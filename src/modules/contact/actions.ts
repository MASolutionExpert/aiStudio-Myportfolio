'use server';

import crypto from 'node:crypto';
import { headers } from 'next/headers';
import { prisma } from '@/src/core/db';
import { consultationFormSchema, ConsultationFormData } from './schemas';

export interface SubmitConsultationResult {
  success: boolean;
  code?: string;
  error?: {
    en: string;
    fa?: string;
  };
}

// In-memory rate limiting and idempotency fallback caches
const memoryRateLimits = new Map<string, { count: number; expiresAt: number }>();
const memorySubmissions = new Map<string, { code: string; timestamp: number }>();
let memorySequenceCounter = 100;

export async function submitConsultationRequest(
  rawData: unknown
): Promise<SubmitConsultationResult> {
  const parseResult = consultationFormSchema.safeParse(rawData);
  if (!parseResult.success) {
    const firstIssue = parseResult.error.issues[0]?.message || 'Invalid form data provided.';
    return {
      success: false,
      error: {
        en: firstIssue,
        fa: 'اطلاعات ارسالی معتبر نیست. لطفاً ورودی‌ها را بررسی فرمایید.',
      },
    };
  }

  const data: ConsultationFormData = parseResult.data;

  // 1. Honeypot Trap
  if (data.honeypot && data.honeypot.trim().length > 0) {
    const dummyYear = new Date().getFullYear();
    const dummyCode = `CR-${dummyYear}-9999`;
    return { success: true, code: dummyCode };
  }

  // 2. Client Identity & IP Extraction
  let clientIp = '127.0.0.1';
  try {
    const h = await headers();
    clientIp =
      h.get('x-forwarded-for')?.split(',')[0].trim() ||
      h.get('x-real-ip') ||
      '127.0.0.1';
  } catch {
    //
  }

  const ipHash = crypto.createHash('sha256').update(clientIp).digest('hex').slice(0, 16);
  const emailHash = crypto.createHash('sha256').update(data.email).digest('hex').slice(0, 16);
  const now = new Date();

  // 3. Rate Limiting Check (5/hr for IP, 3/day for email)
  const hourBucketKey = `ip:${ipHash}:${now.getFullYear()}-${now.getMonth()}-${now.getDate()}-${now.getHours()}`;
  const dayBucketKey = `email:${emailHash}:${now.getFullYear()}-${now.getMonth()}-${now.getDate()}`;

  try {
    const ipBucket = await prisma.rateLimitBucket.findUnique({
      where: { key: hourBucketKey },
    });
    if (ipBucket && ipBucket.count >= 5) {
      return {
        success: false,
        error: {
          en: 'Rate limit exceeded: maximum 5 consultation inquiries per hour per network.',
          fa: 'محدودیت تعداد درخواست: حداکثر ۵ درخواست در ساعت مجاز است.',
        },
      };
    }

    const emailBucket = await prisma.rateLimitBucket.findUnique({
      where: { key: dayBucketKey },
    });
    if (emailBucket && emailBucket.count >= 3) {
      return {
        success: false,
        error: {
          en: 'Rate limit exceeded: maximum 3 consultation inquiries per day for this email address.',
          fa: 'محدودیت تعداد درخواست: حداکثر ۳ درخواست در روز با این آدرس ایمیل مجاز است.',
        },
      };
    }
  } catch {
    // Memory fallback for rate limiting
    const memIp = memoryRateLimits.get(hourBucketKey);
    if (memIp && memIp.count >= 5 && Date.now() < memIp.expiresAt) {
      return {
        success: false,
        error: {
          en: 'Rate limit exceeded: maximum 5 consultation inquiries per hour per network.',
          fa: 'محدودیت تعداد درخواست: حداکثر ۵ درخواست در ساعت مجاز است.',
        },
      };
    }
    const memEmail = memoryRateLimits.get(dayBucketKey);
    if (memEmail && memEmail.count >= 3 && Date.now() < memEmail.expiresAt) {
      return {
        success: false,
        error: {
          en: 'Rate limit exceeded: maximum 3 consultation inquiries per day for this email address.',
          fa: 'محدودیت تعداد درخواست: حداکثر ۳ درخواست در روز با این آدرس ایمیل مجاز است.',
        },
      };
    }
  }

  // 4. Idempotency & Deduplication Check (sha256 of payload within 10 minutes)
  const dedupePayload = `${data.email}:${data.projectType}:${data.message.trim().toLowerCase()}`;
  const dedupeHash = crypto.createHash('sha256').update(dedupePayload).digest('hex');
  const tenMinutesAgo = new Date(now.getTime() - 10 * 60 * 1000);

  try {
    const existing = await prisma.consultationRequest.findFirst({
      where: {
        email: data.email,
        createdAt: { gte: tenMinutesAgo },
      },
      orderBy: { createdAt: 'desc' },
    });

    if (existing) {
      const existingPayload = `${existing.email}:${existing.projectType}:${existing.message.trim().toLowerCase()}`;
      const existingHash = crypto.createHash('sha256').update(existingPayload).digest('hex');
      if (existingHash === dedupeHash) {
        return { success: true, code: existing.code };
      }
    }
  } catch {
    const memDedup = memorySubmissions.get(dedupeHash);
    if (memDedup && Date.now() - memDedup.timestamp < 10 * 60 * 1000) {
      return { success: true, code: memDedup.code };
    }
  }

  // 5. Sequential Code Generation CR-<year>-<4digits>
  const currentYear = now.getFullYear();
  let sequenceNumber = 101;

  try {
    const yearCount = await prisma.consultationRequest.count({
      where: {
        createdAt: {
          gte: new Date(`${currentYear}-01-01T00:00:00.000Z`),
        },
      },
    });
    sequenceNumber = 101 + yearCount;
  } catch {
    memorySequenceCounter += 1;
    sequenceNumber = memorySequenceCounter;
  }

  const formattedCode = `CR-${currentYear}-${String(sequenceNumber).padStart(4, '0')}`;

  // 6. Database Storage with Fallback
  try {
    await prisma.consultationRequest.create({
      data: {
        code: formattedCode,
        name: data.name,
        email: data.email,
        company: data.company || null,
        budget: data.budget,
        projectType: data.projectType,
        message: data.message,
        ipHash,
        status: 'NEW',
      },
    });

    await prisma.rateLimitBucket.upsert({
      where: { key: hourBucketKey },
      update: { count: { increment: 1 } },
      create: { key: hourBucketKey, count: 1, windowStart: now },
    });

    await prisma.rateLimitBucket.upsert({
      where: { key: dayBucketKey },
      update: { count: { increment: 1 } },
      create: { key: dayBucketKey, count: 1, windowStart: now },
    });
  } catch {
    const currentIpCount = (memoryRateLimits.get(hourBucketKey)?.count || 0) + 1;
    memoryRateLimits.set(hourBucketKey, {
      count: currentIpCount,
      expiresAt: Date.now() + 60 * 60 * 1000,
    });
    const currentEmailCount = (memoryRateLimits.get(dayBucketKey)?.count || 0) + 1;
    memoryRateLimits.set(dayBucketKey, {
      count: currentEmailCount,
      expiresAt: Date.now() + 24 * 60 * 60 * 1000,
    });
  }

  memorySubmissions.set(dedupeHash, { code: formattedCode, timestamp: Date.now() });

  return {
    success: true,
    code: formattedCode,
  };
}
