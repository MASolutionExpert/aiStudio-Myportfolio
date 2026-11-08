import fs from 'node:fs';
import path from 'node:path';

export interface PlaceholderDef {
  slug: string;
  initials: string;
  title: string;
  badge: string;
  metric: string;
}

export const PLACEHOLDER_PROJECTS: PlaceholderDef[] = [
  {
    slug: 'fintech-ledger-api',
    initials: 'FL',
    title: 'Fintech Ledger API',
    badge: 'DOUBLE-ENTRY CORE // KAFKA',
    metric: '40M TX/DAY · p99 < 10ms',
  },
  {
    slug: 'saas-analytics-dashboard',
    initials: 'SA',
    title: 'SaaS Analytics Dashboard',
    badge: 'CLICKHOUSE // NEXT.JS',
    metric: '2.4B ROWS · 98% LIGHTHOUSE',
  },
  {
    slug: 'ecommerce-checkout-orchestrator',
    initials: 'EC',
    title: 'E-Commerce Checkout',
    badge: 'CONCURRENCY // REDIS LOCKS',
    metric: '12K RPS · 0 DUPLICATE CHARGES',
  },
  {
    slug: 'realtime-collaboration-engine',
    initials: 'RC',
    title: 'Realtime Collaboration Engine',
    badge: 'CRDT // WEBSOCKETS',
    metric: '50K SOCKETS · < 15ms SYNC',
  },
  {
    slug: 'healthcare-booking-platform',
    initials: 'HB',
    title: 'Healthcare Booking Platform',
    badge: 'HIPAA AUDIT // JALALI CALENDAR',
    metric: '180K BOOKINGS/MO · 0 COLLISIONS',
  },
  {
    slug: 'cloud-cost-optimizer',
    initials: 'CO',
    title: 'Cloud Cost Optimizer',
    badge: 'AWS DAEMON // AUTOSCALING',
    metric: '−37% SPEND · $84K SAVED/YR',
  },
];

export function generateProjectSvg(p: PlaceholderDef): string {
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1280 720" width="1280" height="720">
  <defs>
    <!-- Background Gradient -->
    <linearGradient id="bg" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="#050505" />
      <stop offset="50%" stop-color="#0A0A0A" />
      <stop offset="100%" stop-color="#140807" />
    </linearGradient>

    <!-- Crimson Wireframe Grid Pattern (Charter 72px) -->
    <pattern id="grid" width="72" height="72" patternUnits="userSpaceOnUse">
      <path d="M 72 0 L 0 0 0 72" fill="none" stroke="rgba(226, 55, 43, 0.12)" stroke-width="1" />
    </pattern>

    <!-- Radial Glow -->
    <radialGradient id="radialGlow" cx="50%" cy="50%" r="50%">
      <stop offset="0%" stop-color="rgba(226, 55, 43, 0.22)" />
      <stop offset="70%" stop-color="rgba(226, 55, 43, 0.04)" />
      <stop offset="100%" stop-color="transparent" />
    </radialGradient>
  </defs>

  <!-- Background Base -->
  <rect width="1280" height="720" fill="url(#bg)" />

  <!-- Grid Overlay -->
  <rect width="1280" height="720" fill="url(#grid)" />

  <!-- Ambient Center Glow -->
  <circle cx="640" cy="360" r="420" fill="url(#radialGlow)" />

  <!-- Outer Hairline Frame -->
  <rect x="32" y="32" width="1216" height="656" rx="20" fill="none" stroke="rgba(255, 255, 255, 0.08)" stroke-width="1.5" />

  <!-- Inner Architectural Accents -->
  <line x1="32" y1="96" x2="1248" y2="96" stroke="rgba(255, 255, 255, 0.06)" stroke-width="1" />
  <line x1="32" y1="624" x2="1248" y2="624" stroke="rgba(255, 255, 255, 0.06)" stroke-width="1" />

  <!-- Top Bar Telemetry -->
  <text x="64" y="70" font-family="JetBrains Mono, monospace" font-size="13" font-weight="700" fill="#E2372B" letter-spacing="3">
    ALBORZI // ARCHITECTURAL SHOWCASE
  </text>
  <text x="1216" y="70" text-anchor="end" font-family="JetBrains Mono, monospace" font-size="13" fill="#9A938E" letter-spacing="2">
    ${p.badge}
  </text>

  <!-- Center Monogram Block -->
  <g transform="translate(640, 310)">
    <!-- Watermark Card -->
    <rect x="-110" y="-110" width="220" height="220" rx="36" fill="#0A0A0A" stroke="rgba(226, 55, 43, 0.4)" stroke-width="2" />
    <text x="0" y="24" text-anchor="middle" font-family="Inter Tight, sans-serif" font-size="88" font-weight="900" fill="#EDEAE6" letter-spacing="4">
      ${p.initials}
    </text>
  </g>

  <!-- Project Title and Metric -->
  <text x="640" y="490" text-anchor="middle" font-family="Inter Tight, sans-serif" font-size="34" font-weight="800" fill="#EDEAE6" letter-spacing="-0.5">
    ${p.title}
  </text>

  <rect x="420" y="525" width="440" height="38" rx="19" fill="#140807" stroke="rgba(226, 55, 43, 0.5)" stroke-width="1" />
  <text x="640" y="549" text-anchor="middle" font-family="JetBrains Mono, monospace" font-size="13" font-weight="700" fill="#FF6A55" letter-spacing="2">
    ${p.metric}
  </text>

  <!-- Bottom Telemetry & Status -->
  <circle cx="68" cy="658" r="4" fill="#10B981" />
  <text x="82" y="662" font-family="JetBrains Mono, monospace" font-size="12" fill="#9A938E" letter-spacing="1.5">
    SYSTEM NODE: PRODUCTION READY
  </text>
  <text x="1216" y="662" text-anchor="end" font-family="JetBrains Mono, monospace" font-size="11" fill="#9A938E" letter-spacing="1">
    [DEMO PLACEHOLDER — REPLACE IN /admin/media]
  </text>
</svg>`;
}

export function ensureMediaPlaceholders(): string[] {
  const targetDir = path.join(process.cwd(), 'public', 'assets', 'placeholders');
  if (!fs.existsSync(targetDir)) {
    fs.mkdirSync(targetDir, { recursive: true });
  }

  const generatedPaths: string[] = [];

  for (const item of PLACEHOLDER_PROJECTS) {
    const filename = `${item.slug}.svg`;
    const filePath = path.join(targetDir, filename);
    const svgContent = generateProjectSvg(item);
    fs.writeFileSync(filePath, svgContent, 'utf-8');
    generatedPaths.push(`/assets/placeholders/${filename}`);
  }

  return generatedPaths;
}

if (process.argv[1] && process.argv[1].endsWith('media-placeholders.ts')) {
  console.log('Generating architectural SVG covers...');
  const paths = ensureMediaPlaceholders();
  console.log(`Generated ${paths.length} placeholder covers:`, paths);
}
