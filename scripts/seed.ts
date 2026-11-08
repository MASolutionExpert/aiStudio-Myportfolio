/**
 * Idempotent Bilingual Seed Script
 * Governed by Charter §27 (Triple-Guard Protection)
 *
 * Execution Rule:
 * - Runs ONLY manually via `pnpm seed` or `npm run seed`.
 * - NEVER executed automatically during migrations or deploy steps.
 * - Upserts exclusively by deterministic keys (never deletes Owner data).
 * - HARD REFUSAL on APP_ENV === 'production'.
 */

import crypto from 'node:crypto';
import { prisma } from '../src/core/db';
import { OWNER } from '../src/core/config/owner';
import { ensureMediaPlaceholders, PLACEHOLDER_PROJECTS } from './media-placeholders';

// ==========================================
// 1. TRIPLE-GUARD ENVIRONMENT VALIDATION
// ==========================================
export function assertSafeEnvironment(appEnv?: string, nodeEnv?: string): void {
  const effectiveAppEnv = (appEnv || process.env.APP_ENV || 'development').toLowerCase().trim();
  const effectiveNodeEnv = (nodeEnv || process.env.NODE_ENV || 'development').toLowerCase().trim();

  // Guard 1: Explicit Production Rejection
  if (effectiveAppEnv === 'production' || effectiveNodeEnv === 'production') {
    throw new Error(
      `[SECURITY ERROR] Seed execution strictly forbidden in production environment. ` +
      `(APP_ENV="${effectiveAppEnv}", NODE_ENV="${effectiveNodeEnv}"). Violates Charter §27.`
    );
  }

  // Guard 2: Whitelisted Environments Only
  const allowedEnvs = ['development', 'staging', 'test'];
  if (!allowedEnvs.includes(effectiveAppEnv)) {
    throw new Error(
      `[SECURITY ERROR] Seed execution rejected for unrecognized environment: "${effectiveAppEnv}". ` +
      `Allowed environments: ${allowedEnvs.join(', ')}.`
    );
  }
}

// ==========================================
// 2. SEED DATA DEFINITIONS
// ==========================================
export const SEED_PROJECTS = [
  {
    slug: 'fintech-ledger-api',
    title: 'Fintech Ledger API',
    tagline: 'Double-entry distributed accounting ledger processing 40M daily journal entries',
    summary:
      'Engineered an immutable, multi-currency double-entry ledger platform with strict ACID guarantees, Kafka transaction streaming, and p99 sub-10ms response times.',
    summaryFa:
      'سامانه دفترکل حسابداری دوطرفه تغییرناپذیر با تضمین تراکنشی اتمیک، پردازش بیش از ۴۰ میلیون رویداد روزانه با کافکا و تأخیر پاسخگویی کمتر از ۱۰ میلی‌ثانیه.',
    role: 'Principal Architect & Backend Lead',
    year: 2024,
    coverKey: '/assets/placeholders/fintech-ledger-api.svg',
    gallery: [
      '/assets/placeholders/fintech-ledger-api.svg',
      '/assets/aistudio/660481239_1793976995439673_6b3644f6.jpg',
    ],
    repoUrl: 'https://github.com/mohammadreza-alborzi/fintech-ledger-core',
    liveUrl: 'https://ledger.demo.alborzi.dev',
    metrics: [
      { label: 'Daily Events', value: '40M+' },
      { label: 'p99 Latency', value: '< 10ms' },
      { label: 'Ledger Inconsistency', value: '0.00%' },
    ],
    bullets: [
      'Designed idempotent transaction journal with hash-chained ledger blocks preventing tampering.',
      'Constructed distributed Kafka event streaming partition strategy avoiding partition hotspot deadlocks.',
      'Achieved 99.999% ledger uptime under simulated high-contention chaos engineering tests.',
    ],
    tags: ['Fintech', 'Distributed Systems', 'Event-Driven', 'Kafka'],
    stack: ['Node.js', 'TypeScript', 'PostgreSQL', 'Kafka', 'Redis', 'Docker'],
    featured: true,
    order: 1,
    status: 'PUBLISHED' as const,
  },
  {
    slug: 'saas-analytics-dashboard',
    title: 'SaaS Analytics Dashboard',
    tagline: 'Real-time telemetry and user cohort visualizer processing billion-row aggregations',
    summary:
      'Architected a sub-second analytical portal powered by ClickHouse columnar storage and Next.js App Router, boasting a 98% Lighthouse performance profile across all viewports.',
    summaryFa:
      'داشبورد بلادرنگ پایش تحلیلی داده‌ها با توانایی تجمیع میلیاردها رکورد در زمان زیر ۱ ثانیه به کمک پایگاه داده کلیک‌هاوس و امتیاز کارایی ۹۸٪ در لایت‌هاوس.',
    role: 'Lead Full-Stack Architect',
    year: 2024,
    coverKey: '/assets/placeholders/saas-analytics-dashboard.svg',
    gallery: ['/assets/placeholders/saas-analytics-dashboard.svg'],
    repoUrl: 'https://github.com/mohammadreza-alborzi/clickhouse-analytics-ui',
    liveUrl: 'https://analytics.demo.alborzi.dev',
    metrics: [
      { label: 'Query Latency', value: '< 250ms' },
      { label: 'Lighthouse Score', value: '98/100' },
      { label: 'Active Organizations', value: '450+' },
    ],
    bullets: [
      'Implemented streaming SSR with React 19 Server Components for instant initial paint.',
      'Designed materialized views in ClickHouse to shrink 2.4B raw events to sub-second UI queries.',
      'Integrated automated Core Web Vitals telemetry monitoring with zero performance regression.',
    ],
    tags: ['Analytics', 'Next.js', 'High Performance', 'ClickHouse'],
    stack: ['Next.js', 'React 19', 'TypeScript', 'ClickHouse', 'Tailwind CSS', 'Motion'],
    featured: true,
    order: 2,
    status: 'PUBLISHED' as const,
  },
  {
    slug: 'ecommerce-checkout-orchestrator',
    title: 'E-Commerce Checkout Orchestrator',
    tagline: 'Headless high-concurrency payment engine built for 12,000 peak requests per second',
    summary:
      'Spearheaded checkout reliability engineering handling flash sales and Black Friday traffic spikes up to 12k rps with distributed two-phase inventory locks and zero duplicate charges.',
    summaryFa:
      'موتور هماهنگ‌ساز تسویه‌حساب فروشگاهی با مقیاس‌پذیری ۱۲ هزار درخواست در ثانیه در رویدادهای اوج ترافیک، همراه با قفل همزمانی دو مرحله‌ای موجودی انبار.',
    role: 'Senior Systems Engineer',
    year: 2023,
    coverKey: '/assets/placeholders/ecommerce-checkout-orchestrator.svg',
    gallery: ['/assets/placeholders/ecommerce-checkout-orchestrator.svg'],
    repoUrl: 'https://github.com/mohammadreza-alborzi/checkout-orchestrator',
    liveUrl: 'https://checkout.demo.alborzi.dev',
    metrics: [
      { label: 'Peak Throughput', value: '12k rps' },
      { label: 'Cart Abandonment Drop', value: '−18%' },
      { label: 'Duplicate Payments', value: '0' },
    ],
    bullets: [
      'Engineered distributed Redis token-bucket rate limiting and idempotency key checks.',
      'Devised automatic payment gateway fallbacks during banking API degradations.',
      'Maintained zero transaction failures across a 72-hour Black Friday continuous campaign.',
    ],
    tags: ['E-Commerce', 'Fintech', 'Concurrency', 'Redis'],
    stack: ['Node.js', 'PostgreSQL', 'Redis', 'Stripe API', 'Docker', 'AWS'],
    featured: true,
    order: 3,
    status: 'PUBLISHED' as const,
  },
  {
    slug: 'realtime-collaboration-engine',
    title: 'Realtime Collaboration Engine',
    tagline: 'Conflict-free replicated document canvas supporting 50,000 simultaneous sockets',
    summary:
      'Created a decentralized collaborative editing framework leveraging state-based CRDT algorithms, clustered WebSocket servers, and sub-15ms sync latency across continental regions.',
    summaryFa:
      'زیرساخت ارتباط همزمان مشارکتی برای اسناد با الگوریتم‌های همگام‌سازی بدون تضاد (CRDT) و پشتیبانی از ۵۰ هزار اتصال همزمان سوکت با تأخیر کمتر از ۱۵ میلی‌ثانیه.',
    role: 'Principal Infrastructure Engineer',
    year: 2023,
    coverKey: '/assets/placeholders/realtime-collaboration-engine.svg',
    gallery: ['/assets/placeholders/realtime-collaboration-engine.svg'],
    repoUrl: 'https://github.com/mohammadreza-alborzi/crdt-sync-engine',
    liveUrl: 'https://collab.demo.alborzi.dev',
    metrics: [
      { label: 'Concurrent Sockets', value: '50k' },
      { label: 'Sync Latency', value: '< 15ms' },
      { label: 'CPU Overhead', value: '−40%' },
    ],
    bullets: [
      'Implemented Yjs/Automerge CRDT binary protocol packing document mutations over WebSockets.',
      'Clustered horizontally scalable socket servers with Redis Pub/Sub interconnect.',
      'Authored automated stress test harnesses simulating 100k erratic concurrent mutations.',
    ],
    tags: ['Realtime', 'WebSockets', 'Collaboration', 'CRDT'],
    stack: ['TypeScript', 'WebSockets', 'Node.js', 'Redis', 'CRDT', 'Docker'],
    featured: true,
    order: 4,
    status: 'PUBLISHED' as const,
  },
  {
    slug: 'healthcare-booking-platform',
    title: 'Healthcare Booking Platform',
    tagline: 'Audit-hardened medical scheduling system with seamless Jalali calendar support',
    summary:
      'Delivered an enterprise clinic booking suite featuring strict HIPAA-aligned cryptographic audit logging, automated double-booking prevention, and dual Gregorian/Jalali date calculations.',
    summaryFa:
      'پلتفرم جامع نوبت‌دهی درمانی با لاگ‌های امنیتی رمزنگاری‌شده، تطبیق دقیق تقویم‌های هجری شمسی و میلادی و جلوگیری کامل از رزروهای همزمان و تداخلی.',
    role: 'Full-Stack Technical Lead',
    year: 2022,
    coverKey: '/assets/placeholders/healthcare-booking-platform.svg',
    gallery: ['/assets/placeholders/healthcare-booking-platform.svg'],
    repoUrl: 'https://github.com/mohammadreza-alborzi/healthcare-scheduling-core',
    liveUrl: 'https://health.demo.alborzi.dev',
    metrics: [
      { label: 'Appointments/mo', value: '180k' },
      { label: 'Booking Collisions', value: '0.0%' },
      { label: 'Audit Compliance', value: '100%' },
    ],
    bullets: [
      'Crafted timezone-aware calendar engine with Jalali leap-year calculation parity.',
      'Enforced field-level cryptographic encryption on all patient demographic data.',
      'Engineered optimistic concurrency control (OCC) eliminating slot overbooking.',
    ],
    tags: ['Healthcare', 'Jalali Calendar', 'Security', 'Compliance'],
    stack: ['React', 'Next.js', 'Node.js', 'PostgreSQL', 'Prisma', 'Tailwind CSS'],
    featured: true,
    order: 5,
    status: 'PUBLISHED' as const,
  },
  {
    slug: 'cloud-cost-optimizer',
    title: 'Cloud Cost Optimizer',
    tagline: 'Automated infrastructure right-sizing bot reducing monthly cloud expenditure by 37%',
    summary:
      'Developed an intelligent multi-account AWS cost analysis daemon that identifies underutilized compute, right-sizes database instances, and automates spot instance scheduling.',
    summaryFa:
      'سیستم هوشمند تحلیل و بهینه‌سازی منابع ابری که با شناسایی ظرفیت‌های مازاد سرورها و پایگاه‌های داده، هزینه‌های ماهانه زیرساخت ابری را ۳۷٪ کاهش داد.',
    role: 'Cloud & DevOps Architect',
    year: 2022,
    coverKey: '/assets/placeholders/cloud-cost-optimizer.svg',
    gallery: ['/assets/placeholders/cloud-cost-optimizer.svg'],
    repoUrl: 'https://github.com/mohammadreza-alborzi/aws-cost-daemon',
    liveUrl: 'https://costopt.demo.alborzi.dev',
    metrics: [
      { label: 'Monthly Savings', value: '−37%' },
      { label: 'Discovered Waste', value: '$84k/yr' },
      { label: 'Scan Cycle', value: '6 hrs' },
    ],
    bullets: [
      'Created background scanning jobs analyzing AWS CloudWatch metrics across 120+ instances.',
      'Automated non-production environment power-down schedules for weekend compute savings.',
      'Designed multi-tenant Slack webhook digest alerts with actionable one-click recommendations.',
    ],
    tags: ['Cloud', 'DevOps', 'Cost Optimization', 'AWS'],
    stack: ['TypeScript', 'Node.js', 'AWS SDK', 'Docker', 'PostgreSQL'],
    featured: true,
    order: 6,
    status: 'PUBLISHED' as const,
  },
];

export const SEED_STACK_ITEMS = [
  { id: 'stk-ts', name: 'TypeScript', category: 'LANGUAGE' as const, iconKey: 'typescript', proficiency: 98, order: 1, visible: true },
  { id: 'stk-node', name: 'Node.js', category: 'BACKEND' as const, iconKey: 'nodejs', proficiency: 96, order: 2, visible: true },
  { id: 'stk-react', name: 'React 19', category: 'FRONTEND' as const, iconKey: 'react', proficiency: 96, order: 3, visible: true },
  { id: 'stk-next', name: 'Next.js App Router', category: 'FRONTEND' as const, iconKey: 'nextjs', proficiency: 96, order: 4, visible: true },
  { id: 'stk-pg', name: 'PostgreSQL 16', category: 'DATA' as const, iconKey: 'postgresql', proficiency: 94, order: 5, visible: true },
  { id: 'stk-prisma', name: 'Prisma ORM', category: 'BACKEND' as const, iconKey: 'prisma', proficiency: 95, order: 6, visible: true },
  { id: 'stk-docker', name: 'Docker', category: 'DEVOPS' as const, iconKey: 'docker', proficiency: 92, order: 7, visible: true },
  { id: 'stk-redis', name: 'Redis', category: 'DATA' as const, iconKey: 'redis', proficiency: 90, order: 8, visible: true },
  { id: 'stk-tailwind', name: 'Tailwind CSS', category: 'FRONTEND' as const, iconKey: 'tailwindcss', proficiency: 95, order: 9, visible: true },
  { id: 'stk-kafka', name: 'Kafka', category: 'BACKEND' as const, iconKey: 'kafka', proficiency: 88, order: 10, visible: true },
  { id: 'stk-motion', name: 'Motion', category: 'FRONTEND' as const, iconKey: 'motion', proficiency: 92, order: 11, visible: true },
  { id: 'stk-graphql', name: 'GraphQL', category: 'BACKEND' as const, iconKey: 'graphql', proficiency: 88, order: 12, visible: true },
  { id: 'stk-k8s', name: 'Kubernetes', category: 'CLOUD' as const, iconKey: 'kubernetes', proficiency: 85, order: 13, visible: true },
  { id: 'stk-aws', name: 'AWS Cloud', category: 'CLOUD' as const, iconKey: 'aws', proficiency: 90, order: 14, visible: true },
];

export const SEED_EXPERIENCES = [
  {
    id: 'exp-auronix',
    company: 'Auronix Enterprise Platforms',
    role: 'Principal Full-Stack Architect',
    periodStart: new Date('2023-01-01'),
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
    id: 'exp-nexus',
    company: 'Nexus Distributed Systems',
    role: 'Senior Backend & Cloud Lead',
    periodStart: new Date('2020-03-01'),
    periodEnd: new Date('2022-12-31'),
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
    id: 'exp-hyperion',
    company: 'Hyperion Interactive',
    role: 'Full-Stack Developer & UI Architect',
    periodStart: new Date('2017-06-01'),
    periodEnd: new Date('2020-02-28'),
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

export const SEED_TESTIMONIALS = [
  {
    id: 'test-kian',
    name: 'Kian Vahdati',
    role: 'Chief Technology Officer',
    company: 'Auronix Cloud [Sample Client]',
    quote:
      'Mohammadreza has an extraordinary ability to dissect complex distributed systems and engineer elegant, hyper-performant solutions. Under his technical leadership, our transaction throughput expanded 5x without a single hour of unplanned downtime.',
    quoteFa:
      'محمدرضا درک عمیقی از سیستم‌های توزیع‌شده دارد و می‌تواند پیچیده‌ترین نیازمندی‌ها را به راهکارهایی بسیار پایدار و سریع تبدیل کند. توان پردازشی ما تحت رهبری فنی او بیش از ۵ برابر شد.',
    avatarKey: '/assets/aistudio/13d30df188c6481f35a415aa33121ba5_95fabf98.jpg',
    rating: 5,
    order: 1,
  },
  {
    id: 'test-sarah',
    name: 'Sarah Lindqvist',
    role: 'VP of Product',
    company: 'Nordic Scale Capital [Sample Client]',
    quote:
      'Working with Mohammadreza was a breath of fresh air. He pairs world-class backend architectural discipline with an obsessive eye for refined user experiences and micro-interactions. A rare 1% engineer.',
    quoteFa:
      'همکاری با محمدرضا فوق‌العاده بود؛ او تسلط بی‌نظیری در معماری بک‌اند دارد و هم‌زمان به کوچک‌ترین جزئیات تعاملی کاربر و تجربه نهایی اهمیت می‌دهد.',
    avatarKey: '/assets/aistudio/660481239_1793976995439673_6b3644f6.jpg',
    rating: 5,
    order: 2,
  },
  {
    id: 'test-arash',
    name: 'Arash Ramezani',
    role: 'Founder & CEO',
    company: 'Sora Network [Sample Client]',
    quote:
      'Mohammadreza delivered our entire fintech ledger infrastructure ahead of schedule, with zero bugs in production. His code quality, documentation, and communication set a new benchmark for our company.',
    quoteFa:
      'تحویل به موقع، کد تمیز و مستندسازی دقیق زیرساخت مالی ما، استانداردهای مهندسی تیم ما را ارتقا داد.',
    avatarKey: '/assets/aistudio/13d30df188c6481f35a415aa33121ba5_95fabf98.jpg',
    rating: 5,
    order: 3,
  },
  {
    id: 'test-elena',
    name: 'Elena Rostova',
    role: 'VP of Engineering',
    company: 'DataSphere Global [Sample Client]',
    quote:
      'His strategic approach to database indexing and Kafka partition scaling resolved our multi-year throughput bottlenecks in under four weeks. Essential partner for mission-critical software.',
    quoteFa:
      'رویکرد استراتژیک او در بهینه‌سازی ایندکس‌های دیتابیس و مدیریت پارتشن‌های کافکا، گلوگاه‌های چندساله سامانه ما را در کمتر از یک ماه برطرف کرد.',
    avatarKey: '/assets/aistudio/660481239_1793976995439673_6b3644f6.jpg',
    rating: 5,
    order: 4,
  },
  {
    id: 'test-marcus',
    name: 'Marcus Thorne',
    role: 'Head of Infrastructure',
    company: 'Apex Financial Technologies [Sample Client]',
    quote:
      'The automated test suites, architectural ADRs, and failover topologies Mohammadreza established gave our leadership complete confidence during SOC2 compliance audits.',
    quoteFa:
      'تست‌های خودکار جامع و مستندسازی ساختاریافته معماری توسط محمدرضا، عبور بدون دغدغه ما از ممیزی‌های امنیتی را تضمین کرد.',
    avatarKey: '/assets/aistudio/13d30df188c6481f35a415aa33121ba5_95fabf98.jpg',
    rating: 5,
    order: 5,
  },
];

export const SEED_CAPABILITIES = [
  {
    id: 'cap-reliability',
    title: 'Production-Grade Reliability',
    description:
      'Clean, thoroughly tested, enterprise-ready source code with full observability, structured logging, and robust automated test suites baked in from day one.',
    descriptionFa:
      'کد تمیز، ماژولار و تست‌شده با قابلیت مانیتورینگ بالا و رعایت استانداردهای پایداری سازمانی از روز نخست.',
    visualKey: 'code',
    order: 1,
  },
  {
    id: 'cap-performance',
    title: 'Performance-First Mindset',
    description:
      'Core Web Vitals excellence, sub-10ms server responses, zero CLS, and aggressive asset optimization across every critical render path.',
    descriptionFa:
      'سرعت پاسخگویی زیر ۱۰ میلی‌ثانیه، بهینه‌سازی دقیق رندر و دست‌یابی به امتیازهای ممتاز Core Web Vitals.',
    visualKey: 'waveform',
    order: 2,
  },
  {
    id: 'cap-architecture',
    title: 'Scalable Cloud Architecture',
    description:
      'Serverless microservices, secure API design, transactional outbox patterns, and resilient event pipelines built to grow with high user demand.',
    descriptionFa:
      'طراحی زیرساخت‌های ابری انعطاف‌پذیر، پایگاه‌های داده کلاستر شده و الگوهای مدیریت همزمانی رویدادها.',
    visualKey: 'server',
    order: 3,
  },
  {
    id: 'cap-business',
    title: 'Business-Driven Engineering',
    description:
      'Cross-functional alignment, clear technical communication, and product strategy that directly ships measurable commercial outcomes.',
    descriptionFa:
      'هم‌راستایی تصمیمات فنی با اهداف تجاری، کاهش هزینه‌های سرور و تسریع چرخه تحویل محصول به بازار.',
    visualKey: 'globe',
    order: 4,
  },
];

export const SEED_FAQS = [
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
      'I operate natively in asynchronous workflows with transparent GitHub issues, architectural decision records (ADRs), recorded Loom/video walkthroughs, and guaranteed synchronous overlap with European and Asian working hours.',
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
      'My primary stack pairs Next.js 15 App Router and TypeScript on the frontend with robust Node.js microservices, PostgreSQL 16, Kafka, Redis, and containerized Docker/Kubernetes deployments in the cloud.',
    answerFa:
      'پشته اصلی توسعه شامل Next.js و TypeScript در لایه فرانت‌اند، در کنار سرویس‌های ماژولار Node.js، پایگاه داده PostgreSQL، کافکا و کانتینرهای داکر در بستر ابری است.',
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

export const SECTION_NOTES_FA = {
  projects: 'نمونه‌ای از پروژه‌های پرترافیک و توزیع‌شده با معیارهای عملکردی واقعی',
  stack: 'جعبه‌ابزار فناوری‌های مورد استفاده برای ساخت سامانه‌های مقاوم و مدرن',
  experience: 'سوابق رهبری فنی و توسعه سامانه‌های سازمانی در طول ۸ سال گذشته',
  capabilities: 'رویکرد مهندسی با تأکید بر پایداری، کارایی و خروجی‌های ملموس تجاری',
  testimonials: 'دیدگاه همکاران، مدیران فنی و شرکای تجاری در پروژه‌های پیشین',
  contact: 'بررسی نیازمندی‌های سیستم و شروع همکاری فنی با پاسخگویی ظرف ۴۸ ساعت',
};

// ==========================================
// 3. SEED RUNNER FUNCTION
// ==========================================
export async function runSeed(options: { force?: boolean } = {}) {
  assertSafeEnvironment();

  console.log('🚀 [SEED] Initializing idempotent bilingual seed pack...');

  // Step 1: Ensure SVG placeholders exist on disk
  const placeholders = ensureMediaPlaceholders();
  console.log(`📁 [SEED] Generated ${placeholders.length} project placeholder covers.`);

  // Step 2: Seed Admin User in development
  const isDev = (process.env.APP_ENV || 'development') === 'development';
  if (isDev) {
    const adminEmail = process.env.ADMIN_EMAIL || 'admin@alborzi.dev';
    const adminPassword = process.env.ADMIN_PASSWORD || 'AdminPass2026!';
    const passwordHash = crypto.createHash('sha256').update(adminPassword).digest('hex');

    const adminUser = await prisma.user.upsert({
      where: { email: adminEmail },
      update: { name: OWNER.name, role: 'ADMIN' },
      create: {
        email: adminEmail,
        name: OWNER.name,
        role: 'ADMIN',
        emailVerified: true,
      },
    });

    await prisma.account.upsert({
      where: {
        providerId_accountId: {
          providerId: 'credential',
          accountId: adminEmail,
        },
      },
      update: { password: passwordHash },
      create: {
        userId: adminUser.id,
        providerId: 'credential',
        accountId: adminEmail,
        password: passwordHash,
      },
    });

    console.log(`👤 [SEED] Admin account verified: ${adminEmail}`);
  }

  // Step 3: Upsert Site Settings
  await prisma.siteSettings.upsert({
    where: { id: 'default' },
    update: {
      ownerName: OWNER.name,
      ownerTitle: OWNER.title,
      heroLabel: 'DISTRIBUTED ARCHITECTURE & CLOUD PLATFORMS',
      headlineStrong: 'Engineering scalable systems',
      headlineLight: 'for modern enterprises',
      heroSub:
        'Senior Full-Stack Software Engineer specializing in performant React applications, high-throughput Node.js backend systems, distributed architectures, and cloud optimization.',
      heroSubFa:
        'مهندس ارشد نرم‌افزار تمام‌استک با تمرکز بر سیستم‌های توزیع‌شده با کارایی بالا و رابط‌های کاربری مدرن.',
      available: OWNER.availability.available,
      availabilityLabel: OWNER.availability.labelEn,
      email: OWNER.email,
      phone: OWNER.phone,
      location: OWNER.location,
      timezone: OWNER.timezone,
      videoPosterKey: '/assets/aistudio/660481239_1793976995439673_6b3644f6.jpg',
      ogImageKey: '/assets/aistudio/660481239_1793976995439673_6b3644f6.jpg',
      socials: OWNER.socials as unknown as object,
      counters: [
        { label: 'Years of Experience', value: `${OWNER.counters.years}+`, valueFa: '۸+' },
        { label: 'Projects Engineered', value: OWNER.counters.projects, valueFa: '۴۰+' },
        { label: 'Enterprise Clients', value: `${OWNER.counters.clients}+`, valueFa: '۲۰+' },
        { label: 'Core SLA Uptime', value: `${OWNER.counters.uptime}%`, valueFa: '۹۹.۹٪' },
      ],
      sectionNotesFa: SECTION_NOTES_FA as unknown as object,
      seoTitle: `${OWNER.name} | Senior Full-Stack Architect`,
      seoDescription: `Award-tier portfolio and architectural engineering showcase by ${OWNER.name}.`,
      footerNote: 'Crafted with Next.js App Router, PostgreSQL, Motion, and Tailwind CSS.',
    },
    create: {
      id: 'default',
      ownerName: OWNER.name,
      ownerTitle: OWNER.title,
      heroLabel: 'DISTRIBUTED ARCHITECTURE & CLOUD PLATFORMS',
      headlineStrong: 'Engineering scalable systems',
      headlineLight: 'for modern enterprises',
      heroSub:
        'Senior Full-Stack Software Engineer specializing in performant React applications, high-throughput Node.js backend systems, distributed architectures, and cloud optimization.',
      heroSubFa:
        'مهندس ارشد نرم‌افزار تمام‌استک با تمرکز بر سیستم‌های توزیع‌شده با کارایی بالا و رابط‌های کاربری مدرن.',
      available: OWNER.availability.available,
      availabilityLabel: OWNER.availability.labelEn,
      email: OWNER.email,
      phone: OWNER.phone,
      location: OWNER.location,
      timezone: OWNER.timezone,
      videoPosterKey: '/assets/aistudio/660481239_1793976995439673_6b3644f6.jpg',
      ogImageKey: '/assets/aistudio/660481239_1793976995439673_6b3644f6.jpg',
      socials: OWNER.socials as unknown as object,
      counters: [
        { label: 'Years of Experience', value: `${OWNER.counters.years}+`, valueFa: '۸+' },
        { label: 'Projects Engineered', value: OWNER.counters.projects, valueFa: '۴۰+' },
        { label: 'Enterprise Clients', value: `${OWNER.counters.clients}+`, valueFa: '۲۰+' },
        { label: 'Core SLA Uptime', value: `${OWNER.counters.uptime}%`, valueFa: '۹۹.۹٪' },
      ],
      sectionNotesFa: SECTION_NOTES_FA as unknown as object,
      seoTitle: `${OWNER.name} | Senior Full-Stack Architect`,
      seoDescription: `Award-tier portfolio and architectural engineering showcase by ${OWNER.name}.`,
      footerNote: 'Crafted with Next.js App Router, PostgreSQL, Motion, and Tailwind CSS.',
    },
  });
  console.log('⚙️ [SEED] SiteSettings upserted (id: "default")');

  // Step 4: Upsert Projects (Keyed by deterministic slug)
  for (const p of SEED_PROJECTS) {
    await prisma.project.upsert({
      where: { slug: p.slug },
      update: {
        title: p.title,
        tagline: p.tagline,
        summary: p.summary,
        summaryFa: p.summaryFa,
        role: p.role,
        year: p.year,
        coverKey: p.coverKey,
        gallery: p.gallery,
        repoUrl: p.repoUrl,
        liveUrl: p.liveUrl,
        metrics: p.metrics,
        bullets: p.bullets,
        tags: p.tags,
        stack: p.stack,
        featured: p.featured,
        order: p.order,
        status: p.status,
      },
      create: {
        slug: p.slug,
        title: p.title,
        tagline: p.tagline,
        summary: p.summary,
        summaryFa: p.summaryFa,
        role: p.role,
        year: p.year,
        coverKey: p.coverKey,
        gallery: p.gallery,
        repoUrl: p.repoUrl,
        liveUrl: p.liveUrl,
        metrics: p.metrics,
        bullets: p.bullets,
        tags: p.tags,
        stack: p.stack,
        featured: p.featured,
        order: p.order,
        status: p.status,
      },
    });
  }
  console.log(`📦 [SEED] ${SEED_PROJECTS.length} Projects upserted.`);

  // Step 5: Upsert Stack Items (Keyed by id)
  for (const item of SEED_STACK_ITEMS) {
    await prisma.stackItem.upsert({
      where: { id: item.id },
      update: {
        name: item.name,
        category: item.category,
        iconKey: item.iconKey,
        proficiency: item.proficiency,
        order: item.order,
        visible: item.visible,
      },
      create: {
        id: item.id,
        name: item.name,
        category: item.category,
        iconKey: item.iconKey,
        proficiency: item.proficiency,
        order: item.order,
        visible: item.visible,
      },
    });
  }
  console.log(`⚡ [SEED] ${SEED_STACK_ITEMS.length} Stack Items upserted.`);

  // Step 6: Upsert Experiences
  for (const exp of SEED_EXPERIENCES) {
    await prisma.experience.upsert({
      where: { id: exp.id },
      update: {
        company: exp.company,
        role: exp.role,
        periodStart: exp.periodStart,
        periodEnd: exp.periodEnd,
        current: exp.current,
        bullets: exp.bullets,
        bulletsFa: exp.bulletsFa,
        order: exp.order,
      },
      create: {
        id: exp.id,
        company: exp.company,
        role: exp.role,
        periodStart: exp.periodStart,
        periodEnd: exp.periodEnd,
        current: exp.current,
        bullets: exp.bullets,
        bulletsFa: exp.bulletsFa,
        order: exp.order,
      },
    });
  }
  console.log(`💼 [SEED] ${SEED_EXPERIENCES.length} Experiences upserted.`);

  // Step 7: Upsert Testimonials
  for (const test of SEED_TESTIMONIALS) {
    await prisma.testimonial.upsert({
      where: { id: test.id },
      update: {
        name: test.name,
        role: test.role,
        company: test.company,
        quote: test.quote,
        quoteFa: test.quoteFa,
        avatarKey: test.avatarKey,
        rating: test.rating,
        order: test.order,
      },
      create: {
        id: test.id,
        name: test.name,
        role: test.role,
        company: test.company,
        quote: test.quote,
        quoteFa: test.quoteFa,
        avatarKey: test.avatarKey,
        rating: test.rating,
        order: test.order,
      },
    });
  }
  console.log(`💬 [SEED] ${SEED_TESTIMONIALS.length} Testimonials upserted.`);

  // Step 8: Upsert Capabilities
  for (const cap of SEED_CAPABILITIES) {
    await prisma.capability.upsert({
      where: { id: cap.id },
      update: {
        title: cap.title,
        description: cap.description,
        descriptionFa: cap.descriptionFa,
        visualKey: cap.visualKey,
        order: cap.order,
      },
      create: {
        id: cap.id,
        title: cap.title,
        description: cap.description,
        descriptionFa: cap.descriptionFa,
        visualKey: cap.visualKey,
        order: cap.order,
      },
    });
  }
  console.log(`✨ [SEED] ${SEED_CAPABILITIES.length} Capabilities upserted.`);

  // Step 9: Upsert FAQs
  for (const faq of SEED_FAQS) {
    await prisma.faq.upsert({
      where: { id: faq.id },
      update: {
        question: faq.question,
        answer: faq.answer,
        answerFa: faq.answerFa,
        order: faq.order,
      },
      create: {
        id: faq.id,
        question: faq.question,
        answer: faq.answer,
        answerFa: faq.answerFa,
        order: faq.order,
      },
    });
  }
  console.log(`❓ [SEED] ${SEED_FAQS.length} FAQs upserted.`);

  // Step 10: Upsert MediaAssets for placeholders and owner portrait
  const assetsToRegister = [
    {
      key: '/assets/aistudio/660481239_1793976995439673_6b3644f6.jpg',
      originalName: 'mohammadreza-alborzi-portrait.jpg',
      mime: 'image/jpeg',
      sizeBytes: 1542000,
      alt: 'Mohammadreza Alborzi senior full-stack engineer at workstation',
      width: 1920,
      height: 1080,
    },
    ...PLACEHOLDER_PROJECTS.map((p) => ({
      key: `/assets/placeholders/${p.slug}.svg`,
      originalName: `${p.slug}.svg`,
      mime: 'image/svg+xml',
      sizeBytes: 4200,
      alt: `Architectural cover placeholder for ${p.title}`,
      width: 1280,
      height: 720,
    })),
  ];

  for (const asset of assetsToRegister) {
    await prisma.mediaAsset.upsert({
      where: { key: asset.key },
      update: {
        originalName: asset.originalName,
        mime: asset.mime,
        sizeBytes: asset.sizeBytes,
        alt: asset.alt,
        width: asset.width,
        height: asset.height,
      },
      create: {
        key: asset.key,
        originalName: asset.originalName,
        mime: asset.mime,
        sizeBytes: asset.sizeBytes,
        alt: asset.alt,
        width: asset.width,
        height: asset.height,
      },
    });
  }
  console.log(`🖼️ [SEED] ${assetsToRegister.length} MediaAsset records indexed.`);

  console.log('✅ [SEED] Idempotent bilingual seeding completed successfully.');
}

// Direct Execution Trigger
if (process.argv[1] && process.argv[1].endsWith('seed.ts')) {
  runSeed()
    .then(() => process.exit(0))
    .catch((err) => {
      console.error(err);
      process.exit(1);
    });
}
