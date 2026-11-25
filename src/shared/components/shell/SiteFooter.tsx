import React from 'react';
import Link from 'next/link';
import { ArrowUpRight, Github, Linkedin, Twitter, Mail, Globe } from 'lucide-react';
import { TimeClock } from './TimeClock';
import { SectionLabel } from '@/src/shared/motion/SectionLabel';
import type { SiteSettingsDTO } from '@/src/modules/settings/types';
import type { NavigationItemDTO } from '@/src/modules/navigation/types';

function resolveSocialIcon(label: string) {
  const lower = label.toLowerCase();
  if (lower.includes('github')) return <Github className="h-4 w-4" />;
  if (lower.includes('linkedin')) return <Linkedin className="h-4 w-4" />;
  if (lower.includes('twitter') || lower.includes('x')) return <Twitter className="h-4 w-4" />;
  if (lower.includes('mail') || lower.includes('email')) return <Mail className="h-4 w-4" />;
  return <Globe className="h-4 w-4" />;
}

interface SiteFooterProps {
  settings?: SiteSettingsDTO;
  footerNav?: NavigationItemDTO[];
}

export function SiteFooter({ settings, footerNav }: SiteFooterProps) {
  const email = settings?.email || 'miladalefbusiness@gmail.com';
  const ownerName = settings?.ownerName || 'Mohammadreza Alborzi';
  const timezone = settings?.timezone || 'Asia/Tehran';
  const footerNote =
    settings?.footerNote || 'Built with Next.js App Router • SQLite • Prisma • Redis • Motion';
  const socials =
    settings?.socials && settings.socials.length > 0
      ? settings.socials
      : [
          { label: 'GitHub', href: 'https://github.com/mohammadreza-alborzi' },
          { label: 'LinkedIn', href: 'https://linkedin.com/in/mohammadreza-alborzi' },
          { label: 'Twitter / X', href: 'https://x.com/mralborzi' },
          { label: 'Email', href: `mailto:${email}` },
        ];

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
              className="group inline-flex items-center gap-3 rounded-full border border-crimson-500/40 bg-crimson-600 px-8 py-4 font-display text-base font-bold text-white shadow-[0_0_35px_rgba(179,38,74,0.38)] transition-all duration-300 hover:shadow-[0_0_50px_rgba(179,38,74,0.62)] hover:bg-crimson-500"
            >
              <span>Initiate Consultation</span>
              <ArrowUpRight className="h-5 w-5 transition-transform duration-300 group-hover:translate-x-1 group-hover:-translate-y-1" />
            </Link>
          </div>
        </div>

        <div className="grid grid-cols-1 md:grid-cols-3 gap-8 py-12 border-b border-hairline text-muted">
          <div className="flex flex-col gap-3">
            <span className="font-mono text-[10px] tracking-[0.3em] uppercase text-bone">
              LOCATION &amp; LOCAL TIME
            </span>
            <TimeClock timezone={timezone} locationLabel="Tehran, IR" />
            <p className="text-xs text-muted/80">
              {settings?.availabilityLabel ||
                'Available for select enterprise and venture engineering collaborations.'}
            </p>
          </div>

          <div className="flex flex-col gap-3">
            <span className="font-mono text-[10px] tracking-[0.3em] uppercase text-bone">
              DIRECT INQUIRIES
            </span>
            <a
              href={`mailto:${email}`}
              data-cursor="link"
              className="font-mono text-sm text-bone hover:text-crimson-400 transition-colors"
            >
              {email}
            </a>
            <span className="text-xs text-muted/80">Standard response turnaround within 24 hours.</span>
          </div>

          <div className="flex flex-col gap-3">
            <span className="font-mono text-[10px] tracking-[0.3em] uppercase text-bone">
              NETWORK CHANNELS
            </span>
            <div className="flex flex-wrap gap-3">
              {socials.map((soc) => (
                <a
                  key={soc.label}
                  href={soc.href}
                  target="_blank"
                  rel="noopener noreferrer"
                  data-cursor="link"
                  aria-label={soc.label}
                  className="flex h-9 w-9 items-center justify-center rounded-lg border border-hairline bg-ink-900 text-bone transition-all duration-200 hover:border-crimson-500 hover:text-crimson-400"
                >
                  {resolveSocialIcon(soc.label)}
                </a>
              ))}
            </div>
            {footerNav && footerNav.length > 0 && (
              <div className="flex flex-wrap gap-x-4 gap-y-1.5 pt-2">
                {footerNav.map((item) => (
                  <Link
                    key={item.id}
                    href={item.href}
                    className="font-mono text-[10px] uppercase tracking-wider text-muted hover:text-crimson-400 transition-colors"
                  >
                    {item.label}
                  </Link>
                ))}
              </div>
            )}
          </div>
        </div>

        <div className="flex flex-col sm:flex-row items-center justify-between gap-4 pt-8 text-xs text-muted">
          <p suppressHydrationWarning>© {new Date().getFullYear()} {ownerName} (محمدرضا البرزی). All rights reserved.</p>
          <p className="font-mono text-[10px] uppercase tracking-wider">
            {footerNote}
          </p>
        </div>
      </div>
    </footer>
  );
}
