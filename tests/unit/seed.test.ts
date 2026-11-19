import { describe, it, expect } from 'vitest';
import { DEFAULT_PROJECTS } from '@/src/modules/projects/repository';
import {
  DEFAULT_STACK_ITEMS,
  DEFAULT_CAPABILITIES,
  DEFAULT_EXPERIENCES,
  DEFAULT_TESTIMONIALS,
  DEFAULT_FAQS,
} from '@/src/modules/content/repository';
import { DEFAULT_SITE_SETTINGS } from '@/src/modules/settings/repository';
import { OWNER } from '@/src/core/config/owner';

describe('Portfolio Content & Bilingual Seed Invariants', () => {
  it('preserves verified Owner identity and bi-script names', () => {
    expect(OWNER.name).toBe('Mohammadreza Alborzi');
    expect(OWNER.nameFa).toBe('محمدرضا البرزی');
    expect(OWNER.monogram).toBe('MA');
  });

  it('provides 6 published featured projects with deterministic slugs and Persian summaries', () => {
    expect(DEFAULT_PROJECTS).toHaveLength(6);
    const slugs = new Set(DEFAULT_PROJECTS.map((p) => p.slug));
    expect(slugs.size).toBe(6);

    for (const p of DEFAULT_PROJECTS) {
      expect(p.status).toBe('PUBLISHED');
      expect(p.featured).toBe(true);
      expect(p.metrics.length).toBe(3);
      expect(p.summaryFa && p.summaryFa.length > 20).toBe(true);
    }
  });

  it('includes complete stack, capability, experience, testimonial, FAQ, and settings defaults', () => {
    expect(DEFAULT_STACK_ITEMS.length).toBeGreaterThanOrEqual(14);
    expect(DEFAULT_CAPABILITIES).toHaveLength(4);
    expect(DEFAULT_EXPERIENCES).toHaveLength(3);
    expect(DEFAULT_EXPERIENCES[0].current).toBe(true);
    expect(DEFAULT_TESTIMONIALS).toHaveLength(5);
    expect(DEFAULT_FAQS).toHaveLength(6);
    expect(DEFAULT_SITE_SETTINGS.sectionConfig.length).toBe(8);
  });
});
