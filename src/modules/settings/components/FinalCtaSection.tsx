import React from 'react';
import Link from 'next/link';
import { ArrowUpRight, FileDown } from 'lucide-react';
import { Marquee } from '@/src/shared/motion/Marquee';

export function FinalCtaSection({ resumeUrl }: { resumeUrl?: string }) {
  return (
    <section id="consultation" className="relative scroll-mt-24 py-24 sm:py-32 overflow-hidden bg-gradient-to-b from-ink-900 via-crimson-950/20 to-ink-950 border-t border-hairline">
      {/* Radial crimson backdrop */}
      <div
        aria-hidden="true"
        className="pointer-events-none absolute top-1/2 left-1/2 -translate-x-1/2 -translate-y-1/2 h-[450px] w-[900px] rounded-full bg-crimson-600/10 blur-[150px] -z-10"
      />

      {/* Giant Marquee Bands */}
      <div className="flex flex-col gap-4 py-8">
        <Marquee speed={32} direction="left" edgeFade={false} className="opacity-90">
          <div className="flex items-center gap-10 font-display text-5xl sm:text-7xl lg:text-8xl font-black uppercase tracking-tight text-bone/90 pr-10">
            <span>LET&apos;S BUILD SOMETHING THAT LASTS</span>
            <span className="text-crimson-500">—</span>
            <span className="font-light italic text-transparent bg-clip-text bg-gradient-to-r from-crimson-400 via-crimson-500 to-crimson-600">
              HIGH SCALE ARCHITECTURE
            </span>
            <span className="text-crimson-500">—</span>
          </div>
        </Marquee>

        <Marquee speed={36} direction="right" edgeFade={false} className="opacity-80">
          <div
            dir="rtl"
            lang="fa"
            className="flex items-center gap-12 font-fa text-3xl sm:text-5xl lg:text-6xl font-bold text-bone/70 pr-12"
            style={{ unicodeBidi: 'isolate' }}
          >
            <span>بیایید چیزی بسازیم که می‌ماند</span>
            <span className="text-crimson-500 text-3xl">✦</span>
            <span className="text-bone/90 font-light">طراحی زیرساخت‌های پایدار برای فردا</span>
            <span className="text-crimson-500 text-3xl">✦</span>
          </div>
        </Marquee>
      </div>

      {/* Center CTA Button & Statement */}
      <div className="mx-auto max-w-4xl px-6 sm:px-8 mt-12 flex flex-col items-center text-center gap-8">
        <p className="text-base sm:text-lg text-muted max-w-xl leading-relaxed">
          Open for technical leadership, high-throughput distributed system contracts, and architecture advisory for fast-growing ventures.
        </p>

          <div className="flex flex-wrap items-center justify-center gap-4">
          <Link
            data-magnetic=""
            href="/contact"
            data-cursor="link"
            className="group inline-flex items-center gap-3.5 rounded-full border border-crimson-400/50 bg-gradient-to-r from-crimson-600 via-crimson-500 to-crimson-600 px-10 py-5 font-display text-base sm:text-lg font-bold text-bone-pure shadow-[0_0_40px_color-mix(in_srgb,var(--accent)_40%,transparent)] transition-all duration-300 hover:shadow-[0_0_65px_color-mix(in_srgb,var(--accent)_70%,transparent)] hover:scale-105 hover:border-crimson-300"
          >
            <span>Start a Project</span>
            <ArrowUpRight className="h-5 w-5 transition-transform duration-300 group-hover:translate-x-1 group-hover:-translate-y-1" />
          </Link>
            {resumeUrl && (
              <a
                href={resumeUrl}
                download
                data-cursor="link"
                className="group inline-flex items-center gap-2.5 rounded-full border border-hairline bg-ink-900/90 px-7 py-5 font-mono text-xs uppercase tracking-wider text-bone transition-all duration-300 hover:border-crimson-500/50 hover:bg-ink-800"
              >
                <FileDown className="h-4 w-4 text-crimson-500 transition-transform group-hover:translate-y-0.5" />
                <span>Download CV</span>
              </a>
            )}
          </div>

        <span className="font-mono text-xs uppercase tracking-widest text-muted/80">
          DIRECT RESPONSE WITHIN 24 HOURS • REMOTE &amp; GLOBAL
        </span>
      </div>
    </section>
  );
}
