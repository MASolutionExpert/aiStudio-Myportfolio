import React from 'react';
import type { Metadata } from 'next';
import { Mail, Phone, MapPin, Clock, ArrowUpRight, ShieldCheck } from 'lucide-react';
import { getSiteSettings } from '@/src/modules/settings/repository';
import { getFaqs } from '@/src/modules/content/repository';
import { SectionLabel } from '@/src/shared/motion/SectionLabel';
import { TimeClock } from '@/src/shared/components/shell/TimeClock';
import { ConsultationForm } from '@/src/modules/contact/components/ConsultationForm';
import { FaqAccordion } from '@/src/modules/contact/components/FaqAccordion';
import { OWNER } from '@/src/core/config/owner';

export const metadata: Metadata = {
  title: 'Direct Engagement & Consultation | Mohammadreza Alborzi',
  description:
    'Initiate an enterprise architectural consultation with senior full-stack engineer Mohammadreza Alborzi (محمدرضا البرزی). High-throughput systems, cloud migrations, and full-stack technical leadership.',
  openGraph: {
    title: 'Consultation & Inquiries | Mohammadreza Alborzi',
    description:
      'Initiate an enterprise architectural consultation with senior full-stack engineer Mohammadreza Alborzi (محمدرضا البرزی).',
  },
};

export default async function ContactPage() {
  const [settings, faqs] = await Promise.all([
    getSiteSettings(),
    getFaqs(),
  ]);

  const email = settings.email || OWNER.email;
  const phone = settings.phone;
  const content = settings.contactPage;
  const location = settings.location || OWNER.location;
  const timezone = settings.timezone || OWNER.timezone;

  const contactJsonLd = {
    '@context': 'https://schema.org',
    '@type': 'ContactPage',
    name: 'Initiate Architectural Consultation | Mohammadreza Alborzi',
    description: 'Direct inquiry channel for senior full-stack architecture contracts and advisory.',
    url: `${process.env.APP_URL || 'https://alborzi.dev'}/contact`,
    mainEntity: {
      '@type': 'Person',
      name: OWNER.name,
      alternateName: OWNER.nameFa,
      jobTitle: OWNER.title,
      email,
      telephone: phone || undefined,
      address: {
        '@type': 'PostalAddress',
        addressLocality: 'Tehran',
        addressCountry: 'Iran',
      },
    },
  };

  return (
    <>
      <script
        type="application/ld+json"
        dangerouslySetInnerHTML={{ __html: JSON.stringify(contactJsonLd) }}
      />
      <main className="relative min-h-screen pt-32 pb-24 sm:pt-40 sm:pb-32 overflow-hidden">
        {/* Ambient background glow */}
        <div
          aria-hidden="true"
          className="pointer-events-none absolute top-1/3 left-1/2 -translate-x-1/2 -translate-y-1/2 h-[550px] w-[900px] rounded-full bg-crimson-950/20 blur-[160px] -z-10"
        />

        <div className="mx-auto max-w-7xl px-6 sm:px-8">
          {/* Split View Header & Form */}
          <div className="grid grid-cols-1 lg:grid-cols-12 gap-12 lg:gap-16 items-start pb-20">
            {/* Left Column: Direct Inquiries & Context (Server Component) */}
            <div className="lg:col-span-5 flex flex-col gap-10">
              <div className="flex flex-col gap-3">
                <SectionLabel text="DIRECT ENGAGEMENT" color="crimson" />
                <h1 dir="auto" className="font-display text-[2rem] sm:text-5xl font-extrabold tracking-tight text-bone leading-[1.15]">
                  <span className="block">{content.heading}</span>
                  <span className="block text-balance pb-2 pr-2 text-transparent bg-clip-text bg-gradient-to-r from-crimson-400 via-crimson-500 to-crimson-600 font-light italic">
                    {content.headingAccent}
                  </span>
                </h1>
                {content.intro && (
                  <p dir="auto" className="text-base text-muted leading-relaxed mt-2">{content.intro}</p>
                )}
                {content.introFa && (
                  <p dir="rtl" className="text-xs text-bone/70 font-sans leading-relaxed pt-1" style={{ unicodeBidi: 'isolate' }}>
                    {content.introFa}
                  </p>
                )}
              </div>

              {/* Status & Availability Badge */}
              <div className="flex items-center gap-3.5 rounded-2xl border border-hairline bg-ink-950/80 p-4">
                <span className="relative flex h-3 w-3">
                  <span className="animate-ping absolute inline-flex h-full w-full rounded-full bg-emerald-400 opacity-75" />
                  <span className="relative inline-flex rounded-full h-3 w-3 bg-emerald-500" />
                </span>
                <div className="flex flex-col">
                  <span className="font-display text-xs font-bold text-bone">
                    {settings.availabilityLabel || OWNER.availability.labelEn}
                  </span>
                  {content.availabilityNote && (
                    <span className="font-mono text-[10px] text-muted">{content.availabilityNote}</span>
                  )}
                </div>
              </div>

              {/* Direct Channels */}
              <div className="flex flex-col gap-4">
                <span className="font-mono text-[10px] uppercase tracking-widest text-muted">
                  DIRECT CHANNELS
                </span>

                <div className="flex flex-col gap-3">
                  <a
                    href={`mailto:${email}`}
                    data-cursor="link"
                    className="group flex items-center justify-between p-4 rounded-xl border border-hairline bg-ink-900/60 hover:border-crimson-500/40 hover:bg-ink-900 transition-all"
                  >
                    <div className="flex items-center gap-3">
                      <div className="flex h-9 w-9 items-center justify-center rounded-lg border border-hairline bg-ink-950 text-crimson-400">
                        <Mail className="h-4 w-4" />
                      </div>
                      <div className="flex flex-col">
                        <span className="font-mono text-[10px] text-muted uppercase">Email</span>
                        <span className="font-mono text-xs text-bone group-hover:text-bone-pure transition-colors">
                          {email}
                        </span>
                      </div>
                    </div>
                    <ArrowUpRight className="h-4 w-4 text-muted group-hover:text-crimson-400 transition-colors" />
                  </a>

                  {phone && (
                  <div className="flex items-center justify-between p-4 rounded-xl border border-hairline bg-ink-900/60">
                    <div className="flex items-center gap-3">
                      <div className="flex h-9 w-9 items-center justify-center rounded-lg border border-hairline bg-ink-950 text-crimson-400">
                        <Phone className="h-4 w-4" />
                      </div>
                      <div className="flex flex-col">
                        <span className="font-mono text-[10px] text-muted uppercase">Phone / Telegram</span>
                        <span dir="ltr" className="font-mono text-xs text-bone">
                          {phone}
                        </span>
                      </div>
                    </div>
                  </div>
                  )}

                  <div className="flex flex-col items-start gap-3 sm:flex-row sm:items-center sm:justify-between p-4 rounded-xl border border-hairline bg-ink-900/60">
                    <div className="flex items-center gap-3">
                      <div className="flex h-9 w-9 items-center justify-center rounded-lg border border-hairline bg-ink-950 text-crimson-400">
                        <MapPin className="h-4 w-4" />
                      </div>
                      <div className="flex flex-col">
                        <span className="font-mono text-[10px] text-muted uppercase">Location & Zone</span>
                        <span className="font-mono text-xs text-bone">
                          {location}
                        </span>
                      </div>
                    </div>
                    <div className="flex shrink-0 items-center gap-2 pl-12 sm:pl-2">
                      <Clock className="h-3.5 w-3.5 text-muted" />
                      <TimeClock timezone={timezone} />
                    </div>
                  </div>
                </div>
              </div>

              {/* Service Level Commitment */}
              <div className="rounded-2xl border border-hairline bg-ink-950/60 p-5 flex flex-col gap-2.5">
                <div className="flex items-center gap-2 text-crimson-400">
                  <ShieldCheck className="h-4 w-4" />
                  <span className="font-mono text-[11px] font-bold uppercase tracking-wider">
                    {content.promiseTitle}
                  </span>
                </div>
                {content.promise && <p dir="auto" className="text-xs text-muted leading-relaxed">{content.promise}</p>}
                {content.promiseFa && (
                  <p dir="rtl" className="text-xs text-bone/60 font-sans leading-relaxed pt-1" style={{ unicodeBidi: 'isolate' }}>
                    {content.promiseFa}
                  </p>
                )}
              </div>
            </div>

            {/* Right Column: Interactive Consultation Request Form */}
            <div className="lg:col-span-7">
              <ConsultationForm />
            </div>
          </div>

          {/* Bottom Row: Knowledge Base & FAQ Accordion */}
          <FaqAccordion faqs={faqs} faNote={settings.sectionNotesFa?.contact} />
        </div>
      </main>
    </>
  );
}
