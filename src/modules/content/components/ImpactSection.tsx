'use client';

import React, { useState } from 'react';
import Image from 'next/image';
import { motion, AnimatePresence } from 'motion/react';
import { MetricCounter } from '@/src/modules/settings/types';
import { TestimonialDTO } from '@/src/modules/content/types';
import { SectionHeader } from '@/src/shared/components/bilingual/SectionHeader';
import { CountUp } from '@/src/shared/motion/CountUp';
import { HairlineCard } from '@/src/shared/motion/HairlineCard';
import { ChevronLeft, ChevronRight, Star, Quote } from 'lucide-react';

interface ImpactSectionProps {
  counters: MetricCounter[];
  testimonials: TestimonialDTO[];
  faNote?: string;
}

export function ImpactSection({
  counters,
  testimonials,
  faNote,
}: ImpactSectionProps) {
  const [activeIdx, setActiveIdx] = useState(0);

  const prevTestimonial = () => {
    setActiveIdx((prev) => (prev - 1 + testimonials.length) % testimonials.length);
  };

  const nextTestimonial = () => {
    setActiveIdx((prev) => (prev + 1) % testimonials.length);
  };

  const current = testimonials[activeIdx] || testimonials[0];

  return (
    <section id="impact" className="relative scroll-mt-24 py-24 sm:py-32 border-t border-hairline bg-ink-950/50">
      <div className="mx-auto max-w-7xl px-6 sm:px-8 flex flex-col gap-20">
        <SectionHeader
          label="IMPACT"
          titleLight="Engineering Impact"
          titleStrong="&amp; Client Feedback"
          faNote={faNote}
        />

        {/* 1. Tabular Counters Metric Row */}
        {counters && counters.length > 0 && (
          <div className="grid grid-cols-2 lg:grid-cols-4 gap-6">
            {counters.map((cnt, idx) => (
              <HairlineCard key={idx} className="flex flex-col gap-2 p-6 sm:p-8">
                <span className="font-mono text-3xl sm:text-5xl font-extrabold text-bone tracking-tight">
                  <CountUp
                    value={cnt.value}
                    decimals={cnt.decimals || 0}
                    prefix={cnt.prefix || ''}
                    suffix={cnt.suffix || ''}
                  />
                </span>
                <span className="font-display text-sm font-semibold text-white mt-1">
                  {cnt.label}
                </span>
                {cnt.sublabel && (
                  <span className="font-mono text-[10px] uppercase tracking-wider text-muted/80">
                    {cnt.sublabel}
                  </span>
                )}
              </HairlineCard>
            ))}
          </div>
        )}

        {/* 2. Accessible Testimonial Carousel */}
        {testimonials && testimonials.length > 0 && current && (
          <div
            role="region"
            aria-roledescription="carousel"
            aria-label="Executive Testimonials"
            className="flex flex-col gap-6"
          >
            <div className="flex items-center justify-between border-b border-hairline pb-4">
              <span className="font-mono text-xs text-muted uppercase tracking-wider">
                ENDORSEMENTS {activeIdx + 1} OF {testimonials.length}
              </span>

              {/* Navigation Controls */}
              <div className="flex items-center gap-3">
                <button
                  onClick={prevTestimonial}
                  data-cursor="link"
                  aria-label="Previous testimonial"
                  className="flex h-10 w-10 items-center justify-center rounded-full border border-hairline bg-ink-900 text-bone hover:border-crimson-500 hover:text-white transition-all"
                >
                  <ChevronLeft className="h-5 w-5" />
                </button>
                <button
                  onClick={nextTestimonial}
                  data-cursor="link"
                  aria-label="Next testimonial"
                  className="flex h-10 w-10 items-center justify-center rounded-full border border-hairline bg-ink-900 text-bone hover:border-crimson-500 hover:text-white transition-all"
                >
                  <ChevronRight className="h-5 w-5" />
                </button>
              </div>
            </div>

            <AnimatePresence mode="wait">
              <motion.div
                key={current.id}
                initial={{ opacity: 0, y: 15 }}
                animate={{ opacity: 1, y: 0 }}
                exit={{ opacity: 0, y: -15 }}
                transition={{ duration: 0.35 }}
              >
                <HairlineCard className="flex flex-col gap-8 p-8 sm:p-12">
                  {/* Rating Stars & Quote Icon */}
                  <div className="flex items-center justify-between">
                    <div className="flex items-center gap-1.5 text-crimson-500">
                      {Array.from({ length: current.rating || 5 }).map((_, i) => (
                        <Star key={i} className="h-4 w-4 fill-crimson-500 text-crimson-500" />
                      ))}
                    </div>
                    <Quote className="h-8 w-8 text-white/10" />
                  </div>

                  {/* Main Quote */}
                  <blockquote className="font-display text-xl sm:text-2xl lg:text-3xl font-medium leading-relaxed text-bone">
                    &ldquo;{current.quote}&rdquo;
                  </blockquote>

                  {/* Persian Quote Companion */}
                  {current.quoteFa && (
                    <div
                      dir="rtl"
                      className="border-t border-hairline pt-6 font-persian text-sm sm:text-base leading-relaxed text-muted/90 bidi-isolate"
                    >
                      {current.quoteFa}
                    </div>
                  )}

                  {/* Author Meta */}
                  <div className="flex items-center gap-4 pt-4 border-t border-hairline">
                    {current.avatarKey && (
                      <div className="relative h-12 w-12 rounded-full overflow-hidden border border-hairline bg-ink-950 shrink-0">
                        <Image
                          src={current.avatarKey}
                          alt={current.name}
                          fill
                          className="object-cover"
                          sizes="48px"
                        />
                      </div>
                    )}
                    <div className="flex flex-col">
                      <span className="font-display text-base font-bold text-white">
                        {current.name}
                      </span>
                      <span className="font-mono text-xs text-muted">
                        {current.role} • {current.company}
                      </span>
                    </div>
                  </div>
                </HairlineCard>
              </motion.div>
            </AnimatePresence>
          </div>
        )}
      </div>
    </section>
  );
}
