import { prisma } from '@/src/core/db';
import { ProjectDTO } from './types';

export const DEFAULT_PROJECTS: ProjectDTO[] = [
  {
    id: 'proj-1',
    slug: 'fintech-ledger-api',
    title: 'Fintech Ledger API',
    tagline: 'Double-entry distributed accounting ledger processing 40M daily journal entries.',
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
    status: 'PUBLISHED',
  },
  {
    id: 'proj-2',
    slug: 'saas-analytics-dashboard',
    title: 'SaaS Analytics Dashboard',
    tagline: 'Real-time telemetry and user cohort visualizer processing billion-row aggregations.',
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
    status: 'PUBLISHED',
  },
  {
    id: 'proj-3',
    slug: 'ecommerce-checkout-orchestrator',
    title: 'E-Commerce Checkout Orchestrator',
    tagline: 'Headless high-concurrency payment engine built for 12,000 peak requests per second.',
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
    status: 'PUBLISHED',
  },
  {
    id: 'proj-4',
    slug: 'realtime-collaboration-engine',
    title: 'Realtime Collaboration Engine',
    tagline: 'Conflict-free replicated document canvas supporting 50,000 simultaneous sockets.',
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
    status: 'PUBLISHED',
  },
  {
    id: 'proj-5',
    slug: 'healthcare-booking-platform',
    title: 'Healthcare Booking Platform',
    tagline: 'Audit-hardened medical scheduling system with seamless Jalali calendar support.',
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
    status: 'PUBLISHED',
  },
  {
    id: 'proj-6',
    slug: 'cloud-cost-optimizer',
    title: 'Cloud Cost Optimizer',
    tagline: 'Automated infrastructure right-sizing bot reducing monthly cloud expenditure by 37%.',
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
    status: 'PUBLISHED',
  },
];

export async function getPublishedFeaturedProjects(): Promise<ProjectDTO[]> {
  try {
    const rawList = await prisma.project.findMany({
      where: {
        status: 'PUBLISHED',
        featured: true,
      },
      orderBy: { order: 'asc' },
    });

    if (!rawList || rawList.length === 0) {
      return DEFAULT_PROJECTS;
    }

    return rawList.map((p) => ({
      id: p.id,
      slug: p.slug,
      title: p.title,
      tagline: p.tagline,
      summary: p.summary,
      summaryFa: p.summaryFa,
      role: p.role,
      year: p.year,
      coverKey: p.coverKey,
      gallery: (p.gallery as string[]) || [],
      repoUrl: p.repoUrl,
      liveUrl: p.liveUrl,
      metrics: (p.metrics as unknown as ProjectDTO['metrics']) || [],
      bullets: (p.bullets as string[]) || [],
      tags: (p.tags as string[]) || [],
      stack: (p.stack as string[]) || [],
      featured: p.featured,
      order: p.order,
    }));
  } catch (error) {
    return DEFAULT_PROJECTS;
  }
}

export async function getProjectBySlug(slug: string): Promise<ProjectDTO | null> {
  try {
    const p = await prisma.project.findFirst({
      where: {
        slug,
        status: 'PUBLISHED',
      },
    });

    if (!p) {
      const fallback = DEFAULT_PROJECTS.find((item) => item.slug === slug);
      return fallback || null;
    }

    return {
      id: p.id,
      slug: p.slug,
      title: p.title,
      tagline: p.tagline,
      summary: p.summary,
      summaryFa: p.summaryFa,
      role: p.role,
      year: p.year,
      coverKey: p.coverKey,
      gallery: (p.gallery as string[]) || [],
      repoUrl: p.repoUrl,
      liveUrl: p.liveUrl,
      metrics: (p.metrics as unknown as ProjectDTO['metrics']) || [],
      bullets: (p.bullets as string[]) || [],
      tags: (p.tags as string[]) || [],
      stack: (p.stack as string[]) || [],
      featured: p.featured,
      order: p.order,
    };
  } catch (error) {
    const fallback = DEFAULT_PROJECTS.find((item) => item.slug === slug);
    return fallback || null;
  }
}
