import React from 'react';
import Link from 'next/link';
import { ArrowUpRight } from 'lucide-react';
import { TimeClock } from './TimeClock';
import { SocialChannelIcon } from './SocialChannelIcon';
import { DEFAULT_FOOTER } from '@/src/modules/settings/footer';
import { SectionLabel } from '@/src/shared/motion/SectionLabel';
import type { SiteSettingsDTO } from '@/src/modules/settings/types';
import type { NavigationItemDTO } from '@/src/modules/navigation/types';

interface SiteFooterProps {
  settings?: SiteSettingsDTO;
  footerNav?: NavigationItemDTO[];
}

export function SiteFooter({ settings, footerNav }: SiteFooterProps) {
  const email = settings?.email || 'miladalefbusiness@gmail.com';
  const timezone = settings?.timezone || 'Asia/Tehran';
  const footerNote = settings?.footerNote ?? '';
  const footer = settings?.footer ?? DEFAULT_FOOTER;
  const socials =
    settings?.socials && settings.socials.length > 0
      ? settings.socials
      : [
          { label: 'GitHub', href: 'https://github.com/MASolutionExpert', iconKey: 'github' },
          { label: 'LinkedIn', href: 'https://linkedin.com', iconKey: 'linkedin' },
          { label: 'X / Twitter', href: 'https://x.com', iconKey: 'x' },
          { label: 'Email', href: `mailto:${email}`, iconKey: 'email' },
        ];

  return (
    <footer className="relative border-t border-hairline bg-ink-950 pt-20 pb-12 overflow-hidden">
      <div
        aria-hidden="true"
        className="pointer-events-none absolute bottom-0 left-1/2 -translate-x-1/2 h-[350px] w-[800px] rounded-full bg-crimson-950/40 blur-[140px] -z-10"
      />

      <div className="mx-auto max-w-7xl px-6 sm:px-8">
        <div className="flex flex-col gap-6 pb-16 border-b border-hairline">
          {footer.sectionLabel && <SectionLabel text={footer.sectionLabel} color="crimson" />}

          <div className="flex flex-col lg:flex-row lg:items-end justify-between gap-8">
            <h2
              dir="auto"
              className="font-display text-4xl sm:text-6xl lg:text-7xl font-extrabold tracking-tight text-bone max-w-3xl leading-[1.08]"
            >
              {footer.headingStart}{' '}
              <span className="text-transparent bg-clip-text bg-gradient-to-r from-crimson-400 via-crimson-500 to-crimson-600 font-light italic">
                {footer.headingAccent}
              </span>{' '}
              {footer.headingEnd}
            </h2>

            {footer.ctaLabel && footer.ctaHref && (
              <Link
                data-magnetic=""
                href={footer.ctaHref}
                data-cursor="link"
                className="group inline-flex items-center gap-3 rounded-full border border-crimson-500/40 bg-crimson-600 px-8 py-4 font-display text-base font-bold text-white shadow-[0_0_35px_color-mix(in_srgb,var(--accent)_38%,transparent)] transition-all duration-300 hover:shadow-[0_0_50px_color-mix(in_srgb,var(--accent)_62%,transparent)] hover:bg-crimson-500"
              >
                <span>{footer.ctaLabel}</span>
                <ArrowUpRight className="h-5 w-5 transition-transform duration-300 group-hover:translate-x-1 group-hover:-translate-y-1" />
              </Link>
            )}
          </div>
        </div>

        <div className="grid grid-cols-1 md:grid-cols-2 gap-8 py-12 border-b border-hairline text-muted">
          <div className="flex flex-col gap-3">
            <span className="font-mono text-[10px] tracking-[0.3em] uppercase text-bone">
              {footer.locationTitle}
            </span>
            <TimeClock timezone={timezone} locationLabel={footer.locationLabel} />
            <p className="text-xs text-muted/80">
              {settings?.availabilityLabel ||
                'Available for select enterprise and venture engineering collaborations.'}
            </p>
          </div>

          <div className="flex flex-col gap-3">
            <span className="font-mono text-[10px] tracking-[0.3em] uppercase text-bone">
              {footer.channelsTitle}
            </span>
            <div className="flex flex-wrap gap-2.5">
              {socials.map((soc, idx) => {
                const isDirectProtocol =
                  soc.href.startsWith('mailto:') || soc.href.startsWith('tel:');
                return (
                  <a
                    key={`${soc.iconKey || soc.label}-${idx}`}
                    href={soc.href}
                    target={isDirectProtocol ? undefined : '_blank'}
                    rel={isDirectProtocol ? undefined : 'noopener noreferrer'}
                    data-cursor="link"
                    aria-label={soc.label}
                    title={soc.label}
                    className="inline-flex h-9 items-center gap-2 rounded-lg border border-hairline bg-ink-900 px-3 font-mono text-xs text-bone transition-all duration-200 hover:border-crimson-500 hover:text-crimson-400"
                  >
                    <SocialChannelIcon
                      iconKey={soc.iconKey}
                      label={soc.label}
                      href={soc.href}
                      className="h-4 w-4 shrink-0"
                    />
                    <span>{soc.label}</span>
                  </a>
                );
              })}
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
          <p dir="auto" suppressHydrationWarning>
            {footer.copyright.replaceAll('{year}', String(new Date().getFullYear()))}
          </p>
          <p className="font-mono text-[10px] uppercase tracking-wider">
            {footerNote}
          </p>
        </div>
      </div>
    </footer>
  );
}
