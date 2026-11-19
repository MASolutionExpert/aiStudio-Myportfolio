import { env } from '../config';

/**
 * Centralized CDN-aware Media URL Resolver.
 * - Preserves external HTTP(S) URLs.
 * - Resolves static /assets/* paths directly (or via MEDIA_PUBLIC_URL when configured).
 * - Resolves stored MediaAsset opaque keys to /api/media/<key> (or <MEDIA_PUBLIC_URL>/api/media/<key>).
 */
export function getPublicMediaUrl(keyOrPath?: string | null): string {
  if (!keyOrPath) return '';
  const trimmed = keyOrPath.trim();
  if (!trimmed) return '';

  if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
    return trimmed;
  }

  const cdnBase = env.MEDIA_PUBLIC_URL;

  if (trimmed.startsWith('/assets/') || trimmed.startsWith('/api/media/')) {
    return cdnBase ? `${cdnBase}${trimmed}` : trimmed;
  }

  const normalizedKey = trimmed.replace(/^\/+/, '');
  const encodedPath = normalizedKey
    .split('/')
    .map((segment) => encodeURIComponent(segment))
    .join('/');

  return cdnBase ? `${cdnBase}/api/media/${encodedPath}` : `/api/media/${encodedPath}`;
}

export const mediaUrlService = {
  getPublicMediaUrl,
};
