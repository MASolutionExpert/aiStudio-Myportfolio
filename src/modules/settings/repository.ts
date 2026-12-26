import { getAccent } from './themes';
import { prisma, ensureSqlitePragmas } from '@/src/core/db';
import { cacheService } from '@/src/core/cache';
import { logger, warnDbFallback } from '@/src/core/logging';
import { getPublicMediaUrl } from '@/src/core/storage/media-url';
import { HomepageSectionConfig, SiteSettingsDTO } from './types';
import { DEFAULT_CONTACT, parseContact } from './contact';
import { DEFAULT_FOOTER, parseFooter } from './footer';
import { normalizeSocialLinks } from './social-channels';

export const DEFAULT_SECTION_CONFIG: HomepageSectionConfig[] = [
  { key: 'hero', label: 'Hero Showcase', visible: true, order: 1 },
  { key: 'work', label: 'Featured Projects', visible: true, order: 2 },
  { key: 'stack', label: 'Tech Stack Marquee', visible: true, order: 3 },
  { key: 'capabilities', label: 'Core Capabilities', visible: true, order: 4 },
  { key: 'experience', label: 'Experience Timeline', visible: true, order: 5 },
  { key: 'film', label: 'Philosophy Film', visible: true, order: 6 },
  { key: 'impact', label: 'Metrics & Testimonials', visible: true, order: 7 },
  { key: 'cta', label: 'Final Consultation CTA', visible: true, order: 8 },
];

export const DEFAULT_SITE_SETTINGS: SiteSettingsDTO = {
  id: 'default',
  siteTitle: 'Mohammadreza Alborzi — Senior Full-Stack Architect',
  ownerName: 'Mohammadreza Alborzi',
  ownerTitle: 'Senior Full-Stack Architect',
  logoKey: null,
  faviconKey: null,
  heroLabel: 'DISTRIBUTED ARCHITECTURE & CLUSTER ENGINEERING',
  headlineStrong: 'Engineering scalable architecture',
  headlineLight: 'for modern enterprises',
  heroSub:
    'Full-Stack Software Engineer specializing in performant React applications, robust Node.js backend systems, distributed event engines, and cloud optimization.',
  heroSubFa:
    'توسعه‌دهنده ارشد فول‌استک با تمرکز بر سیستم‌های توزیع‌شده با کارایی بالا، معماری‌های منعطف سازمانی و تجربیات کاربری مدرن',
  heroCtaLabel: 'Book Consultation',
  heroCtaHref: '/contact',
  heroPortraitKey: '/assets/aistudio/13d30df188c6481f35a415aa33121ba5_95fabf98.jpg',
  experienceImageKey: '/assets/aistudio/13d30df188c6481f35a415aa33121ba5_95fabf98.jpg',
  available: true,
  availabilityLabel: 'Available for Select Engagements',
  email: 'miladalefbusiness@gmail.com',
  phone: null,
  location: 'Tehran, Iran (UTC+3:30) / Remote',
  timezone: 'Asia/Tehran',
  resumeFileKey: 'resume-mohammadreza-alborzi.pdf',
  videoUrl: '/assets/video/philosophy.mp4',
  videoPosterKey: '/assets/aistudio/660481239_1793976995439673_6b3644f6.jpg',
  socials: [
    { label: 'GitHub', href: 'https://github.com/MASolutionExpert', iconKey: 'github' },
    { label: 'LinkedIn', href: 'https://linkedin.com', iconKey: 'linkedin' },
    { label: 'X / Twitter', href: 'https://x.com', iconKey: 'x' },
    { label: 'Email', href: 'mailto:miladalefbusiness@gmail.com', iconKey: 'email' },
  ],
  counters: [
    { label: 'Daily Events Processed', value: 40, suffix: 'M+', sublabel: 'sub-10ms latency' },
    { label: 'Service Availability', value: 99.99, decimals: 2, suffix: '%', sublabel: 'mission-critical uptime' },
    { label: 'Production Releases', value: 180, suffix: '+', sublabel: 'zero-downtime deploys' },
    { label: 'Years Engineering', value: 12, suffix: '+', sublabel: 'scalable full-stack systems' },
  ],
  sectionNotesFa: {
    hero: 'توسعه‌دهنده ارشد فول‌استک با تمرکز بر سیستم‌های توزیع‌شده با کارایی بالا و معماری پایدار',
    work: 'مجموعه‌ای گزیده از سیستم‌های پرترافیک و راهکارهای مهندسی نرم‌افزار در مقیاس سازمانی',
    stack: 'تکنولوژی‌های روز مورد استفاده در لایه‌های مختلف پردازش، فرانت‌اند تعاملی و ابزارهای ابری',
    capabilities: 'تمرکز بر کارایی واقعی، مقیاس‌پذیری زیرساخت و تصمیم‌گیری‌های مهندسی هم‌راستا با رشد کسب‌وکار',
    experience: 'سوابق کلیدی رهبری فنی و توسعه زیرساخت در شرکت‌های پیشرو و استارتاپ‌های بزرگ',
    film: 'ویدیویی کوتاه درباره اصول معماری نرم‌افزار، سادگی در طراحی و دوری از پیچیدگی‌های بی‌مورد',
    impact: 'نتایج عملکردی قابل اندازه‌گیری و رضایت کارفرمایان از پایداری سامانه‌های تحویل داده شده',
  },
  sectionConfig: DEFAULT_SECTION_CONFIG,
  seoTitle: 'Mohammadreza Alborzi | Senior Full-Stack Architect',
  seoDescription:
    'Award-tier personal portfolio and headless CMS. Scalable backend architectures, distributed systems, and refined frontend engineering.',
  ogImageKey: null,
  footerNote: 'Crafted with Next.js, SQLite and Prisma.',
  footer: DEFAULT_FOOTER,
  contactPage: DEFAULT_CONTACT,
  themeAccent: 'cherry',
};

function safeJsonParse<T>(raw: string | null | undefined, fallback: T): T {
  if (!raw) return fallback;
  try {
    return JSON.parse(raw) as T;
  } catch (error) {
    warnDbFallback('settings', error);
    return fallback;
  }
}

export async function getSiteSettings(): Promise<SiteSettingsDTO> {
  return cacheService.getOrSet('settings', 'default', async () => {
    try {
      await ensureSqlitePragmas();
      const raw = await prisma.siteSettings.findUnique({
        where: { id: 'default' },
      });

      if (!raw) {
        logger.warn('Repository read returned no rows; serving fallback defaults', {
          metadata: { source: 'settings', reason: 'empty-result' },
        });
        return DEFAULT_SITE_SETTINGS;
      }

      const parsedSectionConfig = safeJsonParse<HomepageSectionConfig[]>(
        raw.sectionConfigJson,
        DEFAULT_SECTION_CONFIG
      );

      return {
        id: raw.id,
        siteTitle: raw.siteTitle || DEFAULT_SITE_SETTINGS.siteTitle,
        ownerName: raw.ownerName,
        ownerTitle: raw.ownerTitle,
        logoKey: raw.logoKey ? getPublicMediaUrl(raw.logoKey) : null,
        faviconKey: raw.faviconKey ? getPublicMediaUrl(raw.faviconKey) : null,
        heroLabel: raw.heroLabel,
        headlineStrong: raw.headlineStrong,
        headlineLight: raw.headlineLight,
        heroSub: raw.heroSub,
        heroSubFa: raw.heroSubFa || DEFAULT_SITE_SETTINGS.heroSubFa,
        heroCtaLabel: raw.heroCtaLabel || DEFAULT_SITE_SETTINGS.heroCtaLabel,
        heroCtaHref: raw.heroCtaHref || DEFAULT_SITE_SETTINGS.heroCtaHref,
        heroPortraitKey: raw.heroPortraitKey
          ? getPublicMediaUrl(raw.heroPortraitKey)
          : DEFAULT_SITE_SETTINGS.heroPortraitKey,
        experienceImageKey: raw.experienceImageKey
          ? getPublicMediaUrl(raw.experienceImageKey)
          : DEFAULT_SITE_SETTINGS.experienceImageKey,
        available: raw.available,
        availabilityLabel: raw.availabilityLabel,
        email: raw.email,
        phone: raw.phone,
        location: raw.location,
        timezone: raw.timezone,
        resumeFileKey: raw.resumeFileKey,
        videoUrl: raw.videoUrl ? getPublicMediaUrl(raw.videoUrl) : null,
        videoPosterKey: raw.videoPosterKey
          ? getPublicMediaUrl(raw.videoPosterKey)
          : DEFAULT_SITE_SETTINGS.videoPosterKey,
        socials: normalizeSocialLinks(
          safeJsonParse<unknown>(raw.socialsJson, DEFAULT_SITE_SETTINGS.socials),
          DEFAULT_SITE_SETTINGS.socials
        ),
        counters: safeJsonParse(raw.countersJson, DEFAULT_SITE_SETTINGS.counters),
        sectionNotesFa: safeJsonParse(raw.sectionNotesFaJson, DEFAULT_SITE_SETTINGS.sectionNotesFa),
        sectionConfig:
          parsedSectionConfig.length > 0 ? parsedSectionConfig : DEFAULT_SECTION_CONFIG,
        seoTitle: raw.seoTitle,
        seoDescription: raw.seoDescription,
        ogImageKey: raw.ogImageKey ? getPublicMediaUrl(raw.ogImageKey) : null,
        footerNote: raw.footerNote,
        footer: parseFooter(raw.footerJson),
        contactPage: parseContact(raw.contactJson),
        themeAccent: getAccent(raw.themeAccent).id,
      };
    } catch (error) {
      warnDbFallback('settings', error);
      return DEFAULT_SITE_SETTINGS;
    }
  });
}
