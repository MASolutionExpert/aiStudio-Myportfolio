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

  const barColorMap = {
    crimson: 'bg-crimson-500',
    muted: 'bg-muted',
    bone: 'bg-bone',
  };

  return (
    <div
      className={`inline-flex items-center gap-2 font-mono text-[10px] font-semibold uppercase tracking-[0.35em] select-none ${colorMap[color]} ${className}`}
    >
      <span
        className={`h-[1.5px] w-3.5 rounded-full shrink-0 ${barColorMap[color]}`}
        aria-hidden="true"
      />
      <span className="opacity-70">{prefix}</span>
      <span>{text}</span>
    </div>
  );
}
