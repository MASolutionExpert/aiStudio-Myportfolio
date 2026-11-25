'use client';

import React from 'react';
import { CapabilityDTO } from '@/src/modules/content/types';
import { SectionHeader } from '@/src/shared/components/bilingual/SectionHeader';
import { HairlineCard } from '@/src/shared/motion/HairlineCard';
import {
  CodeWindowVisual,
  WaveformVisual,
  ServerRackVisual,
  GlobeVisual,
} from '@/src/shared/components/visuals/MiniVisuals';

interface CapabilitiesBentoSectionProps {
  capabilities: CapabilityDTO[];
  faNote?: string;
}

export function CapabilitiesBentoSection({
  capabilities,
  faNote,
}: CapabilitiesBentoSectionProps) {
  const getVisual = (key: string, idx: number) => {
    switch (key) {
      case 'code':
        return <CodeWindowVisual />;
      case 'waveform':
        return <WaveformVisual />;
      case 'server':
        return <ServerRackVisual />;
      case 'globe':
        return <GlobeVisual />;
      default:
        // Fallback by index
        if (idx === 0) return <CodeWindowVisual />;
        if (idx === 1) return <WaveformVisual />;
        if (idx === 2) return <ServerRackVisual />;
        return <GlobeVisual />;
    }
  };

  return (
    <section id="solutions" className="relative scroll-mt-24 py-24 sm:py-32">
      <div className="mx-auto max-w-7xl px-6 sm:px-8 flex flex-col gap-16">
        <SectionHeader
          label="WHY PARTNER WITH ME"
          titleLight="Engineered for"
          titleStrong="Extreme Scale &amp; Performance"
          faNote={faNote}
        />

        {/* 2x2 Bento Grid */}
        <div className="grid grid-cols-1 md:grid-cols-2 gap-8">
          {capabilities.map((cap, idx) => (
            <HairlineCard
              key={cap.id}
              className="flex flex-col justify-between gap-6 p-8"
            >
              {/* Top: Live Interactive Mini-Visual */}
              <div className="w-full">
                {getVisual(cap.visualKey, idx)}
              </div>

              {/* Bottom: Text & Persian Translation */}
              <div className="flex flex-col gap-3">
                <span className="font-mono text-[10px] uppercase tracking-widest text-crimson-400">
                  PILLAR 0{idx + 1}
                </span>

                <h3 className="font-display text-xl sm:text-2xl font-bold text-bone">
                  {cap.title}
                </h3>

                <p className="font-display text-sm text-muted leading-relaxed">
                  {cap.description}
                </p>

                {cap.descriptionFa && (
                  <div
                    dir="rtl"
                    className="mt-1 font-persian text-xs text-muted/80 leading-relaxed border-t border-hairline pt-3 bidi-isolate"
                  >
                    {cap.descriptionFa}
                  </div>
                )}
              </div>
            </HairlineCard>
          ))}
        </div>
      </div>
    </section>
  );
}
