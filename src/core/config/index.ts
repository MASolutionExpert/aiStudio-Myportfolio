import { z } from 'zod';

const envSchema = z.object({
  NODE_ENV: z.enum(['development', 'test', 'production']).default('development'),
  APP_ENV: z.enum(['development', 'staging', 'production']).default('development'),
  APP_URL: z.string().default('http://localhost:3000'),
  DATABASE_URL: z.string().default('postgresql://postgres:postgres@localhost:5432/portfolio?schema=public'),
  AUTH_SECRET: z.string().min(16).default('development_auth_secret_minimum_32_characters_key'),
  PLATFORM_OWNER_USERNAME: z.string().default('platform_owner'),
  PLATFORM_OWNER_PASSWORD: z.string().default('PlatformOwnerPass_2026_Secure!'),
  STORAGE_ROOT: z.string().default('./uploads'),
  SMTP_HOST: z.string().optional(),
  SMTP_PORT: z.coerce.number().optional(),
  SMTP_USER: z.string().optional(),
  SMTP_PASS: z.string().optional(),
  SMTP_FROM: z.string().optional(),
});

const defaultEnv = {
  NODE_ENV: 'development' as const,
  APP_ENV: 'development' as const,
  APP_URL: 'http://localhost:3000',
  DATABASE_URL: 'postgresql://postgres:postgres@localhost:5432/portfolio?schema=public',
  AUTH_SECRET: 'development_auth_secret_minimum_32_characters_key',
  PLATFORM_OWNER_USERNAME: 'platform_owner',
  PLATFORM_OWNER_PASSWORD: 'PlatformOwnerPass_2026_Secure!',
  STORAGE_ROOT: './uploads',
};

function loadConfig() {
  try {
    const result = envSchema.safeParse({
      ...defaultEnv,
      ...process.env,
      AUTH_SECRET: process.env.AUTH_SECRET && process.env.AUTH_SECRET.length >= 16
        ? process.env.AUTH_SECRET
        : defaultEnv.AUTH_SECRET,
    });

    if (!result.success) {
      return defaultEnv;
    }
    return result.data;
  } catch {
    return defaultEnv;
  }
}

export const env = loadConfig();
export type Config = typeof env;
