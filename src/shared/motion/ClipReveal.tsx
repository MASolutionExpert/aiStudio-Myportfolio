'use client';

import React from 'react';
import { motion } from 'motion/react';
import { useInViewOnce } from './useInViewOnce';
import { useSafeReducedMotion } from './useSafeReducedMotion';

export interface ClipRevealProps {
  children: React.ReactNode;
  className?: string;
  innerClassName?: string;
  delay?: number;
  duration?: number;
  direction?: 'bottom-to-top' | 'top-to-bottom' | 'left-to-right';
}

export function ClipReveal({
  children,
  className = '',
  innerClassName = '',
  delay = 0,
  duration = 0.9,
  direction = 'bottom-to-top',
}: ClipRevealProps) {
  const { ref, isInView } = useInViewOnce();
  const shouldReduceMotion = useSafeReducedMotion();
  const easeExpo = [0.16, 1, 0.3, 1] as const;

  const clipInitial = {
    'bottom-to-top': 'inset(100% 0% 0% 0%)',
    'top-to-bottom': 'inset(0% 0% 100% 0%)',
    'left-to-right': 'inset(0% 100% 0% 0%)',
  }[direction];

  const clipFinal = 'inset(0% 0% 0% 0%)';

  return (
    <div ref={ref} className={`relative overflow-hidden ${className}`}>
      <motion.div
        className={`w-full h-full will-change-transform ${innerClassName}`}
        initial={
          shouldReduceMotion
            ? { clipPath: clipFinal, scale: 1 }
            : { clipPath: clipInitial, scale: 1.15 }
        }
        animate={
          shouldReduceMotion || isInView
            ? { clipPath: clipFinal, scale: 1 }
            : { clipPath: clipInitial, scale: 1.15 }
        }
        transition={{
          duration: shouldReduceMotion ? 0 : duration,
          delay: shouldReduceMotion ? 0 : delay,
          ease: easeExpo,
        }}
      >
        {children}
      </motion.div>
    </div>
  );
}
