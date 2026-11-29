import { NextRequest, NextResponse } from 'next/server';
import { z } from 'zod';
import { ADMIN_SESSION_COOKIE, claimInitialAdmin } from '@/src/core/auth';
import { resolveSessionCookieOptions } from '@/src/core/auth/cookie-options';
import { extractClientIp, verifyRequestOrigin } from '@/src/core/security';

const setupSchema = z.object({
  name: z.string().trim().min(2, 'Full name must be at least 2 characters').max(100),
  username: z.string().trim().min(3, 'Username must be at least 3 characters').max(60),
  email: z.string().trim().email('Please enter a valid email address'),
  password: z.string().min(12, 'Password must be at least 12 characters').max(128),
  confirmPassword: z.string().min(12).max(128),
});

export async function POST(req: NextRequest) {
  if (!verifyRequestOrigin(req.headers)) {
    return NextResponse.json(
      { ok: false, error: 'Invalid request origin.' },
      { status: 403, headers: { 'Cache-Control': 'private, no-store' } }
    );
  }

  let body: unknown;
  try {
    body = await req.json();
  } catch {
    return NextResponse.json(
      { ok: false, error: 'Invalid JSON request payload.' },
      { status: 400, headers: { 'Cache-Control': 'private, no-store' } }
    );
  }

  const parsed = setupSchema.safeParse(body);
  if (!parsed.success) {
    return NextResponse.json(
      { ok: false, error: parsed.error.issues[0]?.message || 'Invalid administrator setup input.' },
      { status: 400, headers: { 'Cache-Control': 'private, no-store' } }
    );
  }

  if (parsed.data.password !== parsed.data.confirmPassword) {
    return NextResponse.json(
      { ok: false, error: 'Passwords do not match.' },
      { status: 400, headers: { 'Cache-Control': 'private, no-store' } }
    );
  }

  const ip = extractClientIp(req.headers);
  const userAgent = req.headers.get('user-agent') || undefined;

  const result = await claimInitialAdmin(
    {
      name: parsed.data.name,
      username: parsed.data.username,
      email: parsed.data.email,
      password: parsed.data.password,
    },
    { ip, userAgent }
  );

  if (!result.success || !result.token) {
    return NextResponse.json(
      { ok: false, error: result.error || 'Unable to complete administrator setup.' },
      { status: 400, headers: { 'Cache-Control': 'private, no-store' } }
    );
  }

  const res = NextResponse.json(
    { ok: true },
    { status: 200, headers: { 'Cache-Control': 'private, no-store' } }
  );
  res.cookies.set(
    ADMIN_SESSION_COOKIE,
    result.token,
    resolveSessionCookieOptions(req.headers, true)
  );
  return res;
}
