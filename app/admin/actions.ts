'use server';

import { cookies, headers } from 'next/headers';
import { redirect } from 'next/navigation';
import {
  loginClientAdmin,
  logoutClientAdmin,
  APP_SESSION_COOKIE,
  requireClientAdmin,
} from '@/src/core/auth';
import { db } from '@/src/lib/db';
import { logAuditEvent } from '@/src/core/audit';
import { revalidatePath } from 'next/cache';
import { ProjectStatus, RequestStatus } from '@prisma/client';

export async function loginAdminAction(formData: FormData): Promise<void> {
  const email = formData.get('email') as string;
  const password = formData.get('password') as string;

  if (!email || !password) {
    redirect('/admin/login?error=missing_credentials');
  }

  const reqHeaders = await headers();
  const ip = reqHeaders.get('x-forwarded-for')?.split(',')[0] || reqHeaders.get('x-real-ip') || '127.0.0.1';
  const userAgent = reqHeaders.get('user-agent') || 'Unknown';

  const result = await loginClientAdmin(email, password, { ip, userAgent });

  if (!result.success || !result.token) {
    redirect('/admin/login?error=invalid_credentials');
  }

  const cookieStore = await cookies();
  cookieStore.set(APP_SESSION_COOKIE, result.token, {
    httpOnly: true,
    secure: process.env.NODE_ENV === 'production',
    sameSite: 'lax',
    path: '/',
    maxAge: 30 * 24 * 60 * 60,
  });

  redirect('/admin');
}

export async function logoutAdminAction(): Promise<void> {
  const cookieStore = await cookies();
  const token = cookieStore.get(APP_SESSION_COOKIE)?.value;

  if (token) {
    await logoutClientAdmin(token);
    cookieStore.delete(APP_SESSION_COOKIE);
  }

  redirect('/admin/login');
}

export async function updateProjectStatusAction(formData: FormData): Promise<void> {
  const cookieStore = await cookies();
  const token = cookieStore.get(APP_SESSION_COOKIE)?.value;
  const admin = await requireClientAdmin(token);

  if (!admin) {
    redirect('/admin/login');
  }

  const id = formData.get('id') as string;
  const status = formData.get('status') as ProjectStatus;

  if (!id || !status) {
    return;
  }

  try {
    await db.project.update({
      where: { id },
      data: { status },
    });

    await logAuditEvent({
      actorLabel: `Admin:${admin.email}`,
      action: 'PROJECT_STATUS_UPDATED',
      entity: 'Project',
      entityId: id,
      after: { status },
    });

    revalidatePath('/admin');
    revalidatePath('/');
  } catch {
    // Handled gracefully
  }
}

export async function updateConsultationStatusAction(formData: FormData): Promise<void> {
  const cookieStore = await cookies();
  const token = cookieStore.get(APP_SESSION_COOKIE)?.value;
  const admin = await requireClientAdmin(token);

  if (!admin) {
    redirect('/admin/login');
  }

  const id = formData.get('id') as string;
  const status = formData.get('status') as RequestStatus;

  if (!id || !status) {
    return;
  }

  try {
    await db.consultationRequest.update({
      where: { id },
      data: { status },
    });

    await logAuditEvent({
      actorLabel: `Admin:${admin.email}`,
      action: 'CONSULTATION_STATUS_UPDATED',
      entity: 'ConsultationRequest',
      entityId: id,
      after: { status },
    });

    revalidatePath('/admin');
  } catch {
    // Handled gracefully
  }
}
