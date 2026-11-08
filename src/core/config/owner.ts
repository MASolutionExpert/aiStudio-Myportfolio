/**
 * Canonical Owner Configuration & Identity Constants
 * Governed by MASTER CONTEXT v2 & AI_PROJECT_CHARTER.md
 *
 * Contact endpoints marked with REPLACE_ME are intended for the Owner
 * to replace with production credentials either via the Admin CMS (/admin/settings)
 * or environment variables.
 */

export interface OwnerSocial {
  platform: 'github' | 'linkedin' | 'twitter' | 'telegram';
  label: string;
  url: string;
  handle: string;
  isPlaceholder: boolean;
}

export interface OwnerConfig {
  name: string;
  nameFa: string;
  monogram: string;
  title: string;
  titleFa: string;
  role: string;
  location: string;
  locationFa: string;
  timezone: string;
  email: string;
  phone: string;
  availability: {
    available: boolean;
    labelEn: string;
    labelFa: string;
  };
  socials: OwnerSocial[];
  counters: {
    years: number;
    projects: string;
    clients: number;
    uptime: number;
  };
}

export const OWNER: OwnerConfig = {
  name: 'Mohammadreza Alborzi',
  nameFa: 'محمدرضا البرزی',
  monogram: 'MA',
  title: 'Senior Full-Stack Engineer',
  titleFa: 'مهندس ارشد نرم‌افزار تمام‌استک',
  role: 'Senior Full-Stack & Distributed Systems Architect',
  location: 'Tehran, Iran',
  locationFa: 'تهران، ایران (امکان همکاری ریموت و حضوری)',
  timezone: 'Asia/Tehran',
  email: 'miladalefbusiness@gmail.com', // Active primary contact placeholder
  phone: 'REPLACE_ME_+989120000000',
  availability: {
    available: true,
    labelEn: 'Available for Select Contracts & Technical Advisory',
    labelFa: 'آماده همکاری در پروژه‌های منتخب و مشاوره معماری',
  },
  socials: [
    {
      platform: 'github',
      label: 'GitHub',
      url: 'https://github.com/mohammadreza-alborzi', // REPLACE_ME_IF_DIFFERENT
      handle: '@mohammadreza-alborzi',
      isPlaceholder: true,
    },
    {
      platform: 'linkedin',
      label: 'LinkedIn',
      url: 'https://linkedin.com/in/mohammadreza-alborzi', // REPLACE_ME_IF_DIFFERENT
      handle: 'mohammadreza-alborzi',
      isPlaceholder: true,
    },
    {
      platform: 'twitter',
      label: 'X (Twitter)',
      url: 'https://x.com/mralborzi', // REPLACE_ME_IF_DIFFERENT
      handle: '@mralborzi',
      isPlaceholder: true,
    },
    {
      platform: 'telegram',
      label: 'Telegram',
      url: 'https://t.me/REPLACE_ME_TELEGRAM_HANDLE',
      handle: '@REPLACE_ME',
      isPlaceholder: true,
    },
  ],
  counters: {
    years: 8,
    projects: '40+',
    clients: 20,
    uptime: 99.9,
  },
};
