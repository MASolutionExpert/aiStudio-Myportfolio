import { describe, it, expect } from 'vitest';
import { fetchCaseStudyBySlug } from '@/src/modules/projects/actions';

describe('fetchCaseStudyBySlug server action', () => {
  it('successfully fetches published case study for a valid slug', async () => {
    const result = await fetchCaseStudyBySlug('fintech-ledger-api');
    expect(result.success).toBe(true);
    expect(result.data).toBeDefined();
    expect(result.data?.slug).toBe('fintech-ledger-api');
    expect(result.data?.title).toBe('Fintech Ledger API');
    expect(result.data?.metrics).toHaveLength(3);
  });

  it('rejects invalid slug with spaces or illegal characters', async () => {
    const result = await fetchCaseStudyBySlug('invalid slug with spaces!');
    expect(result.success).toBe(false);
    expect(result.error).toContain('Invalid project identifier');
  });

  it('rejects path traversal attempts in slug', async () => {
    const result = await fetchCaseStudyBySlug('../../../etc/passwd');
    expect(result.success).toBe(false);
    expect(result.error).toContain('Invalid project identifier');
  });

  it('returns not found for non-existent slug', async () => {
    const result = await fetchCaseStudyBySlug('unknown-project-does-not-exist');
    expect(result.success).toBe(false);
    expect(result.error).toContain('Case study not found');
  });
});
