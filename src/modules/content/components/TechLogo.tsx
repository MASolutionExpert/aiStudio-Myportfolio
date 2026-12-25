import React from 'react';
import { Code2 } from 'lucide-react';
import { resolveStackIcon } from '@/src/modules/content/stack-icons';

interface TechLogoProps {
  iconKey: string;
  name?: string;
  size?: number;
  className?: string;
}

export function TechLogo({ iconKey, name, size = 15, className = '' }: TechLogoProps) {
  const meta = resolveStackIcon(iconKey);

  if (!meta) {
    return (
      <Code2
        aria-hidden="true"
        className={`h-3.5 w-3.5 shrink-0 text-crimson-400 ${className}`}
      />
    );
  }

  return (
    <svg
      role="img"
      aria-label={name ? `${name} logo` : `${meta.label} logo`}
      viewBox="0 0 24 24"
      width={size}
      height={size}
      // The near-white stand-in for dark logos follows the theme.
      fill={meta.color === '#EDEAE6' ? 'var(--c-bone)' : meta.color}
      className={`shrink-0 transition-transform duration-300 group-hover:scale-110 ${className}`}
    >
      <path d={meta.path} />
    </svg>
  );
}
