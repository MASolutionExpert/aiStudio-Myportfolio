'use client';

import React, { useState } from 'react';
import { motion, AnimatePresence } from 'motion/react';
import { ChevronDown, HelpCircle } from 'lucide-react';
import { FaqDTO } from '@/src/modules/content/types';
import { SectionLabel } from '@/src/shared/motion/SectionLabel';

interface FaqAccordionProps {
  faqs: FaqDTO[];
  faNote?: string;
}

export function FaqAccordion({ faqs, faNote }: FaqAccordionProps) {
  const [openIndex, setOpenIndex] = useState<number | null>(0);

  const toggleItem = (index: number) => {
    setOpenIndex((current) => (current === index ? null : index));
  };

  return (
    <div className="flex flex-col gap-8 w-full max-w-4xl mx-auto pt-16">
      <div className="flex flex-col items-center text-center gap-3">
        <SectionLabel text="ENGAGEMENT KNOWLEDGE BASE" color="crimson" />
        <h2 className="font-display text-2xl sm:text-3xl font-extrabold tracking-tight text-bone">
          Frequently Answered Inquiries
        </h2>
        {faNote && (
          <p dir="rtl" className="text-xs text-bone/60 font-sans max-w-md">
            {faNote}
          </p>
        )}
      </div>

      <div className="flex flex-col gap-3">
        {faqs.map((faq, index) => {
          const isOpen = openIndex === index;
          const itemId = `faq-content-${index}`;
          const buttonId = `faq-button-${index}`;

          return (
            <div
              key={faq.id || index}
              className={`rounded-2xl border transition-all duration-300 overflow-hidden ${
                isOpen
                  ? 'border-crimson-500/40 bg-ink-950/90 shadow-[0_0_30px_rgba(226,55,43,0.12)]'
                  : 'border-hairline bg-ink-950/40 hover:border-hairline/80'
              }`}
            >
              <button
                id={buttonId}
                aria-expanded={isOpen}
                aria-controls={itemId}
                onClick={() => toggleItem(index)}
                data-cursor="pointer"
                className="w-full flex items-center justify-between p-5 sm:p-6 text-left transition-colors focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-crimson-500"
              >
                <div className="flex items-center gap-3.5 pr-4">
                  <div className="flex h-8 w-8 items-center justify-center rounded-lg border border-hairline bg-ink-900 text-crimson-400 shrink-0">
                    <HelpCircle className="h-4 w-4" />
                  </div>
                  <span className="font-display text-sm sm:text-base font-bold text-bone">
                    {faq.question}
                  </span>
                </div>

                <div
                  className={`flex h-8 w-8 items-center justify-center rounded-lg border border-hairline bg-ink-900 text-muted transition-transform duration-300 shrink-0 ${
                    isOpen ? 'rotate-180 text-crimson-400 border-crimson-500/30' : ''
                  }`}
                >
                  <ChevronDown className="h-4 w-4" />
                </div>
              </button>

              <AnimatePresence initial={false}>
                {isOpen && (
                  <motion.div
                    id={itemId}
                    role="region"
                    aria-labelledby={buttonId}
                    initial={{ height: 0, opacity: 0 }}
                    animate={{ height: 'auto', opacity: 1 }}
                    exit={{ height: 0, opacity: 0 }}
                    transition={{ duration: 0.3, ease: [0.16, 1, 0.3, 1] }}
                    className="overflow-hidden"
                  >
                    <div className="px-5 pb-6 sm:px-6 sm:pb-7 flex flex-col gap-4 border-t border-hairline/60 pt-4">
                      <p className="text-sm text-bone/80 leading-relaxed">
                        {faq.answer}
                      </p>

                      {faq.answerFa && (
                        <div
                          dir="rtl"
                          className="p-4 rounded-xl bg-ink-900/60 border border-hairline text-xs font-sans text-bone/70 leading-relaxed"
                          style={{ unicodeBidi: 'isolate' }}
                        >
                          {faq.answerFa}
                        </div>
                      )}
                    </div>
                  </motion.div>
                )}
              </AnimatePresence>
            </div>
          );
        })}
      </div>
    </div>
  );
}
