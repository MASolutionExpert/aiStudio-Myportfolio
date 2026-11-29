import { z } from 'zod';
import { isSafeHref } from '@/src/core/security';
import type { SocialLink } from './types';
import {
  SOCIAL_CHANNEL_TYPES,
  SOCIAL_CHANNEL_OPTIONS,
  inferSocialIconKey,
  type SocialChannelType,
  type SocialChannelOption,
} from './social-channel-options';

export {
  SOCIAL_CHANNEL_TYPES,
  SOCIAL_CHANNEL_OPTIONS,
  inferSocialIconKey,
  type SocialChannelType,
  type SocialChannelOption,
};

const VALID_TYPE_SET = new Set<string>(SOCIAL_CHANNEL_TYPES);

export const socialChannelSchema = z.object({
  label: z.string().trim().min(1, 'Channel label is required').max(60),
  iconKey: z.enum(SOCIAL_CHANNEL_TYPES),
  href: z
    .string()
    .trim()
    .min(1, 'Channel link is required')
    .max(400)
    .refine(isSafeHref, 'Channel link must use https://, http://, mailto:, tel:, or /'),
});

export const socialChannelsArraySchema = z.array(socialChannelSchema).max(20);

export function normalizeSocialLinks(raw: unknown, fallback: SocialLink[] = []): SocialLink[] {
  if (!Array.isArray(raw)) {
    return fallback;
  }

  const normalized: SocialLink[] = [];
  for (const item of raw) {
    if (!item || typeof item !== 'object') continue;
    const rec = item as Record<string, unknown>;
    const label = typeof rec.label === 'string' ? rec.label.trim() : '';
    const href = typeof rec.href === 'string' ? rec.href.trim() : '';
    const rawIcon = typeof rec.iconKey === 'string' ? rec.iconKey.trim().toLowerCase() : '';
    const iconKey: SocialChannelType = VALID_TYPE_SET.has(rawIcon)
      ? (rawIcon as SocialChannelType)
      : inferSocialIconKey(label, href);

    const parsed = socialChannelSchema.safeParse({
      label: label || SOCIAL_CHANNEL_OPTIONS.find((o) => o.key === iconKey)?.label || 'Link',
      iconKey,
      href,
    });
    if (parsed.success) {
      normalized.push(parsed.data);
    }
  }

  return normalized;
}
