// Next.js instrumentation hook (runs once per server boot on the Node.js runtime).
// Keeps AdminSession / RateLimitBucket tables bounded by purging expired rows hourly.
export async function register() {
  if (process.env.NEXT_RUNTIME !== 'nodejs') return;

  try {
    const { purgeExpiredAuthArtifacts } = await import('@/src/core/auth');
    await purgeExpiredAuthArtifacts();
    const timer = setInterval(() => {
      void purgeExpiredAuthArtifacts();
    }, 60 * 60 * 1000);
    // Do not keep the process alive just for the cleanup timer
    timer.unref?.();
  } catch {
    // Cleanup is best-effort; never block server startup
  }
}
