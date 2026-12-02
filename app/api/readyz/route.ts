import { NextResponse } from 'next/server';
import { checkDatabaseHealth } from '@/src/core/db';
import { storage } from '@/src/core/storage';
import { cacheService } from '@/src/core/cache';
import { env } from '@/src/core/config';

export const dynamic = 'force-dynamic';

export async function GET() {
  const [dbHealth, storageOk, cacheHealth] = await Promise.all([
    checkDatabaseHealth(),
    storage.probeWrite(),
    cacheService.getHealth(),
  ]);

  const isReady = dbHealth.ok && storageOk;

  return NextResponse.json(
    {
      status: isReady ? 'ready' : 'unready',
      checks: {
        liveness: 'ok',
        database: dbHealth.ok ? 'ok' : 'failed',
        storage: storageOk ? 'ok' : 'failed',
        cache: cacheHealth.backend,
        sessionSecret: env.sessionSecretMode,
      },
      timestamp: new Date().toISOString(),
    },
    {
      status: isReady ? 200 : 503,
      headers: { 'Cache-Control': 'no-store' },
    }
  );
}
