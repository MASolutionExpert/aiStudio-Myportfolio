import { z } from 'zod';

const text = (max: number) => z.string().trim().max(max);

/** Every editable piece of the public footer. An empty value hides that piece. */
export const footerSchema = z.object({
  sectionLabel: text(60),
  headingStart: text(80),
  headingAccent: text(60),
  headingEnd: text(80),
  ctaLabel: text(60),
  ctaHref: text(300).regex(/^$|^(\/(?!\/)|https:\/\/|mailto:|tel:)/, 'Footer button link must start with /, https://, mailto: or tel:'),
  locationTitle: text(60),
  locationLabel: text(60),
  channelsTitle: text(60),
  copyright: text(240),
});

export type FooterContent = z.infer<typeof footerSchema>;

export const DEFAULT_FOOTER: FooterContent = {
  sectionLabel: 'GET IN TOUCH',
  headingStart: 'Ready to engineer',
  headingAccent: 'scalable systems',
  headingEnd: 'together?',
  ctaLabel: 'Initiate Consultation',
  ctaHref: '/contact',
  locationTitle: 'LOCATION & LOCAL TIME',
  locationLabel: 'Tehran, IR',
  channelsTitle: 'NETWORK CHANNELS',
  copyright: '© {year} Mohammadreza Alborzi (محمدرضا البرزی). All rights reserved.',
};

/** Stored JSON merged over the defaults; anything invalid falls back to them. */
export function parseFooter(raw: string | null | undefined): FooterContent {
  try {
    const merged = footerSchema.safeParse({ ...DEFAULT_FOOTER, ...JSON.parse(raw || '{}') });
    return merged.success ? merged.data : DEFAULT_FOOTER;
  } catch {
    return DEFAULT_FOOTER;
  }
}
