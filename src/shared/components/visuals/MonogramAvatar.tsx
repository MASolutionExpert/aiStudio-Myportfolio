import React from 'react';

/** Initials on a soft cherry disc: the same quiet avatar for everyone, no photo to load. */
export function MonogramAvatar({ name }: { name: string }) {
  const initials = name
    .trim()
    .split(/\s+/)
    .slice(0, 2)
    .map((word) => Array.from(word)[0])
    .join('\u200c')
    .toUpperCase();

  return (
    <span
      aria-hidden="true"
      className="flex h-12 w-12 shrink-0 items-center justify-center rounded-full border border-crimson-400/30 bg-gradient-to-br from-crimson-500/35 via-crimson-950 to-ink-950 font-display text-sm font-semibold tracking-widest text-bone"
    >
      {initials}
    </span>
  );
}
