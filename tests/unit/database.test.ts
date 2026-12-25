import { describe, it, expect } from 'vitest';
import { db, checkDatabaseHealth, withTransaction } from '@/src/core/db';

describe('SQLite + Prisma ORM Integration', () => {
  it('connects to SQLite in WAL mode via checkDatabaseHealth()', async () => {
    const health = await checkDatabaseHealth();
    expect(health.ok).toBe(true);
    expect(health.journalMode?.toLowerCase()).toBe('wal');
  });

  it('executes transactional Page create/read/delete roundtrip on SQLite', async () => {
    const slug = `test-page-${Date.now()}`;
    const created = await withTransaction(async (tx) => {
      return tx.page.create({
        data: {
          slug,
          title: 'Integration Test Page',
          content: 'Verified transactional persistence on SQLite.',
          status: 'PUBLISHED',
          visible: true,
        },
      });
    });

    try {
      const fetched = await db.page.findUnique({ where: { slug } });
      expect(fetched?.id).toBe(created.id);
      expect(fetched?.title).toBe('Integration Test Page');
    } finally {
      await db.page.delete({ where: { id: created.id } });
    }
  });
});
