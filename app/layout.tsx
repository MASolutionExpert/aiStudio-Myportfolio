import type { Metadata } from 'next';
import './globals.css';
import { SkipLink } from '@/src/shared/components/shell/SkipLink';
import { SiteNav } from '@/src/shared/components/shell/SiteNav';
import { ScrollRibbon } from '@/src/shared/motion/ScrollRibbon';
import { MotionEngine } from '@/src/shared/motion/MotionEngine';
import { PublicChrome } from '@/src/shared/components/shell/PublicChrome';
import { SiteFooter } from '@/src/shared/components/shell/SiteFooter';
import { getSiteSettings } from '@/src/modules/settings/repository';
import { getNavigationItems } from '@/src/modules/navigation/repository';

// Rendered per request from the in-memory cache: a build has no real database.
export const dynamic = 'force-dynamic';

export async function generateMetadata(): Promise<Metadata> {
  const settings = await getSiteSettings();
  return {
    metadataBase: new URL(process.env.APP_URL || 'https://alborzi.dev'),
    alternates: { canonical: './' },
    title: {
      default: settings.seoTitle || 'Mohammadreza Alborzi | Senior Full-Stack Engineer',
      template: `%s | ${settings.ownerName || 'Mohammadreza Alborzi'}`,
    },
    description:
      settings.seoDescription ||
      'Award-tier portfolio and architectural showcases by senior full-stack engineer Mohammadreza Alborzi (محمدرضا البرزی). Distributed systems, scalable Node.js backends, and award-grade frontend engineering.',
    icons: settings.faviconKey ? { icon: settings.faviconKey } : undefined,
    openGraph: {
      title: settings.seoTitle || 'Mohammadreza Alborzi | Senior Full-Stack Engineer',
      description:
        settings.seoDescription ||
        'Award-tier personal portfolio and headless CMS. Scalable backend architectures, distributed systems, and refined frontend engineering.',
      type: 'website',
      locale: 'en_US',
      siteName: settings.siteTitle || 'Mohammadreza Alborzi Portfolio',
    },
    twitter: {
      card: 'summary_large_image',
      title: settings.seoTitle || 'Mohammadreza Alborzi | Senior Full-Stack Engineer',
      description:
        settings.seoDescription ||
        'Award-tier personal portfolio and headless CMS. Scalable backend architectures, distributed systems, and refined frontend engineering.',
    },
  };
}

export default async function RootLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  const [settings, headerNav, footerNav] = await Promise.all([
    getSiteSettings(),
    getNavigationItems('HEADER'),
    getNavigationItems('FOOTER'),
  ]);

  return (
    <html lang="en" data-accent={settings.themeAccent} className="scroll-smooth" data-scroll-behavior="smooth" suppressHydrationWarning>
      <head>
        {/* Runs before the first paint, so a visitor who chose light never sees a dark flash. */}
        <script
          dangerouslySetInnerHTML={{
            __html:
              "try{if(!location.pathname.startsWith('/admin')&&localStorage.getItem('theme')==='light')document.documentElement.dataset.theme='light'}catch(e){}",
          }}
        />
      </head>
      <body className="text-bone selection:bg-cherry selection:text-white" suppressHydrationWarning>
        <SkipLink />
            <PublicChrome>
            <SiteNav
              navItems={headerNav}
              ownerName={settings.ownerName}
              ownerTitle={settings.ownerTitle}
              location={settings.location}
              email={settings.email}
            />
            </PublicChrome>
            <div id="main-content" className="min-h-screen">
              {children}
            </div>
            <PublicChrome>
              <ScrollRibbon />
              <MotionEngine />
              <SiteFooter settings={settings} footerNav={footerNav} />
            </PublicChrome>
      </body>
    </html>
  );
}
