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

export interface SiteSettingsDTO {
  id: string;
  ownerName: string;
  ownerTitle: string;
  heroLabel: string;
  headlineStrong: string;
  headlineLight: string;
  heroSub: string;
  heroSubFa: string;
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
  seoTitle: string;
  seoDescription: string;
  footerNote: string;
}
