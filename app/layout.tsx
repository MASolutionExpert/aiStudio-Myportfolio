import type { Metadata } from 'next';
import './globals.css';
import { CursorProvider } from '@/src/shared/components/cursor/CursorProvider';
import { LenisProvider } from '@/src/shared/components/scroll/LenisProvider';
import { Preloader } from '@/src/shared/components/preloader/Preloader';
import { Grain } from '@/src/shared/components/atmosphere/Grain';
import { SkipLink } from '@/src/shared/components/shell/SkipLink';
import { SiteNav } from '@/src/shared/components/shell/SiteNav';
import { SiteFooter } from '@/src/shared/components/shell/SiteFooter';

export const metadata: Metadata = {
  metadataBase: new URL(process.env.APP_URL || 'https://alborzi.dev'),
  title: {
    default: 'Mohammadreza Alborzi | Senior Full-Stack Engineer',
    template: '%s | Mohammadreza Alborzi',
  },
  description:
    'Award-tier portfolio and architectural showcases by senior full-stack engineer Mohammadreza Alborzi (محمدرضا البرزی). Distributed systems, scalable Node.js backends, and award-grade frontend engineering.',
  openGraph: {
    title: 'Mohammadreza Alborzi | Senior Full-Stack Engineer',
    description:
      'Award-tier personal portfolio and headless CMS. Scalable backend architectures, distributed systems, and refined frontend engineering.',
    type: 'website',
    locale: 'en_US',
    siteName: 'Mohammadreza Alborzi Portfolio',
  },
  twitter: {
    card: 'summary_large_image',
    title: 'Mohammadreza Alborzi | Senior Full-Stack Engineer',
    description:
      'Award-tier personal portfolio and headless CMS. Scalable backend architectures, distributed systems, and refined frontend engineering.',
  },
};

export default function RootLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return (
    <html lang="en" className="scroll-smooth" suppressHydrationWarning>
      <body className="bg-ink-900 text-bone selection:bg-crimson-500 selection:text-white" suppressHydrationWarning>
        <SkipLink />
        <Grain />
        <Preloader />
        <CursorProvider>
          <LenisProvider>
            <SiteNav />
            <div id="main-content" className="min-h-screen">
              {children}
            </div>
            <SiteFooter />
          </LenisProvider>
        </CursorProvider>
      </body>
    </html>
  );
}
