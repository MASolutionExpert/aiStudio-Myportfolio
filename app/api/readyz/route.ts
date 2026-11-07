import { NextResponse } from 'next/server';
import fs from 'node:fs/promises';
import path from 'node:path';

export const dynamic = 'force-dynamic';

export async function GET() {
  const checks: Record<string, 'ok' | 'failed' | 'skipped'> = {
    liveness: 'ok',
    storage: 'ok',
  };

  try {
    const probeDir = path.resolve(process.env.STORAGE_ROOT || './uploads');
    await fs.mkdir(probeDir, { recursive: true });
    const probeFile = path.join(probeDir, `.probe-${Date.now()}.tmp`);
    await fs.writeFile(probeFile, 'readyz');
    await fs.unlink(probeFile);
    checks.storage = 'ok';
  } catch {
    checks.storage = 'failed';
  }

  const isReady = checks.storage === 'ok';

  return NextResponse.json(
    {
      status: isReady ? 'ready' : 'unready',
      checks,
      timestamp: new Date().toISOString(),
    },
    { status: isReady ? 200 : 503 }
  );
}
