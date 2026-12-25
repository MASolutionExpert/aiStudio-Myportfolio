import { defineConfig } from 'prisma/config';

export default defineConfig({
  schema: 'prisma/schema.prisma',
  migrations: { path: 'prisma/migrations' },
  datasource: {
    // The fallback only serves `prisma generate`, which never opens the database.
    url: process.env.DATABASE_URL ?? 'file:./dev.db',
  },
});
