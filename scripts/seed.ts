import { prisma, ensureSqlitePragmas } from '../src/core/db';
import { ensureBootstrapAdmin } from '../src/core/auth';
import { DEFAULT_SITE_SETTINGS, DEFAULT_SECTION_CONFIG } from '../src/modules/settings/repository';
import { DEFAULT_PROJECTS } from '../src/modules/projects/repository';
import {
  DEFAULT_STACK_ITEMS,
  DEFAULT_CAPABILITIES,
  DEFAULT_EXPERIENCES,
  DEFAULT_TESTIMONIALS,
  DEFAULT_FAQS,
} from '../src/modules/content/repository';
import { DEFAULT_HEADER_NAV, DEFAULT_FOOTER_NAV } from '../src/modules/navigation/repository';
import { storage } from '../src/core/storage';
import { cacheService } from '../src/core/cache';

async function main() {
  console.log('[seed] Initializing SQLite WAL pragmas and persistent storage layout...');
  await ensureSqlitePragmas();
  await storage.ensureDirectories();

  // Ensure default resume PDF exists in persistent storage
  const resumeKey = 'documents/resume-mohammadreza-alborzi.pdf';
  if (!(await storage.exists(resumeKey))) {
    const minimalPdf = Buffer.from(
      '%PDF-1.4\n1 0 obj<</Type/Catalog/Pages 2 0 R>>endobj\n2 0 obj<</Type/Pages/Count 1/Kids[3 0 R]>>endobj\n3 0 obj<</Type/Page/MediaBox[0 0 612 792]/Parent 2 0 R/Resources<<>>>>endobj\nxref\n0 4\n0000000000 65535 f\n0000000010 00000 n\n0000000060 00000 n\n0000000117 00000 n\ntrailer<</Size 4/Root 1 0 R>>\nstartxref\n200\n%%EOF'
    );
    await storage.put(resumeKey, minimalPdf, 'application/pdf');
    await prisma.mediaAsset.upsert({
      where: { key: resumeKey },
      update: {},
      create: {
        key: resumeKey,
        category: 'DOCUMENT',
        originalName: 'resume-mohammadreza-alborzi.pdf',
        safeFilename: 'resume-mohammadreza-alborzi.pdf',
        mime: 'application/pdf',
        sizeBytes: minimalPdf.length,
        alt: 'Mohammadreza Alborzi Curriculum Vitae',
      },
    });
  }

  // Demo testimonials are for the very first install only, so deleting them is permanent.
  const freshInstall = !(await prisma.siteSettings.findUnique({ where: { id: 'default' } }));

  // 1. Site Settings (idempotent upsert)
  await prisma.siteSettings.upsert({
    where: { id: 'default' },
    update: {},
    create: {
      id: 'default',
      siteTitle: DEFAULT_SITE_SETTINGS.siteTitle,
      ownerName: DEFAULT_SITE_SETTINGS.ownerName,
      ownerTitle: DEFAULT_SITE_SETTINGS.ownerTitle,
      heroLabel: DEFAULT_SITE_SETTINGS.heroLabel,
      headlineStrong: DEFAULT_SITE_SETTINGS.headlineStrong,
      headlineLight: DEFAULT_SITE_SETTINGS.headlineLight,
      heroSub: DEFAULT_SITE_SETTINGS.heroSub,
      heroSubFa: DEFAULT_SITE_SETTINGS.heroSubFa,
      heroCtaLabel: DEFAULT_SITE_SETTINGS.heroCtaLabel,
      heroCtaHref: DEFAULT_SITE_SETTINGS.heroCtaHref,
      heroPortraitKey: DEFAULT_SITE_SETTINGS.heroPortraitKey,
      available: DEFAULT_SITE_SETTINGS.available,
      availabilityLabel: DEFAULT_SITE_SETTINGS.availabilityLabel,
      email: DEFAULT_SITE_SETTINGS.email,
      phone: DEFAULT_SITE_SETTINGS.phone,
      location: DEFAULT_SITE_SETTINGS.location,
      timezone: DEFAULT_SITE_SETTINGS.timezone,
      resumeFileKey: resumeKey,
      videoUrl: DEFAULT_SITE_SETTINGS.videoUrl,
      videoPosterKey: DEFAULT_SITE_SETTINGS.videoPosterKey,
      socialsJson: JSON.stringify(DEFAULT_SITE_SETTINGS.socials),
      countersJson: JSON.stringify(DEFAULT_SITE_SETTINGS.counters),
      sectionNotesFaJson: JSON.stringify(DEFAULT_SITE_SETTINGS.sectionNotesFa),
      sectionConfigJson: JSON.stringify(DEFAULT_SECTION_CONFIG),
      seoTitle: DEFAULT_SITE_SETTINGS.seoTitle,
      seoDescription: DEFAULT_SITE_SETTINGS.seoDescription,
      footerNote: DEFAULT_SITE_SETTINGS.footerNote,
    },
  });

  // 2. Portfolio Projects (only seed on fresh empty table so admin deletions/edits persist across restarts)
  if ((await prisma.project.count()) === 0) {
    for (const p of DEFAULT_PROJECTS) {
      await prisma.project.upsert({
        where: { slug: p.slug },
        update: {},
        create: {
          slug: p.slug,
          title: p.title,
          category: p.category || 'ARCHITECTURE',
          tagline: p.tagline,
          summary: p.summary,
          summaryFa: p.summaryFa || null,
          role: p.role,
          year: p.year,
          coverKey: p.coverKey,
          videoKey: p.videoKey || null,
          galleryJson: JSON.stringify(p.gallery),
          repoUrl: p.repoUrl || null,
          liveUrl: p.liveUrl || null,
          metricsJson: JSON.stringify(p.metrics),
          bulletsJson: JSON.stringify(p.bullets),
          tagsJson: JSON.stringify(p.tags),
          stackJson: JSON.stringify(p.stack),
          featured: p.featured,
          order: p.order,
          status: p.status || 'PUBLISHED',
        },
      });
    }
  }

  // 3. Stack Items
  if ((await prisma.stackItem.count()) === 0) {
    await prisma.stackItem.createMany({
      data: DEFAULT_STACK_ITEMS.map((item) => ({
        name: item.name,
        category: item.category,
        iconKey: item.iconKey,
        proficiency: item.proficiency ?? null,
        order: item.order,
        visible: item.visible,
      })),
    });
  } else {
    // Idempotently replace legacy site-specific SQLite WAL entry if still present from initial seed
    await prisma.stackItem.updateMany({
      where: { iconKey: 'sqlite', name: 'SQLite WAL' },
      data: { name: 'PostgreSQL', category: 'DATA', iconKey: 'postgresql' },
    });
  }

  // 4. Capabilities
  if ((await prisma.capability.count()) === 0) {
    await prisma.capability.createMany({
      data: DEFAULT_CAPABILITIES.map((c) => ({
        title: c.title,
        description: c.description,
        descriptionFa: c.descriptionFa ?? null,
        visualKey: c.visualKey,
        order: c.order,
      })),
    });
  }

  // 5. Experiences
  if ((await prisma.experience.count()) === 0) {
    for (const e of DEFAULT_EXPERIENCES) {
      await prisma.experience.create({
        data: {
          company: e.company,
          role: e.role,
          periodStart: new Date(e.periodStart),
          periodEnd: e.periodEnd ? new Date(e.periodEnd) : null,
          current: e.current,
          bulletsJson: JSON.stringify(e.bullets),
          bulletsFaJson: JSON.stringify(e.bulletsFa || []),
          order: e.order,
        },
      });
    }
  }

  // 6. Testimonials
  if (freshInstall && (await prisma.testimonial.count()) === 0) {
    await prisma.testimonial.createMany({
      data: DEFAULT_TESTIMONIALS.map((t) => ({
        name: t.name,
        role: t.role,
        company: t.company,
        quote: t.quote,
        quoteFa: t.quoteFa ?? null,
        avatarKey: t.avatarKey ?? null,
        rating: t.rating,
        order: t.order,
      })),
    });
  }

  // 7. FAQs
  if ((await prisma.faq.count()) === 0) {
    await prisma.faq.createMany({
      data: DEFAULT_FAQS.map((f) => ({
        question: f.question,
        answer: f.answer,
        answerFa: f.answerFa ?? null,
        order: f.order,
      })),
    });
  }

  // 8. Navigation Items (Header & Footer)
  if ((await prisma.navigationItem.count()) === 0) {
    await prisma.navigationItem.createMany({
      data: [...DEFAULT_HEADER_NAV, ...DEFAULT_FOOTER_NAV].map((n) => ({
        location: n.location,
        label: n.label,
        href: n.href,
        order: n.order,
        visible: n.visible,
        isExternal: n.isExternal,
      })),
    });
  } else {
    // Idempotent self-heal for legacy broken section anchors without touching custom admin links
    await prisma.navigationItem.updateMany({
      where: { href: { in: ['/#work', '#work'] } },
      data: { href: '/#projects' },
    });
    await prisma.navigationItem.updateMany({
      where: { href: { in: ['/#capabilities', '#capabilities'] } },
      data: { href: '/#solutions' },
    });
  }

  // 9. Sample Published CMS Page (/about) — only seed when no CMS pages exist yet
  if ((await prisma.page.count()) === 0) {
    await prisma.page.upsert({
      where: { slug: 'about' },
      update: {},
      create: {
        slug: 'about',
        title: 'Engineering Philosophy & Approach',
        subtitle: 'Deterministic architecture, observable performance, and durable systems design.',
        excerpt: 'How Mohammadreza Alborzi approaches distributed software systems and frontend craft.',
        content:
          'Modern software systems fail far more often from accidental complexity than from raw traffic volume. My engineering practice centers on clear domain boundaries, relational data integrity, and fast feedback loops.\n\nEvery production platform starts with predictable storage, strict runtime validation at trust boundaries, low-latency caching layers, and interfaces engineered to feel effortless at 60 frames per second.',
        contentFa:
          'معماری نرم‌افزار پایدار بر پایه سادگی آگاهانه، یکپارچگی داده‌ها، کشینگ سریع و تجربه کاربری دقیق بنا می‌شود.',
        status: 'PUBLISHED',
        visible: true,
        order: 1,
        publishedAt: new Date(),
        seoTitle: 'Engineering Philosophy | Mohammadreza Alborzi',
        seoDescription: 'Architecture principles and systems engineering methodology.',
      },
    });
  }

  // 10. Optional Env-Driven Initial Admin Bootstrap (never overwrites existing admin)
  const bootstrapResult = await ensureBootstrapAdmin();
  console.log(`[seed] Completed successfully. Admin bootstrap status: ${bootstrapResult.status}`);
}

async function shutdown(): Promise<void> {
  await Promise.allSettled([
    prisma.$disconnect(),
    cacheService.disconnect(),
  ]);
}

main()
  .then(async () => {
    await shutdown();
    process.exit(0);
  })
  .catch(async (err) => {
    console.error('[seed] Failed:', err);
    await shutdown();
    process.exit(1);
  });
