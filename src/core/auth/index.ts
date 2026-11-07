import { headers } from 'next/headers';
import { cache } from 'react';
import { betterAuth } from 'better-auth';
import { prismaAdapter } from 'better-auth/adapters/prisma';
import { nextCookies } from 'better-auth/next-js';
import { PrismaClient } from '@prisma/client';
import { env } from '@/src/core/config';

// Better Auth requires its own Prisma client instance (separate transaction pool
// from the domain repository singleton — see ADR-001).
const authDb = new PrismaClient({ datasourceUrl: process.env.DATABASE_URL || env.DATABASE_URL });

export const AUTH_COOKIE_NAME = 'better-auth.session_token';

export const auth = betterAuth({
  appName: 'Admin CMS',
  baseURL: env.APP_URL,
  secret: env.AUTH_SECRET,
  database: prismaAdapter(authDb, { provider: 'postgresql' }),
  emailAndPassword: {
    enabled: true,
    // Charter §10 / Phase 5 security: min 12 chars for the single ADMIN account.
    minLength: 12,
    maxLength: 128,
    requireConfirmation: false,
    autoSignIn: false,
  },
  session: {
    expiresIn: 60 * 60 * 8, // 8 hours
    updateAge: 60 * 30, // 30 minutes sliding refresh
    cookieCache: { enabled: false }, // always validate against Postgres (revocation-safe)
  },
  rateLimit: {
    enabled: true,
    window: 60, // seconds
    max: 5, // login attempts per minute per IP (brute-force guard)
    strategy: 'consistent', // in-memory; single-node deployment per Charter §2
  },
  advanced: {
    cookiePrefix: 'better-auth',
    useSecureCookies: env.APP_ENV === 'production',
    defaultCookieAttributes: {
      httpOnly: true,
      sameSite: 'lax',
      secure: env.APP_ENV === 'production',
      path: '/',
    },
  },
  plugins: [nextCookies()],
});

export type SessionUser = {
  id: string;
  name: string;
  email: string;
  role: string;
};

/**
 * Reads the current Better Auth session server-side (header-based, no client JS).
 * Returns null for anonymous visitors or non-admin roles. Fail-closed on any error.
 */
export const getSessionUser = cache(async (): Promise<SessionUser | null> => {
  try {
    const headerList = await headers();
    const cookieHeader = headerList.get('cookie');
    if (!cookieHeader) return null;

    const session = await auth.api.getSession({
      headers: new Headers({ cookie: cookieHeader }),
    });

    const user = session?.user as
      | { id: string; name?: string; email?: string; role?: string }
      | undefined;
    if (!user || !user.id) return null;
    // Single ADMIN role model (ADR-001): anything else is treated as anonymous.
    if ((user.role ?? 'ADMIN') !== 'ADMIN') return null;

    return {
      id: user.id,
      name: user.name ?? 'Admin',
      email: user.email ?? '',
      role: user.role ?? 'ADMIN',
    };
  } catch {
    // DB down / malformed token → treat as unauthenticated (fail closed).
    return null;
  }
});

/**
 * Layout-level server guard (Charter §10.2 — no client-only protection).
 * Redirects anonymous users to /admin/login with a safe internal `next` param.
 */
export async function requireAdmin(): Promise<SessionUser> {
  const user = await getSessionUser();
  if (!user) {
    const headerList = await headers();
    const pathname = headerList.get('x-pathname') ?? '/admin';
    const params = new URLSearchParams();
    // Only allow internal paths beginning with /admin — never an absolute URL.
    const safeNext = pathname.startsWith('/admin') && !pathname.startsWith('//') ? pathname : '/admin';
    params.set('next', safeNext);
    const { redirect } = await import('next/navigation');
    redirect(`/admin/login?${params.toString()}`);
  }
  return user;
}
