import { describe, it, expect } from 'vitest';
import {
  SOCIAL_CHANNEL_TYPES,
  socialChannelsArraySchema,
  normalizeSocialLinks,
  inferSocialIconKey,
} from '@/src/modules/settings/social-channels';

describe('Network Channels Validation & Normalization', () => {
  it('accepts all supported channel types with https, http, mailto, tel, and relative links', () => {
    const sample = [
      { label: 'GitHub', iconKey: 'github', href: 'https://github.com/MASolutionExpert' },
      { label: 'LinkedIn', iconKey: 'linkedin', href: 'https://linkedin.com/in/alborzi' },
      { label: 'X / Twitter', iconKey: 'x', href: 'https://x.com/alborzi' },
      { label: 'Telegram', iconKey: 'telegram', href: 'https://t.me/alborzi' },
      { label: 'WhatsApp', iconKey: 'whatsapp', href: 'https://wa.me/989120000000' },
      { label: 'Instagram', iconKey: 'instagram', href: 'https://instagram.com/alborzi' },
      { label: 'YouTube', iconKey: 'youtube', href: 'https://youtube.com/@alborzi' },
      { label: 'Discord', iconKey: 'discord', href: 'https://discord.gg/example' },
      { label: 'GitLab', iconKey: 'gitlab', href: 'https://gitlab.com/alborzi' },
      { label: 'Direct Email', iconKey: 'email', href: 'mailto:miladalefbusiness@gmail.com' },
      { label: 'Call Studio', iconKey: 'phone', href: 'tel:+989120000000' },
      { label: 'Booking', iconKey: 'website', href: '/contact' },
    ];

    expect(sample.length).toBe(SOCIAL_CHANNEL_TYPES.length);
    const parsed = socialChannelsArraySchema.safeParse(sample);
    expect(parsed.success).toBe(true);
  });

  it('rejects unsafe XSS protocols (javascript:, data:, protocol-relative //) and invalid icon keys', () => {
    const xssPayload = [
      { label: 'Bad JS', iconKey: 'website', href: 'javascript:alert(1)' },
    ];
    expect(socialChannelsArraySchema.safeParse(xssPayload).success).toBe(false);

    const dataPayload = [
      { label: 'Bad Data', iconKey: 'website', href: 'data:text/html,<script>alert(1)</script>' },
    ];
    expect(socialChannelsArraySchema.safeParse(dataPayload).success).toBe(false);

    const protocolRelative = [
      { label: 'Proto Rel', iconKey: 'website', href: '//evil.example.com' },
    ];
    expect(socialChannelsArraySchema.safeParse(protocolRelative).success).toBe(false);

    const invalidType = [
      { label: 'Unknown', iconKey: 'myspace', href: 'https://example.com' },
    ];
    expect(socialChannelsArraySchema.safeParse(invalidType).success).toBe(false);
  });

  it('infers icon keys accurately for legacy records without iconKey and filters malformed items', () => {
    expect(inferSocialIconKey('Telegram', 'https://t.me/mychannel')).toBe('telegram');
    expect(inferSocialIconKey('Contact', 'mailto:test@example.com')).toBe('email');
    expect(inferSocialIconKey('Call', 'tel:+989121112233')).toBe('phone');
    expect(inferSocialIconKey('My X', 'https://x.com/dev')).toBe('x');

    const normalized = normalizeSocialLinks([
      { label: 'GitHub', href: 'https://github.com/MASolutionExpert' },
      { label: 'Email', href: 'mailto:miladalefbusiness@gmail.com' },
      { label: 'XSS', href: 'javascript:alert(1)' },
      { label: '', href: 'https://t.me/test_user' },
    ]);

    expect(normalized).toEqual([
      { label: 'GitHub', iconKey: 'github', href: 'https://github.com/MASolutionExpert' },
      { label: 'Email', iconKey: 'email', href: 'mailto:miladalefbusiness@gmail.com' },
      { label: 'Telegram', iconKey: 'telegram', href: 'https://t.me/test_user' },
    ]);
  });
});
