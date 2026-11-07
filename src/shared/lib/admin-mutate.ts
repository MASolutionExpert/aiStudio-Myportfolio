import { headers } from 'next/headers';
import { redirect } from 'next/navigation';
import { revalidateTag } from 'next/cache';
import { z } from 'zod';
import { prisma } from '@/src/core/db';
import { getSessionUser, type SessionUser } from '@/src/core/auth';
import { writeAudit, type AuditInput } from '@/src/core/audit';
import type { Prisma } from '@prisma/client';

export type ActionState = { ok: boolean; message?: string; errors?: Record<string, string[]> };

export const ID_SCHEMA = z.string().uuid('Invalid record id');

/**
 * Server-action guard used by EVERY admin mutation (Charter §10.2 defense in
 * depth: layout guard + per-action guard). Fails closed → throws redirect to
 * the login screen so no data or mutation can leak to anonymous callers.
 */
export async function requireAdminAction(): Promise<SessionUser> {
  const user = await getSessionUser();
  if (!user) redirect('/admin/login');
  return user;
}

/** Captures request context (ip / user-agent) for audit rows. */
export async function requestContext(): Promise<{ ip: string | null; userAgent: string | null }> {
  try {
    const h = await headers();
    const fwd = h.get('x-forwarded-for');
    return {
      ip: (fwd ? fwd.split(',')[0]!.trim() : h.get('x-real-ip')) ?? null,
      userAgent: h.get('user-agent'),
    };
  } catch {
    return { ip: null, userAgent: null };
  }
}

/**
 * Canonical mutation pipeline (Phase 5 constraint):
 *   Zod-validate → requireAdminAction → prisma.$transaction(data change + audit
 *   row in the SAME transaction) → revalidateTag('content') → plain result.
 *
 * `run` receives the transaction client; whatever it returns becomes `data`.
 * The audit entry is appended automatically inside the same transaction.
 */
export async function adminMutation<TInput, TResult>(opts: {
  input: TInput;
  schema: z.ZodType<TInput>;
  audit: Omit<AuditInput, 'actorId' | 'actorLabel' | 'ip' | 'userAgent'>;
  run: (tx: Prisma.TransactionClient, parsed: TInput) => Promise<TResult>;
}): Promise<{ ok: true; data: TResult } | { ok: false; message: string; errors?: Record<string, string[]> }> {
  // 1. Server-side Zod validation regardless of client checks.
  const parsedResult = opts.schema.safeParse(opts.input);
  if (!parsedResult.success) {
    const flat = parsedResult.error.flatten().fieldErrors as Record<string, string[]>;
    return {
      ok: false,
      message: 'Validation failed. Please review the highlighted fields.',
      errors: flat,
    };
  }

  // 2. Authorization (per-action, never client-only).
  const admin = await requireAdminAction();
  const ctx = await requestContext();

  // 3. Transaction: mutation + audit row atomically.
  try {
    const data = await prisma.$transaction(async (tx) => {
      const result = await opts.run(tx, parsedResult.data);
      await writeAudit(tx, {
        ...opts.audit,
        actorId: admin.id,
        actorLabel: `${admin.name} <${admin.email}>`,
        ip: ctx.ip,
        userAgent: ctx.userAgent,
      });
      return result;
    });

    // 4. Every public content change revalidates the 'content' tag.
    revalidateTag('content', 'revalidate');
    return { ok: true, data };
  } catch (err) {
    console.error('[adminMutation]', err);
    const message =
      err instanceof Error && /Unique constraint/i.test(err.message)
        ? 'A record with the same unique value already exists.'
        : 'The operation could not be completed. Please try again.';
    return { ok: false, message };
  }
}
