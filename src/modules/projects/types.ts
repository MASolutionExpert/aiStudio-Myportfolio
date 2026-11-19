export interface ProjectMetric {
  label: string;
  value: string;
}

export interface ProjectDTO {
  id: string;
  slug: string;
  title: string;
  category?: string;
  tagline: string;
  summary: string;
  summaryFa?: string | null;
  role: string;
  year: number;
  coverKey: string;
  videoKey?: string | null;
  gallery: string[];
  repoUrl?: string | null;
  liveUrl?: string | null;
  metrics: ProjectMetric[];
  bullets: string[];
  tags: string[];
  stack: string[];
  featured: boolean;
  order: number;
  status?: 'DRAFT' | 'PUBLISHED' | 'ARCHIVED';
}
