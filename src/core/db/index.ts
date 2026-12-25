import fs from 'node:fs';
import path from 'node:path';
import { PrismaBetterSqlite3 } from '@prisma/adapter-better-sqlite3';
import { PrismaClient, Prisma } from '@prisma/client';
import { env, getSqliteFilePath } from '@/src/core/config';
import { logger } from '@/src/core/logging';

function ensureSqliteDirectory(databaseUrl: string): void {
  const filePath = getSqliteFilePath(databaseUrl);
  if (!filePath) return;
  const dir = path.dirname(filePath);
  if (!fs.existsSync(dir)) {
    fs.mkdirSync(dir, { recursive: true });
  }
}

const resolvedDatabaseUrl = env.DATABASE_URL;
ensureSqliteDirectory(resolvedDatabaseUrl);

const globalForPrisma = globalThis as unknown as {
  prisma?: PrismaClient;
  sqlitePragmasApplied?: boolean;
};

export const db =
  globalForPrisma.prisma ??
  new PrismaClient({
    // unixepoch-ms keeps dates in the format existing databases already use.
    adapter: new PrismaBetterSqlite3(
      { url: resolvedDatabaseUrl },
      { timestampFormat: 'unixepoch-ms' }
    ),
    log: [],
  });

if (env.NODE_ENV !== 'production') {
  globalForPrisma.prisma = db;
}

let pragmaInitPromise: Promise<void> | null = null;

/**
 * Configure SQLite runtime durability and concurrency pragmas:
 * - WAL journal mode for concurrent readers + safe single writer
 * - Foreign key constraints enforced
 * - Busy timeout to prevent SQLITE_BUSY under burst traffic
 * - Synchronous=NORMAL for safe WAL throughput
 */
export async function ensureSqlitePragmas(): Promise<void> {
  if (globalForPrisma.sqlitePragmasApplied) return;
  if (pragmaInitPromise) return pragmaInitPromise;

  pragmaInitPromise = (async () => {
    try {
      await db.$queryRawUnsafe('PRAGMA journal_mode = WAL;');
      await db.$queryRawUnsafe('PRAGMA foreign_keys = ON;');
      await db.$queryRawUnsafe('PRAGMA busy_timeout = 5000;');
      await db.$queryRawUnsafe('PRAGMA synchronous = NORMAL;');
      globalForPrisma.sqlitePragmasApplied = true;
    } catch (error) {
      logger.warn('SQLite PRAGMA initialization deferred', {
        metadata: { error: String(error) },
      });
    } finally {
      pragmaInitPromise = null;
    }
  })();

  return pragmaInitPromise;
}

// Kick off pragma setup opportunistically on module load
void ensureSqlitePragmas();

export type DbTx = Prisma.TransactionClient;

/**
 * Reusable atomic transaction orchestrator.
 * Participates in an existing transaction when `existingTx` is supplied.
 */
export async function withTransaction<T>(
  action: (tx: DbTx) => Promise<T>,
  existingTx?: DbTx,
  options?: {
    maxWait?: number;
    timeout?: number;
  }
): Promise<T> {
  await ensureSqlitePragmas();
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
    }
  );
}

/**
 * Lightweight DB health probe for readiness checks.
 */
export async function checkDatabaseHealth(): Promise<{
  ok: boolean;
  journalMode?: string;
  latencyMs: number;
}> {
  const start = Date.now();
  try {
    await ensureSqlitePragmas();
    const rows = await db.$queryRawUnsafe<Array<{ journal_mode: string }>>(
      'PRAGMA journal_mode;'
    );
    return {
      ok: true,
      journalMode: rows[0]?.journal_mode ?? 'unknown',
      latencyMs: Date.now() - start,
    };
  } catch {
    return {
      ok: false,
      latencyMs: Date.now() - start,
    };
  }
}

export const prisma = db;
