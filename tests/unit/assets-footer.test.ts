import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';
import { describe, expect, it } from 'vitest';
import { DEFAULT_FOOTER, footerSchema, parseFooter } from '../../src/modules/settings/footer';

describe('bundled SVG artwork', () => {
  const dir = join(process.cwd(), 'public/assets/placeholders');
  it.each(readdirSync(dir).filter((f) => f.endsWith('.svg')))('%s has no raw "<" in text', (file) => {
    // A "<" that does not open a tag makes the XML invalid and the browser shows a broken image.
    expect(readFileSync(join(dir, file), 'utf8')).not.toMatch(/<(?![A-Za-z/!?])/);
  });
});

describe('footer content', () => {
  it('merges stored values over the defaults', () => {
    expect(parseFooter('{"ctaLabel":"Hello"}')).toEqual({ ...DEFAULT_FOOTER, ctaLabel: 'Hello' });
    expect(parseFooter('not json')).toEqual(DEFAULT_FOOTER);
  });
  it('rejects unsafe button links', () => {
    for (const ctaHref of ['javascript:alert(1)', '//evil.example']) {
      expect(footerSchema.safeParse({ ...DEFAULT_FOOTER, ctaHref }).success).toBe(false);
    }
  });
});
