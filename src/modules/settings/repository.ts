import { prisma } from '@/src/core/db';
import { SiteSettingsDTO } from './types';

export const DEFAULT_SITE_SETTINGS: SiteSettingsDTO = {
  id: 'default',
  ownerName: 'Mohammadreza Alborzi',
  ownerTitle: 'Senior Full-Stack Architect',
  heroLabel: 'DISTRIBUTED ARCHITECTURE & CLUSTER ENGINEERING',
  headlineStrong: 'Engineering scalable architecture',
  headlineLight: 'for modern enterprises',
  heroSub:
    'Full-Stack Software Engineer specializing in performant React applications, robust Node.js backend systems, distributed event engines, and cloud optimization.',
  heroSubFa:
    'توسعه‌دهنده ارشد فول‌استک با تمرکز بر سیستم‌های توزیع‌شده با کارایی بالا، معماری‌های منعطف سازمانی و تجربیات کاربری مدرن',
  available: true,
  availabilityLabel: 'Available for Select Engagements',
  email: 'miladalefbusiness@gmail.com',
  phone: '+98 912 000 0000',
  location: 'Tehran, Iran (UTC+3:30) / Remote',
  timezone: 'Asia/Tehran',
  resumeFileKey: 'resume-mohammadreza-alborzi.pdf',
  videoUrl: '/assets/video/philosophy.mp4',
  videoPosterKey: '/assets/aistudio/660481239_1793976995439673_6b3644f6.jpg',
  socials: [
    { label: 'GitHub', href: 'https://github.com' },
    { label: 'LinkedIn', href: 'https://linkedin.com' },
    { label: 'Twitter', href: 'https://x.com' },
    { label: 'Email', href: 'mailto:miladalefbusiness@gmail.com' },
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
  seoTitle: 'Mohammadreza Alborzi | Senior Full-Stack Architect',
  seoDescription: 'Award-tier personal portfolio and headless CMS. Scalable backend architectures, distributed systems, and refined frontend engineering.',
  footerNote: 'Crafted with Next.js App Router, PostgreSQL, Prisma, and Motion.',
};

export async function getSiteSettings(): Promise<SiteSettingsDTO> {
  try {
    const raw = await prisma.siteSettings.findUnique({
      where: { id: 'default' },
    });

    if (!raw) return DEFAULT_SITE_SETTINGS;

    return {
      id: raw.id,
      ownerName: raw.ownerName,
      ownerTitle: raw.ownerTitle,
      heroLabel: raw.heroLabel,
      headlineStrong: raw.headlineStrong,
      headlineLight: raw.headlineLight,
      heroSub: raw.heroSub,
      heroSubFa: raw.heroSubFa || DEFAULT_SITE_SETTINGS.heroSubFa,
      available: raw.available,
      availabilityLabel: raw.availabilityLabel,
      email: raw.email,
      phone: raw.phone,
      location: raw.location,
      timezone: raw.timezone,
      resumeFileKey: raw.resumeFileKey,
      videoUrl: raw.videoUrl,
      videoPosterKey: raw.videoPosterKey,
      socials: (raw.socials as unknown as SiteSettingsDTO['socials']) || DEFAULT_SITE_SETTINGS.socials,
      counters: (raw.counters as unknown as SiteSettingsDTO['counters']) || DEFAULT_SITE_SETTINGS.counters,
      sectionNotesFa: (raw.sectionNotesFa as unknown as SiteSettingsDTO['sectionNotesFa']) || DEFAULT_SITE_SETTINGS.sectionNotesFa,
      seoTitle: raw.seoTitle,
      seoDescription: raw.seoDescription,
      footerNote: raw.footerNote,
    };
  } catch (error) {
    // Fail gracefully: seed-independent query guarantee (Acceptance §8)
    return DEFAULT_SITE_SETTINGS;
  }
}
