import crypto from 'node:crypto';
import { z } from 'zod';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const globalForSecret = globalThis as unknown as { __ephemeralSessionSecret?: string };

function getEphemeralSessionSecret(): string {
  if (!globalForSecret.__ephemeralSessionSecret) {
    globalForSecret.__ephemeralSessionSecret = crypto.randomBytes(32).toString('hex');
  }
  return globalForSecret.__ephemeralSessionSecret;
}

const envSchema = z.object({
  NODE_ENV: z.enum(['development', 'test', 'production']).default('development'),
  PORT: z.coerce.number().int().positive().default(3000),
  APP_URL: z.string().default('http://localhost:3000'),
  DATABASE_URL: z.string().default('file:./data/database/portfolio.sqlite'),
  STORAGE_ROOT: z.string().default('./data/storage'),
  HOST: z.string().optional().default(''),
  DOMAIN: z.string().optional().default(''),
  REDIS_URL: z.string().optional().default(''),
  REDIS_PASSWORD: z.string().optional().default(''),
  CACHE_TTL: z.coerce.number().int().positive().default(300),
  ADMIN_BOOTSTRAP_USERNAME: z.string().min(3).default('admin'),
  ADMIN_BOOTSTRAP_EMAIL: z.string().email().default('admin@example.com'),
  ADMIN_BOOTSTRAP_PASSWORD: z.string().default(''),
  SESSION_SECRET: z.string().min(16).optional(),
  MEDIA_PUBLIC_URL: z.string().optional().default(''),
  UPLOAD_MAX_SIZE: z.coerce.number().int().positive().default(26_214_400), // 25MB
});

export type Config = Omit<z.infer<typeof envSchema>, 'SESSION_SECRET'> & {
  SESSION_SECRET: string;
  /** 'env' = SESSION_SECRET from environment; 'ephemeral' = random per-process fallback (insecure for multi-replica/restarts) */
  sessionSecretMode: 'env' | 'ephemeral';
};

function normalizeSqliteUrl(rawUrl: string): string {
  // Use prisma/ directory as base for relative SQLite paths to match Prisma CLI behavior.
  // Prisma resolves relative paths in DATABASE_URL from the schema.prisma location (prisma/).
  // From src/core/config/index.ts -> ../../../../prisma = prisma/ directory at project root
  const prismaDir = path.resolve(fileURLToPath(import.meta.url), '../../../../prisma');
  const defaultAbs = `file:${path.resolve(prismaDir, 'data/database/portfolio.sqlite')}`;
  if (!rawUrl.startsWith('file:')) {
    return defaultAbs;
  }
  const withoutScheme = rawUrl.slice('file:'.length);
  const queryIdx = withoutScheme.indexOf('?');
  const filePart = queryIdx >= 0 ? withoutScheme.slice(0, queryIdx) : withoutScheme;
  const queryPart = queryIdx >= 0 ? withoutScheme.slice(queryIdx) : '';

  if (!filePart) {
    return defaultAbs;
  }
  if (filePart === ':memory:' || path.isAbsolute(filePart)) {
    return rawUrl;
  }
  // Resolve relative SQLite paths against prisma/ directory so Prisma CLI and Next.js runtime share the exact same DB file
  const absPath = path.resolve(prismaDir, filePart);
  return `file:${absPath}${queryPart}`;
}

function loadConfig(): Config {
  const rawSecret = process.env.SESSION_SECRET?.trim();
  // An empty variable means "not set": it must fall back to the default.
  const read = (name: string) => process.env[name]?.trim() || undefined;
  const parsed = envSchema.safeParse({
    NODE_ENV: read('NODE_ENV'),
    PORT: read('PORT'),
    APP_URL: read('APP_URL'),
    DATABASE_URL: read('DATABASE_URL'),
    STORAGE_ROOT: read('STORAGE_ROOT'),
    HOST: read('HOST'),
    DOMAIN: read('DOMAIN'),
    REDIS_URL: read('REDIS_URL'),
    REDIS_PASSWORD: read('REDIS_PASSWORD'),
    CACHE_TTL: read('CACHE_TTL'),
    ADMIN_BOOTSTRAP_USERNAME: read('ADMIN_BOOTSTRAP_USERNAME'),
    ADMIN_BOOTSTRAP_EMAIL: read('ADMIN_BOOTSTRAP_EMAIL'),
    ADMIN_BOOTSTRAP_PASSWORD: read('ADMIN_BOOTSTRAP_PASSWORD'),
    SESSION_SECRET: rawSecret && rawSecret.length >= 16 ? rawSecret : undefined,
    MEDIA_PUBLIC_URL: read('MEDIA_PUBLIC_URL'),
    UPLOAD_MAX_SIZE: read('UPLOAD_MAX_SIZE'),
  });

  if (!parsed.success && process.env.NODE_ENV === 'production') {
    const details = parsed.error.issues.map((issue) => `${issue.path.join('.')}: ${issue.message}`).join('; ');
    throw new Error(`[config] Invalid production environment: ${details}`);
  }
  if (process.env.NODE_ENV === 'production' && (!rawSecret || rawSecret.length < 32)) {
    throw new Error('[config] SESSION_SECRET must be explicitly configured with at least 32 characters in production.');
  }

  const data = parsed.success ? parsed.data : envSchema.parse({});

  const sessionSecretMode: Config['sessionSecretMode'] = data.SESSION_SECRET ? 'env' : 'ephemeral';

  if (sessionSecretMode === 'ephemeral') {
    // Loud, unmissable warning: with an ephemeral secret, every restart invalidates
    // all admin sessions and replicas cannot share sessions/IP hashes.
    console.error(
      '[config] WARNING: SESSION_SECRET is not set (min 16 chars). ' +
        'Falling back to a random per-process secret — all sessions will be invalidated on restart ' +
        (data.NODE_ENV === 'production'
          ? 'and THIS IS A PRODUCTION MISCONFIGURATION. Set SESSION_SECRET in the environment.'
          : 'and this is only acceptable in local development/test.')
    );
  }

  return {
    ...data,
    SESSION_SECRET: data.SESSION_SECRET ?? getEphemeralSessionSecret(),
    sessionSecretMode,
    DATABASE_URL: normalizeSqliteUrl(data.DATABASE_URL),
    MEDIA_PUBLIC_URL: data.MEDIA_PUBLIC_URL.replace(/\/+$/, ''),
  };
}

export const env: Config = loadConfig();

export function getSqliteFilePath(databaseUrl: string = env.DATABASE_URL): string | null {
  if (!databaseUrl.startsWith('file:')) return null;
  const raw = databaseUrl.slice('file:'.length).split('?')[0];
  if (!raw || raw === ':memory:') return null;
  // From src/core/config/index.ts -> ../../../../prisma = prisma/ directory at project root
  const prismaDir = path.resolve(fileURLToPath(import.meta.url), '../../../../prisma');
  return path.isAbsolute(raw) ? raw : path.resolve(prismaDir, raw);
}
