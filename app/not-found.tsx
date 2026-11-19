import React from 'react';
import Link from 'next/link';
import { ArrowLeft, Terminal } from 'lucide-react';
import { SectionLabel } from '@/src/shared/motion/SectionLabel';
import { RedGrid } from '@/src/shared/components/atmosphere/RedGrid';
import { Magnetic } from '@/src/shared/motion/Magnetic';

export default function NotFound() {
  return (
    <main className="relative flex min-h-[90vh] flex-col items-center justify-center px-6 py-24 text-center overflow-hidden">
      <RedGrid radialCenter="center" intensity="medium" />

      {/* Crimson Ambient Glow */}
      <div
        aria-hidden="true"
        className="pointer-events-none absolute top-1/2 left-1/2 -translate-x-1/2 -translate-y-1/2 h-[550px] w-[550px] rounded-full bg-crimson-950/20 blur-[160px] -z-10"
      />

      <div className="mx-auto flex max-w-xl flex-col items-center gap-6 z-10">
        <SectionLabel text="404 — ROUTE NOT FOUND" color="crimson" />

        <div className="relative my-2">
          <span className="font-mono text-8xl sm:text-9xl font-black tracking-tighter text-bone/15 select-none block">
            404
          </span>
          <div className="absolute inset-0 flex items-center justify-center flex-col">
            <span className="font-mono text-3xl sm:text-4xl font-extrabold tracking-widest text-crimson-500 drop-shadow-[0_0_20px_rgba(179,38,74,0.6)]">
              NULL_PTR
            </span>
            <span className="font-mono text-[10px] tracking-widest text-muted mt-1 uppercase">
              0x00000000 :: UNRESOLVED_URI
            </span>
          </div>
        </div>

        {/* Glitch Monospace Terminal Callout */}
        <div className="inline-flex items-center gap-2.5 rounded-lg border border-hairline bg-ink-950 px-4 py-2 font-mono text-xs text-muted">
          <Terminal className="h-3.5 w-3.5 text-crimson-400" />
          <span>STATUS: 404_PAGE_NOT_FOUND</span>
          <span className="text-hairline">|</span>
          <span className="text-crimson-400">CLUSTER: TEHRAN_EDGE</span>
        </div>

        <p className="text-base text-muted max-w-md leading-relaxed">
          The requested system node does not exist or has been relocated to another architectural cluster.
        </p>

        <p dir="rtl" className="text-xs text-bone/60 font-sans leading-relaxed" style={{ unicodeBidi: 'isolate' }}>
          صفحه مورد نظر یافت نشد یا به آدرس دیگری انتقال یافته است.
        </p>

        <div className="pt-4">
          <Magnetic strength={10}>
            <Link
              href="/"
              data-cursor="link"
              className="inline-flex items-center gap-2.5 rounded-full border border-crimson-500/40 bg-gradient-to-r from-crimson-600 to-crimson-500 px-8 py-3.5 font-display text-xs font-bold text-white shadow-[0_0_25px_rgba(179,38,74,0.35)] transition-all hover:shadow-[0_0_40px_rgba(179,38,74,0.6)] hover:border-crimson-400 active:scale-[0.97]"
            >
              <ArrowLeft className="h-4 w-4" />
              <span>Return to Headquarters</span>
            </Link>
          </Magnetic>
        </div>
      </div>
    </main>
  );
}
