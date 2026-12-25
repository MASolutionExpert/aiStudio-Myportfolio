import { describe, it, expect } from 'vitest';
import {
  ADMIN_SESSION_COOKIE,
  adminPasswordSchema,
  authConfig,
  claimInitialAdmin,
  getAdminBootstrapState,
  hashPassword,
  requireAdmin,
  verifyPassword,
} from '@/src/core/auth';
import { db } from '@/src/core/db';
import {
  hmacDigest,
  safeEqual,
  verifyRequestOrigin,
  isSafeHref,
  sanitizeSlug,
} from '@/src/core/security';

describe('Auth & OWASP ASVS 5.0.0 Security Primitives', () => {
  it('hashes and verifies passwords with Argon2id', async () => {
    const password = 'V2_Strong_Password_#2026!';
    const hash = await hashPassword(password);

    expect(hash.startsWith('$argon2id$')).toBe(true);
    expect(await verifyPassword(hash, password)).toBe(true);
    expect(await verifyPassword(hash, 'WrongPassword_2026!')).toBe(false);
  });

  it('accepts simple 8-character administrator passwords and rejects shorter ones', () => {
    expect(adminPasswordSchema.safeParse('Abc12345').success).toBe(true);
    expect(adminPasswordSchema.safeParse('Abc1234').success).toBe(false);
    expect(adminPasswordSchema.safeParse('a'.repeat(129)).success).toBe(false);
  });

  it('uses secure HttpOnly cookie configuration for single-tier /admin auth', () => {
    expect(ADMIN_SESSION_COOKIE).toBe('portfolio_admin_session');
    expect(authConfig.session.cookie.httpOnly).toBe(true);
    expect(authConfig.session.cookie.sameSite).toBe('lax');
    expect(authConfig.rateLimit.maxAttempts).toBe(5);
  });

  it('produces deterministic keyed HMAC digests and constant-time comparisons', () => {
    const d1 = hmacDigest('raw-session-token', 'session');
    const d2 = hmacDigest('raw-session-token', 'session');
    const d3 = hmacDigest('different-token', 'session');

    expect(d1).toHaveLength(64);
    expect(safeEqual(d1, d2)).toBe(true);
    expect(safeEqual(d1, d3)).toBe(false);
  });

  it('blocks cross-site CSRF Origin / Sec-Fetch-Site headers', () => {
    const sameOrigin = new Headers({
      host: 'alborzi.dev',
      origin: 'https://alborzi.dev',
    });
    expect(verifyRequestOrigin(sameOrigin)).toBe(true);

    const evilOrigin = new Headers({
      host: 'alborzi.dev',
      origin: 'https://evil-attacker.example',
    });
    expect(verifyRequestOrigin(evilOrigin)).toBe(false);

    const crossSiteFetch = new Headers({
      host: 'alborzi.dev',
      'sec-fetch-site': 'cross-site',
    });
    expect(verifyRequestOrigin(crossSiteFetch)).toBe(false);
  });

  it('rejects unsafe javascript:/data: hrefs and sanitizes slugs', () => {
    expect(isSafeHref('/contact')).toBe(true);
    expect(isSafeHref('/#projects')).toBe(true);
    expect(isSafeHref('https://github.com/alborzi')).toBe(true);
    expect(isSafeHref('mailto:test@example.com')).toBe(true);

    expect(isSafeHref('javascript:alert(1)')).toBe(false);
    expect(isSafeHref('data:text/html,<script>alert(1)</script>')).toBe(false);
    expect(isSafeHref('//evil.example.com/phish')).toBe(false);

    expect(sanitizeSlug('  My Custom Page!! 2026  ')).toBe('my-custom-page-2026');
  });

  it('supports atomic one-time first-run admin claim and locks once an admin exists', async () => {
    const existingCount = await db.adminUser.count();
    if (existingCount > 0) {
      const state = await getAdminBootstrapState();
      expect(state.hasAdmin).toBe(true);
      const blocked = await claimInitialAdmin({
        username: 'attacker',
        email: 'attacker@example.com',
        name: 'Attacker',
        password: 'StrongPassword123!',
      });
      expect(blocked.success).toBe(false);
      return;
    }

    const beforeState = await getAdminBootstrapState();
    expect(beforeState.hasAdmin).toBe(false);

    const testIp = `198.51.100.${Math.floor(Math.random() * 200) + 1}`;
    const firstAttempt = await claimInitialAdmin(
      {
        username: 'test_admin_claim',
        email: 'test-claim@example.com',
        name: 'Test Claim Admin',
        password: 'VeryStrongPassword#2026',
      },
      { ip: testIp }
    );
    expect(firstAttempt.success).toBe(true);
    expect(firstAttempt.token).toBeTruthy();

    try {
      const session = await requireAdmin(firstAttempt.token);
      expect(session?.username).toBe('test_admin_claim');
      expect(session?.role).toBe('ADMIN');

      const secondAttempt = await claimInitialAdmin(
        {
          username: 'second_admin',
          email: 'second@example.com',
          name: 'Second Admin',
          password: 'AnotherStrongPassword#2026',
        },
        { ip: testIp }
      );
      expect(secondAttempt.success).toBe(false);
    } finally {
      await db.auditEvent.deleteMany({
        where: { actorLabel: 'Admin:test_admin_claim' },
      });
      await db.adminUser.deleteMany({
        where: { username: 'test_admin_claim' },
      });
    }
  });
});
