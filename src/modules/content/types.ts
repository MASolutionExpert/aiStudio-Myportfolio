export type StackCategory = 'LANGUAGE' | 'FRONTEND' | 'BACKEND' | 'DATA' | 'CLOUD' | 'DEVOPS';

export interface StackItemDTO {
  id: string;
  name: string;
  category: StackCategory;
  iconKey: string;
  proficiency?: number | null;
  order: number;
  visible: boolean;
}

export interface CapabilityDTO {
  id: string;
  title: string;
  description: string;
  descriptionFa?: string | null;
  visualKey: string; // 'code' | 'waveform' | 'server' | 'globe'
  order: number;
}

export interface ExperienceDTO {
  id: string;
  company: string;
  role: string;
  periodStart: string;
  periodEnd?: string | null;
  current: boolean;
  bullets: string[];
  bulletsFa?: string[];
  order: number;
}

export interface TestimonialDTO {
  id: string;
  name: string;
  role: string;
  company: string;
  quote: string;
  quoteFa?: string | null;
  avatarKey?: string | null;
  rating: number;
  order: number;
}

export interface FaqDTO {
  id: string;
  question: string;
  answer: string;
  answerFa?: string | null;
  order: number;
}

