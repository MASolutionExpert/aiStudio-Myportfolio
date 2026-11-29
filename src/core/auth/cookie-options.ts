import { authConfig } from './index';

/**
 * Resolve session cookie attributes dynamically from reverse-proxy headers.
 * Uses SameSite=None; Secure; Partitioned when served inside HTTPS embedded frames
 * (such as AI Studio preview on *.run.app / *.googleusercontent.com), and falls back
 * to SameSite=Lax on standard first-party origins.
 */
export function resolveSessionCookieOptions(hdrs: Headers, includeMaxAge = true) {
  const proto = (hdrs.get('x-forwarded-proto') || '').split(',')[0]?.trim().toLowerCase();
  const host = (hdrs.get('x-forwarded-host') || hdrs.get('host') || '').toLowerCase();
  const isHttps =
    proto === 'https' ||
    (process.env.APP_URL?.trim().toLowerCase().startsWith('https://') ?? false) ||
    (authConfig.session.cookie.secure && proto !== 'http');

  const isEmbeddedContext =
    hdrs.get('sec-fetch-dest') === 'iframe' ||
    host.includes('.run.app') ||
    host.includes('.googleusercontent.com');

  const usePartitionedCrossSite = isHttps && isEmbeddedContext;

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
