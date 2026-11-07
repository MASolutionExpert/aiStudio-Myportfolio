import { z } from 'zod';

const envSchema = z.object({
  NODE_ENV: z.enum(['development', 'test', 'production']).default('development'),
  APP_ENV: z.enum(['development', 'staging', 'production']).default('development'),
  APP_URL: z.string().default('http://localhost:3000'),
  DATABASE_URL: z.string().default('postgresql://postgres:postgres@localhost:5432/portfolio?schema=public'),
  AUTH_SECRET: z.string().min(16).default('development_auth_secret_minimum_32_characters_key'),
  STORAGE_ROOT: z.string().default('./uploads'),
  SMTP_HOST: z.string().optional(),
  SMTP_PORT: z.coerce.number().optional(),
  SMTP_USER: z.string().optional(),
  SMTP_PASS: z.string().optional(),
  SMTP_FROM: z.string().optional(),
});

function loadConfig() {
  const result = envSchema.safeParse(process.env);
  if (!result.success) {
    console.warn('⚠️ Environment warning, using fallbacks:', result.error.flatten().fieldErrors);
    return envSchema.parse({
      ...process.env,
      AUTH_SECRET: process.env.AUTH_SECRET || 'development_auth_secret_minimum_32_characters_key',
    });
  }
  return result.data;
}

export const env = loadConfig();
export type Config = typeof env;
