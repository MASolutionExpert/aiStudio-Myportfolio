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

// Caching requirement: ISR with on-demand revalidation tag 'content'
export const revalidate = false;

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

  return (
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
  );
}
