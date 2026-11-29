export const SOCIAL_CHANNEL_TYPES = [
  'github',
  'linkedin',
  'x',
  'telegram',
  'whatsapp',
  'instagram',
  'youtube',
  'discord',
  'gitlab',
  'email',
  'phone',
  'website',
] as const;

export type SocialChannelType = (typeof SOCIAL_CHANNEL_TYPES)[number];

export interface SocialChannelOption {
  key: SocialChannelType;
  label: string;
  placeholderHref: string;
  brandColor: string;
}

export const SOCIAL_CHANNEL_OPTIONS: SocialChannelOption[] = [
  { key: 'github', label: 'GitHub', placeholderHref: 'https://github.com/username', brandColor: '#FFFFFF' },
  { key: 'linkedin', label: 'LinkedIn', placeholderHref: 'https://linkedin.com/in/username', brandColor: '#0A66C2' },
  { key: 'x', label: 'X / Twitter', placeholderHref: 'https://x.com/username', brandColor: '#FFFFFF' },
  { key: 'telegram', label: 'Telegram', placeholderHref: 'https://t.me/username', brandColor: '#26A5E4' },
  { key: 'whatsapp', label: 'WhatsApp', placeholderHref: 'https://wa.me/989120000000', brandColor: '#25D366' },
  { key: 'instagram', label: 'Instagram', placeholderHref: 'https://instagram.com/username', brandColor: '#FF0069' },
  { key: 'youtube', label: 'YouTube', placeholderHref: 'https://youtube.com/@channel', brandColor: '#FF0000' },
  { key: 'discord', label: 'Discord', placeholderHref: 'https://discord.gg/invite', brandColor: '#5865F2' },
  { key: 'gitlab', label: 'GitLab', placeholderHref: 'https://gitlab.com/username', brandColor: '#FC6D26' },
  { key: 'email', label: 'Email', placeholderHref: 'mailto:miladalefbusiness@gmail.com', brandColor: '#D85A78' },
  { key: 'phone', label: 'Phone', placeholderHref: 'tel:+989120000000', brandColor: '#D85A78' },
  { key: 'website', label: 'Website', placeholderHref: 'https://yourdomain.com', brandColor: '#D85A78' },
];

export function inferSocialIconKey(label?: string | null, href?: string | null): SocialChannelType {
  const rawHref = (href || '').trim().toLowerCase();
  const rawLabel = (label || '').trim().toLowerCase();

  if (rawHref.startsWith('mailto:') || rawLabel.includes('mail')) return 'email';
  if (rawHref.startsWith('tel:') || rawLabel.includes('phone') || rawLabel.includes('call')) return 'phone';
  if (rawHref.includes('github.com') || rawLabel.includes('github')) return 'github';
  if (rawHref.includes('gitlab.com') || rawLabel.includes('gitlab')) return 'gitlab';
  if (rawHref.includes('linkedin.com') || rawLabel.includes('linkedin')) return 'linkedin';
  if (rawHref.includes('t.me') || rawHref.includes('telegram') || rawLabel.includes('telegram')) return 'telegram';
  if (rawHref.includes('wa.me') || rawHref.includes('whatsapp') || rawLabel.includes('whatsapp')) return 'whatsapp';
  if (rawHref.includes('instagram.com') || rawLabel.includes('instagram')) return 'instagram';
  if (rawHref.includes('youtube.com') || rawHref.includes('youtu.be') || rawLabel.includes('youtube')) return 'youtube';
  if (rawHref.includes('discord.') || rawLabel.includes('discord')) return 'discord';
  if (
    rawHref.includes('x.com') ||
    rawHref.includes('twitter.com') ||
    rawLabel.includes('twitter') ||
    rawLabel === 'x' ||
    rawLabel.includes('/ x')
  ) {
    return 'x';
  }
  return 'website';
}
