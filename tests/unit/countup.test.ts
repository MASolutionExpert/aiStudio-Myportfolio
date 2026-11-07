import { describe, it, expect } from 'vitest';
import { formatCountUpNumber } from '@/src/shared/motion/countUpUtils';

describe('CountUp Number Formatting', () => {
  it('formats integer values with thousands comma grouping', () => {
    expect(formatCountUpNumber(1000)).toBe('1,000');
    expect(formatCountUpNumber(1250000)).toBe('1,250,000');
    expect(formatCountUpNumber(42)).toBe('42');
  });

  it('formats floating point numbers with requested decimal precision', () => {
    expect(formatCountUpNumber(99.99, 2)).toBe('99.99');
    expect(formatCountUpNumber(3.14159, 2)).toBe('3.14');
    expect(formatCountUpNumber(0.5, 1)).toBe('0.5');
  });

  it('appends prefix and suffix correctly', () => {
    expect(formatCountUpNumber(40, 0, '', 'M+')).toBe('40M+');
    expect(formatCountUpNumber(99.99, 2, '', '%')).toBe('99.99%');
    expect(formatCountUpNumber(5000, 0, '$', ' USD')).toBe('$5,000 USD');
  });
});
