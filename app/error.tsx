'use client';

import React, { useEffect } from 'react';
import Link from 'next/link';
import { RefreshCw, AlertTriangle, ArrowLeft } from 'lucide-react';
import { SectionLabel } from '@/src/shared/motion/SectionLabel';
import { RedGrid } from '@/src/shared/components/atmosphere/RedGrid';
import { Magnetic } from '@/src/shared/motion/Magnetic';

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

  const faultId = error.digest ? error.digest.slice(0, 12) : '0x7F4A9C10';

  return (
    <main className="relative flex min-h-[90vh] flex-col items-center justify-center px-6 py-24 text-center overflow-hidden">
      <RedGrid radialCenter="center" intensity="medium" />

      {/* Crimson Ambient Glow */}
      <div
        aria-hidden="true"
        className="pointer-events-none absolute top-1/2 left-1/2 -translate-x-1/2 -translate-y-1/2 h-[500px] w-[500px] rounded-full bg-crimson-950/20 blur-[150px] -z-10"
      />

      <div className="mx-auto flex max-w-xl flex-col items-center gap-6 z-10">
        <SectionLabel text="SYSTEM EXCEPTION" color="crimson" />

        <div className="flex h-16 w-16 items-center justify-center rounded-2xl border border-crimson-500/30 bg-crimson-950/40 text-crimson-500 shadow-[0_0_35px_rgba(226,55,43,0.25)]">
          <AlertTriangle className="h-8 w-8" />
        </div>

        <div className="flex flex-col gap-2">
          <h1 className="font-display text-3xl sm:text-4xl font-extrabold text-bone tracking-tight">
            Runtime Exception Intercepted
          </h1>
          {/* Glitch Monospace Code Display */}
          <div className="mt-2 inline-flex items-center gap-3 rounded-lg border border-hairline bg-ink-950 px-4 py-2 font-mono text-xs text-crimson-400">
            <span className="h-2 w-2 rounded-full bg-crimson-500 animate-pulse" />
            <span>FAULT_VECTOR: {faultId}</span>
            <span className="text-muted">|</span>
            <span className="text-muted">TRAP_SIGBUS_RECOVERABLE</span>
          </div>
        </div>

        <p className="text-sm text-muted max-w-md leading-relaxed">
          An execution condition interrupted this rendering pipeline. The fault has been captured in the system audit stream.
        </p>

        <p dir="rtl" className="text-xs text-bone/60 font-sans leading-relaxed" style={{ unicodeBidi: 'isolate' }}>
          خطای سیستمی در این بخش متوقف شد. می‌توانید تلاش مجدد کرده یا به صفحه اصلی بازگردید.
        </p>

        <div className="flex flex-wrap items-center justify-center gap-4 pt-4">
          <Magnetic strength={10}>
            <button
              onClick={() => reset()}
              data-cursor="link"
              className="inline-flex items-center gap-2 rounded-full border border-crimson-500/50 bg-gradient-to-r from-crimson-600 to-crimson-500 px-6 py-3 font-display text-xs font-semibold text-white transition-all hover:bg-crimson-500 hover:shadow-[0_0_25px_rgba(226,55,43,0.4)] active:scale-[0.97]"
            >
              <RefreshCw className="h-4 w-4" />
              <span>Retry Pipeline</span>
            </button>
          </Magnetic>

          <Magnetic strength={6}>
            <Link
              href="/"
              data-cursor="link"
              className="inline-flex items-center gap-2 rounded-full border border-hairline bg-ink-900 px-6 py-3 font-mono text-xs uppercase tracking-wider text-bone hover:border-crimson-500/50 hover:bg-ink-800 transition-all active:scale-[0.97]"
            >
              <ArrowLeft className="h-4 w-4" />
              <span>Return Home</span>
            </Link>
          </Magnetic>
        </div>
      </div>
    </main>
  );
}
