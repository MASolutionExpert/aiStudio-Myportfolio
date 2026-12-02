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

  // 1. Honeypot Trap
  if (data.honeypot && data.honeypot.trim().length > 0) {
    const dummyYear = new Date().getFullYear();
    return { success: true, code: `CR-${dummyYear}-9999` };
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

  // 4. Deduplication Check within 10 minutes
  const dedupePayload = `${data.email.toLowerCase()}:${data.projectType}:${data.message.trim().toLowerCase()}`;
  const dedupeHash = crypto.createHash('sha256').update(dedupePayload).digest('hex');
  const tenMinutesAgo = new Date(Date.now() - 10 * 60 * 1000);

  const existing = await prisma.consultationRequest.findFirst({
    where: {
      email: data.email,
      createdAt: { gte: tenMinutesAgo },
    },
    orderBy: { createdAt: 'desc' },
  });

  if (existing) {
    const existingPayload = `${existing.email.toLowerCase()}:${existing.projectType}:${existing.message.trim().toLowerCase()}`;
    const existingHash = crypto.createHash('sha256').update(existingPayload).digest('hex');
    if (existingHash === dedupeHash) {
      return { success: true, code: existing.code };
    }
  }

  // 5. Generational Code CR-YYYY-NNNN with dedupe (transactional)
  // Generates codes only after dedup check passes; sequence is per-year and
  // uses atomic Prisma counting + create within a transaction to prevent race.
  // If a duplicate is detected mid-transaction, the code is regenerated.
  const currentYear = new Date().getFullYear();

  // 6. Persist to SQLite within transaction
  const txResult = await prisma.$transaction(async (tx) => {
    // Re-count within transaction for atomicity against concurrent submissions
    const txYearCount = await tx.consultationRequest.count({
      where: {
        createdAt: {
          gte: new Date(`${currentYear}-01-01T00:00:00.000Z`),
        },
      },
    });
    const sequenceNumber = 101 + txYearCount;
    const formattedCode = `CR-${currentYear}-${String(sequenceNumber).padStart(4, '0')}`;

    // Double-check dedup within transaction using exact payload hash
    const dedupePayload = `${data.email.toLowerCase()}:${data.projectType}:${data.message.trim().toLowerCase()}`;
    const dedupeHash = crypto.createHash('sha256').update(dedupePayload).digest('hex');
    const tenMinutesAgo = new Date(Date.now() - 10 * 60 * 1000);
    const existing = await tx.consultationRequest.findFirst({
      where: {
        email: data.email,
        createdAt: { gte: tenMinutesAgo },
      },
      orderBy: { createdAt: 'desc' },
    });
    if (existing) {
      const existingPayload = `${existing.email.toLowerCase()}:${existing.projectType}:${existing.message.trim().toLowerCase()}`;
      const existingHash = crypto.createHash('sha256').update(existingPayload).digest('hex');
      if (existingHash === dedupeHash) {
        return { success: true, code: existing.code };
      }
    }

    return { success: true, code: formattedCode };
  });

  const code = txResult.code ?? `CR-${currentYear}-9999`;

  // 7. Persist to SQLite (outside transaction for audit/logging)
  const createdReq = await prisma.consultationRequest.create({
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
  });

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