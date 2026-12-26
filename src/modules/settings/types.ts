import type { AccentId } from './themes';
import type { ContactContent } from './contact';
import type { FooterContent } from './footer';
export interface SocialLink {
  label: string;
  href: string;
  iconKey?: string;
}

export interface MetricCounter {
  label: string;
  value: number;
  suffix?: string;
  prefix?: string;
  decimals?: number;
  sublabel?: string;
}

export interface SectionNotesFa {
  hero?: string;
  work?: string;
  stack?: string;
  capabilities?: string;
  experience?: string;
  film?: string;
  impact?: string;
  contact?: string;
  [key: string]: string | undefined;
}

export interface HomepageSectionConfig {
  key: 'hero' | 'work' | 'stack' | 'capabilities' | 'experience' | 'film' | 'impact' | 'cta';
  label: string;
  visible: boolean;
  order: number;
}

export interface SiteSettingsDTO {
  id: string;
  siteTitle: string;
  ownerName: string;
  ownerTitle: string;
  logoKey?: string | null;
  faviconKey?: string | null;
  heroLabel: string;
  headlineStrong: string;
  headlineLight: string;
  heroSub: string;
  heroSubFa: string;
  heroCtaLabel: string;
  heroCtaHref: string;
  heroPortraitKey?: string | null;
  experienceImageKey?: string | null;
  available: boolean;
  availabilityLabel: string;
  email: string;
  phone?: string | null;
  location: string;
  timezone: string;
  resumeFileKey?: string | null;
  videoUrl?: string | null;
  videoPosterKey?: string | null;
  socials: SocialLink[];
  counters: MetricCounter[];
  sectionNotesFa: SectionNotesFa;
  sectionConfig: HomepageSectionConfig[];
  seoTitle: string;
  seoDescription: string;
  ogImageKey?: string | null;
  footerNote: string;
  footer: FooterContent;
  contactPage: ContactContent;
  themeAccent: AccentId;
}
