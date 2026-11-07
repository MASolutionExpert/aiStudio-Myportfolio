import React from 'react';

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

  return (
    <div
      className={`inline-flex items-center gap-2 font-mono text-[10px] font-semibold uppercase tracking-[0.35em] select-none ${colorMap[color]} ${className}`}
    >
      <span className="opacity-70">{prefix}</span>
      <span>{text}</span>
    </div>
  );
}
