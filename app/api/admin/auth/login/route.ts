import { NextRequest, NextResponse } from 'next/server';
import { z } from 'zod';
import { ADMIN_SESSION_COOKIE, loginAdmin } from '@/src/core/auth';
import { resolveSessionCookieOptions } from '@/src/core/auth/cookie-options';
import { extractClientIp, verifyRequestOrigin } from '@/src/core/security';

const loginSchema = z.object({
  identifier: z.string().trim().min(1, 'Username or email is required').max(120),
  password: z.string().min(1, 'Password is required').max(128),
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

  const parsed = loginSchema.safeParse(body);
  if (!parsed.success) {
    return NextResponse.json(
      { ok: false, error: parsed.error.issues[0]?.message || 'Invalid credentials payload.' },
      { status: 400, headers: { 'Cache-Control': 'private, no-store' } }
    );
  }

  const ip = extractClientIp(req.headers);
  const userAgent = req.headers.get('user-agent') || undefined;

  const result = await loginAdmin(parsed.data.identifier, parsed.data.password, {
    ip,
    userAgent,
  });

  if (!result.success || !result.token) {
    return NextResponse.json(
      { ok: false, error: result.error || 'Invalid administrator credentials.' },
      { status: 401, headers: { 'Cache-Control': 'private, no-store' } }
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
