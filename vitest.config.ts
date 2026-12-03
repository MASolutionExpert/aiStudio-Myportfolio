import { defineConfig } from 'vitest/config';
import path from 'node:path';
import { config } from 'dotenv';

// Load .env before any module imports
config({ path: path.resolve(__dirname, '.env') });

// Ensure DATABASE_URL is set for Prisma
if (!process.env.DATABASE_URL) {
  process.env.DATABASE_URL = 'file:./data/database/portfolio.sqlite';
}

export default defineConfig({
  test: {
    environment: 'node',
    globals: true,
    include: ['tests/unit/**/*.test.{ts,tsx}'],
    exclude: ['tests/e2e/**', 'node_modules/**'],
    setupFiles: ['./vitest.setup.ts'],
  },
  resolve: {
    alias: {
      '@': path.resolve(__dirname, './'),
    },
  },
});
