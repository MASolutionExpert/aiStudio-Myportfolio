'use client';

import React from 'react';
import { motion } from 'motion/react';
import { useSafeReducedMotion } from '@/src/shared/motion/useSafeReducedMotion';

interface PageTransitionProps {
  children: React.ReactNode;
  className?: string;
}

export function PageTransition({ children, className = '' }: PageTransitionProps) {
  const shouldReduceMotion = useSafeReducedMotion();
  const easeExpo = [0.16, 1, 0.3, 1] as const;

  return (
    <motion.div
      initial={shouldReduceMotion ? { opacity: 1, y: 0 } : { opacity: 0, y: 24 }}
      animate={{ opacity: 1, y: 0 }}
      exit={shouldReduceMotion ? { opacity: 1, y: 0 } : { opacity: 0, y: -16 }}
      transition={{
        duration: shouldReduceMotion ? 0 : 0.45,
        ease: easeExpo,
      }}
      className={className}
    >
      {children}
    </motion.div>
  );
}
