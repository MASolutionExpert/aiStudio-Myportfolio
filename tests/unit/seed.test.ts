import { describe, it, expect } from 'vitest';
import {
  assertSafeEnvironment,
  SEED_PROJECTS,
  SEED_STACK_ITEMS,
  SEED_EXPERIENCES,
  SEED_TESTIMONIALS,
  SEED_CAPABILITIES,
  SEED_FAQS,
  SECTION_NOTES_FA,
} from '@/scripts/seed';
import { OWNER } from '@/src/core/config/owner';

describe('Seed Triple-Guard Security (Charter §27)', () => {
  it('strictly rejects execution when APP_ENV is production', () => {
    expect(() => assertSafeEnvironment('production', 'development')).toThrow(
      /\[SECURITY ERROR\] Seed execution strictly forbidden in production environment/
    );
  });

  it('strictly rejects execution when NODE_ENV is production', () => {
    expect(() => assertSafeEnvironment('development', 'production')).toThrow(
      /\[SECURITY ERROR\] Seed execution strictly forbidden in production environment/
    );
  });

  it('rejects execution on unwhitelisted environment strings', () => {
    expect(() => assertSafeEnvironment('custom_cloud_env', 'development')).toThrow(
      /\[SECURITY ERROR\] Seed execution rejected for unrecognized environment/
    );
  });

  it('permits execution in development, staging, and test environments', () => {
    expect(() => assertSafeEnvironment('development', 'development')).not.toThrow();
    expect(() => assertSafeEnvironment('staging', 'development')).not.toThrow();
    expect(() => assertSafeEnvironment('test', 'test')).not.toThrow();
  });
});

describe('Owner Constants & Placeholder Standards', () => {
  it('contains verified Owner identities and bi-script names', () => {
    expect(OWNER.name).toBe('Mohammadreza Alborzi');
    expect(OWNER.nameFa).toBe('محمدرضا البرزی');
    expect(OWNER.monogram).toBe('MA');
    expect(OWNER.title).toBe('Senior Full-Stack Engineer');
    expect(OWNER.titleFa).toBe('مهندس ارشد نرم‌افزار تمام‌استک');
    expect(OWNER.location).toBe('Tehran, Iran');
    expect(OWNER.timezone).toBe('Asia/Tehran');
  });

  it('flags contact channels and sensitive endpoints with REPLACE_ME placeholders', () => {
    expect(OWNER.phone).toContain('REPLACE_ME');
    const placeholders = OWNER.socials.filter((s) => s.isPlaceholder);
    expect(placeholders.length).toBeGreaterThan(0);
  });
});

describe('Bilingual Seed Content Invariants & Scrutiny Checks', () => {
  it('contains exactly 6 published, featured showcase projects with deterministic slugs', () => {
    expect(SEED_PROJECTS).toHaveLength(6);
    const slugs = new Set(SEED_PROJECTS.map((p) => p.slug));
    expect(slugs.size).toBe(6);

    for (const p of SEED_PROJECTS) {
      expect(p.status).toBe('PUBLISHED');
      expect(p.featured).toBe(true);
      expect(p.metrics).toHaveLength(3);
      expect(p.bullets.length).toBeGreaterThanOrEqual(3);
      expect(p.stack.length).toBeGreaterThanOrEqual(4);
      expect(p.summary.length).toBeGreaterThan(30);
      expect(p.summaryFa).toBeDefined();
      expect(p.summaryFa!.length).toBeGreaterThan(30);
    }
  });

  it('validates natural Persian copy and digits in Persian project summaries', () => {
    // Check that Persian digits or natural Persian phrasing exist across summaries
    const persianDigitsRegex = /[۰-۹]/;
    const hasPersianDigits = SEED_PROJECTS.some((p) => persianDigitsRegex.test(p.summaryFa || ''));
    expect(hasPersianDigits).toBe(true);

    // Verify key technical domains in Persian
    const joinedFa = SEED_PROJECTS.map((p) => p.summaryFa).join(' ');
    expect(joinedFa).toContain('دفترکل حسابداری');
    expect(joinedFa).toContain('کلیک‌هاوس');
    expect(joinedFa).toContain('تسویه‌حساب');
    expect(joinedFa).toContain('همگام‌سازی');
    expect(joinedFa).toContain('نوبت‌دهی');
    expect(joinedFa).toContain('بهینه‌سازی');
  });

  it('contains ~14 stack items covering all 6 primary technical categories', () => {
    expect(SEED_STACK_ITEMS.length).toBeGreaterThanOrEqual(14);
    const categories = new Set(SEED_STACK_ITEMS.map((s) => s.category));
    expect(categories.has('LANGUAGE')).toBe(true);
    expect(categories.has('FRONTEND')).toBe(true);
    expect(categories.has('BACKEND')).toBe(true);
    expect(categories.has('DATA')).toBe(true);
    expect(categories.has('CLOUD')).toBe(true);
    expect(categories.has('DEVOPS')).toBe(true);
  });

  it('places current position first in experiences array', () => {
    expect(SEED_EXPERIENCES).toHaveLength(3);
    expect(SEED_EXPERIENCES[0].current).toBe(true);
    expect(SEED_EXPERIENCES[0].periodEnd).toBeNull();
  });

  it('clearly marks fictional client endorsements with sample tags', () => {
    expect(SEED_TESTIMONIALS).toHaveLength(5);
    for (const t of SEED_TESTIMONIALS) {
      expect(t.company).toContain('[Sample Client]');
      expect(t.quoteFa).toBeDefined();
    }
  });

  it('includes 4 capabilities matching Phase 3 visuals and 6 bilingual FAQs', () => {
    expect(SEED_CAPABILITIES).toHaveLength(4);
    const visualKeys = SEED_CAPABILITIES.map((c) => c.visualKey);
    expect(visualKeys).toContain('code');
    expect(visualKeys).toContain('waveform');
    expect(visualKeys).toContain('server');
    expect(visualKeys).toContain('globe');

    expect(SEED_FAQS).toHaveLength(6);
    for (const f of SEED_FAQS) {
      expect(f.question).toBeDefined();
      expect(f.answer).toBeDefined();
      expect(f.answerFa).toBeDefined();
    }
  });

  it('has comprehensive Persian section notes for all main page anchors', () => {
    expect(SECTION_NOTES_FA.projects).toBeDefined();
    expect(SECTION_NOTES_FA.stack).toBeDefined();
    expect(SECTION_NOTES_FA.experience).toBeDefined();
    expect(SECTION_NOTES_FA.capabilities).toBeDefined();
    expect(SECTION_NOTES_FA.testimonials).toBeDefined();
    expect(SECTION_NOTES_FA.contact).toBeDefined();
  });
});
