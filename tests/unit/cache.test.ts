import { describe, it, expect, beforeEach } from 'vitest';
import { CacheService } from '@/src/core/cache';

describe('CacheService (Redis + Automatic LRU Fallback)', () => {
  let cache: CacheService;

  beforeEach(() => {
    // Initialize with empty REDIS_URL so fallback mode is deterministically verified
    cache = new CacheService('', 60);
    cache.clearMemoryForTest();
  });

  it('stores, retrieves, and invalidates namespaced cache entries', async () => {
    await cache.set('projects', 'list', [{ slug: 'fintech-ledger-api' }], 60);
    await cache.set('settings', 'default', { ownerName: 'Mohammadreza Alborzi' }, 60);

    const projects = await cache.get<Array<{ slug: string }>>('projects', 'list');
    expect(projects).toEqual([{ slug: 'fintech-ledger-api' }]);

    await cache.invalidateNamespace('projects');
    expect(await cache.get('projects', 'list')).toBeNull();
    // Unrelated namespace remains intact
    expect(await cache.get<{ ownerName: string }>('settings', 'default')).toEqual({
      ownerName: 'Mohammadreza Alborzi',
    });
  });

  it('populates cache on miss via getOrSet and serves subsequent calls from cache', async () => {
    let calls = 0;
    const loader = async () => {
      calls += 1;
      return { value: 'computed-once' };
    };

    const first = await cache.getOrSet('pages', 'about', loader, 60);
    const second = await cache.getOrSet('pages', 'about', loader, 60);

    expect(first).toEqual({ value: 'computed-once' });
    expect(second).toEqual({ value: 'computed-once' });
    expect(calls).toBe(1);
  });

  it('tracks and resets sliding-window rate limits cleanly', async () => {
    expect(await cache.incrementRateLimit('login:user1', 60)).toBe(1);
    expect(await cache.incrementRateLimit('login:user1', 60)).toBe(2);
    expect(await cache.incrementRateLimit('login:user1', 60)).toBe(3);

    await cache.resetRateLimit('login:user1');
    expect(await cache.incrementRateLimit('login:user1', 60)).toBe(1);
  });

  it('reports memory-fallback health cleanly when Redis is not connected', async () => {
    const health = await cache.getHealth();
    expect(health.backend).toBe('memory-fallback');
    expect(health.connected).toBe(false);
  });

  it('disconnects cleanly without hanging CLI scripts', async () => {
    await expect(cache.disconnect()).resolves.toBeUndefined();
  });
});
