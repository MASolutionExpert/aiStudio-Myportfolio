'use client';

import React, { useState } from 'react';
import Image from 'next/image';
import dynamic from 'next/dynamic';
import { ProjectDTO } from '@/src/modules/projects/types';
import { SectionHeader } from '@/src/shared/components/bilingual/SectionHeader';
import { HairlineCard } from '@/src/shared/motion/HairlineCard';
import { ClipReveal } from '@/src/shared/motion/ClipReveal';
import { ArrowUpRight } from 'lucide-react';

const CaseStudyDialog = dynamic(
  () =>
    import('@/src/shared/components/dialogs/CaseStudyDialog').then(
      (mod) => mod.CaseStudyDialog
    ),
  { ssr: false }
);

interface FeaturedProjectsSectionProps {
  projects: ProjectDTO[];
  faNote?: string;
}

export function FeaturedProjectsSection({
  projects,
  faNote,
}: FeaturedProjectsSectionProps) {
  const [selectedProject, setSelectedProject] = useState<ProjectDTO | null>(null);

  return (
    <section id="projects" className="relative py-24 sm:py-32">
      <div className="mx-auto max-w-7xl px-6 sm:px-8 flex flex-col gap-16">
        <div className="flex flex-col md:flex-row md:items-end justify-between gap-6 border-b border-hairline pb-12">
          <SectionHeader
            label="WORK"
            titleLight="Featured"
            titleStrong="Solutions &amp; Projects"
            faNote={faNote}
          />

          <span className="font-mono text-xs text-muted uppercase tracking-wider">
            {projects.length} CASE STUDIES AVAILABLE
          </span>
        </div>

        {/* Staggered Two-Column Project Grid */}
        <div className="grid grid-cols-1 lg:grid-cols-2 gap-8 lg:gap-12 items-start">
          {projects.map((project, idx) => {
            const isOffsetColumn = idx % 2 === 1;

            return (
              <div
                key={project.id}
                className={`${isOffsetColumn ? 'lg:mt-16' : ''}`}
              >
                <HairlineCard
                  cursor="view"
                  cursorLabel="VIEW"
                  onClick={() => setSelectedProject(project)}
                  className="group cursor-pointer flex flex-col gap-6 p-6 sm:p-8"
                >
                  {/* Image Cover with ClipReveal */}
                  <ClipReveal className="relative h-64 sm:h-80 w-full rounded-2xl overflow-hidden border border-hairline bg-ink-950">
                    <Image
                      src={project.coverKey}
                      alt={project.title}
                      fill
                      className="object-cover transition-transform duration-700 ease-out group-hover:scale-105"
                      sizes="(max-width: 1024px) 100vw, 600px"
                    />
                    <div className="absolute inset-0 bg-gradient-to-t from-ink-950 via-transparent to-transparent opacity-60 group-hover:opacity-40 transition-opacity" />

                    <div className="absolute top-4 right-4 flex h-10 w-10 items-center justify-center rounded-full border border-hairline bg-ink-950/80 text-bone backdrop-blur-md transition-all group-hover:bg-crimson-600 group-hover:text-white group-hover:border-crimson-500">
                      <ArrowUpRight className="h-5 w-5 transition-transform group-hover:translate-x-0.5 group-hover:-translate-y-0.5" />
                    </div>
                  </ClipReveal>

                  {/* Project Details */}
                  <div className="flex flex-col gap-3">
                    <div className="flex items-center justify-between">
                      <span className="font-mono text-xs uppercase tracking-widest text-crimson-400">
                        {project.role} · {project.year}
                      </span>
                      <span className="font-mono text-[10px] text-muted uppercase tracking-wider">
                        TAP TO INSPECT
                      </span>
                    </div>

                    <h3 className="font-display text-2xl sm:text-3xl font-bold tracking-tight text-bone group-hover:text-white transition-colors">
                      {project.title}
                    </h3>

                    <p className="font-display text-sm sm:text-base text-muted line-clamp-2">
                      {project.tagline}
                    </p>

                    {/* Stack tags */}
                    <div className="flex flex-wrap items-center gap-2 pt-2">
                      {project.stack.slice(0, 4).map((tech) => (
                        <span
                          key={tech}
                          className="rounded-full border border-hairline bg-ink-900/90 px-3 py-1 font-mono text-[10px] text-bone/90"
                        >
                          {tech}
                        </span>
                      ))}
                    </div>
                  </div>
                </HairlineCard>
              </div>
            );
          })}
        </div>
      </div>

      {/* Case Study Dialog Modal */}
      <CaseStudyDialog
        project={selectedProject}
        allProjects={projects}
        onClose={() => setSelectedProject(null)}
        onSelectProject={(p) => setSelectedProject(p)}
      />
    </section>
  );
}
