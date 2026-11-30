import Redis from 'ioredis';
import { env } from '../config';
import { logger } from '../logging';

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

/**
 * Bounded in-process LRU cache used as an automatic fallback whenever Redis is
 * unconfigured or temporarily unreachable, so public requests never fail.
 */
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
  private redis: Redis | null = null;
  private redisAvailable = false;
  private lastErrorLoggedAt = 0;
  private readonly memory = new InMemoryLruCache(600);
  private readonly defaultTtl: number;

  constructor(
    redisUrl: string = env.REDIS_URL,
    defaultTtl: number = env.CACHE_TTL,
    redisPassword: string = env.REDIS_PASSWORD
  ) {
    this.defaultTtl = defaultTtl;

    if (redisUrl && env.NODE_ENV !== 'test') {
      try {
        this.redis = new Redis(redisUrl, {
          ...(redisPassword ? { password: redisPassword } : {}),
          lazyConnect: true,
          maxRetriesPerRequest: 1,
          connectTimeout: 1200,
          enableOfflineQueue: false,
          retryStrategy: (times) => {
            if (times > 3) return null; // Stop retrying aggressively; fall back to LRU
            return Math.min(times * 500, 2000);
          },
        });

        this.redis.on('ready', () => {
          this.redisAvailable = true;
          logger.info('Redis cache connected');
        });

        this.redis.on('close', () => {
          this.redisAvailable = false;
        });

        this.redis.on('error', (err) => {
          this.redisAvailable = false;
          const now = Date.now();
          if (now - this.lastErrorLoggedAt > 30_000) {
            this.lastErrorLoggedAt = now;
            logger.warn('Redis unavailable; using in-memory LRU fallback', {
              metadata: { reason: err.message },
            });
          }
        });

        // Attempt non-blocking background connect
        this.redis.connect().catch(() => {
          this.redisAvailable = false;
        });
      } catch {
        this.redis = null;
        this.redisAvailable = false;
      }
    }
  }

  private buildKey(namespace: CacheNamespace, key: string): string {
    return `${KEY_PREFIX}${namespace}:${key}`;
  }

  async get<T>(namespace: CacheNamespace, key: string): Promise<T | null> {
    const fullKey = this.buildKey(namespace, key);

    if (this.redis && this.redisAvailable) {
      try {
        const raw = await this.redis.get(fullKey);
        if (raw !== null) {
          return JSON.parse(raw) as T;
        }
        return null;
      } catch {
        this.redisAvailable = false;
      }
    }

    const memRaw = this.memory.get(fullKey);
    if (!memRaw) return null;
    try {
      return JSON.parse(memRaw) as T;
    } catch {
      return null;
    }
  }

  async set<T>(
    namespace: CacheNamespace,
    key: string,
    value: T,
    ttlSeconds: number = this.defaultTtl
  ): Promise<void> {
    const fullKey = this.buildKey(namespace, key);
    const serialized = JSON.stringify(value);

    // Always populate local memory fallback for instant sub-millisecond reads on failover
    this.memory.set(fullKey, serialized, ttlSeconds);

    if (this.redis && this.redisAvailable) {
      try {
        await this.redis.set(fullKey, serialized, 'EX', ttlSeconds);
      } catch {
        this.redisAvailable = false;
      }
    }
  }

  async getOrSet<T>(
    namespace: CacheNamespace,
    key: string,
    fetcher: () => Promise<T>,
    ttlSeconds: number = this.defaultTtl
  ): Promise<T> {
    const cached = await this.get<T>(namespace, key);
    if (cached !== null) {
      return cached;
    }
    const fresh = await fetcher();
    await this.set(namespace, key, fresh, ttlSeconds);
    return fresh;
  }

  async del(namespace: CacheNamespace, key: string): Promise<void> {
    const fullKey = this.buildKey(namespace, key);
    this.memory.del(fullKey);

    if (this.redis && this.redisAvailable) {
      try {
        await this.redis.del(fullKey);
      } catch {
        this.redisAvailable = false;
      }
    }
  }

  async invalidateNamespace(namespace: CacheNamespace): Promise<void> {
    const prefix = `${KEY_PREFIX}${namespace}:`;
    this.memory.delPrefix(prefix);

    if (this.redis && this.redisAvailable) {
      try {
        let cursor = '0';
        do {
          const [nextCursor, keys] = await this.redis.scan(
            cursor,
            'MATCH',
            `${prefix}*`,
            'COUNT',
            100
          );
          cursor = nextCursor;
          if (keys.length > 0) {
            await this.redis.del(...keys);
          }
        } while (cursor !== '0');
      } catch {
        this.redisAvailable = false;
      }
    }
  }

  async invalidateAllPublic(): Promise<void> {
    await Promise.all([
      this.invalidateNamespace('settings'),
      this.invalidateNamespace('projects'),
      this.invalidateNamespace('pages'),
      this.invalidateNamespace('navigation'),
      this.invalidateNamespace('content'),
    ]);
  }

  /**
   * Sliding-window counter for rate limiting (uses Redis INCR/EXPIRE when online,
   * falls back seamlessly to in-memory counter).
   */
  async incrementRateLimit(
    bucketKey: string,
    windowSeconds: number
  ): Promise<number> {
    const fullKey = this.buildKey('ratelimit', bucketKey);

    if (this.redis && this.redisAvailable) {
      try {
        const count = await this.redis.incr(fullKey);
        if (count === 1) {
          await this.redis.expire(fullKey, windowSeconds);
        }
        return count;
      } catch {
        this.redisAvailable = false;
      }
    }

    return this.memory.incr(fullKey, windowSeconds);
  }

  async resetRateLimit(bucketKey: string): Promise<void> {
    await this.del('ratelimit', bucketKey);
  }

  async getHealth(): Promise<{
    backend: 'redis' | 'memory-fallback';
    connected: boolean;
    configured: boolean;
    memoryEntries: number;
  }> {
    if (this.redis && this.redisAvailable) {
      try {
        const pong = await this.redis.ping();
        if (pong === 'PONG') {
          return {
            backend: 'redis',
            connected: true,
            configured: Boolean(env.REDIS_URL),
            memoryEntries: this.memory.size(),
          };
        }
      } catch {
        this.redisAvailable = false;
      }
    }

    return {
      backend: 'memory-fallback',
      connected: false,
      configured: Boolean(env.REDIS_URL),
      memoryEntries: this.memory.size(),
    };
  }

  async disconnect(): Promise<void> {
    this.redisAvailable = false;
    if (!this.redis) return;
    const client = this.redis;
    this.redis = null;
    try {
      await Promise.race([
        client.quit(),
        new Promise<void>((resolve) => setTimeout(resolve, 1500)),
      ]);
    } catch {
      // Fall through to force disconnect
    } finally {
      try {
        client.disconnect(false);
      } catch {
        // Ignore already disconnected client
      }
    }
  }

  clearMemoryForTest(): void {
    this.memory.clear();
  }
}

const globalForCache = globalThis as unknown as { cacheService?: CacheService };
export const cacheService = globalForCache.cacheService ?? new CacheService();
if (env.NODE_ENV !== 'production') {
  globalForCache.cacheService = cacheService;
}
