'use client';

import React, { useState } from 'react';
import Image from 'next/image';
import {
  SectionLabel,
  HairlineCard,
  Magnetic,
  Marquee,
  CountUp,
  ScrambleText,
  RevealLines,
  ClipReveal,
} from '@/src/shared/motion';
import { RedGrid } from '@/src/shared/components/atmosphere/RedGrid';
import { Preloader } from '@/src/shared/components/preloader/Preloader';
import { RotateCcw, ArrowUpRight, MoveRight, Eye } from 'lucide-react';

export function StyleguideClient() {
  const [replayPreloader, setReplayPreloader] = useState(false);
  const [scrambleKey, setScrambleKey] = useState(0);

  const triggerReplay = () => {
    sessionStorage.removeItem('portfolio_preloader_seen');
    setReplayPreloader(true);
  };

  return (
    <div className="relative min-h-screen bg-ink-900 pt-28 pb-32 text-bone">
      {replayPreloader && (
        <Preloader forceReplay onComplete={() => setReplayPreloader(false)} />
      )}

      <RedGrid radialCenter="50% 20%" intensity="medium" />

      <main className="mx-auto max-w-7xl px-6 sm:px-8 flex flex-col gap-24">
        <div className="flex flex-col gap-4 border-b border-hairline pb-12">
          <div className="flex items-center justify-between flex-wrap gap-4">
            <SectionLabel text="DESIGN SYSTEM QA BENCH" color="crimson" />
            <button
              onClick={triggerReplay}
              data-cursor="link"
              className="inline-flex items-center gap-2 rounded-full border border-crimson-500/40 bg-crimson-950/60 px-4 py-2 font-mono text-xs text-crimson-400 hover:bg-crimson-900 hover:text-white transition-all shadow-[0_0_20px_rgba(179,38,74,0.2)]"
            >
              <RotateCcw className="h-3.5 w-3.5" />
              <span>Replay Preloader Entrance</span>
            </button>
          </div>

          <h1 className="font-display text-4xl sm:text-6xl font-extrabold tracking-tight text-bone">
            Foundational Tokens &amp; Motion Primitives
          </h1>
          <p className="font-mono text-xs uppercase tracking-widest text-muted">
            Dev-only verification workbench • Phase 2 Visual QA Specification
          </p>
        </div>

        {/* 1. Color Palette Tokens */}
        <section className="flex flex-col gap-6">
          <SectionLabel text="01 / PALETTE TOKENS & SWATCHES" color="muted" />
          <div className="grid grid-cols-2 sm:grid-cols-4 lg:grid-cols-6 gap-4">
            {[
              { name: 'ink-950', hex: '#050505', bg: 'bg-[#050505]', border: 'border-white/10' },
              { name: 'ink-900', hex: '#0A0A0A', bg: 'bg-[#0A0A0A]', border: 'border-white/10' },
              { name: 'ink-800', hex: '#141414', bg: 'bg-[#141414]', border: 'border-white/10' },
              { name: 'ink-700', hex: '#1C1C1C', bg: 'bg-[#1C1C1C]', border: 'border-white/10' },
              { name: 'crimson-950', hex: '#2A0B09', bg: 'bg-[#2A0B09]', border: 'border-crimson-500/30' },
              { name: 'crimson-600', hex: '#8F1D3A', bg: 'bg-[#8F1D3A]', border: 'border-none' },
              { name: 'crimson-500', hex: '#B3264A', bg: 'bg-[#B3264A]', border: 'border-none' },
              { name: 'crimson-400', hex: '#D85A78', bg: 'bg-[#D85A78]', border: 'border-none' },
              { name: 'bone', hex: '#EDEAE6', bg: 'bg-[#EDEAE6] text-black', border: 'border-none' },
              { name: 'muted', hex: '#9A938E', bg: 'bg-[#9A938E] text-black', border: 'border-none' },
              { name: 'hairline', hex: 'rgba(255,255,255,.08)', bg: 'bg-white/[0.08]', border: 'border-white/20' },
            ].map((token) => (
              <div
                key={token.name}
                className="flex flex-col gap-2 rounded-xl border border-hairline bg-ink-800/60 p-3"
              >
                <div
                  className={`h-16 w-full rounded-lg ${token.bg} ${token.border} flex items-end p-2`}
                >
                  <span className="font-mono text-[9px] uppercase font-bold tracking-wider opacity-80">
                    {token.hex}
                  </span>
                </div>
                <span className="font-mono text-xs font-semibold text-bone">{token.name}</span>
              </div>
            ))}
          </div>
        </section>

        {/* 2. Custom Cursor Interactive Targets */}
        <section className="flex flex-col gap-6">
          <SectionLabel text="02 / CUSTOM CURSOR BENCHMARK" color="crimson" />
          <p className="text-sm text-muted">
            Hover each target below to observe the rAF lerp interpolation, ring expansion, and contextual micro-labels.
          </p>

          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
            <HairlineCard
              cursor="default"
              className="flex flex-col gap-3 justify-center items-center text-center min-h-[140px]"
            >
              <span className="font-mono text-xs uppercase tracking-widest text-muted">
                DEFAULT TARGET
              </span>
              <p className="text-xs text-bone">Dot 6px + Ring 34px</p>
            </HairlineCard>

            <HairlineCard
              cursor="link"
              className="flex flex-col gap-3 justify-center items-center text-center min-h-[140px]"
            >
              <span className="font-mono text-xs uppercase tracking-widest text-crimson-400">
                LINK TARGET
              </span>
              <p className="text-xs text-bone">Ring expands to 56px (Crimson)</p>
            </HairlineCard>

            <HairlineCard
              cursor="view"
              cursorLabel="VIEW"
              className="flex flex-col gap-3 justify-center items-center text-center min-h-[140px]"
            >
              <Eye className="h-5 w-5 text-crimson-500" />
              <span className="font-mono text-xs uppercase tracking-widest text-bone">
                VIEW TARGET
              </span>
              <p className="text-xs text-muted">Ring expands to 96px + &ldquo;VIEW&rdquo; label</p>
            </HairlineCard>

            <HairlineCard
              cursor="drag"
              cursorLabel="DRAG"
              className="flex flex-col gap-3 justify-center items-center text-center min-h-[140px]"
            >
              <MoveRight className="h-5 w-5 text-crimson-500" />
              <span className="font-mono text-xs uppercase tracking-widest text-bone">
                DRAG TARGET
              </span>
              <p className="text-xs text-muted">Ring expands to 96px + &ldquo;DRAG&rdquo; label</p>
            </HairlineCard>
          </div>
        </section>

        {/* 3. Typography & Reveals */}
        <section className="flex flex-col gap-6">
          <SectionLabel text="03 / TYPOGRAPHIC HIERARCHY & REVEALS" color="muted" />

          <HairlineCard className="flex flex-col gap-8">
            <div>
              <span className="font-mono text-[10px] uppercase tracking-widest text-muted">
                Headline with Mixed Weights (Inter Tight)
              </span>
              <h2 className="font-display text-3xl sm:text-5xl lg:text-6xl tracking-tight text-bone mt-2 leading-[1.1]">
                Engineering <strong className="font-extrabold text-white">scalable</strong> architecture for{' '}
                <span className="font-light italic text-transparent bg-clip-text bg-gradient-to-r from-crimson-400 to-crimson-600">
                  modern enterprises
                </span>
              </h2>
            </div>

            <div className="border-t border-hairline pt-6 flex flex-col gap-3">
              <span className="font-mono text-[10px] uppercase tracking-widest text-muted">
                Line Mask Reveal (RevealLines primitive)
              </span>
              <RevealLines
                as="h3"
                className="font-display text-2xl sm:text-3xl font-bold text-bone"
                lines={[
                  'Designing high-throughput event processing engines',
                  'with sub-10ms latency and resilient database transactions.',
                ]}
              />
            </div>

            <div className="border-t border-hairline pt-6 flex flex-col gap-3">
              <div className="flex items-center justify-between">
                <span className="font-mono text-[10px] uppercase tracking-widest text-muted">
                  ScrambleText Decoder (Click to re-scramble)
                </span>
                <button
                  onClick={() => setScrambleKey((k) => k + 1)}
                  data-cursor="link"
                  className="font-mono text-xs text-crimson-400 hover:text-white"
                >
                  [Re-decode]
                </button>
              </div>
              <p className="font-mono text-lg text-crimson-400">
                <ScrambleText
                  key={scrambleKey}
                  text="CRITICAL_INFRASTRUCTURE // 99.999% SLA VERIFIED"
                />
              </p>
            </div>
          </HairlineCard>
        </section>

        {/* 4. Motion Primitives: Magnetic, Counters, Cards & Image Clip */}
        <section className="flex flex-col gap-6">
          <SectionLabel text="04 / MOTION INTERACTION PRIMITIVES" color="crimson" />

          <div className="grid grid-cols-1 md:grid-cols-3 gap-6">
            <HairlineCard className="flex flex-col justify-between gap-6">
              <div>
                <span className="font-mono text-[10px] uppercase tracking-widest text-muted">
                  MAGNETIC PRIMITIVE (±12px Attraction)
                </span>
                <p className="text-sm text-bone mt-2">
                  Pulls organically toward the cursor using spring physics.
                </p>
              </div>

              <div className="py-6 flex justify-center">
                <Magnetic strength={14}>
                  <button
                    data-cursor="link"
                    className="inline-flex items-center gap-2 rounded-full border border-crimson-500/50 bg-crimson-600 px-6 py-3 font-display text-xs font-bold text-white shadow-[0_0_25px_rgba(179,38,74,0.35)] transition-all hover:bg-crimson-500"
                  >
                    <span>Magnetic CTA</span>
                    <ArrowUpRight className="h-4 w-4" />
                  </button>
                </Magnetic>
              </div>
            </HairlineCard>

            <HairlineCard className="flex flex-col justify-between gap-6">
              <div>
                <span className="font-mono text-[10px] uppercase tracking-widest text-muted">
                  COUNTUP TABULAR METRICS
                </span>
                <p className="text-sm text-bone mt-2">
                  Smooth expo ramp on view with zero CLS layout shifts.
                </p>
              </div>

              <div className="flex flex-col gap-4 py-2">
                <div className="flex items-baseline justify-between border-b border-hairline pb-2">
                  <span className="text-xs text-muted">Daily Processed</span>
                  <CountUp value={40} suffix="M+" className="text-2xl font-bold text-bone" />
                </div>
                <div className="flex items-baseline justify-between border-b border-hairline pb-2">
                  <span className="text-xs text-muted">System Availability</span>
                  <CountUp value={99.99} decimals={2} suffix="%" className="text-2xl font-bold text-crimson-400" />
                </div>
                <div className="flex items-baseline justify-between">
                  <span className="text-xs text-muted">Enterprise Deployments</span>
                  <CountUp value={120} suffix="+" className="text-2xl font-bold text-bone" />
                </div>
              </div>
            </HairlineCard>

            <HairlineCard className="flex flex-col justify-between gap-6">
              <div>
                <span className="font-mono text-[10px] uppercase tracking-widest text-muted">
                  CLIPREVEAL CURTAIN
                </span>
                <p className="text-sm text-bone mt-2">
                  Curtain inset animation + 1.15 scale decompression.
                </p>
              </div>

              <ClipReveal className="h-36 w-full rounded-xl border border-hairline">
                <div className="relative h-full w-full">
                  <Image
                    src="/assets/aistudio/660481239_1793976995439673_6b3644f6.jpg"
                    alt="Developer Workspace"
                    fill
                    className="object-cover"
                    sizes="400px"
                    priority
                  />
                </div>
              </ClipReveal>
            </HairlineCard>
          </div>
        </section>

        {/* 5. Infinite Marquee Ticker */}
        <section className="flex flex-col gap-6">
          <SectionLabel text="05 / INFINITE MARQUEE TICKER" color="muted" />

          <HairlineCard className="flex flex-col gap-6 p-6">
            <span className="font-mono text-[10px] uppercase tracking-widest text-muted">
              Tech Stack Marquee (Duplicated Track, Edge Mask, Pause on Hover)
            </span>

            <Marquee speed={22} className="py-2">
              {[
                'Next.js 15 App Router',
                'TypeScript Strict',
                'PostgreSQL 16',
                'Prisma ORM',
                'Better Auth',
                'Motion',
                'Tailwind CSS',
                'Lenis Smooth Scroll',
                'Docker Monolith',
              ].map((tech) => (
                <div
                  key={tech}
                  className="mx-4 flex items-center gap-3 rounded-full border border-hairline bg-ink-950/80 px-5 py-2 font-mono text-xs font-medium text-bone shadow-sm"
                >
                  <span className="h-1.5 w-1.5 rounded-full bg-crimson-500" />
                  <span>{tech}</span>
                </div>
              ))}
            </Marquee>
          </HairlineCard>
        </section>
      </main>
    </div>
  );
}
