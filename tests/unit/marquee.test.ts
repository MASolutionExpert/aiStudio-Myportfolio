import { describe, it, expect } from 'vitest';
import { createMarqueeTracks } from '@/src/shared/motion/marqueeUtils';

describe('Marquee Primitive', () => {
  it('duplicates its track to create a seamless infinite loop', () => {
    const items = ['Next.js 15', 'TypeScript', 'PostgreSQL 16'];
    const [track1, track2] = createMarqueeTracks(items);

    expect(track1).toEqual(items);
    expect(track2).toEqual(items);
    expect(track1.length).toBe(3);
    expect(track2.length).toBe(3);
  });
});
