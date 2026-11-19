export interface PageDTO {
  id: string;
  slug: string;
  title: string;
  subtitle?: string | null;
  content: string;
  contentFa?: string | null;
  excerpt?: string | null;
  featuredImageKey?: string | null;
  seoTitle?: string | null;
  seoDescription?: string | null;
  status: 'DRAFT' | 'PUBLISHED';
  visible: boolean;
  order: number;
  publishedAt?: string | null;
  updatedAt: string;
}
