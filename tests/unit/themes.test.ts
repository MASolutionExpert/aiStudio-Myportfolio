import fs from 'node:fs';
import path from 'node:path';
import { describe, expect, it } from 'vitest';
import { ACCENT_THEMES, getAccent } from '@/src/modules/settings/themes';

const css = fs.readFileSync(path.resolve(__dirname, '../../app/globals.css'), 'utf8');

describe('accent themes', () => {
  it('has a matching palette in the stylesheet for every offered accent', () => {
    for (const theme of ACCENT_THEMES.slice(1)) {
      expect(css).toContain(`html[data-accent='${theme.id}'] {\n  --accent: ${theme.color};`);
    }
  });

  it('falls back to cherry for unknown values', () => {
    expect(getAccent('nope').id).toBe('cherry');
  });
});
