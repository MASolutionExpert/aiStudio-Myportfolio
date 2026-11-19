'use client';

import React, { useEffect, useState, useRef, useCallback } from 'react';
import Image from 'next/image';
import { motion, AnimatePresence } from 'motion/react';
import { ProjectDTO } from '@/src/modules/projects/types';
import { useLenis } from '@/src/shared/components/scroll/LenisProvider';
import {
  X,
  ArrowUpRight,
  ChevronLeft,
  ChevronRight,
  Github,
  CheckCircle2,
  Calendar,
  Briefcase,
  Layers,
} from 'lucide-react';

interface CaseStudyDialogProps {
  project: ProjectDTO | null;
  allProjects: ProjectDTO[];
  onClose: () => void;
  onSelectProject: (proj: ProjectDTO) => void;
}

export function CaseStudyDialog({
  project,
  allProjects,
  onClose,
  onSelectProject,
}: CaseStudyDialogProps) {
  const { lenis } = useLenis();
  const [activeImageIdx, setActiveImageIdx] = useState(0);
  const dialogRef = useRef<HTMLDivElement>(null);

  // Gallery array: coverKey + any gallery items
  const gallery = project
    ? [project.coverKey, ...(project.gallery || []).filter((g) => g !== project.coverKey)]
    : [];

  const handleClose = useCallback(() => {
    // Restore URL hash cleanly
    if (window.location.hash.startsWith('#work/')) {
      history.pushState(null, '', window.location.pathname);
    }
    onClose();
  }, [onClose]);

  useEffect(() => {
    if (!project) return;

    queueMicrotask(() => {
      setActiveImageIdx(0);
    });

    // Sync URL hash
    const targetHash = `#work/${project.slug}`;
    if (window.location.hash !== targetHash) {
      history.pushState({ slug: project.slug }, '', targetHash);
    }

    // Scroll lock
    const prevOverflow = document.body.style.overflow;
    document.body.style.overflow = 'hidden';
    lenis?.stop();

    // Listen to ESC and popstate
    const handleKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape') {
        handleClose();
      } else if (e.key === 'ArrowRight' && gallery.length > 1) {
        setActiveImageIdx((prev) => (prev + 1) % gallery.length);
      } else if (e.key === 'ArrowLeft' && gallery.length > 1) {
        setActiveImageIdx((prev) => (prev - 1 + gallery.length) % gallery.length);
      }
    };

    const handlePopState = () => {
      if (!window.location.hash.startsWith('#work/')) {
        onClose();
      } else {
        const slug = window.location.hash.replace('#work/', '');
        const targetProj = allProjects.find((p) => p.slug === slug);
        if (targetProj) onSelectProject(targetProj);
      }
    };

    window.addEventListener('keydown', handleKeyDown);
    window.addEventListener('popstate', handlePopState);

    // Focus trap into dialog
    dialogRef.current?.focus();

    return () => {
      document.body.style.overflow = prevOverflow;
      lenis?.start();
      window.removeEventListener('keydown', handleKeyDown);
      window.removeEventListener('popstate', handlePopState);
    };
  }, [project, gallery.length, handleClose, lenis, allProjects, onSelectProject, onClose]);

  if (!project) return null;

  // Previous and next project navigation
  const currentIndex = allProjects.findIndex((p) => p.slug === project.slug);
  const prevProject = currentIndex > 0 ? allProjects[currentIndex - 1] : allProjects[allProjects.length - 1];
  const nextProject = currentIndex < allProjects.length - 1 ? allProjects[currentIndex + 1] : allProjects[0];

  const easeExpo = [0.16, 1, 0.3, 1] as const;

  return (
    <AnimatePresence>
      <div
        role="dialog"
        aria-modal="true"
        aria-labelledby="case-study-title"
        className="fixed inset-0 z-[9990] flex items-center justify-center overflow-y-auto bg-ink-950/95 backdrop-blur-2xl p-4 sm:p-6 md:p-10"
      >
        {/* Backdrop click dismiss */}
        <div
          aria-hidden="true"
          onClick={handleClose}
          className="fixed inset-0 z-0 bg-ink-950/80"
        />

        <motion.div
          ref={dialogRef}
          tabIndex={-1}
          initial={{ opacity: 0, scale: 0.96, y: 30 }}
          animate={{ opacity: 1, scale: 1, y: 0 }}
          exit={{ opacity: 0, scale: 0.96, y: 30 }}
          transition={{ duration: 0.45, ease: easeExpo }}
          className="relative z-10 w-full max-w-5xl rounded-3xl border border-hairline bg-ink-900/95 p-6 sm:p-10 shadow-[0_20px_80px_rgba(0,0,0,0.8)] outline-none overflow-hidden my-auto max-h-[92vh] flex flex-col"
        >
          {/* Header Bar */}
          <div className="flex items-center justify-between border-b border-hairline pb-6">
            <div className="flex items-center gap-3">
              <span className="font-mono text-xs uppercase tracking-[0.3em] text-crimson-400">
                CASE STUDY // {project.year}
              </span>
              <span className="hidden sm:inline-block h-1 w-1 rounded-full bg-hairline-bright" />
              <span className="hidden sm:inline-flex items-center gap-1.5 font-mono text-xs text-muted">
                <Briefcase className="h-3.5 w-3.5" />
                <span>{project.role}</span>
              </span>
            </div>

            <button
              onClick={handleClose}
              data-cursor="link"
              aria-label="Close dialog"
              className="flex h-10 w-10 items-center justify-center rounded-xl border border-hairline bg-ink-800 text-bone hover:border-crimson-500 hover:text-white transition-all"
            >
              <X className="h-5 w-5" />
            </button>
          </div>

          {/* Scrollable Content Body */}
          <div className="overflow-y-auto pr-1 sm:pr-2 pt-6 flex flex-col gap-10">
            {/* Title & Tagline */}
            <div className="flex flex-col gap-3">
              <h1 id="case-study-title" className="font-display text-3xl sm:text-5xl font-extrabold tracking-tight text-bone">
                {project.title}
              </h1>
              <p className="font-display text-lg sm:text-xl text-muted font-normal leading-relaxed">
                {project.tagline}
              </p>
            </div>

            {/* Gallery Showcase */}
            {gallery.length > 0 && (
              <div className="relative h-[260px] sm:h-[420px] w-full rounded-2xl border border-hairline overflow-hidden bg-ink-950">
                <Image
                  src={gallery[activeImageIdx]}
                  alt={`${project.title} preview ${activeImageIdx + 1}`}
                  fill
                  className="object-cover transition-opacity duration-300"
                  sizes="(max-width: 1024px) 100vw, 980px"
                  priority
                />

                {/* Gallery Navigation Controls */}
                {gallery.length > 1 && (
                  <>
                    <button
                      onClick={() => setActiveImageIdx((prev) => (prev - 1 + gallery.length) % gallery.length)}
                      data-cursor="link"
                      aria-label="Previous gallery image"
                      className="absolute left-4 top-1/2 -translate-y-1/2 flex h-9 w-9 items-center justify-center rounded-full border border-hairline bg-ink-950/80 text-bone hover:border-crimson-500"
                    >
                      <ChevronLeft className="h-5 w-5" />
                    </button>
                    <button
                      onClick={() => setActiveImageIdx((prev) => (prev + 1) % gallery.length)}
                      data-cursor="link"
                      aria-label="Next gallery image"
                      className="absolute right-4 top-1/2 -translate-y-1/2 flex h-9 w-9 items-center justify-center rounded-full border border-hairline bg-ink-950/80 text-bone hover:border-crimson-500"
                    >
                      <ChevronRight className="h-5 w-5" />
                    </button>
                    {/* Dots indicator */}
                    <div className="absolute bottom-4 left-1/2 -translate-x-1/2 flex items-center gap-2 rounded-full border border-hairline bg-ink-950/80 px-3 py-1.5 backdrop-blur-md">
                      {gallery.map((_, i) => (
                        <button
                          key={i}
                          onClick={() => setActiveImageIdx(i)}
                          className={`h-2 rounded-full transition-all ${
                            i === activeImageIdx ? 'w-6 bg-crimson-500' : 'w-2 bg-white/30'
                          }`}
                          aria-label={`Slide ${i + 1}`}
                        />
                      ))}
                    </div>
                  </>
                )}
              </div>
            )}

            {/* Metrics Trio Grid */}
            {project.metrics && project.metrics.length > 0 && (
              <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
                {project.metrics.map((m, idx) => (
                  <div
                    key={idx}
                    className="flex flex-col gap-1 rounded-2xl border border-hairline bg-ink-800/80 p-5 inner-glow-crimson"
                  >
                    <span className="font-mono text-[10px] uppercase tracking-widest text-muted">
                      {m.label}
                    </span>
                    <span className="font-mono text-3xl font-extrabold tracking-tight text-bone">
                      {m.value}
                    </span>
                  </div>
                ))}
              </div>
            )}

            {/* English Architectural Summary */}
            <div className="flex flex-col gap-3">
              <span className="font-mono text-xs uppercase tracking-widest text-crimson-400">
                {'// ARCHITECTURAL OVERVIEW'}
              </span>
              <p className="text-base sm:text-lg text-bone leading-relaxed">
                {project.summary}
              </p>
            </div>

            {/* Persian Companion Summary (bidi-isolated) */}
            {project.summaryFa && (
              <div
                dir="rtl"
                className="rounded-2xl border border-hairline bg-ink-800/40 p-6 font-persian text-sm sm:text-base leading-relaxed text-muted/90 bidi-isolate"
              >
                <span className="block font-mono text-[10px] uppercase tracking-widest text-crimson-400 mb-2 font-sans" dir="ltr">
                  {'// خلاصه معماری (فارسی)'}
                </span>
                {project.summaryFa}
              </div>
            )}

            {/* Key Engineering Deliverables */}
            {project.bullets && project.bullets.length > 0 && (
              <div className="flex flex-col gap-4">
                <span className="font-mono text-xs uppercase tracking-widest text-muted">
                  KEY ENGINEERING HIGHLIGHTS
                </span>
                <ul className="flex flex-col gap-3">
                  {project.bullets.map((b, idx) => (
                    <li key={idx} className="flex items-start gap-3 text-sm sm:text-base text-bone/90">
                      <CheckCircle2 className="h-5 w-5 text-crimson-500 shrink-0 mt-0.5" />
                      <span>{b}</span>
                    </li>
                  ))}
                </ul>
              </div>
            )}

            {/* Tech Stack Chips & External Links */}
            <div className="flex flex-col sm:flex-row items-start sm:items-center justify-between gap-6 border-t border-hairline pt-6">
              <div className="flex flex-wrap items-center gap-2">
                <span className="font-mono text-xs text-muted mr-1">Stack:</span>
                {project.stack.map((s) => (
                  <span
                    key={s}
                    className="rounded-full border border-hairline bg-ink-800 px-3 py-1 font-mono text-[11px] text-bone"
                  >
                    {s}
                  </span>
                ))}
              </div>

              <div className="flex items-center gap-3">
                {project.repoUrl && (
                  <a
                    href={project.repoUrl}
                    target="_blank"
                    rel="noopener noreferrer"
                    data-cursor="link"
                    className="inline-flex items-center gap-2 rounded-full border border-hairline bg-ink-800 px-4 py-2 font-display text-xs font-semibold text-bone hover:border-crimson-500"
                  >
                    <Github className="h-4 w-4" />
                    <span>Source Code</span>
                  </a>
                )}
                {project.liveUrl && (
                  <a
                    href={project.liveUrl}
                    target="_blank"
                    rel="noopener noreferrer"
                    data-cursor="link"
                    className="inline-flex items-center gap-2 rounded-full bg-crimson-600 px-5 py-2 font-display text-xs font-bold text-white hover:bg-crimson-500 shadow-[0_0_20px_rgba(179,38,74,0.3)]"
                  >
                    <span>Inspect Live</span>
                    <ArrowUpRight className="h-4 w-4" />
                  </a>
                )}
              </div>
            </div>

            {/* Previous / Next Project Footer Nav */}
            <div className="flex items-center justify-between border-t border-hairline pt-6 pb-2">
              <button
                onClick={() => onSelectProject(prevProject)}
                data-cursor="link"
                className="group flex items-center gap-2 font-mono text-xs text-muted hover:text-bone transition-colors"
              >
                <ChevronLeft className="h-4 w-4 transition-transform group-hover:-translate-x-1" />
                <span>Prev: {prevProject.title}</span>
              </button>

              <button
                onClick={() => onSelectProject(nextProject)}
                data-cursor="link"
                className="group flex items-center gap-2 font-mono text-xs text-muted hover:text-bone transition-colors"
              >
                <span>Next: {nextProject.title}</span>
                <ChevronRight className="h-4 w-4 transition-transform group-hover:translate-x-1" />
              </button>
            </div>
          </div>
        </motion.div>
      </div>
    </AnimatePresence>
  );
}
