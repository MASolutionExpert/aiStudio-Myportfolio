import { z } from 'zod';

const text = (max: number) => z.string().trim().max(max);

/** Editable texts of the /contact page. An empty value hides that piece. */
export const contactSchema = z.object({
  heading: text(80),
  headingAccent: text(80),
  intro: text(400),
  introFa: text(400),
  availabilityNote: text(120),
  promiseTitle: text(80),
  promise: text(400),
  promiseFa: text(400),
});

export type ContactContent = z.infer<typeof contactSchema>;

export const DEFAULT_CONTACT: ContactContent = {
  heading: 'Initiate a',
  headingAccent: 'technical dialogue',
  intro:
    'Available for principal system architecture contracts, high-throughput backend design, and executive technical advisory.',
  introFa:
    'آماده همکاری در پروژه‌های منتخب معماری نرم‌افزار، مقیاس‌پذیری زیرساخت‌های پرترافیک و مشاوره فنی سازمانی.',
  availabilityNote: '',
  promiseTitle: 'SLA & Confidentiality Guarantee',
  promise:
    'All technical consultations are covered by standard mutual non-disclosure agreements. Direct response guaranteed within 48 business hours.',
  promiseFa:
    'تمامی گفتگوهای فنی تحت توافق‌نامه محرمانگی (NDA) انجام می‌شود و حداکثر ظرف ۴۸ ساعت پاسخ رسمی داده خواهد شد.',
};

export function parseContact(raw: string | null | undefined): ContactContent {
  try {
    const merged = contactSchema.safeParse({ ...DEFAULT_CONTACT, ...JSON.parse(raw || '{}') });
    return merged.success ? merged.data : DEFAULT_CONTACT;
  } catch {
    return DEFAULT_CONTACT;
  }
}
