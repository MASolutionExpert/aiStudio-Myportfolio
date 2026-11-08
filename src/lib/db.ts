import { PrismaClient, Prisma } from '@prisma/client';
import { env } from '@/src/core/config';

// Ensure DATABASE_URL is populated in process.env
if (!process.env.DATABASE_URL) {
  process.env.DATABASE_URL =
    env.DATABASE_URL || 'postgresql://postgres:postgres@localhost:5432/portfolio?schema=public';
}

const globalForPrisma = globalThis as unknown as { prisma?: PrismaClient };

export const db =
  globalForPrisma.prisma ??
  new PrismaClient({
    datasourceUrl:
      process.env.DATABASE_URL ||
      env.DATABASE_URL ||
      'postgresql://postgres:postgres@localhost:5432/portfolio?schema=public',
    log: [], // Handled gracefully via try/catch in repositories without polluting stdout
  });

if (env.NODE_ENV !== 'production') {
  globalForPrisma.prisma = db;
}

// Canonical transaction client type
export type DbTx = Prisma.TransactionClient;

/**
 * Reusable transaction orchestration helper.
 * If an existing transaction client (tx) is provided, reuses it to avoid nested transactions.
 * Otherwise, opens an atomic database transaction.
 */
export async function withTransaction<T>(
  action: (tx: DbTx) => Promise<T>,
  existingTx?: DbTx,
  options?: {
    maxWait?: number;
    timeout?: number;
    isolationLevel?: Prisma.TransactionIsolationLevel;
  }
): Promise<T> {
  if (existingTx) {
    return action(existingTx);
  }

  return db.$transaction(
    async (tx) => {
      return action(tx);
    },
    {
      maxWait: options?.maxWait ?? 5000,
      timeout: options?.timeout ?? 10000,
      isolationLevel: options?.isolationLevel,
    }
  );
}

// Backwards-compatible alias for existing modules referencing prisma
export const prisma = db;
