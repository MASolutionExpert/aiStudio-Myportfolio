import { NextRequest, NextResponse } from 'next/server';
import { ADMIN_SESSION_COOKIE, logoutAdmin } from '@/src/core/auth';
import { resolveSessionCookieOptions } from '@/src/core/auth/cookie-options';
import { verifyRequestOrigin } from '@/src/core/security';

export async function POST(req: NextRequest) {
  if (!verifyRequestOrigin(req.headers)) {
    return NextResponse.json(
      { ok: false, error: 'Invalid request origin.' },
      { status: 403, headers: { 'Cache-Control': 'private, no-store' } }
    );
  }

  const token = req.cookies.get(ADMIN_SESSION_COOKIE)?.value;
  if (token) {
    await logoutAdmin(token);
  }

  const res = NextResponse.json(
    { ok: true },
    { status: 200, headers: { 'Cache-Control': 'private, no-store' } }
  );
  res.cookies.set(ADMIN_SESSION_COOKIE, '', {
    ...resolveSessionCookieOptions(req.headers, false),
    maxAge: 0,
  });
  return res;
}
