import { prisma } from '../db';
import { logger } from '../logging';

export interface AuditParams {
  actorId?: string;
  actorLabel: string;
  action: string;
  entity: string;
  entityId?: string;
  before?: unknown;
  after?: unknown;
  ip?: string;
  userAgent?: string;
}

function safeJsonStringify(value: unknown): string | null {
  if (value === undefined || value === null) return null;
  try {
    return JSON.stringify(value);
  } catch {
    return null;
  }
}

export async function logAuditEvent(params: AuditParams): Promise<void> {
  try {
    await prisma.auditEvent.create({
      data: {
        actorId: params.actorId || null,
        actorLabel: params.actorLabel,
        action: params.action,
        entity: params.entity,
        entityId: params.entityId || null,
        beforeJson: safeJsonStringify(params.before),
        afterJson: safeJsonStringify(params.after),
        ip: params.ip || null,
        userAgent: params.userAgent || null,
      },
    });
  } catch (error) {
    logger.warn('Failed to persist audit event to database', {
      metadata: { action: params.action, entity: params.entity, error: String(error) },
    });
  }
}
