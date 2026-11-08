'use server';

import { cookies, headers } from 'next/headers';
import { redirect } from 'next/navigation';
import {
  loginPlatformOwner,
  logoutPlatformOwner,
  syncPlatformOwner,
  hashPassword,
  PLATFORM_SESSION_COOKIE,
  requirePlatformOwner,
} from '@/src/core/auth';
import { db } from '@/src/lib/db';
import { logAuditEvent } from '@/src/core/audit';
import { revalidatePath } from 'next/cache';

export async function loginPlatformAction(formData: FormData): Promise<void> {
  const username = formData.get('username') as string;
  const password = formData.get('password') as string;

  if (!username || !password) {
    redirect('/platform/login?error=missing_credentials');
  }

  const reqHeaders = await headers();
  const ip = reqHeaders.get('x-forwarded-for')?.split(',')[0] || reqHeaders.get('x-real-ip') || '127.0.0.1';
  const userAgent = reqHeaders.get('user-agent') || 'Unknown';

  const result = await loginPlatformOwner(username, password, { ip, userAgent });

  if (!result.success || !result.token) {
    redirect('/platform/login?error=invalid_credentials');
  }

  const cookieStore = await cookies();
  cookieStore.set(PLATFORM_SESSION_COOKIE, result.token, {
    httpOnly: true,
    secure: process.env.NODE_ENV === 'production',
    sameSite: 'lax',
    path: '/',
    maxAge: 30 * 24 * 60 * 60,
  });

  redirect('/platform');
}

export async function logoutPlatformAction(): Promise<void> {
  const cookieStore = await cookies();
  const token = cookieStore.get(PLATFORM_SESSION_COOKIE)?.value;

  if (token) {
    await logoutPlatformOwner(token);
    cookieStore.delete(PLATFORM_SESSION_COOKIE);
  }

  redirect('/platform/login');
}

export async function createClientAdminAction(formData: FormData): Promise<void> {
  const cookieStore = await cookies();
  const token = cookieStore.get(PLATFORM_SESSION_COOKIE)?.value;
  const owner = await requirePlatformOwner(token);

  if (!owner) {
    redirect('/platform/login');
  }

  const name = formData.get('name') as string;
  const email = formData.get('email') as string;
  const password = formData.get('password') as string;

  if (!name || !email || !password) {
    return;
  }

  try {
    const existing = await db.user.findUnique({ where: { email } });
    if (existing) {
      return;
    }

    const passwordHash = await hashPassword(password);

    const user = await db.user.create({
      data: {
        name,
        email,
        role: 'ADMIN',
        accounts: {
          create: {
            providerId: 'credential',
            accountId: email,
            password: passwordHash,
          },
        },
      },
    });

    await logAuditEvent({
      actorLabel: `PlatformOwner:${owner.username}`,
      action: 'CLIENT_ADMIN_CREATED',
      entity: 'User',
      entityId: user.id,
      after: { name, email, role: 'ADMIN' },
    });

    revalidatePath('/platform');
  } catch {
    // Handled gracefully
  }
}

export async function triggerPlatformSyncAction(): Promise<void> {
  const cookieStore = await cookies();
  const token = cookieStore.get(PLATFORM_SESSION_COOKIE)?.value;
  const owner = await requirePlatformOwner(token);

  if (!owner) {
    redirect('/platform/login');
  }

  await syncPlatformOwner();
  revalidatePath('/platform');
}
