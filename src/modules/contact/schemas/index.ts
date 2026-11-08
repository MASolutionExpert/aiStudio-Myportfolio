import { z } from 'zod';

export const BudgetBucketEnum = z.enum([
  'UNDER_5K',
  'K5_15',
  'K15_50',
  'K50_PLUS',
  'UNSURE',
]);

export type BudgetBucket = z.infer<typeof BudgetBucketEnum>;

export const BUDGET_LABELS: Record<BudgetBucket, { en: string; fa: string }> = {
  UNDER_5K: { en: '< $5,000 (Advisory / Audit)', fa: 'کمتر از ۵ هزار دلار (مشاوره و ممیزی)' },
  K5_15: { en: '$5,000 – $15,000 (Focused Sprint)', fa: '۵ تا ۱۵ هزار دلار (اسپرینت متمرکز)' },
  K15_50: { en: '$15,000 – $50,000 (Core Platform Deliverable)', fa: '۱۵ تا ۵۰ هزار دلار (تحویل سامانه اصلی)' },
  K50_PLUS: { en: '$50,000+ (Fractional CTO / Enterprise Architecture)', fa: 'بیش از ۵۰ هزار دلار (رهبری فنی سازمانی)' },
  UNSURE: { en: 'Scope Exploratory / Flexible', fa: 'تعیین محدوده در جلسه بررسی' },
};

export const PROJECT_TYPES = [
  'High-Scale Backend & API',
  'Real-Time Web Application (Next.js)',
  'Distributed Systems & Event Pipelines',
  'Cloud Cost & Performance Optimization',
  'Architecture Audit & Triage',
  'Other / Custom Inquiry',
] as const;

export const consultationFormSchema = z.object({
  name: z
    .string()
    .trim()
    .min(2, { message: 'Full name must contain at least 2 characters.' })
    .max(100, { message: 'Name cannot exceed 100 characters.' }),
  email: z
    .string()
    .trim()
    .email({ message: 'Please provide a valid corporate or professional email address.' })
    .toLowerCase(),
  company: z
    .string()
    .trim()
    .max(100, { message: 'Company name cannot exceed 100 characters.' })
    .optional(),
  budget: BudgetBucketEnum,
  projectType: z
    .string()
    .min(1, { message: 'Please select a technical project category.' }),
  message: z
    .string()
    .trim()
    .min(20, { message: 'Please provide at least 20 characters describing your technical requirements.' })
    .max(5000, { message: 'Message cannot exceed 5000 characters.' }),
  consent: z
    .boolean()
    .refine((val) => val === true, {
      message: 'You must acknowledge the consultation inquiry terms to submit.',
    }),
  honeypot: z.string().optional(),
});

export type ConsultationFormData = z.infer<typeof consultationFormSchema>;
