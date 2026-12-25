'use client';

import React, { useSyncExternalStore } from 'react';
import { Moon, Sun } from 'lucide-react';

const listeners = new Set<() => void>();

function subscribe(listener: () => void) {
  listeners.add(listener);
  return () => listeners.delete(listener);
}

const isLight = () => document.documentElement.dataset.theme === 'light';

/** Dark is the default; only an explicit choice of the visitor is remembered. */
function toggle() {
  const next = isLight() ? 'dark' : 'light';
  document.documentElement.dataset.theme = next;
  try {
    localStorage.setItem('theme', next);
  } catch {
    // Storage can be blocked; the choice then lasts for this visit.
  }
  listeners.forEach((listener) => listener());
}

export function ThemeToggle() {
  const light = useSyncExternalStore(subscribe, isLight, () => false);

  return (
    <button
      type="button"
      role="switch"
      aria-checked={light}
      aria-label="Light theme"
      title={light ? 'Switch to dark' : 'Switch to light'}
      onClick={toggle}
      data-cursor="link"
      className="relative flex h-8 w-16 shrink-0 cursor-pointer items-center justify-between rounded-full border border-hairline bg-ink-900/80 px-2 text-muted backdrop-blur-md transition-colors hover:border-crimson-500/60"
    >
      <Moon aria-hidden="true" className="h-3.5 w-3.5" />
      <Sun aria-hidden="true" className="h-3.5 w-3.5" />
      <span
        aria-hidden="true"
        className={`absolute left-1 top-1 flex h-[22px] w-[22px] items-center justify-center rounded-full bg-cherry text-white shadow-[0_0_12px_color-mix(in_srgb,var(--accent)_55%,transparent)] transition-transform duration-300 ease-expo ${
          light ? 'translate-x-8' : 'translate-x-0'
        }`}
      >
        {light ? <Sun className="h-3.5 w-3.5" /> : <Moon className="h-3.5 w-3.5" />}
      </span>
    </button>
  );
}
