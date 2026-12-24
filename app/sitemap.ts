import type { MetadataRoute } from 'next';
import { getPublishedPages } from '@/src/modules/pages/repository';
import { env } from '@/src/core/config';

export const dynamic = 'force-dynamic';

export default async function sitemap(): Promise<MetadataRoute.Sitemap> {
  // Never hardcode a production domain as fallback — use the configured APP_URL
  // (defaults to http://localhost:3000 outside production).
  const appUrl = env.APP_URL.replace(/\/+$/, '');
  const lastModified = new Date();
  const pages = await getPublishedPages();

  const staticRoutes: MetadataRoute.Sitemap = [
    {
      url: `${appUrl}`,
      lastModified,
      changeFrequency: 'weekly',
      priority: 1.0,
    },
    {
      url: `${appUrl}/contact`,
      lastModified,
      changeFrequency: 'monthly',
      priority: 0.8,
    },
  ];

  const dynamicPageRoutes: MetadataRoute.Sitemap = pages.map((page) => ({
    url: `${appUrl}/${page.slug}`,
    lastModified: new Date(page.updatedAt),
    changeFrequency: 'monthly',
    priority: 0.7,
  }));

  return [...staticRoutes, ...dynamicPageRoutes];
}
