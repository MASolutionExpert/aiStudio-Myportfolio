import React from 'react';

export interface HairlineCardProps {
  children: React.ReactNode;
  className?: string;
  glow?: boolean;
  cursor?: 'default' | 'view' | 'drag' | 'link';
  cursorLabel?: string;
  as?: 'div' | 'article' | 'section';
  onClick?: () => void;
  style?: React.CSSProperties;
}

export function HairlineCard({
  children,
  className = '',
  glow = true,
  cursor,
  cursorLabel,
  as: Component = 'div',
  onClick,
  style,
}: HairlineCardProps) {
  return (
    <Component
      onClick={onClick}
      style={style}
      data-cursor={cursor}
      data-cursor-label={cursorLabel}
      className={`hairline-card relative overflow-hidden bg-ink-800/80 backdrop-blur-sm p-6 sm:p-8 ${
        glow ? 'inner-glow-crimson' : ''
      } ${className}`}
    >
      <div
        aria-hidden="true"
        className="pointer-events-none absolute inset-x-0 top-0 h-[1px] bg-gradient-to-r from-transparent via-white/10 to-transparent"
      />
      {children}
    </Component>
  );
}
