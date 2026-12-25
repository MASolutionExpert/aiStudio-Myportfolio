'use client';

import React, { useState } from 'react';
import Image from 'next/image';
import { SectionHeader } from '@/src/shared/components/bilingual/SectionHeader';
import { Play } from 'lucide-react';

interface PhilosophyFilmSectionProps {
  videoUrl?: string | null;
  videoPosterKey?: string | null;
  faNote?: string;
}

export function PhilosophyFilmSection({
  videoUrl = '/api/media/philosophy.mp4',
  videoPosterKey = '/assets/aistudio/660481239_1793976995439673_6b3644f6.jpg',
  faNote,
}: PhilosophyFilmSectionProps) {
  const [isPlaying, setIsPlaying] = useState(false);

  return (
    <section id="philosophy" className="relative scroll-mt-24 py-24 sm:py-32 border-t border-hairline overflow-hidden">
      <div className="mx-auto max-w-7xl px-6 sm:px-8 flex flex-col gap-12 items-center text-center">
        <SectionHeader
          align="center"
          label="THE ENGINEER BEHIND THE CODE"
          titleLight="A Short Film on My"
          titleStrong="Engineering Philosophy"
          faNote={faNote}
        />

        {/* Video Facade Container */}
        <div
          data-cursor="view"
          data-cursor-label="PLAY"
          className="theme-dark relative h-[340px] sm:h-[520px] w-full max-w-4xl rounded-3xl border border-hairline overflow-hidden bg-ink-950 shadow-[0_0_80px_color-mix(in_srgb,var(--accent)_15%,transparent)] group"
        >
          {!isPlaying ? (
            <div
              onClick={() => setIsPlaying(true)}
              className="relative h-full w-full cursor-pointer"
            >
              <Image
                src={videoPosterKey || '/assets/aistudio/660481239_1793976995439673_6b3644f6.jpg'}
                alt="Engineering Philosophy Film Cover"
                fill
                className="object-cover transition-transform duration-700 ease-out group-hover:scale-105"
                sizes="(max-width: 1024px) 100vw, 896px"
              />
              <div className="absolute inset-0 bg-ink-950/40 group-hover:bg-ink-950/20 transition-colors" />

              {/* Pulsing Play Button */}
              <div className="absolute inset-0 flex items-center justify-center">
                <div className="flex h-20 w-20 items-center justify-center rounded-full border border-crimson-500/60 bg-crimson-600/90 text-white shadow-[0_0_40px_color-mix(in_srgb,var(--accent)_60%,transparent)] transition-all duration-300 group-hover:scale-110 group-hover:bg-crimson-500">
                  <Play className="h-8 w-8 ml-1 fill-bone-pure" />
                </div>
              </div>

              {/* Micro Caption */}
              <div className="absolute bottom-6 left-6 right-6 flex items-center justify-between text-xs text-bone font-mono">
                <span>RUNTIME // 02:40</span>
                <span className="hidden sm:inline">HIGH DEFINITION • RANGE STREAMED</span>
              </div>
            </div>
          ) : (
            <video
              src={videoUrl || '/api/media/philosophy.mp4'}
              controls
              autoPlay
              preload="metadata"
              className="h-full w-full object-cover"
            />
          )}
        </div>
      </div>
    </section>
  );
}
