import React from 'react';
import { getPublicMediaUrl } from '@/src/core/storage/media-url';
import { getSiteSettings, DEFAULT_SECTION_CONFIG } from '@/src/modules/settings/repository';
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

export default async function HomePage() {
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
        name: settings.ownerName || OWNER.name,
        alternateName: OWNER.nameFa,
        jobTitle: settings.ownerTitle || OWNER.title,
        url: appUrl,
        image: `${appUrl}${settings.heroPortraitKey || '/assets/aistudio/13d30df188c6481f35a415aa33121ba5_95fabf98.jpg'}`,
        email: settings.email || OWNER.email,
        telephone: settings.phone || undefined,
        address: {
          '@type': 'PostalAddress',
          addressLocality: 'Tehran',
          addressCountry: 'Iran',
        },
        sameAs: settings.socials
          .filter((s) => s.href.startsWith('http'))
          .map((s) => s.href),
        knowsAbout: [
          'Distributed Systems',
          'Cloud Architecture',
          'Node.js',
          'Next.js',
          'SQLite WAL',
          'Prisma ORM',
          'High Throughput Engineering',
        ],
      },
      {
        '@type': 'WebSite',
        '@id': `${appUrl}/#website`,
        url: appUrl,
        name: settings.siteTitle || `${OWNER.name} | Senior Full-Stack Engineer`,
        description: settings.seoDescription,
        publisher: {
          '@id': `${appUrl}/#person`,
        },
        inLanguage: ['en-US', 'fa-IR'],
      },
      {
        '@type': 'ProfilePage',
        '@id': `${appUrl}/#webpage`,
        url: appUrl,
        name: `${settings.ownerName || OWNER.name} — Technical Architecture Showcase`,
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

  const sectionConfig =
    settings.sectionConfig && settings.sectionConfig.length > 0
      ? [...settings.sectionConfig].sort((a, b) => a.order - b.order)
      : DEFAULT_SECTION_CONFIG;

  const renderSection = (key: string) => {
    switch (key) {
      case 'hero':
        return <HeroSection key="hero" settings={settings} />;
      case 'stack':
        return (
          <StackMarqueeSection
            key="stack"
            stackItems={stackItems}
            faNote={settings.sectionNotesFa?.stack}
          />
        );
      case 'work':
        return (
          <FeaturedProjectsSection
            key="work"
            projects={projects}
            faNote={settings.sectionNotesFa?.work}
          />
        );
      case 'capabilities':
        return (
          <CapabilitiesBentoSection
            key="capabilities"
            capabilities={capabilities}
            faNote={settings.sectionNotesFa?.capabilities}
          />
        );
      case 'experience':
        return (
          <ExperienceTimelineSection
            imageSrc={settings.experienceImageKey}
            imageAlt={settings.ownerName}
            key="experience"
            experiences={experiences}
            faNote={settings.sectionNotesFa?.experience}
          />
        );
      case 'film':
        return (
          <PhilosophyFilmSection
            key="film"
            videoUrl={settings.videoUrl}
            videoPosterKey={settings.videoPosterKey}
            faNote={settings.sectionNotesFa?.film}
          />
        );
      case 'impact':
        return (
          <ImpactSection
            key="impact"
            counters={settings.counters}
            testimonials={testimonials}
            faNote={settings.sectionNotesFa?.impact}
          />
        );
      case 'cta':
        return (
          <FinalCtaSection
            key="cta"
            resumeUrl={
              settings.resumeFileKey ? `${getPublicMediaUrl(settings.resumeFileKey)}?download=true` : undefined
            }
          />
        );
      default:
        return null;
    }
  };

  return (
    <>
      <script
        type="application/ld+json"
        dangerouslySetInnerHTML={{ __html: JSON.stringify(homeJsonLd) }}
      />
      <main className="relative flex flex-col w-full overflow-hidden">
        {sectionConfig.filter((s) => s.visible).map((s) => renderSection(s.key))}
      </main>
    </>
  );
}
