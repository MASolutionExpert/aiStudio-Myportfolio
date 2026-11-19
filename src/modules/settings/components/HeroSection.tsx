'use client';

import React from 'react';
import Image from 'next/image';
import Link from 'next/link';
import { ArrowUpRight, FileDown, ShieldCheck, Cpu } from 'lucide-react';
import { SiteSettingsDTO } from '@/src/modules/settings/types';
import { SectionLabel } from '@/src/shared/motion/SectionLabel';
import { ScrambleText } from '@/src/shared/motion/ScrambleText';
import { Magnetic } from '@/src/shared/motion/Magnetic';
import { TimeClock } from '@/src/shared/components/shell/TimeClock';
import { RedGrid } from '@/src/shared/components/atmosphere/RedGrid';

interface HeroSectionProps {
  settings: SiteSettingsDTO;
}

export function HeroSection({ settings }: HeroSectionProps) {
  const resumeUrl = settings.resumeFileKey
    ? `/api/media/${encodeURIComponent(settings.resumeFileKey)}?download=true`
    : '/api/media/resume-mohammadreza-alborzi.pdf?download=true';

  return (
    <section className="relative min-h-[92vh] pt-32 pb-20 sm:pt-40 sm:pb-28 overflow-hidden flex flex-col justify-between">
      {/* Ambient background glows */}
      <div
        aria-hidden="true"
        className="pointer-events-none absolute top-1/4 left-1/2 -translate-x-1/2 -translate-y-1/2 h-[550px] w-[950px] rounded-full bg-crimson-950/25 blur-[160px] -z-20"
      />

      <div className="mx-auto max-w-7xl px-6 sm:px-8 w-full flex-1 flex flex-col justify-center">
        {/* Top Kicker Bar */}
        <div className="flex flex-wrap items-center justify-between gap-4 pb-8 sm:pb-12 border-b border-hairline/60">
          <div className="flex items-center gap-3">
            <SectionLabel
              text={settings.heroLabel || 'SENIOR FULL-STACK ARCHITECT & DISTRIBUTED SYSTEMS'}
              color="crimson"
            />
          </div>

          <div className="flex items-center gap-6 text-muted">
            <TimeClock
              timezone={settings.timezone || 'Asia/Tehran'}
              locationLabel="Tehran, IR"
            />
            <div className="hidden sm:flex items-center gap-2 font-mono text-[11px] text-bone/90">
              <span className="relative flex h-2 w-2">
                <span className="absolute inline-flex h-full w-full animate-ping rounded-full bg-crimson-500 opacity-75" />
                <span className="relative inline-flex h-2 w-2 rounded-full bg-crimson-500" />
              </span>
              <span>{settings.availabilityLabel || 'Available for Select Engagements'}</span>
            </div>
          </div>
        </div>

        {/* Main 2-Column Split */}
        <div className="grid grid-cols-1 lg:grid-cols-12 gap-12 lg:gap-16 items-center py-12 sm:py-16">
          {/* Left Column: Typographic Hierarchy */}
          <div className="lg:col-span-7 flex flex-col gap-8">
            <div className="flex flex-col gap-3">
              <h1 className="font-display text-4xl sm:text-6xl xl:text-7xl font-extrabold tracking-tight text-bone leading-[1.06]">
                <ScrambleText
                  text={settings.headlineStrong || 'Engineering scalable systems'}
                  scrambleDuration={750}
                  speed={28}
                  className="block"
                />
                <span className="block font-light italic text-transparent bg-clip-text bg-gradient-to-r from-crimson-400 via-crimson-500 to-crimson-600">
                  {settings.headlineLight || 'for modern enterprises'}
                </span>
              </h1>
            </div>

            {/* English Subheadline */}
            <p className="text-base sm:text-lg text-muted max-w-2xl leading-relaxed">
              {settings.heroSub ||
                'Full-Stack Software Engineer specializing in performant React applications, robust Node.js backend systems, distributed event engines, and cloud optimization.'}
            </p>

            {/* Persian Companion Copy */}
            {settings.heroSubFa && (
              <div
                dir="rtl"
                lang="fa"
                className="rounded-xl border border-hairline/80 bg-ink-950/60 p-4 sm:p-5 max-w-2xl backdrop-blur-sm"
              >
                <p className="font-fa text-sm sm:text-base leading-relaxed text-bone/90" style={{ unicodeBidi: 'isolate' }}>
                  {settings.heroSubFa}
                </p>
                <div className="flex items-center gap-2 mt-2 pt-2 border-t border-hairline/40 text-muted/70 text-xs font-fa">
                  <ShieldCheck className="h-3.5 w-3.5 text-crimson-500 shrink-0" />
                  <span>طراحی ساختاریافته · کارایی پایدار · تضمین عملکرد سازمانی</span>
                </div>
              </div>
            )}

            {/* Actions Row */}
            <div className="flex flex-wrap items-center gap-4 sm:gap-6 pt-2">
              <Magnetic strength={12}>
                <Link
                  href={settings.heroCtaHref || '/contact'}
                  data-cursor="link"
                  className="group relative inline-flex items-center gap-3 overflow-hidden rounded-full border border-crimson-500/40 bg-gradient-to-r from-crimson-600 via-crimson-500 to-crimson-600 px-8 py-4 font-display text-sm sm:text-base font-bold text-white shadow-[0_0_35px_rgba(179,38,74,0.38)] transition-all duration-300 hover:shadow-[0_0_55px_rgba(179,38,74,0.62)] hover:border-crimson-400"
                >
                  <span>{settings.heroCtaLabel || "Let's Talk"}</span>
                  <ArrowUpRight className="h-4 w-4 transition-transform duration-300 group-hover:translate-x-1 group-hover:-translate-y-1" />
                </Link>
              </Magnetic>

              <Magnetic strength={8}>
                <a
                  href={resumeUrl}
                  download="Mohammadreza_Alborzi_Resume.pdf"
                  data-cursor="link"
                  className="group inline-flex items-center gap-2.5 rounded-full border border-hairline bg-ink-900/90 px-6 py-4 font-mono text-xs uppercase tracking-wider text-bone transition-all duration-300 hover:border-crimson-500/50 hover:bg-ink-800"
                >
                  <FileDown className="h-4 w-4 text-crimson-500 transition-transform group-hover:translate-y-0.5" />
                  <span>Download CV</span>
                </a>
              </Magnetic>
            </div>
          </div>

          {/* Right Column: High-End Portrait Visual Frame */}
          <div className="lg:col-span-5 flex justify-center lg:justify-end">
            <div className="relative w-full max-w-md sm:max-w-lg aspect-[4/5] rounded-3xl overflow-hidden border border-hairline bg-ink-950 shadow-[0_0_60px_rgba(0,0,0,0.8)]">
              {/* RedGrid Backdrop inside portrait card */}
              <RedGrid intensity="medium" radialCenter="50% 40%" />

              {/* Owner Portrait Image */}
              <Image
                src={settings.heroPortraitKey || '/assets/aistudio/13d30df188c6481f35a415aa33121ba5_95fabf98.jpg'}
                alt={`${settings.ownerName || 'Mohammadreza Alborzi'} — ${settings.ownerTitle || 'Senior Full-Stack Engineer'}`}
                fill
                priority
                referrerPolicy="no-referrer"
                className="object-cover object-top opacity-95 transition-transform duration-700 hover:scale-105"
                sizes="(max-width: 768px) 100vw, (max-width: 1200px) 45vw, 480px"
              />

              {/* Dramatic Gradient Scrim for Contrast & Integration */}
              <div
                aria-hidden="true"
                className="pointer-events-none absolute inset-0 bg-gradient-to-t from-ink-950 via-ink-950/20 to-transparent"
              />

              {/* Crimson Atmospheric Edge Glow */}
              <div
                aria-hidden="true"
                className="pointer-events-none absolute inset-0 rounded-3xl ring-1 ring-inset ring-crimson-500/20"
              />

              {/* Floating Bottom Card Overlays */}
              <div className="absolute bottom-5 left-5 right-5 flex flex-col gap-2 rounded-2xl border border-hairline/80 bg-ink-950/85 p-4 backdrop-blur-md">
                <div className="flex items-center justify-between">
                  <div className="flex items-center gap-2">
                    <Cpu className="h-4 w-4 text-crimson-500" />
                    <span className="font-display text-sm font-bold text-bone">
                      Mohammadreza Alborzi
                    </span>
                  </div>
                  <span className="font-mono text-[10px] tracking-widest uppercase text-crimson-400">
                    MA-CORE
                  </span>
                </div>
                <div className="flex items-center justify-between text-muted font-mono text-[11px] pt-1 border-t border-hairline/60">
                  <span>Distributed Systems</span>
                  <span className="text-bone">12+ Years Exp</span>
                </div>
              </div>
            </div>
          </div>
        </div>

        {/* Full-Width Key Metrics Strip Below Split */}
        <div className="mt-8 pt-8 border-t border-hairline/60 grid grid-cols-2 md:grid-cols-4 gap-6 sm:gap-8">
          {settings.counters && settings.counters.length > 0 ? (
            settings.counters.map((ctr) => (
              <div key={ctr.label} className="flex flex-col gap-1">
                <div className="font-mono text-2xl sm:text-3xl font-extrabold tabular-nums tracking-tight text-bone">
                  {ctr.prefix}
                  {ctr.value}
                  <span className="text-crimson-500">{ctr.suffix}</span>
                </div>
                <span className="font-display text-xs sm:text-sm font-semibold text-bone/90">
                  {ctr.label}
                </span>
                {ctr.sublabel && (
                  <span className="font-mono text-[10px] uppercase tracking-wider text-muted">
                    {ctr.sublabel}
                  </span>
                )}
              </div>
            ))
          ) : (
            <>
              <div className="flex flex-col gap-1">
                <div className="font-mono text-2xl sm:text-3xl font-extrabold tabular-nums text-bone">
                  40<span className="text-crimson-500">M+</span>
                </div>
                <span className="font-display text-xs sm:text-sm font-semibold text-bone/90">
                  Daily Events Processed
                </span>
                <span className="font-mono text-[10px] uppercase text-muted">sub-10ms latency</span>
              </div>
              <div className="flex flex-col gap-1">
                <div className="font-mono text-2xl sm:text-3xl font-extrabold tabular-nums text-bone">
                  99.99<span className="text-crimson-500">%</span>
                </div>
                <span className="font-display text-xs sm:text-sm font-semibold text-bone/90">
                  Service Availability
                </span>
                <span className="font-mono text-[10px] uppercase text-muted">mission-critical</span>
              </div>
              <div className="flex flex-col gap-1">
                <div className="font-mono text-2xl sm:text-3xl font-extrabold tabular-nums text-bone">
                  180<span className="text-crimson-500">+</span>
                </div>
                <span className="font-display text-xs sm:text-sm font-semibold text-bone/90">
                  Production Releases
                </span>
                <span className="font-mono text-[10px] uppercase text-muted">zero-downtime</span>
              </div>
              <div className="flex flex-col gap-1">
                <div className="font-mono text-2xl sm:text-3xl font-extrabold tabular-nums text-bone">
                  12<span className="text-crimson-500">+</span>
                </div>
                <span className="font-display text-xs sm:text-sm font-semibold text-bone/90">
                  Years Engineering
                </span>
                <span className="font-mono text-[10px] uppercase text-muted">high-scale systems</span>
              </div>
            </>
          )}
        </div>
      </div>
    </section>
  );
}
