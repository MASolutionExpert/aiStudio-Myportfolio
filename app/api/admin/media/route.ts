import crypto from 'node:crypto';
import path from 'node:path';
import { NextRequest, NextResponse } from 'next/server';
import { cookies } from 'next/headers';
import { db } from '@/src/core/db';
import { ADMIN_SESSION_COOKIE, requireAdmin } from '@/src/core/auth';
import {
  storage,
  validateUploadFile,
  generateOpaqueMediaKey,
  StorageValidationError,
} from '@/src/core/storage';
import { getPublicMediaUrl } from '@/src/core/storage/media-url';
import { verifyRequestOrigin, extractClientIp, hmacDigest } from '@/src/core/security';
import { logAuditEvent } from '@/src/core/audit';
import { cacheService } from '@/src/core/cache';

export const dynamic = 'force-dynamic';

async function getAuthenticatedAdmin() {
  const cookieStore = await cookies();
  const token = cookieStore.get(ADMIN_SESSION_COOKIE)?.value;
  return requireAdmin(token);
}

async function collectReferencedMediaKeys(): Promise<Set<string>> {
  const used = new Set<string>();
  const [settings, projects, pages, testimonials] = await Promise.all([
    db.siteSettings.findUnique({ where: { id: 'default' } }),
    db.project.findMany({
      select: { coverKey: true, videoKey: true, galleryJson: true },
    }),
    db.page.findMany({ select: { featuredImageKey: true } }),
    db.testimonial.findMany({ select: { avatarKey: true } }),
  ]);

  if (settings) {
    for (const k of [
      settings.logoKey,
      settings.faviconKey,
      settings.heroPortraitKey,
      settings.experienceImageKey,
      settings.resumeFileKey,
      settings.videoUrl,
      settings.videoPosterKey,
      settings.ogImageKey,
    ]) {
      if (k) used.add(k.replace(/^.*\/api\/media\//, ''));
    }
  }

  for (const p of projects) {
    if (p.coverKey) used.add(p.coverKey);
    if (p.videoKey) used.add(p.videoKey);
    try {
      const gallery = JSON.parse(p.galleryJson) as string[];
      if (Array.isArray(gallery)) {
        for (const item of gallery) {
          if (typeof item === 'string') used.add(item);
        }
      }
    } catch {
      // Ignore invalid JSON
    }
  }

  for (const pg of pages) {
    if (pg.featuredImageKey) used.add(pg.featuredImageKey);
  }
  for (const t of testimonials) {
    if (t.avatarKey) used.add(t.avatarKey);
  }

  return used;
}

export async function GET(req: NextRequest) {
  const admin = await getAuthenticatedAdmin();
  if (!admin) {
    return NextResponse.json({ error: 'Unauthorized' }, { status: 401 });
  }

  const category = req.nextUrl.searchParams.get('category');
  const query = req.nextUrl.searchParams.get('q')?.trim().toLowerCase() || '';

  const [assets, usedKeys] = await Promise.all([
    db.mediaAsset.findMany({
      where: category && category !== 'ALL' ? { category } : undefined,
      orderBy: { createdAt: 'desc' },
    }),
    collectReferencedMediaKeys(),
  ]);

  const filtered = query
    ? assets.filter(
        (a) =>
          a.originalName.toLowerCase().includes(query) ||
          a.key.toLowerCase().includes(query) ||
          (a.alt || '').toLowerCase().includes(query)
      )
    : assets;

  const stats = assets.reduce(
    (acc, a) => {
      acc.totalBytes += a.sizeBytes;
      acc.totalCount += 1;
      acc.byCategory[a.category] = (acc.byCategory[a.category] || 0) + 1;
      return acc;
    },
    { totalBytes: 0, totalCount: 0, byCategory: {} as Record<string, number> }
  );

  return NextResponse.json(
    {
      assets: filtered.map((a) => ({
        ...a,
        url: getPublicMediaUrl(a.key),
        isOrphan: !usedKeys.has(a.key) && !usedKeys.has(getPublicMediaUrl(a.key)),
      })),
      stats,
    },
    { headers: { 'Cache-Control': 'no-store' } }
  );
}

export async function POST(req: NextRequest) {
  if (!verifyRequestOrigin(req.headers)) {
    return NextResponse.json({ error: 'Forbidden origin' }, { status: 403 });
  }

  const admin = await getAuthenticatedAdmin();
  if (!admin) {
    return NextResponse.json({ error: 'Unauthorized' }, { status: 401 });
  }

  try {
    const formData = await req.formData();
    const file = formData.get('file');
    const alt = String(formData.get('alt') || '').trim().slice(0, 240);

    if (!(file instanceof File)) {
      return NextResponse.json({ error: 'Missing file in multipart form data.' }, { status: 400 });
    }

    const arrayBuffer = await file.arrayBuffer();
    const buffer = Buffer.from(arrayBuffer);

    const spec = validateUploadFile({
      originalName: file.name,
      mimeType: file.type,
      data: buffer,
    });

    const ext = path.extname(file.name).toLowerCase() || spec.extensions[0];
    const key = generateOpaqueMediaKey(spec.subdir, ext);
    const safeFilename = path.basename(key);
    const sha256 = crypto.createHash('sha256').update(buffer).digest('hex');

    await storage.ensureDirectories();
    await storage.put(key, buffer, spec.mime);

    const asset = await db.mediaAsset.create({
      data: {
        key,
        category: spec.category,
        originalName: file.name.slice(0, 200),
        safeFilename,
        mime: spec.mime,
        sizeBytes: buffer.length,
        alt: alt || file.name.replace(/\.[^.]+$/, ''),
        sha256,
      },
    });

    await logAuditEvent({
      actorId: admin.adminId,
      actorLabel: `Admin:${admin.username}`,
      action: 'MEDIA_UPLOADED',
      entity: 'MediaAsset',
      entityId: asset.id,
      after: { key: asset.key, mime: asset.mime, sizeBytes: asset.sizeBytes },
      ip: hmacDigest(extractClientIp(req.headers), 'ip'),
    });

    await cacheService.invalidateAllPublic();

    return NextResponse.json(
      {
        asset: {
          ...asset,
          url: getPublicMediaUrl(asset.key),
          isOrphan: true,
        },
      },
      { status: 201, headers: { 'Cache-Control': 'no-store' } }
    );
  } catch (err) {
    if (err instanceof StorageValidationError) {
      return NextResponse.json({ error: err.message }, { status: 400 });
    }
    return NextResponse.json({ error: 'Failed to store uploaded media asset.' }, { status: 500 });
  }
}

export async function PATCH(req: NextRequest) {
  if (!verifyRequestOrigin(req.headers)) {
    return NextResponse.json({ error: 'Forbidden origin' }, { status: 403 });
  }

  const admin = await getAuthenticatedAdmin();
  if (!admin) {
    return NextResponse.json({ error: 'Unauthorized' }, { status: 401 });
  }

  const body = (await req.json().catch(() => null)) as { id?: string; alt?: string } | null;
  if (!body?.id) {
    return NextResponse.json({ error: 'Asset ID required.' }, { status: 400 });
  }

  const existing = await db.mediaAsset.findUnique({ where: { id: body.id } });
  if (!existing) {
    return NextResponse.json({ error: 'Media asset not found.' }, { status: 404 });
  }

  const updated = await db.mediaAsset.update({
    where: { id: body.id },
    data: { alt: String(body.alt || '').trim().slice(0, 240) },
  });

  await logAuditEvent({
    actorId: admin.adminId,
    actorLabel: `Admin:${admin.username}`,
    action: 'MEDIA_METADATA_UPDATED',
    entity: 'MediaAsset',
    entityId: updated.id,
    after: { alt: updated.alt },
  });

  return NextResponse.json({ asset: { ...updated, url: getPublicMediaUrl(updated.key) } });
}

export async function DELETE(req: NextRequest) {
  if (!verifyRequestOrigin(req.headers)) {
    return NextResponse.json({ error: 'Forbidden origin' }, { status: 403 });
  }

  const admin = await getAuthenticatedAdmin();
  if (!admin) {
    return NextResponse.json({ error: 'Unauthorized' }, { status: 401 });
  }

  const id = req.nextUrl.searchParams.get('id');
  if (!id) {
    return NextResponse.json({ error: 'Asset ID required.' }, { status: 400 });
  }

  const existing = await db.mediaAsset.findUnique({ where: { id } });
  if (!existing) {
    return NextResponse.json({ error: 'Media asset not found.' }, { status: 404 });
  }

  await storage.delete(existing.key);
  if (existing.thumbnailKey) {
    await storage.delete(existing.thumbnailKey);
  }
  await db.mediaAsset.delete({ where: { id } });

  await logAuditEvent({
    actorId: admin.adminId,
    actorLabel: `Admin:${admin.username}`,
    action: 'MEDIA_DELETED',
    entity: 'MediaAsset',
    entityId: existing.id,
    before: { key: existing.key, originalName: existing.originalName },
    ip: hmacDigest(extractClientIp(req.headers), 'ip'),
  });

  await cacheService.invalidateAllPublic();

  return NextResponse.json({ ok: true });
}
