'use client';

import React from 'react';
import { motion } from 'motion/react';
import { useInViewOnce } from './useInViewOnce';
import { useSafeReducedMotion } from './useSafeReducedMotion';

export interface RevealLinesProps {
  lines: Array<string | React.ReactNode>;
  className?: string;
  lineClassName?: string;
  delay?: number;
  stagger?: number;
  as?: 'h1' | 'h2' | 'h3' | 'h4' | 'h5' | 'h6' | 'p' | 'div';
}

export function RevealLines({
  lines,
  className = '',
  lineClassName = '',
  delay = 0,
  stagger = 0.08,
  as: Component = 'div',
}: RevealLinesProps) {
  const { ref, isInView } = useInViewOnce();
  const shouldReduceMotion = useSafeReducedMotion();
  const easeExpo = [0.16, 1, 0.3, 1] as const;

  return (
    <Component ref={ref} className={className}>
      {lines.map((line, idx) => (
        <span key={idx} className="block overflow-hidden">
          <motion.span
            className={`block will-change-transform ${lineClassName}`}
            initial={shouldReduceMotion ? { y: '0%' } : { y: '110%' }}
            animate={
              shouldReduceMotion || isInView
                ? { y: '0%' }
                : { y: '110%' }
            }
            transition={{
              duration: shouldReduceMotion ? 0 : 0.85,
              delay: shouldReduceMotion ? 0 : delay + idx * stagger,
              ease: easeExpo,
            }}
          >
            {line}
          </motion.span>
        </span>
      ))}
    </Component>
  );
}
