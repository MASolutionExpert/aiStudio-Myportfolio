import { z } from 'zod';

export const BudgetBucketEnum = z.enum([
  'UNDER_5K',
  'K5_15',
  'K15_50',
  'K50_PLUS',
  'UNSURE',
]);

export type BudgetBucket = z.infer<typeof BudgetBucketEnum>;

export { BUDGET_LABELS, PROJECT_TYPES } from './options';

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
