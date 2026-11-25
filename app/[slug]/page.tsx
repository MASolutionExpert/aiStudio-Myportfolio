import React from 'react';
import { notFound } from 'next/navigation';
import Link from 'next/link';
import Image from 'next/image';
import type { Metadata } from 'next';
import { ArrowLeft, Calendar, FileText } from 'lucide-react';
import { getPublishedPageBySlug } from '@/src/modules/pages/repository';
import { SectionLabel } from '@/src/shared/motion/SectionLabel';

export const revalidate = 300;

export async function generateMetadata({
  params,
}: {
  params: Promise<{ slug: string }>;
}): Promise<Metadata> {
  const { slug } = await params;
  const page = await getPublishedPageBySlug(slug);
  if (!page) return { title: 'Page Not Found' };

  return {
    title: page.seoTitle || page.title,
    description: page.seoDescription || page.excerpt || page.subtitle || undefined,
    openGraph: {
      title: page.seoTitle || page.title,
      description: page.seoDescription || page.excerpt || undefined,
      images: page.featuredImageKey ? [{ url: page.featuredImageKey }] : undefined,
    },
  };
}

export default async function CmsDynamicPage({
  params,
}: {
  params: Promise<{ slug: string }>;
}) {
  const { slug } = await params;
  const page = await getPublishedPageBySlug(slug);

  if (!page) {
    notFound();
  }

  const paragraphs = page.content
    .split(/\n{2,}/)
    .map((p) => p.trim())
    .filter(Boolean);

  return (
    <main className="relative min-h-screen pt-32 pb-28 sm:pt-40">
      <div
        aria-hidden="true"
        className="pointer-events-none absolute top-24 left-1/2 -translate-x-1/2 h-[400px] w-[760px] rounded-full bg-crimson-950/30 blur-[150px] -z-10"
      />

      <article className="mx-auto max-w-4xl px-6 sm:px-8">
        <Link
          href="/"
          data-cursor="link"
          className="inline-flex items-center gap-2 font-mono text-xs uppercase tracking-widest text-muted hover:text-crimson-400 transition-colors mb-10"
        >
          <ArrowLeft className="h-3.5 w-3.5" />
          <span>Back to Portfolio</span>
        </Link>

        <header className="flex flex-col gap-5 pb-10 border-b border-hairline">
          <SectionLabel text={`CMS PAGE // ${page.slug.toUpperCase()}`} color="crimson" />
          <h1 className="font-display text-4xl sm:text-5xl lg:text-6xl font-extrabold tracking-tight text-bone leading-[1.08]">
            {page.title}
          </h1>
          {page.subtitle && (
            <p className="text-lg sm:text-xl text-muted max-w-2xl leading-relaxed">
              {page.subtitle}
            </p>
          )}
          <div className="flex flex-wrap items-center gap-5 pt-2 font-mono text-[11px] uppercase tracking-wider text-muted">
            <span className="inline-flex items-center gap-1.5">
              <FileText className="h-3.5 w-3.5 text-crimson-500" />
              Published Document
            </span>
            {page.publishedAt && (
              <span className="inline-flex items-center gap-1.5">
                <Calendar className="h-3.5 w-3.5 text-crimson-500" />
                {new Date(page.publishedAt).toLocaleDateString('en-US', {
                  year: 'numeric',
                  month: 'long',
                  day: 'numeric',
                  timeZone: 'UTC',
                })}
              </span>
            )}
          </div>
        </header>

        {page.featuredImageKey && (
          <div className="relative my-10 aspect-[16/9] w-full overflow-hidden rounded-3xl border border-hairline bg-ink-950">
            <Image
              src={page.featuredImageKey}
              alt={page.title}
              fill
              referrerPolicy="no-referrer"
              className="object-cover"
              sizes="(max-width: 1024px) 100vw, 896px"
            />
          </div>
        )}

        <div className="mt-10 flex flex-col gap-6 text-base sm:text-lg leading-relaxed text-bone/90">
          {paragraphs.map((para, idx) => (
            <p key={idx} className="whitespace-pre-line">
              {para}
            </p>
          ))}
        </div>

        {page.contentFa && (
          <div
            dir="rtl"
            lang="fa"
            className="mt-12 rounded-2xl border border-hairline bg-ink-950/70 p-6 sm:p-8"
          >
            <p className="font-fa text-base leading-loose text-bone/90 whitespace-pre-line">
              {page.contentFa}
            </p>
          </div>
        )}
      </article>
    </main>
  );
}
