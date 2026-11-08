import React from 'react';
import { getSiteSettings } from '@/src/modules/settings/repository';
import { getPublishedFeaturedProjects } from '@/src/modules/projects/repository';
import {
  getVisibleStackItems,
  getCapabilities,
  getExperiences,
  getTestimonials,
} from '@/src/modules/content/repository';

import { HeroSection } from '@/src/modules/settings/components/HeroSection';
import { StackMarqueeSection } from '@/src/modules/content/components/StackMarqueeSection';
import { FeaturedProjectsSection } from '@/src/modules/projects/components/FeaturedProjectsSection';
import { CapabilitiesBentoSection } from '@/src/modules/content/components/CapabilitiesBentoSection';
import { ExperienceTimelineSection } from '@/src/modules/content/components/ExperienceTimelineSection';
import { PhilosophyFilmSection } from '@/src/modules/settings/components/PhilosophyFilmSection';
import { ImpactSection } from '@/src/modules/content/components/ImpactSection';
import { FinalCtaSection } from '@/src/modules/settings/components/FinalCtaSection';
import { OWNER } from '@/src/core/config/owner';

// Caching requirement: ISR with on-demand revalidation tag 'content'
export const revalidate = 3600;

export default async function HomePage() {
  // Fetch CMS data in parallel with fallback safety
  const [
    settings,
    projects,
    stackItems,
    capabilities,
    experiences,
    testimonials,
  ] = await Promise.all([
    getSiteSettings(),
    getPublishedFeaturedProjects(),
    getVisibleStackItems(),
    getCapabilities(),
    getExperiences(),
    getTestimonials(),
  ]);

  const appUrl = process.env.APP_URL || 'https://alborzi.dev';

  const homeJsonLd = {
    '@context': 'https://schema.org',
    '@graph': [
      {
        '@type': 'Person',
        '@id': `${appUrl}/#person`,
        name: OWNER.name,
        alternateName: OWNER.nameFa,
        jobTitle: OWNER.title,
        url: appUrl,
        image: `${appUrl}/assets/aistudio/13d30df188c6481f35a415aa33121ba5_95fabf98.jpg`,
        email: settings.email || OWNER.email,
        telephone: settings.phone || OWNER.phone,
        address: {
          '@type': 'PostalAddress',
          addressLocality: 'Tehran',
          addressCountry: 'Iran',
        },
        sameAs: [
          'https://github.com/mohammadreza-alborzi',
          'https://linkedin.com/in/mohammadreza-alborzi',
        ],
        knowsAbout: [
          'Distributed Systems',
          'Cloud Architecture',
          'Node.js',
          'Next.js',
          'PostgreSQL',
          'Prisma',
          'High Throughput Engineering',
        ],
      },
      {
        '@type': 'WebSite',
        '@id': `${appUrl}/#website`,
        url: appUrl,
        name: `${OWNER.name} | Senior Full-Stack Engineer`,
        description:
          'Award-tier portfolio and architectural showcases by senior full-stack engineer Mohammadreza Alborzi (محمدرضا البرزی).',
        publisher: {
          '@id': `${appUrl}/#person`,
        },
        inLanguage: ['en-US', 'fa-IR'],
      },
      {
        '@type': 'ProfilePage',
        '@id': `${appUrl}/#webpage`,
        url: appUrl,
        name: `${OWNER.name} — Technical Architecture Showcase`,
        isPartOf: {
          '@id': `${appUrl}/#website`,
        },
        about: {
          '@id': `${appUrl}/#person`,
        },
        mainEntity: {
          '@id': `${appUrl}/#person`,
        },
      },
    ],
  };

  return (
    <>
      <script
        type="application/ld+json"
        dangerouslySetInnerHTML={{ __html: JSON.stringify(homeJsonLd) }}
      />
      <main className="relative flex flex-col w-full overflow-hidden">
        {/* 1. Hero Section */}
        <HeroSection settings={settings} />

        {/* 2. Stack Marquee Section */}
        <StackMarqueeSection
          stackItems={stackItems}
          faNote={settings.sectionNotesFa?.stack}
        />

        {/* 3. Featured Work Section (Staggered Grid with Case Study Dialogs) */}
        <FeaturedProjectsSection
          projects={projects}
          faNote={settings.sectionNotesFa?.work}
        />

        {/* 4. Capabilities Bento Section (Live Mini-Visuals) */}
        <CapabilitiesBentoSection
          capabilities={capabilities}
          faNote={settings.sectionNotesFa?.capabilities}
        />

        {/* 5. Experience Timeline Section (Sticky Two-Column) */}
        <ExperienceTimelineSection
          experiences={experiences}
          faNote={settings.sectionNotesFa?.experience}
        />

        {/* 6. Philosophy Film Section (Video Facade Poster) */}
        <PhilosophyFilmSection
          videoUrl={settings.videoUrl}
          videoPosterKey={settings.videoPosterKey}
          faNote={settings.sectionNotesFa?.film}
        />

        {/* 7. Impact Section (Tabular CountUp Counters & Accessible Testimonial Carousel) */}
        <ImpactSection
          counters={settings.counters}
          testimonials={testimonials}
          faNote={settings.sectionNotesFa?.impact}
        />

        {/* 8. Final CTA Section (Dual Marquee & Magnetic Button) */}
        <FinalCtaSection />
      </main>
    </>
  );
}
