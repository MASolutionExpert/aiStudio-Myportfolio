import { prisma, ensureSqlitePragmas } from '@/src/core/db';
import { cacheService } from '@/src/core/cache';
import { logger, warnDbFallback } from '@/src/core/logging';
import { NavigationItemDTO, NavigationLocation } from './types';

export const HOMEPAGE_SECTION_IDS = [
  'projects',
  'stack',
  'solutions',
  'experience',
  'philosophy',
  'impact',
  'consultation',
] as const;

const LEGACY_ANCHOR_MAP: Record<string, string> = {
  '#work': '/#projects',
  '/#work': '/#projects',
  '#projects': '/#projects',
  '#stack': '/#stack',
  '#capabilities': '/#solutions',
  '/#capabilities': '/#solutions',
  '#solutions': '/#solutions',
  '#experience': '/#experience',
  '#philosophy': '/#philosophy',
  '#film': '/#philosophy',
  '/#film': '/#philosophy',
  '#impact': '/#impact',
  '#consultation': '/#consultation',
};

export function normalizeNavigationHref(rawHref: string): string {
  const trimmed = rawHref.trim();
  if (!trimmed) return '/';
  const lower = trimmed.toLowerCase();
  if (LEGACY_ANCHOR_MAP[lower]) {
    return LEGACY_ANCHOR_MAP[lower];
  }
  return trimmed;
}

export const DEFAULT_HEADER_NAV: NavigationItemDTO[] = [
  { id: 'nav-h-1', location: 'HEADER', label: 'Work', href: '/#projects', order: 1, visible: true, isExternal: false },
  { id: 'nav-h-2', location: 'HEADER', label: 'Stack', href: '/#stack', order: 2, visible: true, isExternal: false },
  { id: 'nav-h-3', location: 'HEADER', label: 'Capabilities', href: '/#solutions', order: 3, visible: true, isExternal: false },
  { id: 'nav-h-4', location: 'HEADER', label: 'Experience', href: '/#experience', order: 4, visible: true, isExternal: false },
  { id: 'nav-h-5', location: 'HEADER', label: 'Impact', href: '/#impact', order: 5, visible: true, isExternal: false },
  { id: 'nav-h-6', location: 'HEADER', label: 'Contact', href: '/contact', order: 6, visible: true, isExternal: false },
];

export const DEFAULT_FOOTER_NAV: NavigationItemDTO[] = [
  { id: 'nav-f-1', location: 'FOOTER', label: 'Selected Work', href: '/#projects', order: 1, visible: true, isExternal: false },
  { id: 'nav-f-2', location: 'FOOTER', label: 'Tech Stack', href: '/#stack', order: 2, visible: true, isExternal: false },
  { id: 'nav-f-3', location: 'FOOTER', label: 'Capabilities', href: '/#solutions', order: 3, visible: true, isExternal: false },
  { id: 'nav-f-4', location: 'FOOTER', label: 'Experience', href: '/#experience', order: 4, visible: true, isExternal: false },
  { id: 'nav-f-5', location: 'FOOTER', label: 'Impact', href: '/#impact', order: 5, visible: true, isExternal: false },
  { id: 'nav-f-6', location: 'FOOTER', label: 'Book Consultation', href: '/contact', order: 6, visible: true, isExternal: false },
];

export async function getNavigationItems(
  location: NavigationLocation
): Promise<NavigationItemDTO[]> {
  return cacheService.getOrSet('navigation', location.toLowerCase(), async () => {
    try {
      await ensureSqlitePragmas();
      const rows = await prisma.navigationItem.findMany({
        where: { location, visible: true },
        orderBy: { order: 'asc' },
      });

      if (!rows || rows.length === 0) {
        logger.warn('Repository read returned no rows; serving fallback defaults', {
          metadata: { source: 'navigation', location, reason: 'empty-result' },
        });
        return location === 'HEADER' ? DEFAULT_HEADER_NAV : DEFAULT_FOOTER_NAV;
      }

      const byId = new Map<string, NavigationItemDTO>();
      const roots: NavigationItemDTO[] = [];

      for (const r of rows) {
        byId.set(r.id, {
          id: r.id,
          location: r.location === 'FOOTER' ? 'FOOTER' : 'HEADER',
          parentId: r.parentId,
          label: r.label,
          href: normalizeNavigationHref(r.href),
          order: r.order,
          visible: r.visible,
          isExternal: r.isExternal,
          children: [],
        });
      }

      for (const item of byId.values()) {
        if (item.parentId && byId.has(item.parentId)) {
          byId.get(item.parentId)!.children!.push(item);
        } else {
          roots.push(item);
        }
      }

      return roots;
    } catch (error) {
      warnDbFallback('navigation', error);
      return location === 'HEADER' ? DEFAULT_HEADER_NAV : DEFAULT_FOOTER_NAV;
    }
  });
}
