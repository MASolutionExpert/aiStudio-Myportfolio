/** @type {import('next').NextConfig} */

function buildMediaRemotePatterns() {
  /** @type {NonNullable<import('next').NextConfig['images']>['remotePatterns']} */
  const patterns = [
    {
      protocol: 'https',
      hostname: 'picsum.photos',
      pathname: '/**',
    },
  ];

  const mediaOrigin = process.env.MEDIA_PUBLIC_URL?.trim();
  if (mediaOrigin) {
    try {
      const parsed = new URL(mediaOrigin);
      patterns.push({
        protocol: parsed.protocol === 'http:' ? 'http' : 'https',
        hostname: parsed.hostname,
        port: parsed.port || '',
        pathname: '/**',
      });
    } catch {
      // Ignore invalid MEDIA_PUBLIC_URL at build time
    }
  }

  return patterns;
}

const mediaCdnOrigin = (() => {
  const raw = process.env.MEDIA_PUBLIC_URL?.trim();
  if (!raw) return '';
  try {
    return new URL(raw).origin;
  } catch {
    return '';
  }
})();

function buildAllowedServerActionOrigins() {
  const origins = new Set(['localhost:3000', '127.0.0.1:3000']);

  const rawAppUrl = process.env.APP_URL?.trim();
  if (rawAppUrl) {
    try {
      origins.add(new URL(rawAppUrl).host);
    } catch {
      // Ignore malformed URL at build time
    }
  }

  const rawDomain = process.env.DOMAIN?.trim().toLowerCase();
  if (rawDomain) {
    origins.add(rawDomain);
    if (!rawDomain.startsWith('www.')) {
      origins.add(`www.${rawDomain}`);
    }
  }

  // NOTE: never add wildcard origins (e.g. '*.run.app'). If APP_URL itself is a
  // preview host (e.g. https://xyz.run.app), its exact host was already added
  // above from rawAppUrl — that is the only third-party origin allowed.
  return Array.from(origins);
}

/** @type {import('next').NextConfig} */
const nextConfig = {
  reactStrictMode: true,
  poweredByHeader: false,
  eslint: {
    // Lint runs during `next build` as an extra gate (CI lint remains the primary gate).
    ignoreDuringBuilds: false,
  },
  typescript: {
    ignoreBuildErrors: false,
  },
  experimental: {
    serverActions: {
      // Aligned with UPLOAD_MAX_SIZE default (25MB) — media uploads go through the
      // /api/admin/media route handler, not server actions.
      bodySizeLimit: '26mb',
      allowedOrigins: buildAllowedServerActionOrigins(),
    },
  },
  images: {
    formats: ['image/avif', 'image/webp'],
    remotePatterns: buildMediaRemotePatterns(),
  },
  async headers() {
    const imgSrc = ["'self'", 'data:', 'blob:', 'https://picsum.photos', mediaCdnOrigin]
      .filter(Boolean)
      .join(' ');
    const mediaSrc = ["'self'", 'blob:', mediaCdnOrigin].filter(Boolean).join(' ');

    const cspDirectives = [
      "default-src 'self'",
      // Next.js hydrates through inline scripts; without 'unsafe-inline' the page stays blank.
      // Per-request nonces would be the stricter alternative. 'unsafe-eval' stays forbidden.
      "script-src 'self' 'unsafe-inline'",
      "style-src 'self' 'unsafe-inline'",
      `img-src ${imgSrc}`,
      `media-src ${mediaSrc}`,
      "font-src 'self' data:",
      "connect-src 'self'",
      "frame-ancestors 'self' https://*.google.com https://*.googleusercontent.com",
      "base-uri 'self'",
      "form-action 'self'",
      "object-src 'none'",
    ].join('; ');

    return [
      {
        source: '/:path*',
        headers: [
          { key: 'Content-Security-Policy', value: cspDirectives },
          { key: 'Strict-Transport-Security', value: 'max-age=63072000; includeSubDomains; preload' },
          { key: 'X-Content-Type-Options', value: 'nosniff' },
          { key: 'Referrer-Policy', value: 'strict-origin-when-cross-origin' },
          { key: 'Permissions-Policy', value: 'camera=(), microphone=(), geolocation=()' },
          { key: 'Cross-Origin-Resource-Policy', value: 'same-origin' },
        ],
      },
      {
        source: '/admin/:path*',
        headers: [
          { key: 'Cache-Control', value: 'private, no-store, max-age=0, must-revalidate' },
          { key: 'X-Robots-Tag', value: 'noindex, nofollow, noarchive' },
        ],
      },
      {
        source: '/api/admin/:path*',
        headers: [
          { key: 'Cache-Control', value: 'private, no-store, max-age=0, must-revalidate' },
        ],
      },
    ];
  },
  webpack: (config, { dev }) => {
    if (dev && process.env.DISABLE_HMR === 'true') {
      config.watchOptions = {
        ignored: /.*/,
      };
    }
    return config;
  },
};

export default nextConfig;
