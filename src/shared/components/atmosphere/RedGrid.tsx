import React from 'react';

interface RedGridProps {
  className?: string;
  radialCenter?: string;
  intensity?: 'subtle' | 'medium' | 'vibrant';
}

export function RedGrid({
  className = '',
  radialCenter = 'center',
  intensity = 'subtle',
}: RedGridProps) {
  const opacityMap = {
    subtle: 'opacity-60',
    medium: 'opacity-85',
    vibrant: 'opacity-100',
  };

  return (
    <div
      aria-hidden="true"
      className={`pointer-events-none absolute inset-0 -z-10 overflow-hidden ${className}`}
    >
      <div
        className={`h-full w-full bg-red-grid ${opacityMap[intensity]}`}
        style={{
          maskImage: `radial-gradient(circle at ${radialCenter}, black 15%, transparent 75%)`,
          WebkitMaskImage: `radial-gradient(circle at ${radialCenter}, black 15%, transparent 75%)`,
        }}
      />
    </div>
  );
}
