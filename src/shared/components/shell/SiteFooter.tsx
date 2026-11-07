import React from 'react';
import Link from 'next/link';
import { ArrowUpRight, Github, Linkedin, Twitter, Mail } from 'lucide-react';
import { TimeClock } from './TimeClock';
import { SectionLabel } from '@/src/shared/motion/SectionLabel';

interface SocialLink {
  label: string;
  href: string;
  icon: React.ReactNode;
}

const DEFAULT_SOCIALS: SocialLink[] = [
  { label: 'GitHub', href: 'https://github.com/mohammadreza-alborzi', icon: <Github className="h-4 w-4" /> },
  { label: 'LinkedIn', href: 'https://linkedin.com/in/mohammadreza-alborzi', icon: <Linkedin className="h-4 w-4" /> },
  { label: 'Twitter / X', href: 'https://x.com/mralborzi', icon: <Twitter className="h-4 w-4" /> },
  { label: 'Email', href: 'mailto:info@alborzi.dev', icon: <Mail className="h-4 w-4" /> },
];

export function SiteFooter() {
  return (
    <footer className="relative border-t border-hairline bg-ink-950 pt-20 pb-12 overflow-hidden">
      <div
        aria-hidden="true"
        className="pointer-events-none absolute bottom-0 left-1/2 -translate-x-1/2 h-[350px] w-[800px] rounded-full bg-crimson-950/40 blur-[140px] -z-10"
      />

      <div className="mx-auto max-w-7xl px-6 sm:px-8">
        <div className="flex flex-col gap-6 pb-16 border-b border-hairline">
          <SectionLabel text="GET IN TOUCH" color="crimson" />
          
          <div className="flex flex-col lg:flex-row lg:items-end justify-between gap-8">
            <h2 className="font-display text-4xl sm:text-6xl lg:text-7xl font-extrabold tracking-tight text-bone max-w-3xl leading-[1.08]">
              Ready to engineer{' '}
              <span className="text-transparent bg-clip-text bg-gradient-to-r from-crimson-400 via-crimson-500 to-crimson-600 font-light italic">
                scalable systems
              </span>{' '}
              together?
            </h2>

            <Link
              href="/contact"
              data-cursor="link"
              className="group inline-flex items-center gap-3 rounded-full border border-crimson-500/40 bg-crimson-600 px-8 py-4 font-display text-base font-bold text-white shadow-[0_0_35px_rgba(226,55,43,0.35)] transition-all duration-300 hover:shadow-[0_0_50px_rgba(226,55,43,0.6)] hover:bg-crimson-500"
            >
              <span>Initiate Consultation</span>
              <ArrowUpRight className="h-5 w-5 transition-transform duration-300 group-hover:translate-x-1 group-hover:-translate-y-1" />
            </Link>
          </div>
        </div>

        <div className="grid grid-cols-1 md:grid-cols-3 gap-8 py-12 border-b border-hairline text-muted">
          <div className="flex flex-col gap-3">
            <span className="font-mono text-[10px] tracking-[0.3em] uppercase text-bone">
              LOCATION & LOCAL TIME
            </span>
            <TimeClock timezone="Asia/Tehran" locationLabel="Tehran, IR" />
            <p className="text-xs text-muted/80">Available for select enterprise and venture engineering collaborations.</p>
          </div>

          <div className="flex flex-col gap-3">
            <span className="font-mono text-[10px] tracking-[0.3em] uppercase text-bone">
              DIRECT INQUIRIES
            </span>
            <a
              href="mailto:info@alborzi.dev"
              data-cursor="link"
              className="font-mono text-sm text-bone hover:text-crimson-400 transition-colors"
            >
              info@alborzi.dev
            </a>
            <span className="text-xs text-muted/80">Standard response turnaround within 24 hours.</span>
          </div>

          <div className="flex flex-col gap-3">
            <span className="font-mono text-[10px] tracking-[0.3em] uppercase text-bone">
              NETWORK CHANNELS
            </span>
            <div className="flex flex-wrap gap-3">
              {DEFAULT_SOCIALS.map((soc) => (
                <a
                  key={soc.label}
                  href={soc.href}
                  target="_blank"
                  rel="noopener noreferrer"
                  data-cursor="link"
                  aria-label={soc.label}
                  className="flex h-9 w-9 items-center justify-center rounded-lg border border-hairline bg-ink-900 text-bone transition-all duration-200 hover:border-crimson-500 hover:text-crimson-400"
                >
                  {soc.icon}
                </a>
              ))}
            </div>
          </div>
        </div>

        <div className="flex flex-col sm:flex-row items-center justify-between gap-4 pt-8 text-xs text-muted">
          <p>© {new Date().getFullYear()} Mohammadreza Alborzi (محمدرضا البرزی). All rights reserved.</p>
          <p className="font-mono text-[10px] uppercase tracking-wider">
            Built with Next.js App Router • Prisma • Better Auth • Motion
          </p>
        </div>
      </div>
    </footer>
  );
}
