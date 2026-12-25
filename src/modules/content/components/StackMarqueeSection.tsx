import React from 'react';
import { StackItemDTO } from '@/src/modules/content/types';
import { Marquee } from '@/src/shared/motion/Marquee';
import { SectionLabel } from '@/src/shared/motion/SectionLabel';
import { TechLogo } from '@/src/modules/content/components/TechLogo';

interface StackMarqueeSectionProps {
  stackItems: StackItemDTO[];
  faNote?: string;
}

export function StackMarqueeSection({ stackItems, faNote }: StackMarqueeSectionProps) {
  // Split items into two equal tracks for opposite direction marquees
  const half = Math.ceil(stackItems.length / 2);
  const row1 = stackItems.slice(0, half);
  const row2 = stackItems.slice(half);

  return (
    <section id="stack" className="relative scroll-mt-24 py-20 border-y border-hairline bg-ink-950/70 overflow-hidden">
      <div className="mx-auto max-w-7xl px-6 sm:px-8 mb-10 flex flex-col sm:flex-row sm:items-end justify-between gap-4">
        <div className="flex flex-col gap-2">
          <SectionLabel text="TECHNICAL STACK" color="crimson" />
          <h2 className="font-display text-2xl sm:text-3xl font-extrabold text-bone">
            Core Technologies &amp; Infrastructure
          </h2>
        </div>
        {faNote && (
          <div dir="rtl" className="font-persian text-xs text-muted/80 max-w-md bidi-isolate">
            {faNote}
          </div>
        )}
      </div>

      <div className="flex flex-col gap-5">
        {/* Row 1: Leftward Marquee */}
        <Marquee speed={28} direction="left" edgeFade pauseOnHover>
          {row1.map((item) => (
            <div
              key={item.id}
              data-cursor="link"
              className="mx-2.5 group flex items-center gap-2.5 rounded-full border border-hairline bg-ink-900/90 px-4 py-2 backdrop-blur-sm transition-all duration-300 hover:border-crimson-500/60 hover:scale-[1.03] hover:shadow-[0_0_20px_color-mix(in_srgb,var(--accent)_25%,transparent)] select-none"
            >
              <span className="flex h-6 w-6 items-center justify-center rounded-full border border-line/10 bg-ink-950/90 shrink-0">
                <TechLogo iconKey={item.iconKey} name={item.name} size={13} />
              </span>
              <span className="font-mono text-xs font-semibold text-bone/95 group-hover:text-bone-pure transition-colors whitespace-nowrap">
                {item.name}
              </span>
              <span className="font-mono text-[9px] uppercase tracking-wider text-muted/60">
                {item.category}
              </span>
            </div>
          ))}
        </Marquee>

        {/* Row 2: Rightward Marquee */}
        <Marquee speed={30} direction="right" edgeFade pauseOnHover>
          {row2.map((item) => (
            <div
              key={item.id}
              data-cursor="link"
              className="mx-2.5 group flex items-center gap-2.5 rounded-full border border-hairline bg-ink-900/90 px-4 py-2 backdrop-blur-sm transition-all duration-300 hover:border-crimson-500/60 hover:scale-[1.03] hover:shadow-[0_0_20px_color-mix(in_srgb,var(--accent)_25%,transparent)] select-none"
            >
              <span className="flex h-6 w-6 items-center justify-center rounded-full border border-line/10 bg-ink-950/90 shrink-0">
                <TechLogo iconKey={item.iconKey} name={item.name} size={13} />
              </span>
              <span className="font-mono text-xs font-semibold text-bone/95 group-hover:text-bone-pure transition-colors whitespace-nowrap">
                {item.name}
              </span>
              <span className="font-mono text-[9px] uppercase tracking-wider text-muted/60">
                {item.category}
              </span>
            </div>
          ))}
        </Marquee>
      </div>
    </section>
  );
}
