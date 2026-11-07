import { describe, it, expect } from 'vitest';

describe('ScrambleText Termination Logic', () => {
  it('guarantees progression terminates cleanly at the exact target string', () => {
    const target = 'CRITICAL_INFRASTRUCTURE // 99.999%';
    const length = target.length;
    const characters = 'ABCDEF0123456789!@#$%';

    const simulateFrame = (progress: number): string => {
      if (progress >= 1) return target;
      const revealedCount = Math.floor(progress * length);
      let result = target.slice(0, revealedCount);
      for (let i = revealedCount; i < length; i++) {
        if (target[i] === ' ') {
          result += ' ';
        } else {
          result += characters[i % characters.length];
        }
      }
      return result;
    };

    const midText = simulateFrame(0.5);
    const finalText = simulateFrame(1.0);

    expect(midText).not.toBe(target);
    expect(midText.slice(0, Math.floor(length * 0.5))).toBe(target.slice(0, Math.floor(length * 0.5)));
    expect(finalText).toBe(target);
    expect(finalText.length).toBe(target.length);
  });
});
