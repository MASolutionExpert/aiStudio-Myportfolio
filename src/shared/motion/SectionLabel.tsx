'use client';

import React from 'react';
import { motion } from 'motion/react';

export interface SectionLabelProps {
  text: string;
  prefix?: string;
  className?: string;
  color?: 'crimson' | 'muted' | 'bone';
}

export function SectionLabel({
  text,
  prefix = '//',
  className = '',
  color = 'crimson',
}: SectionLabelProps) {
  const colorMap = {
    crimson: 'text-crimson-400',
    muted: 'text-muted',
    bone: 'text-bone',
  };

  const barColorMap = {
    crimson: 'bg-crimson-500',
    muted: 'bg-muted',
    bone: 'bg-bone',
  };

  return (
    <div
      className={`inline-flex items-center gap-2 font-mono text-[10px] font-semibold uppercase tracking-[0.35em] select-none ${colorMap[color]} ${className}`}
    >
      {/* Scroll-triggered dash animation */}
      <motion.span
        initial={{ width: 0, opacity: 0 }}
        whileInView={{ width: 14, opacity: 1 }}
        viewport={{ once: true }}
        transition={{ duration: 0.45, ease: [0.16, 1, 0.3, 1] }}
        className={`h-[1.5px] rounded-full shrink-0 ${barColorMap[color]}`}
        aria-hidden="true"
      />
      <span className="opacity-70">{prefix}</span>
      <span>{text}</span>
    </div>
  );
}
