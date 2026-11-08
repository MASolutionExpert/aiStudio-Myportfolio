import { describe, it, expect, beforeEach } from 'vitest';
import {
  recordFailedAttempt,
  clearFailedAttempts,
  isLockedOut,
  authConfig,
  verifySingleAdminInvariant,
  hashPassword,
  verifyPassword,
  syncPlatformOwner,
  PLATFORM_SESSION_COOKIE,
  APP_SESSION_COOKIE,
} from '@/src/core/auth';

describe('Auth Hardening & Rate-Limiting', () => {
  const testId = 'attacker@malicious.com';

  beforeEach(() => {
    clearFailedAttempts(testId);
  });

  it('allows initial attempts without lockout', () => {
    const res1 = recordFailedAttempt(testId);
    expect(res1.locked).toBe(false);

    const res2 = recordFailedAttempt(testId);
    expect(res2.locked).toBe(false);

    expect(isLockedOut(testId).locked).toBe(false);
  });

  it('triggers lockout upon reaching threshold of 5 failed attempts', () => {
    recordFailedAttempt(testId);
    recordFailedAttempt(testId);
    recordFailedAttempt(testId);
    recordFailedAttempt(testId);
    const fifth = recordFailedAttempt(testId);

    expect(fifth.locked).toBe(true);
    expect(fifth.remainingMinutes).toBe(authConfig.rateLimit.lockoutDurationMinutes);

    const check = isLockedOut(testId);
    expect(check.locked).toBe(true);
  });

  it('clears lockout on explicit reset', () => {
    for (let i = 0; i < 5; i++) {
      recordFailedAttempt(testId);
    }
    expect(isLockedOut(testId).locked).toBe(true);

    clearFailedAttempts(testId);
    expect(isLockedOut(testId).locked).toBe(false);
  });

  it('verifies single admin invariant', async () => {
    const isCompliant = await verifySingleAdminInvariant();
    expect(typeof isCompliant).toBe('boolean');
    expect(isCompliant).toBe(true);
  });

  it('correctly hashes and verifies passwords using Argon2id', async () => {
    const password = 'SuperSecret_Password_2026!';
    const hash = await hashPassword(password);

    expect(typeof hash).toBe('string');
    expect(hash.startsWith('$argon2')).toBe(true);

    const isValid = await verifyPassword(hash, password);
    expect(isValid).toBe(true);

    const isInvalid = await verifyPassword(hash, 'Wrong_Password_123');
    expect(isInvalid).toBe(false);
  });

  it('enforces distinct cookie names for Two-Tier session isolation', () => {
    expect(PLATFORM_SESSION_COOKIE).toBe('platform_session');
    expect(APP_SESSION_COOKIE).toBe('app_session');
    expect(PLATFORM_SESSION_COOKIE).not.toBe(APP_SESSION_COOKIE);
  });

  it('handles platform owner synchronization idempotently', async () => {
    const result = await syncPlatformOwner();
    expect(result).toBeDefined();
    expect(result.username).toBe('platform_owner');
    expect(typeof result.unchanged).toBe('boolean');
  });
});
