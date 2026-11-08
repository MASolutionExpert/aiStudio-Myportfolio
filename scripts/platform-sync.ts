import { syncPlatformOwner } from '../src/core/auth';
import { db } from '../src/lib/db';

async function main() {
  console.log('[platform:sync] Starting Platform Owner credential synchronization...');

  try {
    const result = await syncPlatformOwner();

    if (result.created) {
      console.log(`[platform:sync] SUCCESS: Created initial Platform Owner account for user "${result.username}".`);
    } else if (result.updated) {
      console.log(`[platform:sync] SUCCESS: Updated credentials and invalidated sessions for user "${result.username}".`);
    } else {
      console.log(`[platform:sync] NO-OP: Platform Owner account for user "${result.username}" is up-to-date.`);
    }

    process.exit(0);
  } catch (error) {
    console.error('[platform:sync] FATAL: Synchronization failed:', error instanceof Error ? error.message : error);
    process.exit(1);
  } finally {
    await db.$disconnect();
  }
}

main();
