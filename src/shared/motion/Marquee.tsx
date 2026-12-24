import React from 'react';

export interface MarqueeProps {
  children: React.ReactNode;
  direction?: 'left' | 'right';
  speed?: number;
  pauseOnHover?: boolean;
  edgeFade?: boolean;
  className?: string;
}

export function Marquee({
  children,
  direction = 'left',
  speed = 25,
  pauseOnHover = true,
  edgeFade = true,
  className = '',
}: MarqueeProps) {
  const animClass = direction === 'left' ? 'animate-marquee-left' : 'animate-marquee-right';
  const pauseClass = pauseOnHover ? 'marquee-pause-hover' : '';
  const fadeClass = edgeFade ? 'mask-marquee-edges' : '';

  return (
    <div
      data-marquee=""
      className={`relative w-full overflow-hidden ${fadeClass} ${pauseClass} ${className}`}
      style={{ '--marquee-duration': `${speed}s` } as React.CSSProperties}
    >
      <div className={`flex w-max shrink-0 ${animClass}`}>
        <div data-testid="marquee-track-1" className="flex shrink-0 items-center">
          {children}
        </div>

        <div data-testid="marquee-track-2" aria-hidden="true" className="flex shrink-0 items-center">
          {children}
        </div>
      </div>
    </div>
  );
}
