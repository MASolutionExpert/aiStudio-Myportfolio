'use client';

import React, { useRef, useState, useSyncExternalStore } from 'react';

export interface HairlineCardProps {
  children: React.ReactNode;
  className?: string;
  glow?: boolean;
  tilt?: boolean;
  cursor?: 'default' | 'view' | 'drag' | 'link';
  cursorLabel?: string;
  as?: 'div' | 'article' | 'section';
  onClick?: () => void;
  style?: React.CSSProperties;
}

const subscribeReducedMotion = (callback: () => void) => {
  if (typeof window === 'undefined') return () => {};
  const mq = window.matchMedia('(prefers-reduced-motion: reduce)');
  mq.addEventListener('change', callback);
  return () => mq.removeEventListener('change', callback);
};

const getReducedMotionSnapshot = () =>
  typeof window !== 'undefined' && window.matchMedia('(prefers-reduced-motion: reduce)').matches;

const getServerReducedMotion = () => false;

export function HairlineCard({
  children,
  className = '',
  glow = true,
  tilt = true,
  cursor,
  cursorLabel,
  as: Component = 'div',
  onClick,
  style,
}: HairlineCardProps) {
  const cardRef = useRef<HTMLDivElement>(null);
  const [transformStyle, setTransformStyle] = useState<string>('');
  const prefersReducedMotion = useSyncExternalStore(
    subscribeReducedMotion,
    getReducedMotionSnapshot,
    getServerReducedMotion
  );

  const handleMouseMove = (e: React.MouseEvent<HTMLDivElement>) => {
    if (!tilt || prefersReducedMotion || !cardRef.current) return;
    const rect = cardRef.current.getBoundingClientRect();
    const x = e.clientX - rect.left;
    const y = e.clientY - rect.top;
    const centerX = rect.width / 2;
    const centerY = rect.height / 2;

    // Subtle tilt clamped to max 2 degrees
    const rotateX = Math.max(-2, Math.min(2, ((y - centerY) / centerY) * -2));
    const rotateY = Math.max(-2, Math.min(2, ((x - centerX) / centerX) * 2));

    setTransformStyle(
      `perspective(1000px) rotateX(${rotateX.toFixed(2)}deg) rotateY(${rotateY.toFixed(2)}deg)`
    );
  };

  const handleMouseLeave = () => {
    if (!tilt || prefersReducedMotion) return;
    setTransformStyle('perspective(1000px) rotateX(0deg) rotateY(0deg)');
  };

  return (
    <Component
      ref={cardRef as React.Ref<never>}
      onClick={onClick}
      onMouseMove={handleMouseMove}
      onMouseLeave={handleMouseLeave}
      style={{
        ...style,
        transform: transformStyle || undefined,
        transition: 'transform 0.25s cubic-bezier(0.16, 1, 0.3, 1), border-color 0.4s ease, box-shadow 0.4s ease',
      }}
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
