import { env } from '../config';

export type CacheNamespace =
  | 'settings'
  | 'projects'
  | 'pages'
  | 'navigation'
  | 'content'
  | 'ratelimit';

interface MemoryEntry {
  value: string;
  expiresAt: number;
}

/** Bounded in-process LRU cache. One server process, so no network cache is needed. */
class InMemoryLruCache {
  private readonly maxEntries: number;
  private store = new Map<string, MemoryEntry>();

  constructor(maxEntries = 500) {
    this.maxEntries = maxEntries;
  }

  get(key: string): string | null {
    const entry = this.store.get(key);
    if (!entry) return null;
    if (Date.now() > entry.expiresAt) {
      this.store.delete(key);
      return null;
    }
    // Refresh LRU recency
    this.store.delete(key);
    this.store.set(key, entry);
    return entry.value;
  }

  set(key: string, value: string, ttlSeconds: number): void {
    if (this.store.size >= this.maxEntries && !this.store.has(key)) {
      const oldestKey = this.store.keys().next().value;
      if (oldestKey !== undefined) {
        this.store.delete(oldestKey);
      }
    }
    this.store.set(key, {
      value,
      expiresAt: Date.now() + ttlSeconds * 1000,
    });
  }

  del(key: string): void {
    this.store.delete(key);
  }

  delPrefix(prefix: string): number {
    let removed = 0;
    for (const k of this.store.keys()) {
      if (k.startsWith(prefix)) {
        this.store.delete(k);
        removed += 1;
      }
    }
    return removed;
  }

  incr(key: string, windowSeconds: number): number {
    const now = Date.now();
    const existing = this.store.get(key);
    if (!existing || now > existing.expiresAt) {
      this.store.set(key, {
        value: '1',
        expiresAt: now + windowSeconds * 1000,
      });
      return 1;
    }
    const next = Number.parseInt(existing.value, 10) + 1;
    this.store.set(key, {
      value: String(next),
      expiresAt: existing.expiresAt,
    });
    return next;
  }

  size(): number {
    return this.store.size;
  }

  clear(): void {
    this.store.clear();
  }
}

const KEY_PREFIX = 'portfolio:v2:';

export class CacheService {
  private readonly memory = new InMemoryLruCache(600);
  // Separate store: public content churn must never evict rate-limit counters.
  private readonly counters = new InMemoryLruCache(5000);

  constructor(private readonly defaultTtl: number = env.CACHE_TTL) {}

  private buildKey(namespace: CacheNamespace, key: string): string {
    return `${KEY_PREFIX}${namespace}:${key}`;
  }

  async get<T>(namespace: CacheNamespace, key: string): Promise<T | null> {
    const raw = this.memory.get(this.buildKey(namespace, key));
    return raw === null ? null : (JSON.parse(raw) as T);
  }

  async set<T>(namespace: CacheNamespace, key: string, value: T, ttlSeconds: number = this.defaultTtl): Promise<void> {
    this.memory.set(this.buildKey(namespace, key), JSON.stringify(value), ttlSeconds);
  }

  async getOrSet<T>(namespace: CacheNamespace, key: string, fetcher: () => Promise<T>, ttlSeconds: number = this.defaultTtl): Promise<T> {
    const cached = await this.get<T>(namespace, key);
    if (cached !== null) return cached;
    const fresh = await fetcher();
    await this.set(namespace, key, fresh, ttlSeconds);
    return fresh;
  }

  async del(namespace: CacheNamespace, key: string): Promise<void> {
    this.memory.del(this.buildKey(namespace, key));
  }

  async invalidateNamespace(namespace: CacheNamespace): Promise<void> {
    this.memory.delPrefix(`${KEY_PREFIX}${namespace}:`);
  }

  async invalidateAllPublic(): Promise<void> {
    for (const namespace of ['settings', 'projects', 'pages', 'navigation', 'content'] as const) {
      await this.invalidateNamespace(namespace);
    }
  }

  async incrementRateLimit(bucketKey: string, windowSeconds: number): Promise<number> {
    return this.counters.incr(this.buildKey('ratelimit', bucketKey), windowSeconds);
  }

  async resetRateLimit(bucketKey: string): Promise<void> {
    this.counters.del(this.buildKey('ratelimit', bucketKey));
  }

  async getHealth(): Promise<{ backend: 'memory'; memoryEntries: number }> {
    return { backend: 'memory', memoryEntries: this.memory.size() };
  }

  async disconnect(): Promise<void> {}

  clearMemoryForTest(): void {
    this.memory.clear();
    this.counters.clear();
  }
}

const globalForCache = globalThis as unknown as { cacheService?: CacheService };
export const cacheService = globalForCache.cacheService ?? new CacheService();
// Shared across route bundles so that an admin save invalidates what pages read.
globalForCache.cacheService = cacheService;
