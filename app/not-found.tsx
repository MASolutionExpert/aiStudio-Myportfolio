import React from 'react';
import Link from 'next/link';
import { ArrowLeft } from 'lucide-react';
import { SectionLabel } from '@/src/shared/motion/SectionLabel';
import { RedGrid } from '@/src/shared/components/atmosphere/RedGrid';

export default function NotFound() {
  return (
    <main className="relative flex min-h-[85vh] flex-col items-center justify-center px-6 text-center">
      <RedGrid radialCenter="center" intensity="medium" />

      <div className="mx-auto flex max-w-xl flex-col items-center gap-6">
        <SectionLabel text="404 — ROUTE NOT FOUND" color="crimson" />

        <div className="relative">
          <h1 className="font-mono text-8xl sm:text-9xl font-black tracking-tighter text-bone/20 select-none">
            404
          </h1>
          <p className="absolute inset-0 flex items-center justify-center font-mono text-4xl sm:text-5xl font-extrabold tracking-widest text-crimson-500">
            NULL_PTR
          </p>
        </div>

        <p className="text-base text-muted max-w-md">
          The requested system node does not exist or has been relocated to another architectural cluster.
        </p>

        <Link
          href="/"
          data-cursor="link"
          className="inline-flex items-center gap-2 rounded-full border border-hairline bg-ink-800 px-6 py-3 font-display text-xs font-semibold text-bone hover:border-crimson-500 hover:text-white transition-all shadow-[0_0_20px_rgba(0,0,0,0.5)]"
        >
          <ArrowLeft className="h-4 w-4" />
          <span>Return to Headquarters</span>
        </Link>
      </div>
    </main>
  );
}
