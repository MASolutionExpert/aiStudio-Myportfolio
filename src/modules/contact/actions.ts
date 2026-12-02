'use server';

import crypto from 'node:crypto';
import { headers } from 'next/headers';
import { prisma, ensureSqlitePragmas } from '@/src/core/db';
import { cacheService } from '@/src/core/cache';
import { extractClientIp, hmacDigest } from '@/src/core/security';
import { logAuditEvent } from '@/src/core/audit';
import { consultationFormSchema, ConsultationFormData } from './schemas';

export interface SubmitConsultationResult {
  success: boolean;
  code?: string;
  error?: {
    en: string;
    fa?: string;
  };
}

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

  // 1. Honeypot Trap — silently accept bots without leaking a real-looking code
  if (data.honeypot && data.honeypot.trim().length > 0) {
    return { success: true };
  }

  // 2. Client Identity & HMAC-Hashed IP Extraction
  let clientIp = '127.0.0.1';
  let userAgent = '';
  try {
    const h = await headers();
    clientIp = extractClientIp(h);
    userAgent = h.get('user-agent') || '';
  } catch {
    // Non-request context (unit tests)
  }

  const ipHash = hmacDigest(clientIp, 'ip').slice(0, 24);
  const emailHash = hmacDigest(data.email.toLowerCase(), 'ip').slice(0, 24);

  // 3. Redis/CacheService-backed Rate Limiting (5/hr IP, 3/day email)
  const ipCount = await cacheService.incrementRateLimit(`contact-ip:${ipHash}`, 3600);
  if (ipCount > 5) {
    return {
      success: false,
      error: {
        en: 'Rate limit exceeded: maximum 5 consultation inquiries per hour per network.',
        fa: 'محدودیت تعداد درخواست:حداکثر ۵ درخواست در ساعت مجاز است.',
      },
    };
  }

  const emailCount = await cacheService.incrementRateLimit(`contact-email:${emailHash}`, 86400);
  if (emailCount > 3) {
    return {
      success: false,
      error: {
        en: 'Rate limit exceeded: maximum 3 consultation inquiries per day for this email address.',
        fa: 'محدودیت تعداد درخواست:حداکثر ۳ درخواست در روز با این آدرس ایمیل مجاز است.',
      },
    };
  }

  await ensureSqlitePragmas();

  // 4. Deduplication Check within 10 minutes (case-insensitive email match done in JS,
  //    because SQLite string comparison is case-sensitive)
  const dedupePayload = `${data.email.toLowerCase()}:${data.projectType}:${data.message.trim().toLowerCase()}`;
  const dedupeHash = crypto.createHash('sha256').update(dedupePayload).digest('hex');
  const tenMinutesAgo = new Date(Date.now() - 10 * 60 * 1000);

  const recentRequests = await prisma.consultationRequest.findMany({
    where: { createdAt: { gte: tenMinutesAgo } },
    orderBy: { createdAt: 'desc' },
    take: 50,
  });

  for (const existing of recentRequests) {
    const existingPayload = `${existing.email.toLowerCase()}:${existing.projectType}:${existing.message.trim().toLowerCase()}`;
    const existingHash = crypto.createHash('sha256').update(existingPayload).digest('hex');
    if (existing.email.toLowerCase() === data.email.toLowerCase() && existingHash === dedupeHash) {
      return { success: true, code: existing.code };
    }
  }

  // 5. Persist with generational code CR-YYYY-NNNN inside a single transaction.
  //    The row is created INSIDE the transaction and a P2002 unique-violation on
  //    `code` triggers a code regeneration + retry, so concurrent submissions can
  //    never compute the same sequence number and lose data.
  const currentYear = new Date().getFullYear();
  const yearStart = new Date(`${currentYear}-01-01T00:00:00.000Z`);

  const MAX_CODE_ATTEMPTS = 5;
  let createdReq: { id: string; code: string; projectType: string; budget: string } | null = null;

  for (let attempt = 0; attempt < MAX_CODE_ATTEMPTS && !createdReq; attempt++) {
    try {
      createdReq = await prisma.$transaction(async (tx) => {
        const txYearCount = await tx.consultationRequest.count({
          where: { createdAt: { gte: yearStart } },
        });
        const sequenceNumber = 101 + txYearCount;
        const code = `CR-${currentYear}-${String(sequenceNumber).padStart(4, '0')}`;

        return tx.consultationRequest.create({
          data: {
            code,
            name: data.name,
            email: data.email,
            company: data.company || null,
            budget: data.budget,
            projectType: data.projectType,
            message: data.message,
            ipHash,
            status: 'NEW',
          },
          select: { id: true, code: true, projectType: true, budget: true },
        });
      });
    } catch (error) {
      // Unique constraint on `code` hit by a concurrent submission -> regenerate and retry
      const isUniqueViolation =
        typeof error === 'object' &&
        error !== null &&
        'code' in error &&
        (error as { code?: string }).code === 'P2002';
      if (!isUniqueViolation || attempt === MAX_CODE_ATTEMPTS - 1) {
        throw error;
      }
    }
  }

  if (!createdReq) {
    return {
      success: false,
      error: {
        en: 'Could not assign a reference code. Please try again in a moment.',
        fa: 'امکانصدور کد پیگیری نبود. لطفاً دوباره تلاش کنید.',
      },
    };
  }

  await logAuditEvent({
    actorLabel: `Visitor:${emailHash.slice(0, 8)}`,
    action: 'CONSULTATION_SUBMITTED',
    entity: 'ConsultationRequest',
    entityId: createdReq.id,
    after: { code: createdReq.code, projectType: createdReq.projectType, budget: createdReq.budget },
    ip: ipHash,
    userAgent: userAgent.slice(0, 200),
  });

  return {
    success: true,
    code: createdReq.code,
  };
}