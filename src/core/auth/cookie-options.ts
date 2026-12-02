import { authConfig } from './index';

/**
 * Resolve session cookie attributes dynamically from reverse-proxy headers.
 * Uses SameSite=None; Secure; Partitioned ONLY when the app is served from a
 * known third-party preview host (*.run.app / *.googleusercontent.com, which is
 * where AI Studio embeds the preview). On every standard first-party origin the
 * cookie stays SameSite=Lax — a `sec-fetch-dest: iframe` header alone must never
 * downgrade the cookie, because any site can load our page in an iframe.
 */
export function resolveSessionCookieOptions(hdrs: Headers, includeMaxAge = true) {
  const proto = (hdrs.get('x-forwarded-proto') || '').split(',')[0]?.trim().toLowerCase();
  const host = (hdrs.get('x-forwarded-host') || hdrs.get('host') || '').toLowerCase();
  const isHttps =
    proto === 'https' ||
    (process.env.APP_URL?.trim().toLowerCase().startsWith('https://') ?? false) ||
    (authConfig.session.cookie.secure && proto !== 'http');

  const isThirdPartyPreviewHost =
    host.endsWith('.run.app') || host.endsWith('.googleusercontent.com');

  const usePartitionedCrossSite = isHttps && isThirdPartyPreviewHost;

  return {
    httpOnly: true,
    secure: isHttps,
    sameSite: usePartitionedCrossSite ? ('none' as const) : ('lax' as const),
    ...(usePartitionedCrossSite ? { partitioned: true } : {}),
    path: '/',
    ...(includeMaxAge
      ? { maxAge: authConfig.session.expiresInDays * 24 * 60 * 60 }
      : {}),
  };
}
