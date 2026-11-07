import { z } from 'zod';

// ---------------------------------------------------------------------------
// Shared Zod schemas for the Admin CMS (Phase 5). These are the SINGLE source
// of truth: server actions validate with them regardless of client checks, and
// client forms mirror them via react-hook-form for instant feedback.
// ---------------------------------------------------------------------------

export const SLUG_REGEX = /^[a-z0-9]+(?:-[a-z0-9]+)*$/;

export const slugSchema = z
  .string()
  .trim()
  .min(2, 'Slug must be at least 2 characters')
  .max(100, 'Slug must be at most 100 characters')
  .regex(SLUG_REGEX, 'Slug may only contain lowercase letters, digits and single hyphens');

/** Accepts http(s) absolute URLs; empty string / undefined → null (optional field). */
export const urlOrEmpty = (label: string) =>
  z
    .union([z.literal(''), z.string().trim()])
    .transform((v) => (v.trim() === '' ? null : v.trim()))
    .refine(
      (v) => {
        if (v === null) return true;
        try {
          const u = new URL(v);
          return u.protocol === 'http:' || u.protocol === 'https:';
        } catch {
          return false;
        }
      },
      (v) => ({ message: `${label} must be a valid http(s) URL${v ? ` (got "${String(v).slice(0, 60)}")` : ''}` })
    );

export const shortText = (max = 200) => z.string().trim().min(1, 'Required').max(max);
export const optionalText = (max = 4000) =>
  z
    .union([z.literal(''), z.string()])
    .transform((v) => (v.trim() === '' ? null : v))
    .pipe(z.string().max(max).nullable());

export const yearSchema = z.coerce
  .number({ message: 'Year is required' })
  .int('Year must be an integer')
  .min(1990, 'Year too early')
  .max(2100, 'Year too far in the future');

export const orderSchema = z.coerce.number().int().min(-10000).max(10000);

export const chipArray = (maxItems = 40, maxLen = 60) =>
  z
    .array(z.string().trim().min(1).max(maxLen))
    .max(maxItems)
    .transform((arr) => Array.from(new Set(arr)));

export const keyList = (maxItems = 40) =>
  z.array(z.string().trim().min(1, 'Invalid media key').max(300)).max(maxItems);

export const metricSchema = z.object({
  label: z.string().trim().min(1, 'Metric label required').max(80),
  value: z.string().trim().min(1, 'Metric value required').max(80),
});

export const projectStatusSchema = z.enum(['DRAFT', 'PUBLISHED', 'ARCHIVED']);

export const projectInputSchema = z.object({
  id: z.union([z.string().uuid(), z.literal('')]).optional(),
  slug: slugSchema,
  title: shortText(160),
  tagline: shortText(300),
  summary: z.string().trim().min(10, 'Summary must be at least 10 characters').max(8000),
  summaryFa: optionalText(8000),
  role: shortText(120),
  year: yearSchema,
  coverKey: z.string().trim().min(1, 'A cover image is required').max(300),
  gallery: keyList(30),
  repoUrl: urlOrEmpty('Repository URL'),
  liveUrl: urlOrEmpty('Live URL'),
  metrics: z.array(metricSchema).max(12),
  bullets: z.array(z.string().trim().min(1).max(1000)).max(30),
  tags: chipArray(30),
  stack: chipArray(30),
  featured: z.boolean(),
  status: projectStatusSchema,
  order: orderSchema,
});
export type ProjectInput = z.infer<typeof projectInputSchema>;

export const stackCategorySchema = z.enum(['LANGUAGE', 'FRONTEND', 'BACKEND', 'DATA', 'CLOUD', 'DEVOPS']);
export const stackItemInputSchema = z.object({
  id: z.union([z.string().uuid(), z.literal('')]).optional(),
  name: shortText(80),
  category: stackCategorySchema,
  iconKey: shortText(80),
  proficiency: z.preprocess(
    (v) => (v === '' || v === null || v === undefined ? null : Number(v)),
    z.union([z.literal(null), z.coerce.number().int().min(0).max(100)]).optional()
  ),
  visible: z.boolean(),
  order: orderSchema,
});
export type StackItemInput = z.infer<typeof stackItemInputSchema>;

const dateStr = z
  .string()
  .trim()
  .regex(/^\d{4}-\d{2}-\d{2}$/, 'Use YYYY-MM-DD format');

export const experienceInputSchema = z.object({
  id: z.union([z.string().uuid(), z.literal('')]).optional(),
  company: shortText(160),
  role: shortText(160),
  periodStart: dateStr,
  periodEnd: z
    .union([z.literal(''), dateStr])
    .transform((v) => (v === '' ? null : v))
    .nullable()
    .optional()
    .or(z.literal(null)),
  current: z.boolean(),
  bullets: z.array(z.string().trim().min(1).max(1000)).max(30),
  bulletsFa: z.array(z.string().trim().min(1).max(1000)).max(30),
  order: orderSchema,
});
export type ExperienceInput = z.infer<typeof experienceInputSchema>;

export const testimonialInputSchema = z.object({
  id: z.union([z.string().uuid(), z.literal('')]).optional(),
  name: shortText(120),
  role: shortText(120),
  company: shortText(160),
  quote: z.string().trim().min(10, 'Quote must be at least 10 characters').max(4000),
  quoteFa: optionalText(4000),
  avatarKey: z
    .union([z.literal(''), z.string().trim().max(300)])
    .transform((v) => (v === '' ? null : v))
    .nullable()
    .optional()
    .or(z.literal(null)),
  rating: z.coerce.number().int().min(1).max(5),
  order: orderSchema,
});
export type TestimonialInput = z.infer<typeof testimonialInputSchema>;

export const capabilityInputSchema = z.object({
  id: z.union([z.string().uuid(), z.literal('')]).optional(),
  title: shortText(160),
  description: z.string().trim().min(10).max(4000),
  descriptionFa: optionalText(4000),
  visualKey: z.enum(['code', 'waveform', 'server', 'globe']),
  order: orderSchema,
});
export type CapabilityInput = z.infer<typeof capabilityInputSchema>;

export const faqInputSchema = z.object({
  id: z.union([z.string().uuid(), z.literal('')]).optional(),
  question: shortText(400),
  answer: z.string().trim().min(5).max(4000),
  answerFa: optionalText(4000),
  order: orderSchema,
});
export type FaqInput = z.infer<typeof faqInputSchema>;

export const socialLinkSchema = z.object({
  label: shortText(60),
  href: z
    .string()
    .trim()
    .max(500)
    .refine((v) => {
      try {
        const u = new URL(v);
        return ['http:', 'https:', 'mailto:', 'tel:'].includes(u.protocol);
      } catch {
        return false;
      }
    }, 'Must be a valid http(s)/mailto/tel URL'),
});

export const counterSchema = z.object({
  label: shortText(80),
  value: z.coerce.number().min(0).max(1_000_000_000),
  suffix: z
    .union([z.literal(''), z.string().trim().max(10)])
    .transform((v) => (v === '' ? undefined : v))
    .optional(),
  prefix: z
    .union([z.literal(''), z.string().trim().max(10)])
    .transform((v) => (v === '' ? undefined : v))
    .optional(),
  decimals: z.preprocess(
    (v) => (v === '' || v === null || v === undefined ? undefined : Number(v)),
    z.coerce.number().int().min(0).max(4).optional()
  ),
  sublabel: z
    .union([z.literal(''), z.string().trim().max(120)])
    .transform((v) => (v === '' ? undefined : v))
    .optional(),
});

export const siteSettingsInputSchema = z.object({
  ownerName: shortText(160),
  ownerNameFa: shortText(160),
  ownerTitle: shortText(160),
  monogram: z.string().trim().min(1, 'Monogram required').max(8),
  heroLabel: shortText(160),
  headlineStrong: shortText(240),
  headlineLight: shortText(240),
  heroSub: z.string().trim().min(10).max(2000),
  heroSubFa: optionalText(2000),
  available: z.boolean(),
  availabilityLabel: shortText(120),
  email: z.string().trim().email('Enter a valid email address').max(200),
  phone: z
    .union([z.literal(''), z.string().trim().max(40)])
    .transform((v) => (v === '' ? null : v))
    .nullable()
    .optional()
    .or(z.literal(null)),
  location: shortText(200),
  timezone: shortText(80),
  resumeFileKey: z
    .union([z.literal(''), z.string().trim().max(300)])
    .transform((v) => (v === '' ? null : v))
    .nullable()
    .optional()
    .or(z.literal(null)),
  videoUrl: z
    .union([z.literal(''), z.string().trim().max(500)])
    .transform((v) => (v === '' ? null : v))
    .nullable()
    .optional()
    .or(z.literal(null)),
  videoPosterKey: z
    .union([z.literal(''), z.string().trim().max(300)])
    .transform((v) => (v === '' ? null : v))
    .nullable()
    .optional()
    .or(z.literal(null)),
  ogImageKey: z
    .union([z.literal(''), z.string().trim().max(300)])
    .transform((v) => (v === '' ? null : v))
    .nullable()
    .optional()
    .or(z.literal(null)),
  socials: z.array(socialLinkSchema).max(12),
  counters: z.array(counterSchema).max(12),
  sectionNotesFa: z.object({
    work: z.string().max(2000).default(''),
    stack: z.string().max(2000).default(''),
    capabilities: z.string().max(2000).default(''),
    experience: z.string().max(2000).default(''),
    impact: z.string().max(2000).default(''),
    contact: z.string().max(2000).default(''),
    film: z.string().max(2000).default(''),
  }),
  seoTitle: shortText(180),
  seoDescription: z.string().trim().min(10).max(320),
  footerNote: shortText(300),
});
export type SiteSettingsInput = z.infer<typeof siteSettingsInputSchema>;

export const mediaAltInputSchema = z.object({
  id: z.string().uuid(),
  alt: z.string().trim().max(300).transform((v) => (v === '' ? null : v)).nullable(),
  altFa: z.string().trim().max(300).transform((v) => (v === '' ? null : v)).nullable(),
});

export const requestStatusSchema = z.enum(['NEW', 'READ', 'REPLIED', 'CLOSED']);

// Inbox state machine (Phase 5 §4.7): NEW→READ→REPLIED→CLOSED.
// REPLIED→READ allowed for re-work; CLOSED is terminal.
export const REQUEST_TRANSITIONS: Record<'NEW' | 'READ' | 'REPLIED' | 'CLOSED', Array<'NEW' | 'READ' | 'REPLIED' | 'CLOSED'>> = {
  NEW: ['READ'],
  READ: ['REPLIED', 'CLOSED'],
  REPLIED: ['READ', 'CLOSED'],
  CLOSED: [],
};

export function canTransition(from: string, to: string): boolean {
  const allowed = REQUEST_TRANSITIONS[from as keyof typeof REQUEST_TRANSITIONS];
  return !!allowed && (allowed as string[]).includes(to);
}

export const inboxTransitionSchema = z.object({
  id: z.string().uuid(),
  to: requestStatusSchema,
  note: z.string().trim().max(2000).optional(),
});

export const reorderSchema = z.object({
  id: z.string().uuid(),
  direction: z.enum(['up', 'down']),
});
