import { cookies } from 'next/headers';
import { redirect } from 'next/navigation';
import { ADMIN_SESSION_COOKIE, requireAdmin } from '@/src/core/auth';
import { db, checkDatabaseHealth } from '@/src/core/db';
import { cacheService } from '@/src/core/cache';
import { getSiteSettings } from '@/src/modules/settings/repository';
import { getPublicMediaUrl } from '@/src/core/storage/media-url';
import { AdminWorkspace } from './_components/AdminWorkspace';

export const dynamic = 'force-dynamic';

function parseArray(raw: string): string[] {
  try {
    const parsed = JSON.parse(raw);
    return Array.isArray(parsed) ? parsed.map(String) : [];
  } catch {
    return [];
  }
}

export default async function AdminDashboardPage() {
  const cookieStore = await cookies();
  const token = cookieStore.get(ADMIN_SESSION_COOKIE)?.value;
  const admin = await requireAdmin(token);

  if (!admin) {
    redirect('/admin/login');
  }

  const [
    settings,
    projects,
    stackItems,
    testimonials,
    pages,
    navItems,
    consultations,
    mediaAssets,
    auditEvents,
    dbHealth,
    cacheHealth,
  ] = await Promise.all([
    getSiteSettings(),
    db.project.findMany({ orderBy: { order: 'asc' } }),
    db.stackItem.findMany({ orderBy: { order: 'asc' } }),
    db.testimonial.findMany({ orderBy: { order: 'asc' } }),
    db.page.findMany({ orderBy: [{ order: 'asc' }, { updatedAt: 'desc' }] }),
    db.navigationItem.findMany({ orderBy: [{ location: 'asc' }, { order: 'asc' }] }),
    db.consultationRequest.findMany({ orderBy: { createdAt: 'desc' }, take: 50 }),
    db.mediaAsset.findMany({ orderBy: { createdAt: 'desc' }, take: 100 }),
    db.auditEvent.findMany({ orderBy: { createdAt: 'desc' }, take: 30 }),
    checkDatabaseHealth(),
    cacheService.getHealth(),
  ]);

  // Identify media references for orphan badges
  const referencedKeys = new Set<string>();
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
    if (k) referencedKeys.add(k.replace(/^.*\/api\/media\//, ''));
  }
  for (const p of projects) {
    if (p.coverKey) referencedKeys.add(p.coverKey);
    if (p.videoKey) referencedKeys.add(p.videoKey);
  }
  for (const t of testimonials) {
    if (t.avatarKey) referencedKeys.add(t.avatarKey);
  }
  for (const pg of pages) {
    if (pg.featuredImageKey) referencedKeys.add(pg.featuredImageKey);
  }

  return (
    <AdminWorkspace
      admin={{
        adminId: admin.adminId,
        username: admin.username,
        email: admin.email,
        name: admin.name,
      }}
      settings={settings}
      projects={projects.map((p) => ({
        id: p.id,
        slug: p.slug,
        title: p.title,
        category: p.category,
        tagline: p.tagline,
        summary: p.summary,
        summaryFa: p.summaryFa || '',
        role: p.role,
        year: p.year,
        coverKey: p.coverKey,
        videoKey: p.videoKey || '',
        repoUrl: p.repoUrl || '',
        liveUrl: p.liveUrl || '',
        tagsCsv: parseArray(p.tagsJson).join(', '),
        stackCsv: parseArray(p.stackJson).join(', '),
        bulletsText: parseArray(p.bulletsJson).join('\n'),
        featured: p.featured,
        order: p.order,
        status: (p.status as 'DRAFT' | 'PUBLISHED' | 'ARCHIVED') || 'PUBLISHED',
      }))}
      stackItems={stackItems.map((s) => ({
        id: s.id,
        name: s.name,
        category: s.category as 'LANGUAGE' | 'FRONTEND' | 'BACKEND' | 'DATA' | 'CLOUD' | 'DEVOPS',
        iconKey: s.iconKey,
        proficiency: s.proficiency,
        order: s.order,
        visible: s.visible,
      }))}
      testimonials={testimonials.map((t) => ({
        id: t.id,
        name: t.name,
        role: t.role,
        company: t.company,
        quote: t.quote,
        quoteFa: t.quoteFa || '',
        avatarKey: t.avatarKey || '',
        order: t.order,
      }))}
      pages={pages.map((pg) => ({
        id: pg.id,
        slug: pg.slug,
        title: pg.title,
        subtitle: pg.subtitle || '',
        excerpt: pg.excerpt || '',
        content: pg.content,
        contentFa: pg.contentFa || '',
        featuredImageKey: pg.featuredImageKey || '',
        seoTitle: pg.seoTitle || '',
        seoDescription: pg.seoDescription || '',
        status: pg.status === 'PUBLISHED' ? 'PUBLISHED' : 'DRAFT',
        visible: pg.visible,
        order: pg.order,
        updatedAt: pg.updatedAt.toISOString(),
      }))}
      navItems={navItems.map((n) => ({
        id: n.id,
        location: n.location === 'FOOTER' ? 'FOOTER' : 'HEADER',
        label: n.label,
        href: n.href,
        order: n.order,
        visible: n.visible,
        isExternal: n.isExternal,
      }))}
      consultations={consultations.map((c) => ({
        id: c.id,
        code: c.code,
        name: c.name,
        email: c.email,
        company: c.company,
        budget: c.budget,
        projectType: c.projectType,
        message: c.message,
        status: (c.status as 'NEW' | 'READ' | 'REPLIED' | 'CLOSED') || 'NEW',
        note: c.note,
        createdAt: c.createdAt.toISOString(),
      }))}
      initialMedia={mediaAssets.map((m) => {
        const url = getPublicMediaUrl(m.key);
        return {
          id: m.id,
          key: m.key,
          category: m.category,
          originalName: m.originalName,
          mime: m.mime,
          sizeBytes: m.sizeBytes,
          alt: m.alt,
          url,
          isOrphan: !referencedKeys.has(m.key) && !referencedKeys.has(url),
          createdAt: m.createdAt.toISOString(),
        };
      })}
      auditEvents={auditEvents.map((e) => ({
        id: e.id,
        actorLabel: e.actorLabel,
        action: e.action,
        entity: e.entity,
        entityId: e.entityId,
        createdAt: e.createdAt.toISOString(),
      }))}
      systemHealth={{
        dbOk: dbHealth.ok,
        journalMode: dbHealth.journalMode || 'wal',
        cacheBackend: cacheHealth.backend,
      }}
    />
  );
}
