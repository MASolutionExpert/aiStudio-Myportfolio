import crypto from 'node:crypto';
import { env } from '../config';

/**
 * Compute an HMAC-SHA256 digest keyed with SESSION_SECRET.
 * Used for hashing session tokens and client IPs so raw values are never persisted in SQLite.
 */
export function hmacDigest(value: string, purpose: 'session' | 'ip' | 'csrf' = 'session'): string {
  return crypto
    .createHmac('sha256', `${env.SESSION_SECRET}:${purpose}`)
    .update(value)
    .digest('hex');
}

/**
 * Constant-time string comparison.
 */
export function safeEqual(a: string, b: string): boolean {
  const bufA = Buffer.from(a);
  const bufB = Buffer.from(b);
  if (bufA.length !== bufB.length) return false;
  return crypto.timingSafeEqual(bufA, bufB);
}

/**
 * Verify Origin / Referer header on state-changing requests (CSRF defense per OWASP ASVS V4).
 * Accepts same-origin requests and configured APP_URL origin.
 */
export function verifyRequestOrigin(headers: Headers): boolean {
  const origin = headers.get('origin');
  const rawForwardedHost = headers.get('x-forwarded-host');
  const rawHost = headers.get('host');

  // Non-browser or same-origin server action calls without Origin fall back to Referer or Sec-Fetch-Site
  const secFetchSite = headers.get('sec-fetch-site');
  if (secFetchSite && secFetchSite === 'cross-site') {
    return false;
  }

  const allowedHosts = new Set<string>();
  if (rawForwardedHost) {
    for (const part of rawForwardedHost.split(',')) {
      const cleaned = part.trim().toLowerCase();
      if (cleaned) allowedHosts.add(cleaned);
    }
  }
  if (rawHost) {
    allowedHosts.add(rawHost.trim().toLowerCase());
  }
  try {
    const appHost = new URL(env.APP_URL).host.toLowerCase();
    allowedHosts.add(appHost);
  } catch {
    // Ignore malformed APP_URL
  }

  if (origin !== null && origin.trim() === '') {
    // An empty Origin header is malformed and must never be trusted
    return false;
  }

  if (origin) {
    try {
      const originHost = new URL(origin).host.toLowerCase();
      return allowedHosts.has(originHost);
    } catch {
      return false;
    }
  }

  const referer = headers.get('referer');
  if (referer) {
    try {
      const refHost = new URL(referer).host.toLowerCase();
      return allowedHosts.has(refHost);
    } catch {
      return false;
    }
  }

  // Allow requests without Origin/Referer when Sec-Fetch-Site is not cross-site (e.g. direct API tests)
  return true;
}

/**
 * Extract best-effort client IP from forwarded headers.
 *
 * The host Nginx appends the direct peer address to the END of
 * `X-Forwarded-For` (`$proxy_add_x_forwarded_for`), so the LAST entry is the
 * one added by our trusted proxy and is the real client IP. The first entry
 * is client-controlled and therefore spoofable.
 */
export function extractClientIp(headers: Headers): string {
  const forwarded = headers.get('x-forwarded-for');
  if (forwarded) {
    const entries = forwarded.split(',').map((part) => part.trim()).filter(Boolean);
    const last = entries[entries.length - 1];
    if (last && /^(\d{1,3}\.){3}\d{1,3}$|^[0-9a-fA-F:]+$/.test(last)) {
      return last;
    }
  }
  const realIp = headers.get('x-real-ip')?.trim();
  if (realIp) return realIp;
  return '127.0.0.1';
}

/**
 * Validate URLs stored in CMS fields (blocks javascript:, data:, vbscript: XSS vectors).
 */
export function isSafeHref(href: string): boolean {
  const trimmed = href.trim();
  if (!trimmed) return false;
  if (trimmed.startsWith('/') || trimmed.startsWith('#')) {
    return !trimmed.startsWith('//');
  }
  try {
    const parsed = new URL(trimmed);
    return (
      parsed.protocol === 'https:' ||
      parsed.protocol === 'http:' ||
      parsed.protocol === 'mailto:' ||
      parsed.protocol === 'tel:'
    );
  } catch {
    return false;
  }
}

/**
 * Normalize and validate URL slugs for CMS pages and portfolio projects.
 */
export function sanitizeSlug(input: string): string {
  return input
    .toLowerCase()
    .trim()
    .replace(/[^a-z0-9-]+/g, '-')
    .replace(/-{2,}/g, '-')
    .replace(/^-|-$/g, '');
}
