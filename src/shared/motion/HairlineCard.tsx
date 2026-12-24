import React from 'react';

export interface HairlineCardProps {
  children: React.ReactNode;
  className?: string;
  glow?: boolean;
  tilt?: boolean;
  cursor?: 'default' | 'view' | 'drag' | 'link';
  cursorLabel?: string;
  onClick?: () => void;
}

/** Card surface. Tilt and spotlight come from MotionEngine through `data-tilt`. */
export function HairlineCard({
  children,
  className = '',
  glow = true,
  tilt = true,
  cursor,
  cursorLabel,
  onClick,
}: HairlineCardProps) {
  return (
    <div
      onClick={onClick}
      data-tilt={tilt ? '' : undefined}
      data-cursor={cursor}
      data-cursor-label={cursorLabel}
      className={`hairline-card relative overflow-hidden bg-ink-800/80 p-6 sm:p-8 ${
        glow ? 'inner-glow-crimson' : ''
      } ${className}`}
    >
      <div
        aria-hidden="true"
        className="pointer-events-none absolute inset-x-0 top-0 h-[1px] bg-gradient-to-r from-transparent via-white/10 to-transparent"
      />
      {children}
    </div>
  );
}
