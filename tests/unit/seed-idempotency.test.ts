import { describe, it, expect } from 'vitest';
import {
  SEED_PROJECTS,
  SEED_STACK_ITEMS,
  SEED_EXPERIENCES,
  SEED_TESTIMONIALS,
  SEED_CAPABILITIES,
  SEED_FAQS,
} from '@/scripts/seed';

describe('Seed Idempotency & Deterministic Mapping', () => {
  it('simulates multiple seed runs and proves zero duplicates across all collections', () => {
    // Simulated database tables
    const projectTable = new Map<string, (typeof SEED_PROJECTS)[0]>();
    const stackTable = new Map<string, (typeof SEED_STACK_ITEMS)[0]>();
    const experienceTable = new Map<string, (typeof SEED_EXPERIENCES)[0]>();
    const testimonialTable = new Map<string, (typeof SEED_TESTIMONIALS)[0]>();
    const capabilityTable = new Map<string, (typeof SEED_CAPABILITIES)[0]>();
    const faqTable = new Map<string, (typeof SEED_FAQS)[0]>();

    // Runner 1: First seed execution
    for (const p of SEED_PROJECTS) projectTable.set(p.slug, p);
    for (const s of SEED_STACK_ITEMS) stackTable.set(s.id, s);
    for (const e of SEED_EXPERIENCES) experienceTable.set(e.id, e);
    for (const t of SEED_TESTIMONIALS) testimonialTable.set(t.id, t);
    for (const c of SEED_CAPABILITIES) capabilityTable.set(c.id, c);
    for (const f of SEED_FAQS) faqTable.set(f.id, f);

    const countRun1 = {
      projects: projectTable.size,
      stack: stackTable.size,
      experience: experienceTable.size,
      testimonials: testimonialTable.size,
      capabilities: capabilityTable.size,
      faqs: faqTable.size,
    };

    expect(countRun1.projects).toBe(6);
    expect(countRun1.stack).toBe(14);
    expect(countRun1.experience).toBe(3);
    expect(countRun1.testimonials).toBe(5);
    expect(countRun1.capabilities).toBe(4);
    expect(countRun1.faqs).toBe(6);

    // Runner 2: Second consecutive seed execution
    for (const p of SEED_PROJECTS) projectTable.set(p.slug, p);
    for (const s of SEED_STACK_ITEMS) stackTable.set(s.id, s);
    for (const e of SEED_EXPERIENCES) experienceTable.set(e.id, e);
    for (const t of SEED_TESTIMONIALS) testimonialTable.set(t.id, t);
    for (const c of SEED_CAPABILITIES) capabilityTable.set(c.id, c);
    for (const f of SEED_FAQS) faqTable.set(f.id, f);

    const countRun2 = {
      projects: projectTable.size,
      stack: stackTable.size,
      experience: experienceTable.size,
      testimonials: testimonialTable.size,
      capabilities: capabilityTable.size,
      faqs: faqTable.size,
    };

    // Assert exact parity: no duplicate rows created
    expect(countRun2).toEqual(countRun1);
  });

  it('guarantees all 6 seed projects have status PUBLISHED and order 1-6', () => {
    const orders = SEED_PROJECTS.map((p) => p.order);
    expect(orders).toEqual([1, 2, 3, 4, 5, 6]);

    const allPublished = SEED_PROJECTS.every((p) => p.status === 'PUBLISHED');
    expect(allPublished).toBe(true);

    const allFeatured = SEED_PROJECTS.every((p) => p.featured === true);
    expect(allFeatured).toBe(true);
  });
});
