import type { MetadataRoute } from 'next';
import { getPublishedPages } from '@/src/modules/pages/repository';

export default async function sitemap(): Promise<MetadataRoute.Sitemap> {
  const appUrl = process.env.APP_URL || 'https://alborzi.dev';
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
