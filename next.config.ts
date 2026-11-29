import type { NextConfig } from 'next';

function buildMediaRemotePatterns(): NonNullable<NextConfig['images']>['remotePatterns'] {
  const patterns: NonNullable<NextConfig['images']>['remotePatterns'] = [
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

function buildAllowedServerActionOrigins(): string[] {
  const origins = new Set<string>(['localhost:3000', '127.0.0.1:3000']);

  for (const rawUrl of [
    process.env.APP_URL,
    process.env.SERVICE_URL_APP_3000,
    process.env.SERVICE_URL_APP,
  ]) {
    const trimmed = rawUrl?.trim();
    if (!trimmed) continue;
    try {
      origins.add(new URL(trimmed).host);
    } catch {
      // Ignore malformed URL at build time
    }
  }

  const fqdn = process.env.SERVICE_FQDN_APP?.trim();
  if (fqdn) {
    origins.add(fqdn);
  }

  if (process.env.NODE_ENV !== 'production' || process.env.APP_URL?.includes('.run.app')) {
    origins.add('*.run.app');
    origins.add('*.googleusercontent.com');
  }

  return Array.from(origins);
}

const nextConfig: NextConfig = {
  reactStrictMode: true,
  poweredByHeader: false,
  eslint: {
    ignoreDuringBuilds: true,
  },
  typescript: {
    ignoreBuildErrors: false,
  },
  experimental: {
    serverActions: {
      bodySizeLimit: '30mb',
      allowedOrigins: buildAllowedServerActionOrigins(),
    },
  },
  images: {
    formats: ['image/avif', 'image/webp'],
    remotePatterns: buildMediaRemotePatterns(),
  },
  transpilePackages: ['motion'],
  async headers() {
    const imgSrc = ["'self'", 'data:', 'blob:', 'https://picsum.photos', mediaCdnOrigin]
      .filter(Boolean)
      .join(' ');
    const mediaSrc = ["'self'", 'blob:', mediaCdnOrigin].filter(Boolean).join(' ');

    const cspDirectives = [
      "default-src 'self'",
      "script-src 'self' 'unsafe-inline' 'unsafe-eval'",
      "style-src 'self' 'unsafe-inline'",
      `img-src ${imgSrc}`,
      `media-src ${mediaSrc}`,
      "font-src 'self' data:",
      "connect-src 'self'",
      "frame-ancestors 'self' https://*.google.com https://*.googleusercontent.com",
      "base-uri 'self'",
      "form-action 'self'",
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
