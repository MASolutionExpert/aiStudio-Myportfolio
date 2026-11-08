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

export async function logAuditEvent(params: AuditParams): Promise<void> {
  try {
    await prisma.auditEvent.create({
      data: {
        actorId: params.actorId || null,
        actorLabel: params.actorLabel,
        action: params.action,
        entity: params.entity,
        entityId: params.entityId || null,
        before: (params.before as object) || undefined,
        after: (params.after as object) || undefined,
        ip: params.ip || null,
        userAgent: params.userAgent || null,
      },
    });
  } catch (error) {
    // Audit logging should never bring down a transactional mutation
    logger.warn('Failed to persist audit event to database', {
      metadata: { action: params.action, entity: params.entity, error: String(error) },
    });
  }
}
