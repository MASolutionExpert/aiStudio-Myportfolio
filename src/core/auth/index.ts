import crypto from 'node:crypto';
import { hash as argon2Hash, verify as argon2Verify } from '@node-rs/argon2';
import { z } from 'zod';
import { db, ensureSqlitePragmas } from '@/src/lib/db';
import { env } from '../config';
import { logAuditEvent } from '../audit';
import { cacheService } from '../cache';
import { hmacDigest } from '../security';
import { logger } from '../logging';

export const ADMIN_SESSION_COOKIE = 'portfolio_admin_session';
// Backwards-compatible alias
export const APP_SESSION_COOKIE = ADMIN_SESSION_COOKIE;

export interface AdminSessionData {
  adminId: string;
  username: string;
  email: string;
  name: string;
  role: string;
  sessionId: string;
  expiresAt: Date;
}

export type ClientAdminSessionData = AdminSessionData;
export type AuthSession = AdminSessionData;

export interface LockoutStatus {
  locked: boolean;
  remainingMinutes?: number;
}

export const authConfig = {
  appName: 'Mohammadreza Alborzi Portfolio CMS',
  session: {
    expiresInDays: 7,
    cookie: {
      name: ADMIN_SESSION_COOKIE,
      secure: env.NODE_ENV === 'production',
      httpOnly: true,
      sameSite: 'lax' as const,
      path: '/',
    },
  },
  rateLimit: {
    maxAttempts: 5,
    lockoutWindowSeconds: 15 * 60,
  },
};

const ARGON2_OPTIONS = {
  algorithm: 2 as const, // Argon2id
  memoryCost: 19_456, // 19 MiB (OWASP recommended baseline)
  timeCost: 2,
  parallelism: 1,
};

/**
 * Argon2id password hashing helper (OWASP ASVS V2).
 */
export async function hashPassword(password: string): Promise<string> {
  return argon2Hash(password, ARGON2_OPTIONS);
}

/**
 * Argon2id password verification helper.
 */
export async function verifyPassword(hash: string, password: string): Promise<boolean> {
  try {
    return await argon2Verify(hash, password);
  } catch {
    return false;
  }
}

export function hasValidBootstrapEnvPassword(): boolean {
  const password = process.env.ADMIN_BOOTSTRAP_PASSWORD || env.ADMIN_BOOTSTRAP_PASSWORD;
  return Boolean(password && password.length >= 8 && password.length <= 128 && !password.includes('REPLACE_WITH'));
}

/**
 * First-boot idempotent admin bootstrapper.
 * Creates the initial administrator account ONLY when zero AdminUser rows exist.
 * NEVER overwrites or resets an existing admin account on subsequent boots.
 */
export async function ensureBootstrapAdmin(): Promise<{
  status: 'existing' | 'bootstrapped' | 'unconfigured';
  username?: string;
}> {
  await ensureSqlitePragmas();

  const existingCount = await db.adminUser.count();
  if (existingCount > 0) {
    return { status: 'existing' };
  }

  const username = (process.env.ADMIN_BOOTSTRAP_USERNAME || env.ADMIN_BOOTSTRAP_USERNAME).trim();
  const email = (process.env.ADMIN_BOOTSTRAP_EMAIL || env.ADMIN_BOOTSTRAP_EMAIL).trim().toLowerCase();
  const password = process.env.ADMIN_BOOTSTRAP_PASSWORD || env.ADMIN_BOOTSTRAP_PASSWORD;

  if (!hasValidBootstrapEnvPassword()) {
    logger.warn('Admin bootstrap skipped: ADMIN_BOOTSTRAP_PASSWORD is not configured (min 8 chars required)');
    return { status: 'unconfigured' };
  }

  const passwordHash = await hashPassword(password);
  const created = await db.adminUser.create({
    data: {
      username,
      email,
      name: 'Mohammadreza Alborzi',
      passwordHash,
      role: 'ADMIN',
    },
  });

  await logAuditEvent({
    actorId: created.id,
    actorLabel: 'SYSTEM:bootstrap',
    action: 'ADMIN_BOOTSTRAPPED',
    entity: 'AdminUser',
    entityId: created.id,
    after: { username: created.username, email: created.email },
  });

  return { status: 'bootstrapped', username: created.username };
}

/**
 * Inspect whether an admin account exists (after attempting env bootstrap).
 * Used by /admin/login to decide between Sign In vs First-Run Setup.
 */
export async function getAdminBootstrapState(): Promise<{
  hasAdmin: boolean;
  envConfigured: boolean;
}> {
  const envConfigured = hasValidBootstrapEnvPassword();
  try {
    await ensureBootstrapAdmin();
    const count = await db.adminUser.count();
    return { hasAdmin: count > 0, envConfigured };
  } catch (error) {
    logger.warn('Unable to inspect admin bootstrap state', {
      metadata: { error: String(error) },
    });
    return { hasAdmin: false, envConfigured };
  }
}

// Shared credential schemas — used by BOTH first-run claim and credential updates
// so every write path enforces identical strength rules.
export const adminUsernameSchema = z
  .string()
  .trim()
  .min(3, 'Username must be at least 3 characters.')
  .max(60, 'Username must be at most 60 characters.')
  .regex(/^[a-zA-Z0-9._-]+$/, 'Username may only contain letters, numbers, dots, underscores, and hyphens.');
export const adminEmailSchema = z
  .string()
  .trim()
  .email('Please enter a valid administrator email address.')
  .max(254)
  .toLowerCase();
export const adminPasswordSchema = z
  .string()
  .min(8, 'Password must be at least 8 characters.')
  .max(128, 'Password must be at most 128 characters.');

// Precomputed Argon2id hash of a random dummy password. Verifying against it when
// the account does not exist keeps login timing uniform (no user-enumeration oracle).
const DUMMY_ARGON2_HASH =
  '$argon2id$v=19$m=19456,t=2,p=1$5ZUVi+jMfUifzHKSMxY4ag$kWhoA74JlgahtaB7by87/kevApR7SsiBfwnfzlBFGWk';

const claimInitialAdminSchema = z.object({
  username: adminUsernameSchema,
  email: adminEmailSchema,
  name: z.string().trim().min(2, 'Full name must be at least 2 characters.').max(100),
  password: adminPasswordSchema,
});

/**
 * Atomic one-time first-run administrator setup.
 * Only succeeds when zero AdminUser records exist AND ADMIN_BOOTSTRAP_PASSWORD is not configured.
 * Automatically locks itself permanently once the first admin account is claimed.
 */
export async function claimInitialAdmin(
  rawInput: unknown,
  clientInfo?: { ip?: string; userAgent?: string }
): Promise<{ success: boolean; token?: string; error?: string }> {
  await ensureSqlitePragmas();

  const ipHash = clientInfo?.ip ? hmacDigest(clientInfo.ip, 'ip') : 'unknown';
  const claimRateKey = `admin-claim:${ipHash}`;

  if (hasValidBootstrapEnvPassword()) {
    await ensureBootstrapAdmin();
    return {
      success: false,
      error: 'Administrator bootstrap is managed by server environment configuration. Please sign in.',
    };
  }

  const parsed = claimInitialAdminSchema.safeParse(rawInput);
  if (!parsed.success) {
    return {
      success: false,
      error: parsed.error.issues[0]?.message || 'Invalid administrator setup input.',
    };
  }

  const { username, email, name, password } = parsed.data;
  const normalizedUsername = username.toLowerCase();

  try {
    const passwordHash = await hashPassword(password);
    const rawToken = crypto.randomBytes(32).toString('hex');
    const tokenHash = hmacDigest(rawToken, 'session');
    const expiresAt = new Date(
      Date.now() + authConfig.session.expiresInDays * 24 * 60 * 60 * 1000
    );

    // Increment rate limit inside transaction for atomic reset on failure
    const attempts = await cacheService.incrementRateLimit(
      claimRateKey,
      authConfig.rateLimit.lockoutWindowSeconds
    );

    const created = await db.$transaction(async (tx) => {
      // Check rate limit within transaction - if exceeded, fail gracefully
      if (attempts >= authConfig.rateLimit.maxAttempts) {
        throw new Error('RATE_LIMIT_EXCEEDED');
      }

      const existingCount = await tx.adminUser.count();
      if (existingCount > 0) {
        throw new Error('ALREADY_CLAIMED');
      }

      const user = await tx.adminUser.create({
        data: {
          username: normalizedUsername,
          email,
          name,
          passwordHash,
          role: 'ADMIN',
          lastLoginAt: new Date(),
        },
      });

      await tx.adminSession.create({
        data: {
          adminUserId: user.id,
          tokenHash,
          expiresAt,
          ipAddress: ipHash,
          userAgent: clientInfo?.userAgent?.slice(0, 255) || null,
        },
      });

      return user;
    });

    // Only reset rate limit if transaction succeeded
    if (created) {
      await Promise.all([
        cacheService.resetRateLimit(claimRateKey),
        cacheService.resetRateLimit(`admin-login:${ipHash}:${normalizedUsername}`),
        cacheService.resetRateLimit(`admin-login:${ipHash}:${email}`),
        cacheService.resetRateLimit(`admin-login:${ipHash}:admin`),
      ]);
    }

    await logAuditEvent({
      actorId: created.id,
      actorLabel: `Admin:${created.username}`,
      action: 'ADMIN_CLAIMED_FIRST_RUN',
      entity: 'AdminUser',
      entityId: created.id,
      ip: ipHash,
      userAgent: clientInfo?.userAgent,
      after: { username: created.username, email: created.email },
    });

    return { success: true, token: rawToken };
  } catch (error) {
    if (error instanceof Error && error.message === 'ALREADY_CLAIMED') {
      return {
        success: false,
        error: 'An administrator account already exists. Please sign in.',
      };
    }
    if (error instanceof Error && error.message === 'RATE_LIMIT_EXCEEDED') {
      return {
        success: false,
        error: 'Too many setup attempts. Please wait 15 minutes and try again.',
      };
    }
    logger.error('Initial admin claim error', {
      metadata: { error: String(error) },
    });
    return {
      success: false,
      error: 'Unable to complete administrator setup.',
    };
  }
}

/**
 * Authenticate administrator (by username or email) with Argon2id,
 * enforce brute-force lockout via CacheService + DB lockout,
 * and issue an opaque session token whose HMAC-SHA256 digest is stored in SQLite.
 */
export async function loginAdmin(
  identifier: string,
  rawPassword: string,
  clientInfo?: { ip?: string; userAgent?: string }
): Promise<{ success: boolean; token?: string; error?: string }> {
  await ensureSqlitePragmas();

  // Attempt first-boot admin creation only if zero admins exist
  await ensureBootstrapAdmin();

  const normalized = identifier.trim().toLowerCase();
  const ipHash = clientInfo?.ip ? hmacDigest(clientInfo.ip, 'ip') : 'unknown';
  const rateKey = `admin-login:${ipHash}:${normalized}`;

  // Distributed/Redis-backed brute force check
  const attempts = await cacheService.incrementRateLimit(
    rateKey,
    authConfig.rateLimit.lockoutWindowSeconds
  );

  if (attempts > authConfig.rateLimit.maxAttempts) {
    await logAuditEvent({
      actorLabel: `Admin:${normalized}`,
      action: 'ADMIN_LOGIN_RATE_LIMITED',
      entity: 'AdminUser',
      ip: ipHash,
      userAgent: clientInfo?.userAgent,
    });
    return {
      success: false,
      error: 'Too many failed sign-in attempts. Please wait 15 minutes and try again.',
    };
  }

  try {
    const user = await db.adminUser.findFirst({
      where: {
        OR: [
          { username: identifier.trim() },
          { username: normalized },
          { email: normalized },
        ],
      },
    });

    if (!user || user.role !== 'ADMIN') {
      // Burn the same Argon2id work as a real verify to prevent user-enumeration via timing
      await verifyPassword(DUMMY_ARGON2_HASH, rawPassword);
      return { success: false, error: 'Invalid administrator credentials.' };
    }

    if (user.lockedUntil && user.lockedUntil > new Date()) {
      const remainingMin = Math.max(
        1,
        Math.ceil((user.lockedUntil.getTime() - Date.now()) / 60_000)
      );
      return {
        success: false,
        error: `Account temporarily locked. Try again in ${remainingMin} minute(s).`,
      };
    }

    const valid = await verifyPassword(user.passwordHash, rawPassword);
    if (!valid) {
      const nextCount = user.failedLoginCount + 1;
      const shouldLock = nextCount >= authConfig.rateLimit.maxAttempts;
      await db.adminUser.update({
        where: { id: user.id },
        data: {
          failedLoginCount: nextCount,
          lockedUntil: shouldLock
            ? new Date(Date.now() + authConfig.rateLimit.lockoutWindowSeconds * 1000)
            : null,
        },
      });

      await logAuditEvent({
        actorId: user.id,
        actorLabel: `Admin:${user.username}`,
        action: shouldLock ? 'ADMIN_ACCOUNT_LOCKED' : 'ADMIN_LOGIN_FAILED',
        entity: 'AdminUser',
        entityId: user.id,
        ip: ipHash,
        userAgent: clientInfo?.userAgent,
      });

      return { success: false, error: 'Invalid administrator credentials.' };
    }

    // Success: reset failure counters & rate limit bucket
    await cacheService.resetRateLimit(rateKey);

    const rawToken = crypto.randomBytes(32).toString('hex');
    const tokenHash = hmacDigest(rawToken, 'session');
    const expiresAt = new Date(
      Date.now() + authConfig.session.expiresInDays * 24 * 60 * 60 * 1000
    );

    await db.$transaction([
      db.adminUser.update({
        where: { id: user.id },
        data: {
          failedLoginCount: 0,
          lockedUntil: null,
          lastLoginAt: new Date(),
        },
      }),
      db.adminSession.create({
        data: {
          adminUserId: user.id,
          tokenHash,
          expiresAt,
          ipAddress: ipHash,
          userAgent: clientInfo?.userAgent?.slice(0, 255) || null,
        },
      }),
    ]);

    await logAuditEvent({
      actorId: user.id,
      actorLabel: `Admin:${user.username}`,
      action: 'ADMIN_LOGIN_SUCCESS',
      entity: 'AdminUser',
      entityId: user.id,
      ip: ipHash,
      userAgent: clientInfo?.userAgent,
    });

    return { success: true, token: rawToken };
  } catch (error) {
    logger.error('Admin login error', {
      metadata: { error: String(error) },
    });
    return { success: false, error: 'Authentication service temporarily unavailable.' };
  }
}

export const loginClientAdmin = loginAdmin;

/**
 * Server guard: verify admin session cookie token against SQLite AdminSession.
 */
export async function requireAdmin(rawToken?: string): Promise<AdminSessionData | null> {
  if (!rawToken || rawToken.length < 32) return null;

  try {
    await ensureSqlitePragmas();
    const tokenHash = hmacDigest(rawToken, 'session');
    const session = await db.adminSession.findUnique({
      where: { tokenHash },
      include: { adminUser: true },
    });

    if (!session || session.revokedAt || session.expiresAt < new Date()) {
      return null;
    }

    if (session.adminUser.role !== 'ADMIN') {
      return null;
    }

    return {
      adminId: session.adminUser.id,
      username: session.adminUser.username,
      email: session.adminUser.email,
      name: session.adminUser.name,
      role: session.adminUser.role,
      sessionId: session.id,
      expiresAt: session.expiresAt,
    };
  } catch {
    return null;
  }
}

export const requireClientAdmin = requireAdmin;

/**
 * Revoke a single admin session on logout.
 */
export async function logoutAdmin(rawToken: string): Promise<boolean> {
  try {
    const tokenHash = hmacDigest(rawToken, 'session');
    await db.adminSession.updateMany({
      where: { tokenHash, revokedAt: null },
      data: { revokedAt: new Date() },
    });
    return true;
  } catch {
    return false;
  }
}

export const logoutClientAdmin = logoutAdmin;

/**
 * Periodic hygiene: delete expired sessions, sessions revoked more than 7 days ago,
 * and stale rate-limit bucket rows so the tables never grow unbounded.
 * Safe to call repeatedly; failures are logged and swallowed.
 */
export async function purgeExpiredAuthArtifacts(): Promise<{
  sessions: number;
  rateLimitBuckets: number;
}> {
  const now = new Date();
  const revokedCutoff = new Date(now.getTime() - 7 * 24 * 60 * 60 * 1000);
  const bucketCutoff = new Date(now.getTime() - 24 * 60 * 60 * 1000);
  try {
    const [sessions, buckets] = await Promise.all([
      db.adminSession.deleteMany({
        where: {
          OR: [{ expiresAt: { lt: now } }, { revokedAt: { lt: revokedCutoff } }],
        },
      }),
      db.rateLimitBucket.deleteMany({
        where: { windowStart: { lt: bucketCutoff } },
      }),
    ]);
    return { sessions: sessions.count, rateLimitBuckets: buckets.count };
  } catch (error) {
    logger.warn('Failed to purge expired auth artifacts', {
      metadata: { error: String(error) },
    });
    return { sessions: 0, rateLimitBuckets: 0 };
  }
}

/**
 * Revoke all active sessions for an administrator across all devices.
 */
export async function logoutEverywhere(adminId: string): Promise<number> {
  try {
    const result = await db.adminSession.updateMany({
      where: { adminUserId: adminId, revokedAt: null },
      data: { revokedAt: new Date() },
    });
    await logAuditEvent({
      actorId: adminId,
      actorLabel: `Admin:${adminId}`,
      action: 'ADMIN_LOGOUT_EVERYWHERE',
      entity: 'AdminUser',
      entityId: adminId,
      after: { revokedSessions: result.count },
    });
    return result.count;
  } catch {
    return 0;
  }
}

/**
 * Securely update admin username/email/password, requiring current password verification.
 * Automatically revokes all other active sessions when the password changes.
 */
export async function updateAdminCredentials(params: {
  adminId: string;
  currentSessionId: string;
  currentPassword: string;
  newUsername?: string;
  newEmail?: string;
  newName?: string;
  newPassword?: string;
}): Promise<{ ok: boolean; error?: string }> {
  const user = await db.adminUser.findUnique({ where: { id: params.adminId } });
  if (!user) return { ok: false, error: 'Administrator account not found.' };

  const valid = await verifyPassword(user.passwordHash, params.currentPassword);
  if (!valid) {
    return { ok: false, error: 'Current password is incorrect.' };
  }

  const updateData: {
    username?: string;
    email?: string;
    name?: string;
    passwordHash?: string;
  } = {};

  if (params.newUsername) {
    const parsed = adminUsernameSchema.safeParse(params.newUsername);
    if (!parsed.success) {
      return { ok: false, error: parsed.error.issues[0]?.message || 'Invalid username.' };
    }
    updateData.username = parsed.data;
  }
  if (params.newEmail) {
    const parsed = adminEmailSchema.safeParse(params.newEmail);
    if (!parsed.success) {
      return { ok: false, error: parsed.error.issues[0]?.message || 'Invalid email address.' };
    }
    updateData.email = parsed.data;
  }
  if (params.newName && params.newName.trim().length >= 2) {
    updateData.name = params.newName.trim();
  }
  if (params.newPassword) {
    const parsed = adminPasswordSchema.safeParse(params.newPassword);
    if (!parsed.success) {
      return { ok: false, error: parsed.error.issues[0]?.message || 'Invalid password.' };
    }
    updateData.passwordHash = await hashPassword(parsed.data);
  }

  // Uniqueness pre-check for friendly errors (the DB unique constraint is the backstop)
  if (updateData.username || updateData.email) {
    const conflict = await db.adminUser.findFirst({
      where: {
        NOT: { id: user.id },
        OR: [
          ...(updateData.username ? [{ username: updateData.username }] : []),
          ...(updateData.email ? [{ email: updateData.email }] : []),
        ],
      },
      select: { id: true },
    });
    if (conflict) {
      return { ok: false, error: 'That username or email is already in use by another account.' };
    }
  }

  try {
    await db.adminUser.update({
      where: { id: user.id },
      data: updateData,
    });
  } catch (error) {
    const isUniqueViolation =
      typeof error === 'object' &&
      error !== null &&
      'code' in error &&
      (error as { code?: string }).code === 'P2002';
    if (isUniqueViolation) {
      return { ok: false, error: 'That username or email is already in use by another account.' };
    }
    throw error;
  }

  if (updateData.passwordHash) {
    await db.adminSession.updateMany({
      where: {
        adminUserId: user.id,
        id: { not: params.currentSessionId },
        revokedAt: null,
      },
      data: { revokedAt: new Date() },
    });
  }

  await logAuditEvent({
    actorId: user.id,
    actorLabel: `Admin:${updateData.username || user.username}`,
    action: 'ADMIN_CREDENTIALS_UPDATED',
    entity: 'AdminUser',
    entityId: user.id,
    after: {
      username: updateData.username || user.username,
      email: updateData.email || user.email,
      passwordRotated: Boolean(updateData.passwordHash),
    },
  });

  return { ok: true };
}
