import { prisma } from '@/src/core/db';
import { StackItemDTO, CapabilityDTO, ExperienceDTO, TestimonialDTO } from './types';

export const DEFAULT_STACK_ITEMS: StackItemDTO[] = [
  { id: 'stk-1', name: 'TypeScript', category: 'LANGUAGE', iconKey: 'typescript', proficiency: 98, order: 1, visible: true },
  { id: 'stk-2', name: 'Node.js', category: 'BACKEND', iconKey: 'nodejs', proficiency: 95, order: 2, visible: true },
  { id: 'stk-3', name: 'React 19', category: 'FRONTEND', iconKey: 'react', proficiency: 96, order: 3, visible: true },
  { id: 'stk-4', name: 'Next.js App Router', category: 'FRONTEND', iconKey: 'nextjs', proficiency: 96, order: 4, visible: true },
  { id: 'stk-5', name: 'PostgreSQL 16', category: 'DATA', iconKey: 'postgresql', proficiency: 94, order: 5, visible: true },
  { id: 'stk-6', name: 'Docker', category: 'DEVOPS', iconKey: 'docker', proficiency: 92, order: 6, visible: true },
  { id: 'stk-7', name: 'Prisma ORM', category: 'BACKEND', iconKey: 'prisma', proficiency: 95, order: 7, visible: true },
  { id: 'stk-8', name: 'Redis', category: 'DATA', iconKey: 'redis', proficiency: 90, order: 8, visible: true },
  { id: 'stk-9', name: 'Tailwind CSS', category: 'FRONTEND', iconKey: 'tailwindcss', proficiency: 95, order: 9, visible: true },
  { id: 'stk-10', name: 'GraphQL', category: 'BACKEND', iconKey: 'graphql', proficiency: 88, order: 10, visible: true },
  { id: 'stk-11', name: 'Motion', category: 'FRONTEND', iconKey: 'motion', proficiency: 92, order: 11, visible: true },
  { id: 'stk-12', name: 'Kafka', category: 'BACKEND', iconKey: 'kafka', proficiency: 86, order: 12, visible: true },
  { id: 'stk-13', name: 'Kubernetes', category: 'CLOUD', iconKey: 'kubernetes', proficiency: 85, order: 13, visible: true },
  { id: 'stk-14', name: 'AWS / Cloud Run', category: 'CLOUD', iconKey: 'aws', proficiency: 90, order: 14, visible: true },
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
      'Spearheaded the core platform rewrite migrating legacy monoliths to a Next.js App Router and PostgreSQL modular architecture.',
      'Reduced average customer onboarding latency by 68% and trimmed cloud compute infrastructure spend by $42,000 monthly.',
      'Mentored 16 full-stack engineers across distributed timezones, instituting strict TypeScript and migration standards.',
    ],
    bulletsFa: [
      'رهبری بازنویسی معماری پلتفرم با Next.js و PostgreSQL در قالب ماژولار مونولیت با پایداری ۹۹.۹۹٪.',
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
      'Authored zero-downtime expand/contract schema migration policies for production PostgreSQL databases.',
      'Collaborated with security teams to enforce end-to-end data encryption and SOC2 compliance.',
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
];

export async function getVisibleStackItems(): Promise<StackItemDTO[]> {
  try {
    const items = await prisma.stackItem.findMany({
      where: { visible: true },
      orderBy: { order: 'asc' },
    });
    if (!items || items.length === 0) return DEFAULT_STACK_ITEMS;
    return items.map((i) => ({
      id: i.id,
      name: i.name,
      category: i.category as StackItemDTO['category'],
      iconKey: i.iconKey,
      proficiency: i.proficiency,
      order: i.order,
      visible: i.visible,
    }));
  } catch {
    return DEFAULT_STACK_ITEMS;
  }
}

export async function getCapabilities(): Promise<CapabilityDTO[]> {
  try {
    const caps = await prisma.capability.findMany({
      orderBy: { order: 'asc' },
    });
    if (!caps || caps.length === 0) return DEFAULT_CAPABILITIES;
    return caps.map((c) => ({
      id: c.id,
      title: c.title,
      description: c.description,
      descriptionFa: c.descriptionFa,
      visualKey: c.visualKey,
      order: c.order,
    }));
  } catch {
    return DEFAULT_CAPABILITIES;
  }
}

export async function getExperiences(): Promise<ExperienceDTO[]> {
  try {
    const exps = await prisma.experience.findMany({
      orderBy: { order: 'asc' },
    });
    if (!exps || exps.length === 0) return DEFAULT_EXPERIENCES;
    return exps.map((e) => ({
      id: e.id,
      company: e.company,
      role: e.role,
      periodStart: e.periodStart.toISOString().split('T')[0],
      periodEnd: e.periodEnd ? e.periodEnd.toISOString().split('T')[0] : null,
      current: e.current,
      bullets: (e.bullets as string[]) || [],
      bulletsFa: (e.bulletsFa as string[]) || [],
      order: e.order,
    }));
  } catch {
    return DEFAULT_EXPERIENCES;
  }
}

export async function getTestimonials(): Promise<TestimonialDTO[]> {
  try {
    const tests = await prisma.testimonial.findMany({
      orderBy: { order: 'asc' },
    });
    if (!tests || tests.length === 0) return DEFAULT_TESTIMONIALS;
    return tests.map((t) => ({
      id: t.id,
      name: t.name,
      role: t.role,
      company: t.company,
      quote: t.quote,
      quoteFa: t.quoteFa,
      avatarKey: t.avatarKey,
      rating: t.rating,
      order: t.order,
    }));
  } catch {
    return DEFAULT_TESTIMONIALS;
  }
}
