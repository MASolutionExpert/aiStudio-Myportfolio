import { prisma, ensureSqlitePragmas } from '@/src/core/db';
import { cacheService } from '@/src/core/cache';
import { logger, warnDbFallback } from '@/src/core/logging';
import { getPublicMediaUrl } from '@/src/core/storage/media-url';
import { PageDTO } from './types';

function mapPageRow(row: {
  id: string;
  slug: string;
  title: string;
  subtitle: string | null;
  content: string;
  contentFa: string | null;
  excerpt: string | null;
  featuredImageKey: string | null;
  seoTitle: string | null;
  seoDescription: string | null;
  status: string;
  visible: boolean;
  order: number;
  publishedAt: Date | null;
  updatedAt: Date;
}): PageDTO {
  return {
    id: row.id,
    slug: row.slug,
    title: row.title,
    subtitle: row.subtitle,
    content: row.content,
    contentFa: row.contentFa,
    excerpt: row.excerpt,
    featuredImageKey: row.featuredImageKey ? getPublicMediaUrl(row.featuredImageKey) : null,
    seoTitle: row.seoTitle,
    seoDescription: row.seoDescription,
    status: row.status === 'PUBLISHED' ? 'PUBLISHED' : 'DRAFT',
    visible: row.visible,
    order: row.order,
    publishedAt: row.publishedAt ? row.publishedAt.toISOString() : null,
    updatedAt: row.updatedAt.toISOString(),
  };
}

export async function getPublishedPages(): Promise<PageDTO[]> {
  return cacheService.getOrSet('pages', 'published-all', async () => {
    try {
      await ensureSqlitePragmas();
      const rows = await prisma.page.findMany({
        where: { status: 'PUBLISHED', visible: true },
        orderBy: [{ order: 'asc' }, { createdAt: 'desc' }],
      });
      return rows.map(mapPageRow);
    } catch (error) {
      warnDbFallback('pages', error);
      return [];
    }
  });
}

export async function getPublishedPageBySlug(slug: string): Promise<PageDTO | null> {
  return cacheService.getOrSet('pages', `slug:${slug}`, async () => {
    try {
      await ensureSqlitePragmas();
      const row = await prisma.page.findFirst({
        where: { slug, status: 'PUBLISHED', visible: true },
      });
      return row ? mapPageRow(row) : null;
    } catch (error) {
      warnDbFallback('pages', error);
      return null;
    }
  });
}
