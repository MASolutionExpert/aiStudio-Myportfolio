'use client';

import React, { useEffect, useState } from 'react';
import { useInViewOnce } from './useInViewOnce';
import { formatCountUpNumber } from './countUpUtils';

export { formatCountUpNumber };

export interface CountUpProps {
  value: number;
  from?: number;
  duration?: number;
  delay?: number;
  decimals?: number;
  prefix?: string;
  suffix?: string;
  className?: string;
}

export function CountUp({
  value,
  from = 0,
  duration = 1.8,
  delay = 0,
  decimals = 0,
  prefix = '',
  suffix = '',
  className = '',
}: CountUpProps) {
  const { ref, isInView } = useInViewOnce();
  const [hasFinished, setHasFinished] = useState(false);
  const [currentVal, setCurrentVal] = useState<number>(from);

  useEffect(() => {
    if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) {
      queueMicrotask(() => {
        setCurrentVal(value);
        setHasFinished(true);
      });
      return;
    }

    if (!isInView || hasFinished) return;

    let rafId: number;
    let timeoutId: ReturnType<typeof setTimeout>;

    timeoutId = setTimeout(() => {
      const startTime = performance.now();
      const totalMs = duration * 1000;
      const startVal = from;
      const targetVal = value;

      const easeOutExpo = (x: number): number => {
        return x === 1 ? 1 : 1 - Math.pow(2, -10 * x);
      };

      const step = (now: number) => {
        const elapsed = now - startTime;
        const progress = Math.min(elapsed / totalMs, 1);
        const eased = easeOutExpo(progress);

        const next = startVal + (targetVal - startVal) * eased;
        setCurrentVal(next);

        if (progress < 1) {
          rafId = requestAnimationFrame(step);
        } else {
          setCurrentVal(targetVal);
          setHasFinished(true);
        }
      };

      rafId = requestAnimationFrame(step);
    }, delay);

    return () => {
      clearTimeout(timeoutId);
      cancelAnimationFrame(rafId);
    };
  }, [isInView, value, from, duration, delay, hasFinished]);

  return (
    <span
      ref={ref}
      className={`font-mono tabular-nums select-none ${className}`}
      data-testid="count-up-value"
    >
      {formatCountUpNumber(currentVal, decimals, prefix, suffix)}
    </span>
  );
}
