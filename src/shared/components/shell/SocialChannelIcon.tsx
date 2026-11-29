import React from 'react';
import {
  siGithub,
  siX,
  siTelegram,
  siWhatsapp,
  siInstagram,
  siYoutube,
  siDiscord,
  siGitlab,
} from 'simple-icons';
import { Linkedin, Mail, Phone, Globe } from 'lucide-react';
import { inferSocialIconKey, type SocialChannelType } from '@/src/modules/settings/social-channel-options';

interface SimpleBrandIcon {
  path: string;
}

const BRAND_ICON_MAP: Partial<Record<SocialChannelType, SimpleBrandIcon>> = {
  github: siGithub,
  x: siX,
  telegram: siTelegram,
  whatsapp: siWhatsapp,
  instagram: siInstagram,
  youtube: siYoutube,
  discord: siDiscord,
  gitlab: siGitlab,
};

interface SocialChannelIconProps {
  iconKey?: string | null;
  label?: string | null;
  href?: string | null;
  className?: string;
}

export function SocialChannelIcon({
  iconKey,
  label,
  href,
  className = 'h-4 w-4 shrink-0',
}: SocialChannelIconProps) {
  const resolvedKey = (
    iconKey ? iconKey.trim().toLowerCase() : inferSocialIconKey(label, href)
  ) as SocialChannelType;

  const brand = BRAND_ICON_MAP[resolvedKey];
  if (brand) {
    return (
      <svg
        role="img"
        viewBox="0 0 24 24"
        fill="currentColor"
        aria-hidden="true"
        className={className}
      >
        <path d={brand.path} />
      </svg>
    );
  }

  switch (resolvedKey) {
    case 'linkedin':
      return <Linkedin className={className} aria-hidden="true" />;
    case 'email':
      return <Mail className={className} aria-hidden="true" />;
    case 'phone':
      return <Phone className={className} aria-hidden="true" />;
    default:
      return <Globe className={className} aria-hidden="true" />;
  }
}
