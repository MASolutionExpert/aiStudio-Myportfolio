import { prisma } from '@/src/core/db';
import { ProjectDTO } from './types';

export const DEFAULT_PROJECTS: ProjectDTO[] = [
  {
    id: 'proj-1',
    slug: 'fintech-ledger-api',
    title: 'Fintech Ledger API',
    tagline: 'High-throughput transactional data engine processing 40M+ daily events with sub-10ms latency.',
    summary:
      'Architected and implemented a fault-tolerant double-entry financial ledger engine for a Tier-1 fintech provider. Built with strict idempotency keys, atomic PostgreSQL balance settlements, and distributed Kafka consumer groups.',
    summaryFa:
      'طراحی و پیاده‌سازی موتور دفترکل مالی با قابلیت تحمل خطای بالا و پردازش بیش از ۴۰ میلیون تراکنش روزانه با تاخیر کمتر از ۱۰ میلی‌ثانیه، مجهز به مکانیزم کلیدهای یکتا و تراکنش‌های اتمیک در پایگاه‌داده.',
    role: 'Lead Architect',
    year: 2025,
    coverKey: '/assets/aistudio/660481239_1793976995439673_6b3644f6.jpg',
    gallery: [
      '/assets/aistudio/660481239_1793976995439673_6b3644f6.jpg',
      '/assets/aistudio/13d30df188c6481f35a415aa33121ba5_95fabf98.jpg',
    ],
    repoUrl: 'https://github.com',
    liveUrl: 'https://auronix.ledger.io',
    metrics: [
      { label: 'Throughput', value: '40M/day' },
      { label: 'P99 Latency', value: '8.4ms' },
      { label: 'Settlement Accuracy', value: '100%' },
    ],
    bullets: [
      'Eliminated duplicate accounting reconciliations using distributed Redis lock leases and PostgreSQL serializable isolation.',
      'Achieved 12x read acceleration by implementing partitioned time-series ledger storage.',
      'Designed end-to-end audit trail recording actor IP, cryptographic signatures, and payload deltas.',
    ],
    tags: ['Fintech', 'Distributed Systems', 'High Throughput'],
    stack: ['Node.js', 'PostgreSQL 16', 'Kafka', 'Prisma', 'Docker'],
    featured: true,
    order: 1,
  },
  {
    id: 'proj-2',
    slug: 'saas-analytics-dashboard',
    title: 'SaaS Analytics Dashboard',
    tagline: 'Real-time telemetry and ops observability platform with complex visual data streaming.',
    summary:
      'Engineered an enterprise real-time observability console aggregating live telemetry across multi-cloud clusters. Integrated WebSockets, server-sent events, and GPU-accelerated canvas charts for instantaneous metric inspection.',
    summaryFa:
      'توسعه داشبورد مانیتورینگ بلادرنگ و تله‌متری سازمانی جهت پایش کلاسترهای ابری، همراه با استریم داده از طریق وب‌سوکت و نمودارهای پردازش‌شده روی کارت گرافیک بدون افت فریم.',
    role: 'Full-Stack Lead',
    year: 2025,
    coverKey: '/assets/aistudio/13d30df188c6481f35a415aa33121ba5_95fabf98.jpg',
    gallery: [
      '/assets/aistudio/13d30df188c6481f35a415aa33121ba5_95fabf98.jpg',
      '/assets/aistudio/660481239_1793976995439673_6b3644f6.jpg',
    ],
    repoUrl: 'https://github.com',
    liveUrl: 'https://ops-matrix.cloud',
    metrics: [
      { label: 'Stream FPS', value: '60 FPS' },
      { label: 'Data Points/s', value: '150K' },
      { label: 'Query Speedup', value: '4.8x' },
    ],
    bullets: [
      'Implemented WebGL metric renderers eliminating UI thread freezes during heavy data ingestion.',
      'Architected granular Role-Based Access Control (RBAC) across multinational enterprise divisions.',
      'Streamlined build pipeline from 18 minutes to 95 seconds using Turbo and containerized caching.',
    ],
    tags: ['Observability', 'Real-time', 'WebSockets'],
    stack: ['Next.js 15', 'TypeScript', 'Tailwind', 'ClickHouse', 'Docker'],
    featured: true,
    order: 2,
  },
  {
    id: 'proj-3',
    slug: 'ecommerce-orchestrator',
    title: 'E-Commerce Orchestrator',
    tagline: 'Headless multi-vendor checkout and inventory sync engine with zero-inventory-drift guarantees.',
    summary:
      'Delivered a composable headless checkout orchestration platform capable of handling flash-sale spikes exceeding 25,000 orders/minute with automated payment gateway fallback.',
    summaryFa:
      'طراحی پلتفرم ارکستراسیون سفارشات فروشگاهی با معماری هدلس، مقاوم در برابر ترافیک‌های سنگین حراج‌های دوره‌ای با بیش از ۲۵ هزار تراکنش در دقیقه و سوئیچ هوشمند درگاه‌های پرداخت.',
    role: 'Systems Architect',
    year: 2024,
    coverKey: '/assets/aistudio/660481239_1793976995439673_6b3644f6.jpg',
    gallery: [
      '/assets/aistudio/660481239_1793976995439673_6b3644f6.jpg',
    ],
    repoUrl: 'https://github.com',
    liveUrl: 'https://verdana.commerce.io',
    metrics: [
      { label: 'Peak Capacity', value: '25K req/min' },
      { label: 'Checkout Abandonment', value: '-18%' },
      { label: 'Inventory Drift', value: '0%' },
    ],
    bullets: [
      'Enforced row-level locking and distributed optimistic concurrency control to prevent inventory overselling.',
      'Built localized Persian-English bidi checkout form with automated address parsing and Postal Code validation.',
      'Integrated real-time webhooks with retry backoff and dead-letter queue recovery.',
    ],
    tags: ['E-Commerce', 'Checkout', 'High Concurrency'],
    stack: ['React', 'Node.js', 'PostgreSQL', 'Redis', 'Zod'],
    featured: true,
    order: 3,
  },
  {
    id: 'proj-4',
    slug: 'cloud-ai-inference-gateway',
    title: 'Cloud AI Inference Gateway',
    tagline: 'Multi-model proxy layer with token budget enforcement, semantic caching, and streaming fallback.',
    summary:
      'Engineered an enterprise generative AI middleware layer providing intelligent prompt routing, local semantic caching, and unified rate-limiting across foundational models.',
    summaryFa:
      'معماری درگاه یکپارچه واسط مدل‌های هوش مصنوعی با قابلیت کش هوشمند معنایی پرسش‌ها، کنترل بودجه توکن و مسیریابی خودکار به سریع‌ترین مدل در دسترس.',
    role: 'Staff Engineer',
    year: 2024,
    coverKey: '/assets/aistudio/13d30df188c6481f35a415aa33121ba5_95fabf98.jpg',
    gallery: [
      '/assets/aistudio/13d30df188c6481f35a415aa33121ba5_95fabf98.jpg',
    ],
    repoUrl: 'https://github.com',
    liveUrl: 'https://gateway.neural.ai',
    metrics: [
      { label: 'Cache Hit Rate', value: '41%' },
      { label: 'Token Cost Saved', value: '38%' },
      { label: 'Avg TTFT', value: '180ms' },
    ],
    bullets: [
      'Reduced LLM query costs by 38% via embedding-similarity caching before upstream invocation.',
      'Designed streaming Server-Sent Events (SSE) edge handler ensuring instant first-token delivery.',
      'Built security sanitizer filtering PII, API tokens, and prompt injection attempts.',
    ],
    tags: ['AI Gateway', 'Middleware', 'Streaming'],
    stack: ['TypeScript', 'Node.js', 'PostgreSQL', 'Fastify', 'Docker'],
    featured: true,
    order: 4,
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
