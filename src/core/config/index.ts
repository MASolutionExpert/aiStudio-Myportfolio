import { z } from 'zod';
import path from 'node:path';

const envSchema = z.object({
  NODE_ENV: z.enum(['development', 'test', 'production']).default('development'),
  PORT: z.coerce.number().int().positive().default(3000),
  APP_URL: z.string().default('http://localhost:3000'),
  DATABASE_URL: z.string().default('file:./data/database/portfolio.sqlite'),
  STORAGE_ROOT: z.string().default('./data/storage'),
  REDIS_URL: z.string().optional().default(''),
  CACHE_TTL: z.coerce.number().int().positive().default(300),
  ADMIN_BOOTSTRAP_USERNAME: z.string().min(3).default('admin'),
  ADMIN_BOOTSTRAP_EMAIL: z.string().email().default('miladalefbusiness@gmail.com'),
  ADMIN_BOOTSTRAP_PASSWORD: z.string().default(''),
  SESSION_SECRET: z.string().min(16).default('local_dev_session_secret_change_in_production_32ch'),
  MEDIA_PUBLIC_URL: z.string().optional().default(''),
  UPLOAD_MAX_SIZE: z.coerce.number().int().positive().default(26_214_400), // 25MB
});

export type Config = z.infer<typeof envSchema>;

function normalizeSqliteUrl(rawUrl: string): string {
  if (!rawUrl.startsWith('file:')) {
    return 'file:./data/database/portfolio.sqlite';
  }
  const filePart = rawUrl.slice('file:'.length);
  if (filePart === ':memory:' || path.isAbsolute(filePart)) {
    return rawUrl;
  }
  // Resolve relative SQLite paths cleanly against workspace root so Prisma CLI and Next.js runtime share the exact same DB file
  const absPath = path.resolve(process.cwd(), filePart);
  return `file:${absPath}`;
}

function loadConfig(): Config {
  const parsed = envSchema.safeParse({
    NODE_ENV: process.env.NODE_ENV,
    PORT: process.env.PORT,
    APP_URL: process.env.APP_URL,
    DATABASE_URL: process.env.DATABASE_URL,
    STORAGE_ROOT: process.env.STORAGE_ROOT,
    REDIS_URL: process.env.REDIS_URL,
    CACHE_TTL: process.env.CACHE_TTL,
    ADMIN_BOOTSTRAP_USERNAME: process.env.ADMIN_BOOTSTRAP_USERNAME,
    ADMIN_BOOTSTRAP_EMAIL: process.env.ADMIN_BOOTSTRAP_EMAIL,
    ADMIN_BOOTSTRAP_PASSWORD: process.env.ADMIN_BOOTSTRAP_PASSWORD,
    SESSION_SECRET:
      process.env.SESSION_SECRET && process.env.SESSION_SECRET.length >= 16
        ? process.env.SESSION_SECRET
        : undefined,
    MEDIA_PUBLIC_URL: process.env.MEDIA_PUBLIC_URL,
    UPLOAD_MAX_SIZE: process.env.UPLOAD_MAX_SIZE,
  });

  const data = parsed.success
    ? parsed.data
    : envSchema.parse({});

  return {
    ...data,
    DATABASE_URL: normalizeSqliteUrl(data.DATABASE_URL),
    MEDIA_PUBLIC_URL: data.MEDIA_PUBLIC_URL.replace(/\/+$/, ''),
  };
}

export const env: Config = loadConfig();

export function getSqliteFilePath(databaseUrl: string = env.DATABASE_URL): string | null {
  if (!databaseUrl.startsWith('file:')) return null;
  const raw = databaseUrl.slice('file:'.length).split('?')[0];
  if (!raw || raw === ':memory:') return null;
  return path.isAbsolute(raw) ? raw : path.resolve(process.cwd(), raw);
}
