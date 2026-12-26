'use server';

import { cookies, headers } from 'next/headers';
import { redirect } from 'next/navigation';
import { revalidatePath } from 'next/cache';
import { z } from 'zod';
import { contactSchema } from '@/src/modules/settings/contact';
import { ACCENT_THEMES } from '@/src/modules/settings/themes';
import { footerSchema } from '@/src/modules/settings/footer';
import {
  ADMIN_SESSION_COOKIE,
  logoutEverywhere,
  requireAdmin,
  updateAdminCredentials,
} from '@/src/core/auth';
import { resolveSessionCookieOptions } from '@/src/core/auth/cookie-options';
import { db } from '@/src/core/db';
import { logAuditEvent } from '@/src/core/audit';
import { cacheService } from '@/src/core/cache';
import {
  verifyRequestOrigin,
  extractClientIp,
  hmacDigest,
  isSafeHref,
  sanitizeSlug,
} from '@/src/core/security';
import { normalizeNavigationHref } from '@/src/modules/navigation/repository';
import { socialChannelsArraySchema } from '@/src/modules/settings/social-channels';

export interface ActionResult {
  ok: boolean;
  message?: string;
  error?: string;
}

async function assertAdminMutation() {
  const hdrs = await headers();
  if (!verifyRequestOrigin(hdrs)) {
    throw new Error('CSRF origin verification failed.');
  }
  const cookieStore = await cookies();
  const token = cookieStore.get(ADMIN_SESSION_COOKIE)?.value;
  const session = await requireAdmin(token);
  if (!session) {
    redirect('/admin/login');
  }
  const ipHash = hmacDigest(extractClientIp(hdrs), 'ip');
  return { session, ipHash, userAgent: hdrs.get('user-agent') || undefined };
}

// =============================================================================
// 1. Authentication Actions
// =============================================================================

export async function logoutEverywhereAction(): Promise<ActionResult> {
  const hdrs = await headers();
  const { session } = await assertAdminMutation();
  const revoked = await logoutEverywhere(session.adminId);
  const cookieStore = await cookies();
  cookieStore.set(ADMIN_SESSION_COOKIE, '', {
    ...resolveSessionCookieOptions(hdrs, false),
    maxAge: 0,
  });
  return { ok: true, message: `Revoked ${revoked} active session(s).` };
}

const credentialsSchema = z.object({
  currentPassword: z.string().min(1, 'Current password is required'),
  newUsername: z.string().min(3).max(60).optional().or(z.literal('')),
  newEmail: z.string().email().optional().or(z.literal('')),
  newName: z.string().min(2).max(100).optional().or(z.literal('')),
  newPassword: z.string().min(12, 'New password must be at least 12 characters').optional().or(z.literal('')),
});

export async function changeAdminCredentialsAction(raw: unknown): Promise<ActionResult> {
  const { session } = await assertAdminMutation();
  const parsed = credentialsSchema.safeParse(raw);
  if (!parsed.success) {
    return { ok: false, error: parsed.error.issues[0]?.message || 'Invalid credential input.' };
  }

  const res = await updateAdminCredentials({
    adminId: session.adminId,
    currentSessionId: session.sessionId,
    currentPassword: parsed.data.currentPassword,
    newUsername: parsed.data.newUsername || undefined,
    newEmail: parsed.data.newEmail || undefined,
    newName: parsed.data.newName || undefined,
    newPassword: parsed.data.newPassword || undefined,
  });

  if (!res.ok) return { ok: false, error: res.error };
  revalidatePath('/admin');
  return { ok: true, message: 'Administrator credentials updated successfully.' };
}

// =============================================================================
// 2. Global Site Settings & Homepage Configuration
// =============================================================================

const siteSettingsSchema = z.object({
  siteTitle: z.string().min(2).max(160),
  ownerName: z.string().min(2).max(120),
  ownerTitle: z.string().min(2).max(120),
  heroLabel: z.string().min(2).max(160),
  headlineStrong: z.string().min(2).max(200),
  headlineLight: z.string().min(2).max(200),
  heroSub: z.string().min(5).max(1000),
  heroSubFa: z.string().max(1000).optional().default(''),
  heroCtaLabel: z.string().min(1).max(60),
  heroCtaHref: z.string().min(1).max(200).refine(isSafeHref, 'Invalid CTA URL'),
  heroPortraitKey: z.string().max(300).optional().default(''),
  experienceImageKey: z.string().max(300).optional().default(''),
  available: z.boolean(),
  availabilityLabel: z.string().min(2).max(120),
  email: z.string().email(),
  phone: z.string().max(60).optional().default(''),
  location: z.string().min(2).max(160),
  timezone: z.string().min(2).max(60),
  resumeFileKey: z.string().max(300).optional().default(''),
  videoUrl: z.string().max(300).optional().default(''),
  videoPosterKey: z.string().max(300).optional().default(''),
  seoTitle: z.string().min(2).max(160),
  seoDescription: z.string().min(5).max(320),
  footerNote: z.string().max(240),
  footer: footerSchema,
  contactPage: contactSchema,
  socialsJson: z.string().optional(),
  sectionConfigJson: z.string().optional(),
});

export async function updateSiteSettingsAction(raw: unknown): Promise<ActionResult> {
  const { session, ipHash } = await assertAdminMutation();
  const parsed = siteSettingsSchema.safeParse(raw);
  if (!parsed.success) {
    return { ok: false, error: parsed.error.issues[0]?.message || 'Invalid settings payload.' };
  }

  const d = parsed.data;

  let validatedSocialsJson: string | undefined;
  let socialsCount: number | undefined;
  if (typeof d.socialsJson === 'string') {
    let decoded: unknown;
    try {
      decoded = JSON.parse(d.socialsJson);
    } catch {
      return { ok: false, error: 'Invalid Network Channels JSON format.' };
    }
    const socialsParsed = socialChannelsArraySchema.safeParse(decoded);
    if (!socialsParsed.success) {
      return {
        ok: false,
        error: socialsParsed.error.issues[0]?.message || 'Invalid Network Channel entry.',
      };
    }
    validatedSocialsJson = JSON.stringify(socialsParsed.data);
    socialsCount = socialsParsed.data.length;
  }

  await db.siteSettings.upsert({
    where: { id: 'default' },
    create: {
      id: 'default',
      siteTitle: d.siteTitle,
      ownerName: d.ownerName,
      ownerTitle: d.ownerTitle,
      heroLabel: d.heroLabel,
      headlineStrong: d.headlineStrong,
      headlineLight: d.headlineLight,
      heroSub: d.heroSub,
      heroSubFa: d.heroSubFa || null,
      heroCtaLabel: d.heroCtaLabel,
      heroCtaHref: d.heroCtaHref,
      heroPortraitKey: d.heroPortraitKey || null,
      experienceImageKey: d.experienceImageKey || null,
      available: d.available,
      availabilityLabel: d.availabilityLabel,
      email: d.email,
      phone: d.phone || null,
      location: d.location,
      timezone: d.timezone,
      resumeFileKey: d.resumeFileKey || null,
      videoUrl: d.videoUrl || null,
      videoPosterKey: d.videoPosterKey || null,
      seoTitle: d.seoTitle,
      seoDescription: d.seoDescription,
      footerNote: d.footerNote,
      footerJson: JSON.stringify(d.footer),
      contactJson: JSON.stringify(d.contactPage),
      socialsJson: validatedSocialsJson ?? '[]',
      sectionConfigJson: d.sectionConfigJson || '[]',
    },
    update: {
      siteTitle: d.siteTitle,
      ownerName: d.ownerName,
      ownerTitle: d.ownerTitle,
      heroLabel: d.heroLabel,
      headlineStrong: d.headlineStrong,
      headlineLight: d.headlineLight,
      heroSub: d.heroSub,
      heroSubFa: d.heroSubFa || null,
      heroCtaLabel: d.heroCtaLabel,
      heroCtaHref: d.heroCtaHref,
      heroPortraitKey: d.heroPortraitKey || null,
      experienceImageKey: d.experienceImageKey || null,
      available: d.available,
      availabilityLabel: d.availabilityLabel,
      email: d.email,
      phone: d.phone || null,
      location: d.location,
      timezone: d.timezone,
      resumeFileKey: d.resumeFileKey || null,
      videoUrl: d.videoUrl || null,
      videoPosterKey: d.videoPosterKey || null,
      seoTitle: d.seoTitle,
      seoDescription: d.seoDescription,
      footerNote: d.footerNote,
      footerJson: JSON.stringify(d.footer),
      contactJson: JSON.stringify(d.contactPage),
      ...(validatedSocialsJson !== undefined ? { socialsJson: validatedSocialsJson } : {}),
      ...(d.sectionConfigJson ? { sectionConfigJson: d.sectionConfigJson } : {}),
    },
  });

  await logAuditEvent({
    actorId: session.adminId,
    actorLabel: `Admin:${session.username}`,
    action: 'SITE_SETTINGS_UPDATED',
    entity: 'SiteSettings',
    entityId: 'default',
    after: {
      siteTitle: d.siteTitle,
      available: d.available,
      ...(socialsCount !== undefined ? { socialsCount } : {}),
    },
    ip: ipHash,
  });

  await cacheService.invalidateNamespace('settings');
  revalidatePath('/');
  revalidatePath('/contact');
  revalidatePath('/admin');
  return { ok: true, message: 'Site settings saved and public cache invalidated.' };
}

// =============================================================================
// 3. Portfolio Projects CRUD
// =============================================================================

const projectSchema = z.object({
  id: z.string().optional(),
  slug: z.string().min(2).max(120),
  title: z.string().min(2).max(160),
  category: z.string().min(2).max(60).default('ARCHITECTURE'),
  tagline: z.string().min(4).max(240),
  summary: z.string().min(10).max(2000),
  summaryFa: z.string().max(2000).optional().default(''),
  role: z.string().min(2).max(120),
  year: z.coerce.number().int().min(2000).max(2100),
  coverKey: z.string().min(1).max(400),
  videoKey: z.string().max(400).optional().default(''),
  repoUrl: z.string().max(300).optional().default(''),
  liveUrl: z.string().max(300).optional().default(''),
  tagsCsv: z.string().optional().default(''),
  stackCsv: z.string().optional().default(''),
  bulletsText: z.string().optional().default(''),
  featured: z.boolean().default(true),
  order: z.coerce.number().int().default(0),
  status: z.enum(['DRAFT', 'PUBLISHED', 'ARCHIVED']).default('PUBLISHED'),
});

export async function updateThemeAccentAction(accent: string): Promise<ActionResult> {
  const { session, ipHash } = await assertAdminMutation();
  if (!ACCENT_THEMES.some((theme) => theme.id === accent)) {
    return { ok: false, error: 'Unknown accent colour.' };
  }

  await db.siteSettings.upsert({
    where: { id: 'default' },
    create: { id: 'default', themeAccent: accent },
    update: { themeAccent: accent },
  });
  await logAuditEvent({
    actorId: session.adminId,
    actorLabel: `Admin:${session.username}`,
    action: 'SITE_SETTINGS_UPDATED',
    entity: 'SiteSettings',
    entityId: 'default',
    after: { themeAccent: accent },
    ip: ipHash,
  });

  await cacheService.invalidateNamespace('settings');
  revalidatePath('/', 'layout');
  return { ok: true, message: 'Accent colour saved.' };
}

export async function upsertProjectAction(raw: unknown): Promise<ActionResult> {
  const { session, ipHash } = await assertAdminMutation();
  const parsed = projectSchema.safeParse(raw);
  if (!parsed.success) {
    return { ok: false, error: parsed.error.issues[0]?.message || 'Invalid project data.' };
  }

  const d = parsed.data;
  const slug = sanitizeSlug(d.slug || d.title);
  if (!slug) return { ok: false, error: 'Project slug cannot be empty.' };

  if (d.repoUrl && !isSafeHref(d.repoUrl)) {
    return { ok: false, error: 'Repository URL must use http:// or https://.' };
  }
  if (d.liveUrl && !isSafeHref(d.liveUrl)) {
    return { ok: false, error: 'Live URL must use http:// or https://.' };
  }

  const tags = d.tagsCsv
    .split(',')
    .map((s) => s.trim())
    .filter(Boolean);
  const stack = d.stackCsv
    .split(',')
    .map((s) => s.trim())
    .filter(Boolean);
  const bullets = d.bulletsText
    .split('\n')
    .map((s) => s.trim())
    .filter(Boolean);

  const payload = {
    slug,
    title: d.title,
    category: d.category,
    tagline: d.tagline,
    summary: d.summary,
    summaryFa: d.summaryFa || null,
    role: d.role,
    year: d.year,
    coverKey: d.coverKey,
    videoKey: d.videoKey || null,
    galleryJson: JSON.stringify([d.coverKey]),
    repoUrl: d.repoUrl || null,
    liveUrl: d.liveUrl || null,
    tagsJson: JSON.stringify(tags),
    stackJson: JSON.stringify(stack),
    bulletsJson: JSON.stringify(bullets),
    featured: d.featured,
    order: d.order,
    status: d.status,
  };

  let savedId: string;
  if (d.id) {
    const updated = await db.project.update({ where: { id: d.id }, data: payload });
    savedId = updated.id;
  } else {
    const created = await db.project.create({ data: payload });
    savedId = created.id;
  }

  await logAuditEvent({
    actorId: session.adminId,
    actorLabel: `Admin:${session.username}`,
    action: d.id ? 'PROJECT_UPDATED' : 'PROJECT_CREATED',
    entity: 'Project',
    entityId: savedId,
    after: { slug, title: d.title, status: d.status },
    ip: ipHash,
  });

  await cacheService.invalidateNamespace('projects');
  revalidatePath('/');
  revalidatePath('/admin');
  return { ok: true, message: d.id ? 'Project updated.' : 'Project created.' };
}

export async function deleteProjectAction(id: string): Promise<ActionResult> {
  const { session, ipHash } = await assertAdminMutation();
  const existing = await db.project.findUnique({ where: { id } });
  if (!existing) return { ok: false, error: 'Project not found.' };

  await db.project.delete({ where: { id } });

  await logAuditEvent({
    actorId: session.adminId,
    actorLabel: `Admin:${session.username}`,
    action: 'PROJECT_DELETED',
    entity: 'Project',
    entityId: id,
    before: { slug: existing.slug, title: existing.title },
    ip: ipHash,
  });

  await cacheService.invalidateNamespace('projects');
  revalidatePath('/');
  revalidatePath('/admin');
  return { ok: true, message: 'Project deleted.' };
}

// =============================================================================
// 4. CMS Pages CRUD
// =============================================================================

const RESERVED_SLUGS = new Set(['admin', 'api', 'contact', 'styleguide', 'sitemap.xml', 'robots.txt']);

const pageSchema = z.object({
  id: z.string().optional(),
  slug: z.string().min(2).max(120),
  title: z.string().min(2).max(160),
  subtitle: z.string().max(240).optional().default(''),
  excerpt: z.string().max(400).optional().default(''),
  content: z.string().min(1),
  contentFa: z.string().optional().default(''),
  featuredImageKey: z.string().max(400).optional().default(''),
  seoTitle: z.string().max(160).optional().default(''),
  seoDescription: z.string().max(320).optional().default(''),
  status: z.enum(['DRAFT', 'PUBLISHED']).default('DRAFT'),
  visible: z.boolean().default(true),
  order: z.coerce.number().int().default(0),
});

export async function upsertPageAction(raw: unknown): Promise<ActionResult> {
  const { session, ipHash } = await assertAdminMutation();
  const parsed = pageSchema.safeParse(raw);
  if (!parsed.success) {
    return { ok: false, error: parsed.error.issues[0]?.message || 'Invalid page payload.' };
  }

  const d = parsed.data;
  const slug = sanitizeSlug(d.slug || d.title);
  if (!slug || RESERVED_SLUGS.has(slug)) {
    return { ok: false, error: `Slug "${slug}" is reserved or invalid.` };
  }

  const data = {
    slug,
    title: d.title,
    subtitle: d.subtitle || null,
    excerpt: d.excerpt || null,
    content: d.content,
    contentFa: d.contentFa || null,
    featuredImageKey: d.featuredImageKey || null,
    seoTitle: d.seoTitle || null,
    seoDescription: d.seoDescription || null,
    status: d.status,
    visible: d.visible,
    order: d.order,
    publishedAt: d.status === 'PUBLISHED' ? new Date() : null,
  };

  let savedId: string;
  if (d.id) {
    const updated = await db.page.update({ where: { id: d.id }, data });
    savedId = updated.id;
  } else {
    const created = await db.page.create({ data });
    savedId = created.id;
  }

  await logAuditEvent({
    actorId: session.adminId,
    actorLabel: `Admin:${session.username}`,
    action: d.id ? 'PAGE_UPDATED' : 'PAGE_CREATED',
    entity: 'Page',
    entityId: savedId,
    after: { slug, title: d.title, status: d.status },
    ip: ipHash,
  });

  await cacheService.invalidateNamespace('pages');
  revalidatePath(`/${slug}`);
  revalidatePath('/sitemap.xml');
  revalidatePath('/admin');
  return { ok: true, message: d.id ? 'Page updated.' : 'Page created.' };
}

export async function deletePageAction(id: string): Promise<ActionResult> {
  const { session, ipHash } = await assertAdminMutation();
  const existing = await db.page.findUnique({ where: { id } });
  if (!existing) return { ok: false, error: 'Page not found.' };

  await db.page.delete({ where: { id } });

  await logAuditEvent({
    actorId: session.adminId,
    actorLabel: `Admin:${session.username}`,
    action: 'PAGE_DELETED',
    entity: 'Page',
    entityId: id,
    before: { slug: existing.slug, title: existing.title },
    ip: ipHash,
  });

  await cacheService.invalidateNamespace('pages');
  revalidatePath(`/${existing.slug}`);
  revalidatePath('/admin');
  return { ok: true, message: 'Page deleted.' };
}

// =============================================================================
// 5. Navigation Management
// =============================================================================

const navItemSchema = z.object({
  id: z.string().optional(),
  location: z.enum(['HEADER', 'FOOTER']),
  label: z.string().min(1).max(60),
  href: z.string().min(1).max(240).refine(isSafeHref, 'Navigation URL is invalid or unsafe.'),
  order: z.coerce.number().int().default(0),
  visible: z.boolean().default(true),
  isExternal: z.boolean().default(false),
});

export async function upsertNavigationItemAction(raw: unknown): Promise<ActionResult> {
  const { session, ipHash } = await assertAdminMutation();
  const parsed = navItemSchema.safeParse(raw);
  if (!parsed.success) {
    return { ok: false, error: parsed.error.issues[0]?.message || 'Invalid navigation item.' };
  }

  const d = parsed.data;
  const payload = {
    location: d.location,
    label: d.label,
    href: normalizeNavigationHref(d.href),
    order: d.order,
    visible: d.visible,
    isExternal: d.isExternal,
  };

  let savedId: string;
  if (d.id) {
    const updated = await db.navigationItem.update({ where: { id: d.id }, data: payload });
    savedId = updated.id;
  } else {
    const created = await db.navigationItem.create({ data: payload });
    savedId = created.id;
  }

  await logAuditEvent({
    actorId: session.adminId,
    actorLabel: `Admin:${session.username}`,
    action: d.id ? 'NAVIGATION_UPDATED' : 'NAVIGATION_CREATED',
    entity: 'NavigationItem',
    entityId: savedId,
    after: payload,
    ip: ipHash,
  });

  await cacheService.invalidateNamespace('navigation');
  revalidatePath('/');
  revalidatePath('/contact');
  revalidatePath('/admin');
  return { ok: true, message: 'Navigation item saved.' };
}

export async function deleteNavigationItemAction(id: string): Promise<ActionResult> {
  const { session, ipHash } = await assertAdminMutation();
  const existing = await db.navigationItem.findUnique({ where: { id } });
  if (!existing) return { ok: false, error: 'Navigation item not found.' };

  await db.navigationItem.delete({ where: { id } });
  await logAuditEvent({
    actorId: session.adminId,
    actorLabel: `Admin:${session.username}`,
    action: 'NAVIGATION_DELETED',
    entity: 'NavigationItem',
    entityId: id,
    before: { label: existing.label, href: existing.href },
    ip: ipHash,
  });

  await cacheService.invalidateNamespace('navigation');
  revalidatePath('/');
  revalidatePath('/contact');
  revalidatePath('/admin');
  return { ok: true, message: 'Navigation item removed.' };
}

// =============================================================================
// 6. Consultation Inbox & Cache Controls
// =============================================================================

export async function updateConsultationStatusAction(
  id: string,
  status: 'NEW' | 'READ' | 'REPLIED' | 'CLOSED',
  note?: string
): Promise<ActionResult> {
  const { session, ipHash } = await assertAdminMutation();
  const existing = await db.consultationRequest.findUnique({ where: { id } });
  if (!existing) return { ok: false, error: 'Consultation inquiry not found.' };

  await db.consultationRequest.update({
    where: { id },
    data: { status, ...(note !== undefined ? { note } : {}) },
  });

  await logAuditEvent({
    actorId: session.adminId,
    actorLabel: `Admin:${session.username}`,
    action: 'CONSULTATION_STATUS_UPDATED',
    entity: 'ConsultationRequest',
    entityId: id,
    before: { status: existing.status },
    after: { status },
    ip: ipHash,
  });

  revalidatePath('/admin');
  return { ok: true, message: `Status updated to ${status}.` };
}

export async function flushPublicCacheAction(): Promise<ActionResult> {
  const { session, ipHash } = await assertAdminMutation();
  await cacheService.invalidateAllPublic();
  revalidatePath('/');
  revalidatePath('/contact');

  await logAuditEvent({
    actorId: session.adminId,
    actorLabel: `Admin:${session.username}`,
    action: 'CACHE_FLUSHED',
    entity: 'CacheService',
    ip: ipHash,
  });

  return { ok: true, message: 'Public cache flushed and routes revalidated.' };
}

// =============================================================================
// 7. Tech Stack CMS CRUD
// =============================================================================

const stackItemSchema = z.object({
  id: z.string().optional(),
  name: z.string().trim().min(1, 'Technology name is required.').max(60),
  category: z.enum(['LANGUAGE', 'FRONTEND', 'BACKEND', 'DATA', 'CLOUD', 'DEVOPS']),
  iconKey: z
    .string()
    .trim()
    .toLowerCase()
    .min(1, 'Icon key is required.')
    .max(40)
    .regex(/^[a-z0-9-]+$/, 'Icon key may only contain lowercase letters, numbers, and hyphens.'),
  proficiency: z.coerce.number().int().min(1).max(100).optional().nullable(),
  order: z.coerce.number().int().min(0).max(9999).default(0),
  visible: z.boolean().default(true),
});

export async function upsertStackItemAction(raw: unknown): Promise<ActionResult> {
  const { session, ipHash } = await assertAdminMutation();
  const parsed = stackItemSchema.safeParse(raw);
  if (!parsed.success) {
    return { ok: false, error: parsed.error.issues[0]?.message || 'Invalid stack item payload.' };
  }

  const d = parsed.data;
  const payload = {
    name: d.name,
    category: d.category,
    iconKey: d.iconKey,
    proficiency: d.proficiency ?? null,
    order: d.order,
    visible: d.visible,
  };

  let savedId: string;
  if (d.id) {
    const existing = await db.stackItem.findUnique({ where: { id: d.id } });
    if (!existing) return { ok: false, error: 'Technology item not found.' };
    const updated = await db.stackItem.update({ where: { id: d.id }, data: payload });
    savedId = updated.id;
  } else {
    const created = await db.stackItem.create({ data: payload });
    savedId = created.id;
  }

  await logAuditEvent({
    actorId: session.adminId,
    actorLabel: `Admin:${session.username}`,
    action: d.id ? 'STACK_ITEM_UPDATED' : 'STACK_ITEM_CREATED',
    entity: 'StackItem',
    entityId: savedId,
    after: payload,
    ip: ipHash,
  });

  await cacheService.invalidateNamespace('content');
  revalidatePath('/');
  revalidatePath('/admin');
  return { ok: true, message: d.id ? 'Technology updated.' : 'Technology added to stack.' };
}

export async function deleteStackItemAction(id: string): Promise<ActionResult> {
  const { session, ipHash } = await assertAdminMutation();
  const existing = await db.stackItem.findUnique({ where: { id } });
  if (!existing) return { ok: false, error: 'Technology item not found.' };

  await db.stackItem.delete({ where: { id } });

  await logAuditEvent({
    actorId: session.adminId,
    actorLabel: `Admin:${session.username}`,
    action: 'STACK_ITEM_DELETED',
    entity: 'StackItem',
    entityId: id,
    before: { name: existing.name, category: existing.category, iconKey: existing.iconKey },
    ip: ipHash,
  });

  await cacheService.invalidateNamespace('content');
  revalidatePath('/');
  revalidatePath('/admin');
  return { ok: true, message: 'Technology removed from stack.' };
}

// =============================================================================
// Testimonials
// =============================================================================

const testimonialSchema = z.object({
  id: z.string().max(80).optional(),
  name: z.string().trim().min(2, 'Name is required.').max(100),
  role: z.string().trim().max(100),
  company: z.string().trim().max(100),
  quote: z.string().trim().min(5, 'The quote is required.').max(1000),
  quoteFa: z.string().trim().max(1000),
  avatarKey: z.string().trim().max(400),
  order: z.coerce.number().int().min(0).max(1000),
});

async function publishTestimonials() {
  await cacheService.invalidateNamespace('content');
  revalidatePath('/');
  revalidatePath('/admin');
}

export async function upsertTestimonialAction(raw: unknown): Promise<ActionResult> {
  const { session, ipHash } = await assertAdminMutation();
  const parsed = testimonialSchema.safeParse(raw);
  if (!parsed.success) {
    return { ok: false, error: parsed.error.issues[0]?.message || 'Invalid testimonial.' };
  }

  const { id, ...d } = parsed.data;
  const data = { ...d, quoteFa: d.quoteFa || null, avatarKey: d.avatarKey || null };
  if (id && !(await db.testimonial.findUnique({ where: { id } }))) {
    return { ok: false, error: 'Testimonial not found.' };
  }
  const saved = id
    ? await db.testimonial.update({ where: { id }, data })
    : await db.testimonial.create({ data });

  await logAuditEvent({
    actorId: session.adminId,
    actorLabel: `Admin:${session.username}`,
    action: id ? 'TESTIMONIAL_UPDATED' : 'TESTIMONIAL_CREATED',
    entity: 'Testimonial',
    entityId: saved.id,
    after: { name: saved.name },
    ip: ipHash,
  });
  await publishTestimonials();
  return { ok: true, message: 'Testimonial saved.' };
}

export async function deleteTestimonialAction(id: string): Promise<ActionResult> {
  const { session, ipHash } = await assertAdminMutation();
  const existing = await db.testimonial.findUnique({ where: { id } });
  if (!existing) return { ok: false, error: 'Testimonial not found.' };

  await db.testimonial.delete({ where: { id } });
  await logAuditEvent({
    actorId: session.adminId,
    actorLabel: `Admin:${session.username}`,
    action: 'TESTIMONIAL_DELETED',
    entity: 'Testimonial',
    entityId: id,
    before: { name: existing.name },
    ip: ipHash,
  });
  await publishTestimonials();
  return { ok: true, message: 'Testimonial deleted.' };
}
