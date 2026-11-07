'use client';

import React, { useEffect } from 'react';
import { RefreshCw, AlertTriangle } from 'lucide-react';
import { SectionLabel } from '@/src/shared/motion/SectionLabel';
import { RedGrid } from '@/src/shared/components/atmosphere/RedGrid';

export default function ErrorBoundary({
  error,
  reset,
}: {
  error: Error & { digest?: string };
  reset: () => void;
}) {
  useEffect(() => {
    console.error('Handled application boundary fault:', error.message);
  }, [error]);

  return (
    <main className="relative flex min-h-[85vh] flex-col items-center justify-center px-6 text-center">
      <RedGrid radialCenter="center" intensity="medium" />

      <div className="mx-auto flex max-w-lg flex-col items-center gap-6">
        <SectionLabel text="SYSTEM EXCEPTION" color="crimson" />

        <div className="flex h-16 w-16 items-center justify-center rounded-2xl border border-crimson-500/30 bg-crimson-950/40 text-crimson-500 shadow-[0_0_30px_rgba(226,55,43,0.2)]">
          <AlertTriangle className="h-8 w-8" />
        </div>

        <h1 className="font-display text-3xl font-extrabold text-bone">
          Execution Fault Caught
        </h1>

        <p className="text-sm text-muted">
          A runtime condition prevented this view from rendering cleanly. The incident has been recorded.
        </p>

        <button
          onClick={() => reset()}
          data-cursor="link"
          className="inline-flex items-center gap-2 rounded-full border border-crimson-500/50 bg-crimson-600 px-6 py-3 font-display text-xs font-semibold text-white transition-all hover:bg-crimson-500 hover:shadow-[0_0_25px_rgba(226,55,43,0.4)]"
        >
          <RefreshCw className="h-4 w-4" />
          <span>Retry Operation</span>
        </button>
      </div>
    </main>
  );
}
