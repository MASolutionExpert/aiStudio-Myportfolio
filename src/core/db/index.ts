import { PrismaClient } from '@prisma/client';
import { env } from '../config';

// Ensure DATABASE_URL is always populated so PrismaClient never errors on missing env
if (!process.env.DATABASE_URL) {
  process.env.DATABASE_URL = env.DATABASE_URL;
}

const globalForPrisma = globalThis as unknown as { prisma?: PrismaClient };

export const prisma =
  globalForPrisma.prisma ??
  new PrismaClient({
    datasourceUrl: process.env.DATABASE_URL || env.DATABASE_URL,
    log: env.NODE_ENV === 'development' ? ['error'] : ['error'],
  });

if (env.NODE_ENV !== 'production') globalForPrisma.prisma = prisma;
