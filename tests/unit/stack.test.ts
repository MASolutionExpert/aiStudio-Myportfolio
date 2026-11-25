import { describe, it, expect } from 'vitest';
import { DEFAULT_STACK_ITEMS } from '@/src/modules/content/repository';
import { resolveStackIcon, STACK_ICON_OPTIONS } from '@/src/modules/content/stack-icons';

describe('Modern Full-Stack Registry & Brand Logos', () => {
  it('resolves an official vector logo and dark-surface-safe hex color for every default stack item', () => {
    expect(DEFAULT_STACK_ITEMS.length).toBeGreaterThanOrEqual(16);

    const names = DEFAULT_STACK_ITEMS.map((item) => item.name);
    expect(names).not.toContain('SQLite WAL');
    expect(names).toContain('Next.js');
    expect(names).toContain('PostgreSQL');
    expect(names).toContain('Go');
    expect(names).toContain('Rust');

    for (const item of DEFAULT_STACK_ITEMS) {
      const icon = resolveStackIcon(item.iconKey);
      expect(icon, `Missing icon for ${item.name} (${item.iconKey})`).not.toBeNull();
      expect(icon!.path.length).toBeGreaterThan(20);
      expect(icon!.color).toMatch(/^#[0-9A-Fa-f]{6}$/);
      // Dark monochrome brand logos must automatically shift to Bone (#EDEAE6) for contrast
      expect(icon!.color.toLowerCase()).not.toBe('#000000');
    }
  });

  it('exposes curated icon options for Admin CMS selector and handles unknown keys safely', () => {
    expect(STACK_ICON_OPTIONS.length).toBeGreaterThanOrEqual(20);
    expect(resolveStackIcon('  TypeScript  ')?.key).toBe('typescript');
    expect(resolveStackIcon('non-existent-icon')).toBeNull();
  });
});
