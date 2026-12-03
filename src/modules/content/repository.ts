import { prisma, ensureSqlitePragmas } from '@/src/core/db';
import { cacheService } from '@/src/core/cache';
import { logger, warnDbFallback } from '@/src/core/logging';
import { getPublicMediaUrl } from '@/src/core/storage/media-url';
import { StackItemDTO, CapabilityDTO, ExperienceDTO, TestimonialDTO, FaqDTO } from './types';

function safeJsonParse<T>(raw: string | null | undefined, fallback: T): T {
  if (!raw) return fallback;
  try {
    return JSON.parse(raw) as T;
  } catch (error) {
    warnDbFallback('content', error);
    return fallback;
  }
}

export const DEFAULT_STACK_ITEMS: StackItemDTO[] = [
  { id: 'stk-1', name: 'TypeScript', category: 'LANGUAGE', iconKey: 'typescript', proficiency: 98, order: 1, visible: true },
  { id: 'stk-2', name: 'Next.js', category: 'FRONTEND', iconKey: 'nextjs', proficiency: 96, order: 2, visible: true },
  { id: 'stk-3', name: 'React 19', category: 'FRONTEND', iconKey: 'react', proficiency: 96, order: 3, visible: true },
  { id: 'stk-4', name: 'Node.js', category: 'BACKEND', iconKey: 'nodejs', proficiency: 95, order: 4, visible: true },
  { id: 'stk-5', name: 'Go', category: 'LANGUAGE', iconKey: 'go', proficiency: 90, order: 5, visible: true },
  { id: 'stk-6', name: 'Rust', category: 'LANGUAGE', iconKey: 'rust', proficiency: 85, order: 6, visible: true },
  { id: 'stk-7', name: 'Python', category: 'LANGUAGE', iconKey: 'python', proficiency: 91, order: 7, visible: true },
  { id: 'stk-8', name: 'Tailwind CSS', category: 'FRONTEND', iconKey: 'tailwindcss', proficiency: 95, order: 8, visible: true },
  { id: 'stk-9', name: 'PostgreSQL', category: 'DATA', iconKey: 'postgresql', proficiency: 95, order: 9, visible: true },
  { id: 'stk-10', name: 'Redis', category: 'DATA', iconKey: 'redis', proficiency: 93, order: 10, visible: true },
  { id: 'stk-11', name: 'GraphQL', category: 'BACKEND', iconKey: 'graphql', proficiency: 89, order: 11, visible: true },
  { id: 'stk-12', name: 'tRPC', category: 'BACKEND', iconKey: 'trpc', proficiency: 92, order: 12, visible: true },
  { id: 'stk-13', name: 'NestJS', category: 'BACKEND', iconKey: 'nestjs', proficiency: 90, order: 13, visible: true },
  { id: 'stk-14', name: 'Apache Kafka', category: 'BACKEND', iconKey: 'kafka', proficiency: 88, order: 14, visible: true },
  { id: 'stk-15', name: 'Docker', category: 'DEVOPS', iconKey: 'docker', proficiency: 94, order: 15, visible: true },
  { id: 'stk-16', name: 'Kubernetes', category: 'CLOUD', iconKey: 'kubernetes', proficiency: 87, order: 16, visible: true },
];

export const DEFAULT_CAPABILITIES: CapabilityDTO[] = [
  {
    id: 'cap-1',
    title: 'Production-Grade Reliability',
    description: 'Clean, thoroughly tested, enterprise-ready source code with full observability, structured logging, and robust automated test suites baked in from day one.',
    descriptionFa: 'کد تمیز، ماژولار و تست‌شده با قابلیت مانیتورینگ بالا و رعایت استانداردهای پایداری سازمانی از روز نخست.',
    visualKey: 'code',
    order: 1,
  },
  {
    id: 'cap-2',
    title: 'Performance-First Mindset',
    description: 'Core Web Vitals excellence, sub-10ms server responses, zero CLS, and aggressive asset optimization across every critical render path.',
    descriptionFa: 'سرعت پاسخگویی زیر ۱۰ میلی‌ثانیه، بهینه‌سازی دقیق رندر و دست‌یابی به امتیازهای ممتاز Core Web Vitals.',
    visualKey: 'waveform',
    order: 2,
  },
  {
    id: 'cap-3',
    title: 'Scalable Cloud Architecture',
    description: 'Serverless microservices, secure API design, transactional outbox patterns, and resilient event pipelines built to grow with high user demand.',
    descriptionFa: 'طراحی زیرساخت‌های ابری انعطاف‌پذیر، پایگاه‌های داده کلاستر شده و الگوهای مدیریت همزمانی رویدادها.',
    visualKey: 'server',
    order: 3,
  },
  {
    id: 'cap-4',
    title: 'Business-Driven Engineering',
    description: 'Cross-functional alignment, clear technical communication, and product strategy that directly ships measurable commercial outcomes.',
    descriptionFa: 'هم‌راستایی تصمیمات فنی با اهداف تجاری، کاهش هزینه‌های سرور و تسریع چرخه تحویل محصول به بازار.',
    visualKey: 'globe',
    order: 4,
  },
];

export const DEFAULT_EXPERIENCES: ExperienceDTO[] = [
  {
    id: 'exp-1',
    company: 'Auronix Enterprise Platforms',
    role: 'Principal Full-Stack Architect',
    periodStart: '2023-01-01',
    periodEnd: null,
    current: true,
    bullets: [
      'Spearheaded the core platform rewrite migrating legacy monoliths to a Next.js App Router, Prisma, and Redis modular architecture.',
      'Reduced average customer onboarding latency by 68% and trimmed cloud compute infrastructure spend by $42,000 monthly.',
      'Mentored 16 full-stack engineers across distributed timezones, instituting strict TypeScript and migration standards.',
    ],
    bulletsFa: [
      'رهبری بازنویسی معماری پلتفرم با Next.js، Prisma و Redis در قالب ماژولار مونولیت با پایداری ۹۹.۹۹٪.',
      'کاهش ۶۸ درصدی زمان پاسخگویی سیستم و صرفه‌جویی ۴۲ هزار دلاری در هزینه‌های ماهانه سرورهای ابری.',
    ],
    order: 1,
  },
  {
    id: 'exp-2',
    company: 'Nexus Distributed Systems',
    role: 'Senior Backend & Cloud Lead',
    periodStart: '2020-03-01',
    periodEnd: '2022-12-31',
    current: false,
    bullets: [
      'Designed a distributed Kafka event streaming pipeline handling 250M+ weekly ledger records with zero message loss.',
      'Authored zero-downtime expand/contract schema migration policies for production relational databases.',
      'Collaborated with security teams to enforce end-to-end data encryption and OWASP ASVS compliance.',
    ],
    bulletsFa: [
      'طراحی خطوط لوله رویداد توزیع‌شده با کافکا جهت پردازش بیش از ۲۵۰ میلیون رکورد هفتگی بدون از دست رفتن داده.',
    ],
    order: 2,
  },
  {
    id: 'exp-3',
    company: 'Hyperion Interactive',
    role: 'Full-Stack Developer & UI Architect',
    periodStart: '2017-06-01',
    periodEnd: '2020-02-28',
    current: false,
    bullets: [
      'Constructed award-winning interactive web applications recognized on Awwwards and FWA for technical craft.',
      'Built custom WebGL and Canvas visualizers rendering real-time geospatial flight paths at 60 FPS.',
    ],
    bulletsFa: [
      'توسعه برنامه‌های وب تعاملی با عملکرد بصری ۶۰ فریم بر ثانیه و برنده جوایز معتبر بین‌المللی طراحی وب.',
    ],
    order: 3,
  },
];

export const DEFAULT_TESTIMONIALS: TestimonialDTO[] = [
  {
    id: 'test-1',
    name: 'Kian Vahdati',
    role: 'Chief Technology Officer',
    company: 'Auronix Cloud',
    quote:
      'Mohammadreza has an extraordinary ability to dissect complex distributed systems and engineer elegant, hyper-performant solutions. Under his technical leadership, our transaction throughput expanded 5x without a single hour of unplanned downtime.',
    quoteFa:
      'محمدرضا درک عمیقی از سیستم‌های توزیع‌شده دارد و می‌تواند پیچیده‌ترین نیازمندی‌ها را به راهکارهایی بسیار پایدار و سریع تبدیل کند. توان پردازشی ما تحت رهبری فنی او بیش از ۵ برابر شد.',
    avatarKey: '/assets/aistudio/13d30df188c6481f35a415aa33121ba5_95fabf98.jpg',
    rating: 5,
    order: 1,
  },
  {
    id: 'test-2',
    name: 'Sarah Lindqvist',
    role: 'VP of Product',
    company: 'Nordic Scale Capital',
    quote:
      'Working with Mohammadreza was a breath of fresh air. He pairs world-class backend architectural discipline with an obsessive eye for refined user experiences and micro-interactions. A rare 1% engineer.',
    quoteFa:
      'همکاری با محمدرضا فوق‌العاده بود؛ او تسلط بی‌نظیری در معماری بک‌اند دارد و هم‌زمان به کوچک‌ترین جزئیات تعاملی کاربر و تجربه نهایی اهمیت می‌دهد.',
    avatarKey: '/assets/aistudio/660481239_1793976995439673_6b3644f6.jpg',
    rating: 5,
    order: 2,
  },
  {
    id: 'test-3',
    name: 'Arash Ramezani',
    role: 'Founder & CEO',
    company: 'Sora Network',
    quote:
      'Mohammadreza delivered our entire fintech ledger infrastructure ahead of schedule, with zero bugs in production. His code quality, documentation, and communication set a new benchmark for our company.',
    quoteFa:
      'تحویل به موقع، کد تمیز و مستندسازی دقیق زیرساخت مالی ما، استانداردهای مهندسی تیم ما را ارتقا داد.',
    avatarKey: '/assets/aistudio/13d30df188c6481f35a415aa33121ba5_95fabf98.jpg',
    rating: 5,
    order: 3,
  },
  {
    id: 'test-4',
    name: 'Elena Rostova',
    role: 'VP of Engineering',
    company: 'DataSphere Global',
    quote:
      'His strategic approach to database indexing and Kafka partition scaling resolved our multi-year throughput bottlenecks in under four weeks. Essential partner for mission-critical software.',
    quoteFa:
      'رویکرد استراتژیک او در بهینه‌سازی ایندکس‌های دیتابیس و مدیریت پارتشن‌های کافکا، گلوگاه‌های چندساله سامانه ما را در کمتر از یک ماه برطرف کرد.',
    avatarKey: '/assets/aistudio/660481239_1793976995439673_6b3644f6.jpg',
    rating: 5,
    order: 4,
  },
  {
    id: 'test-5',
    name: 'Marcus Thorne',
    role: 'Head of Infrastructure',
    company: 'Apex Financial Technologies',
    quote:
      'The automated test suites, architectural ADRs, and failover topologies Mohammadreza established gave our leadership complete confidence during security compliance audits.',
    quoteFa:
      'تست‌های خودکار جامع و مستندسازی ساختاریافته معماری توسط محمدرضا، عبور بدون دغدغه ما از ممیزی‌های امنیتی را تضمین کرد.',
    avatarKey: '/assets/aistudio/13d30df188c6481f35a415aa33121ba5_95fabf98.jpg',
    rating: 5,
    order: 5,
  },
];

export const DEFAULT_FAQS: FaqDTO[] = [
  {
    id: 'faq-1',
    question: 'What engagement structures do you accommodate for technical leadership?',
    answer:
      'I offer high-impact architectural advisory, fixed-scope platform deliverables, fractional CTO engagements, and full-cycle engineering leadership for venture-backed startups and enterprises.',
    answerFa:
      'همکاری‌ها به صورت مشاوره معماری نرم‌افزار، پروژه‌های مشخص با زمان‌بندی دقیق، رهبری فنی پاره‌وقت و طراحی سیستم‌های مقیاس‌پذیر برای استارتاپ‌ها و سازمان‌های بزرگ انجام می‌شود.',
    order: 1,
  },
  {
    id: 'faq-2',
    question: 'What is your typical turnaround timeline for architecture reviews?',
    answer:
      'Initial comprehensive architectural audits and bottleneck diagnostics are typically delivered within 5–7 business days, complete with executive summaries, latency benchmarks, and prioritized mitigation roadmaps.',
    answerFa:
      'ارزیابی اولیه معماری و شناسایی گلوگاه‌های کارایی سامانه ظرف ۵ الی ۷ روز کاری همراه با نقشه راه اولویت‌بندی شده و نتایج بنچمارک ارائه می‌گردد.',
    order: 2,
  },
  {
    id: 'faq-3',
    question: 'How do you coordinate with distributed teams across international time zones?',
    answer:
      'I operate natively in asynchronous workflows with transparent GitHub issues, architectural decision records (ADRs), recorded video walkthroughs, and guaranteed synchronous overlap with European and Asian working hours.',
    answerFa:
      'همکاری با تیم‌های توزیع‌شده با استفاده از مستندسازی ساختاریافته (ADRs)، گزارش‌های شفاف و هماهنگی ساعات کاری مشترک جهت جلسات فنی پیش می‌رود.',
    order: 3,
  },
  {
    id: 'faq-4',
    question: 'Do you work under strict mutual non-disclosure agreements (NDAs)?',
    answer:
      'Yes. Protecting client proprietary IP, architectural invariants, and security practices is paramount. Standard mutual NDAs are executed prior to reviewing internal repositories or production data.',
    answerFa:
      'بله، حفظ محرمانگی داده‌ها و کدهای منبع کارفرمایان اولویت اول است و توافق‌نامه‌های عدم افشای اطلاعات (NDA) قبل از بررسی کدهای پروژه امضا می‌شود.',
    order: 4,
  },
  {
    id: 'faq-5',
    question: 'What is your primary technology stack for mission-critical web applications?',
    answer:
      'My primary stack pairs Next.js 15 App Router and TypeScript on the frontend with robust Node.js services, Prisma ORM, SQLite WAL / relational storage, Redis caching, and containerized Docker deployments.',
    answerFa:
      'پشته اصلی توسعه شامل Next.js و TypeScript در لایه فرانت‌اند، در کنار سرویس‌های ماژولار Node.js، پایگاه داده رابطه‌ای، ردیس و کانتینرهای داکر است.',
    order: 5,
  },
  {
    id: 'faq-6',
    question: 'Can you assist an existing engineering team with urgent performance remediation?',
    answer:
      'Yes. I frequently embed into ongoing platform teams during high-stakes incidents to diagnose database query bottlenecks, memory leaks, and distributed cache invalidation anomalies.',
    answerFa:
      'بله، امکان پیوستن موقت به تیم‌های فنی در زمان بحران جهت عیب‌یابی گلوگاه‌های کوئری، نشت حافظه و بهینه‌سازی کش توزیع‌شده وجود دارد.',
    order: 6,
  },
];

export async function getVisibleStackItems(): Promise<StackItemDTO[]> {
  return cacheService.getOrSet('content', 'stack-items', async () => {
    try {
      await ensureSqlitePragmas();
      const items = await prisma.stackItem.findMany({
        where: { visible: true },
        orderBy: { order: 'asc' },
      });
      if (!items || items.length === 0) {
        logger.warn('Repository read returned no rows; serving fallback defaults', {
          metadata: { source: 'content', resource: 'stack-items', reason: 'empty-result' },
        });
        return DEFAULT_STACK_ITEMS;
      }
      return items.map((i) => ({
        id: i.id,
        name: i.name,
        category: i.category as StackItemDTO['category'],
        iconKey: i.iconKey,
        proficiency: i.proficiency,
        order: i.order,
        visible: i.visible,
      }));
    } catch (error) {
      warnDbFallback('content', error);
      return DEFAULT_STACK_ITEMS;
    }
  });
}

export async function getCapabilities(): Promise<CapabilityDTO[]> {
  return cacheService.getOrSet('content', 'capabilities', async () => {
    try {
      await ensureSqlitePragmas();
      const caps = await prisma.capability.findMany({
        orderBy: { order: 'asc' },
      });
      if (!caps || caps.length === 0) {
        logger.warn('Repository read returned no rows; serving fallback defaults', {
          metadata: { source: 'content', resource: 'capabilities', reason: 'empty-result' },
        });
        return DEFAULT_CAPABILITIES;
      }
      return caps.map((c) => ({
        id: c.id,
        title: c.title,
        description: c.description,
        descriptionFa: c.descriptionFa,
        visualKey: c.visualKey,
        order: c.order,
      }));
    } catch (error) {
      warnDbFallback('content', error);
      return DEFAULT_CAPABILITIES;
    }
  });
}

export async function getExperiences(): Promise<ExperienceDTO[]> {
  return cacheService.getOrSet('content', 'experiences', async () => {
    try {
      await ensureSqlitePragmas();
      const exps = await prisma.experience.findMany({
        orderBy: { order: 'asc' },
      });
      if (!exps || exps.length === 0) {
        logger.warn('Repository read returned no rows; serving fallback defaults', {
          metadata: { source: 'content', resource: 'experiences', reason: 'empty-result' },
        });
        return DEFAULT_EXPERIENCES;
      }
      return exps.map((e) => ({
        id: e.id,
        company: e.company,
        role: e.role,
        periodStart: e.periodStart.toISOString().split('T')[0],
        periodEnd: e.periodEnd ? e.periodEnd.toISOString().split('T')[0] : null,
        current: e.current,
        bullets: safeJsonParse<string[]>(e.bulletsJson, []),
        bulletsFa: safeJsonParse<string[]>(e.bulletsFaJson, []),
        order: e.order,
      }));
    } catch (error) {
      warnDbFallback('content', error);
      return DEFAULT_EXPERIENCES;
    }
  });
}

export async function getTestimonials(): Promise<TestimonialDTO[]> {
  return cacheService.getOrSet('content', 'testimonials', async () => {
    try {
      await ensureSqlitePragmas();
      const tests = await prisma.testimonial.findMany({
        orderBy: { order: 'asc' },
      });
      if (!tests || tests.length === 0) {
        logger.warn('Repository read returned no rows; serving fallback defaults', {
          metadata: { source: 'content', resource: 'testimonials', reason: 'empty-result' },
        });
        return DEFAULT_TESTIMONIALS;
      }
      return tests.map((t) => ({
        id: t.id,
        name: t.name,
        role: t.role,
        company: t.company,
        quote: t.quote,
        quoteFa: t.quoteFa,
        avatarKey: t.avatarKey ? getPublicMediaUrl(t.avatarKey) : null,
        rating: t.rating,
        order: t.order,
      }));
    } catch (error) {
      warnDbFallback('content', error);
      return DEFAULT_TESTIMONIALS;
    }
  });
}

export async function getFaqs(): Promise<FaqDTO[]> {
  return cacheService.getOrSet('content', 'faqs', async () => {
    try {
      await ensureSqlitePragmas();
      const list = await prisma.faq.findMany({
        orderBy: { order: 'asc' },
      });
      if (!list || list.length === 0) {
        logger.warn('Repository read returned no rows; serving fallback defaults', {
          metadata: { source: 'content', resource: 'faqs', reason: 'empty-result' },
        });
        return DEFAULT_FAQS;
      }
      return list.map((f) => ({
        id: f.id,
        question: f.question,
        answer: f.answer,
        answerFa: f.answerFa,
        order: f.order,
      }));
    } catch (error) {
      warnDbFallback('content', error);
      return DEFAULT_FAQS;
    }
  });
}
