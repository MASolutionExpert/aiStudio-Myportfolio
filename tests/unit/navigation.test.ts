import { describe, it, expect } from 'vitest';
import {
  DEFAULT_HEADER_NAV,
  DEFAULT_FOOTER_NAV,
  HOMEPAGE_SECTION_IDS,
  normalizeNavigationHref,
} from '@/src/modules/navigation/repository';

describe('Navigation Canonical Anchors & Normalization', () => {
  it('maps every default header and footer anchor to a real homepage section ID', () => {
    const validIds = new Set<string>(HOMEPAGE_SECTION_IDS);

    for (const item of [...DEFAULT_HEADER_NAV, ...DEFAULT_FOOTER_NAV]) {
      if (item.href.includes('#')) {
        const hashId = item.href.split('#')[1];
        expect(validIds.has(hashId)).toBe(true);
        expect(item.href.startsWith('/#')).toBe(true);
      } else {
        expect(item.href.startsWith('/')).toBe(true);
      }
    }
  });

  it('repairs legacy broken anchors to canonical homepage section IDs', () => {
    expect(normalizeNavigationHref('/#work')).toBe('/#projects');
    expect(normalizeNavigationHref('#work')).toBe('/#projects');
    expect(normalizeNavigationHref('/#capabilities')).toBe('/#solutions');
    expect(normalizeNavigationHref('#capabilities')).toBe('/#solutions');
    expect(normalizeNavigationHref('#stack')).toBe('/#stack');
    expect(normalizeNavigationHref('/#film')).toBe('/#philosophy');
    expect(normalizeNavigationHref('/contact')).toBe('/contact');
    expect(normalizeNavigationHref('https://github.com')).toBe('https://github.com');
  });
});
