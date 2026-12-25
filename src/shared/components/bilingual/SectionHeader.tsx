import React from 'react';
import { SectionLabel } from '@/src/shared/motion/SectionLabel';

export interface SectionHeaderProps {
  label: string;
  titleLight?: string;
  titleStrong?: string;
  titleEnd?: string;
  faNote?: string;
  align?: 'left' | 'center';
  className?: string;
}

export function SectionHeader({
  label,
  titleLight,
  titleStrong,
  titleEnd,
  faNote,
  align = 'left',
  className = '',
}: SectionHeaderProps) {
  const alignClass = align === 'center' ? 'items-center text-center' : 'items-start text-left';

  return (
    <div className={`flex flex-col gap-4 ${alignClass} ${className}`}>
      <SectionLabel text={label} color="crimson" />

      <h2 className="font-display text-3xl sm:text-5xl lg:text-6xl font-extrabold tracking-tight text-bone leading-[1.1]">
        {titleLight && <span className="font-light text-muted mr-3">{titleLight}</span>}
        {titleStrong && <span className="text-bone-pure">{titleStrong}</span>}
        {titleEnd && <span className="ml-3 font-medium text-bone">{titleEnd}</span>}
      </h2>

      {faNote && (
        <div
          dir="rtl"
          className="mt-1 max-w-2xl font-persian text-sm sm:text-base leading-relaxed text-muted/90 bidi-isolate"
        >
          {faNote}
        </div>
      )}
    </div>
  );
}
