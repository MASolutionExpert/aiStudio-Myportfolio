import { prisma } from '@/src/core/db';
import type { Prisma, PrismaClient } from '@prisma/client';

/**
 * Transactional audit logging (Charter: every admin mutation writes an
 * AuditEvent inside the SAME transaction as the data change).
 *
 * Pass `tx` from an interactive prisma.$transaction(async (tx) => ...) when
 * available; otherwise a standalone client is used (the write then happens
 * immediately after — still one round trip, but not atomic).
 */
export interface AuditInput {
  actorId?: string | null;
  actorLabel: string;
  action: string; // e.g. 'project.update', 'media.upload', 'inbox.transition'
  entity: string; // e.g. 'Project', 'SiteSettings', 'MediaAsset'
  entityId?: string | null;
  before?: unknown;
  after?: unknown;
  ip?: string | null;
  userAgent?: string | null;
}

type Client = PrismaClient | Prisma.TransactionClient;

function pick<T>(value: unknown): T | undefined {
  if (value === undefined || value === null) return undefined;
  try {
    // Ensure JSON-serializable; strip circular refs defensively.
    return JSON.parse(JSON.stringify(value)) as T;
  } catch {
    return undefined;
  }
}

export async function writeAudit(tx: Client, input: AuditInput): Promise<void> {
  await tx.auditEvent.create({
    data: {
      actorId: input.actorId ?? null,
      actorLabel: input.actorLabel,
      action: input.action,
      entity: input.entity,
      entityId: input.entityId ?? null,
      before: pick<Prisma.InputJsonValue>(input.before) ?? Prisma.DbNull,
      after: pick<Prisma.InputJsonValue>(input.after) ?? Prisma.DbNull,
      ip: input.ip ?? null,
      userAgent: input.userAgent ?? null,
    },
  });
}

/** Convenience wrapper for non-transactional contexts (rare; prefer tx form). */
export async function writeAuditStandalone(input: AuditInput): Promise<void> {
  await writeAudit(prisma, input);
}
