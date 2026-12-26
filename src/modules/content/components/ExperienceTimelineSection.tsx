import React from 'react';
import Image from 'next/image';
import { ExperienceDTO } from '@/src/modules/content/types';
import { SectionLabel } from '@/src/shared/motion/SectionLabel';
import { HairlineCard } from '@/src/shared/motion/HairlineCard';
import { Calendar } from 'lucide-react';

interface ExperienceTimelineSectionProps {
  experiences: ExperienceDTO[];
  faNote?: string;
  imageSrc?: string | null;
  imageAlt: string;
}

export function ExperienceTimelineSection({
  experiences,
  faNote,
  imageSrc,
  imageAlt,
}: ExperienceTimelineSectionProps) {
  return (
    <section id="experience" className="relative scroll-mt-24 py-24 sm:py-32 border-t border-hairline">
      <div className="mx-auto max-w-7xl px-6 sm:px-8">
        <div className="grid grid-cols-1 lg:grid-cols-12 gap-12 lg:gap-16">
          {/* Left Column: Sticky Summary Panel */}
          <div className="lg:col-span-5">
            <div className="lg:sticky lg:top-32 flex flex-col gap-8">
              <div className="flex flex-col gap-4">
                <SectionLabel text="EXPERIENCE" color="crimson" />
                <h2 className="font-display text-3xl sm:text-5xl font-extrabold tracking-tight text-bone leading-[1.08]">
                  Professional <span className="text-bone-pure">Milestones</span> &amp; Impact
                </h2>
                {faNote && (
                  <div dir="rtl" className="font-persian text-sm text-muted leading-relaxed bidi-isolate">
                    {faNote}
                  </div>
                )}
              </div>

              {/* Big Year + Portrait Thumbnail Badge */}
              <HairlineCard className="flex items-center gap-6 p-6">
                <div className="relative h-20 w-20 rounded-2xl overflow-hidden border border-hairline bg-ink-950 shrink-0">
                  <Image
                    src={imageSrc || '/assets/aistudio/13d30df188c6481f35a415aa33121ba5_95fabf98.jpg'}
                    alt={imageAlt}
                    fill
                    className="object-cover"
                    sizes="80px"
                  />
                </div>
                <div className="flex flex-col">
                  <span className="font-mono text-3xl font-black text-bone">2026</span>
                  <span className="font-mono text-xs uppercase tracking-wider text-crimson-400 font-semibold">
                    12+ Years Industry Lead
                  </span>
                  <span className="text-xs text-muted mt-0.5">Architecting Tier-1 Distributed Software</span>
                </div>
              </HairlineCard>
            </div>
          </div>

          {/* Right Column: Timeline Cards */}
          <div className="lg:col-span-7 flex flex-col gap-8">
            {experiences.map((exp) => (
              <HairlineCard
                key={exp.id}
                className="flex flex-col gap-6 p-8 relative overflow-hidden"
              >
                {/* Header of Role */}
                <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3 border-b border-hairline pb-4">
                  <div className="flex flex-col">
                    <div className="flex items-center gap-2.5">
                      <h3 className="font-display text-xl sm:text-2xl font-bold text-bone">
                        {exp.role}
                      </h3>
                      {exp.current && (
                        <span className="inline-flex items-center gap-1.5 rounded-full border border-crimson-500/40 bg-crimson-950/60 px-2.5 py-0.5 font-mono text-[9px] uppercase tracking-wider text-crimson-400">
                          <span className="h-1.5 w-1.5 rounded-full bg-crimson-500 animate-pulse" />
                          Current
                        </span>
                      )}
                    </div>
                    <span className="font-display text-sm font-medium text-crimson-400 mt-1">
                      {exp.company}
                    </span>
                  </div>

                  <div className="flex items-center gap-1.5 font-mono text-xs text-muted">
                    <Calendar className="h-3.5 w-3.5" />
                    <span>
                      {exp.periodStart} — {exp.current ? 'Present' : exp.periodEnd}
                    </span>
                  </div>
                </div>

                {/* Bullets */}
                <ul className="flex flex-col gap-3">
                  {exp.bullets.map((b, i) => (
                    <li key={i} className="flex items-start gap-3 text-sm text-bone/90 leading-relaxed">
                      <span className="h-1.5 w-1.5 rounded-full bg-crimson-500 shrink-0 mt-2" />
                      <span>{b}</span>
                    </li>
                  ))}
                </ul>

                {/* Persian bullets if provided */}
                {exp.bulletsFa && exp.bulletsFa.length > 0 && (
                  <div dir="rtl" className="border-t border-hairline pt-4 flex flex-col gap-2 font-persian text-xs text-muted/80 bidi-isolate">
                    {exp.bulletsFa.map((bf, idx) => (
                      <p key={idx}>{bf}</p>
                    ))}
                  </div>
                )}
              </HairlineCard>
            ))}
          </div>
        </div>
      </div>
    </section>
  );
}
