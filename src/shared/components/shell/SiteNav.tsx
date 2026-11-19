'use client';

import React, { useState, useEffect, useMemo } from 'react';
import Link from 'next/link';
import { motion, AnimatePresence, useScroll, useSpring } from 'motion/react';
import { Magnetic } from '@/src/shared/motion/Magnetic';
import { Menu, X, ArrowUpRight } from 'lucide-react';
import { SectionLabel } from '@/src/shared/motion/SectionLabel';
import { OWNER } from '@/src/core/config/owner';
import type { NavigationItemDTO } from '@/src/modules/navigation/types';

interface NavLink {
  label: string;
  href: string;
  id: string;
  isExternal?: boolean;
}

const FALLBACK_NAV_ITEMS: NavLink[] = [
  { label: 'Work', href: '/#projects', id: 'projects' },
  { label: 'Solutions', href: '/#solutions', id: 'solutions' },
  { label: 'Stack', href: '/#stack', id: 'stack' },
  { label: 'Experience', href: '/#experience', id: 'experience' },
  { label: 'Impact', href: '/#impact', id: 'impact' },
];

interface SiteNavProps {
  navItems?: NavigationItemDTO[];
  ownerName?: string;
  ownerTitle?: string;
  location?: string;
  email?: string;
}

export function SiteNav({
  navItems,
  ownerName = OWNER.name,
  ownerTitle = OWNER.title,
  location = `${OWNER.location} / Remote`,
  email = OWNER.email,
}: SiteNavProps) {
  const [isOpen, setIsOpen] = useState(false);
  const [isScrolled, setIsScrolled] = useState(false);
  const [activeSection, setActiveSection] = useState<string>('');

  const items: NavLink[] = useMemo(() => {
    if (!navItems || navItems.length === 0) return FALLBACK_NAV_ITEMS;
    return navItems.map((n) => ({
      label: n.label,
      href: n.href,
      id: n.href.includes('#') ? n.href.split('#')[1] || n.id : n.id,
      isExternal: n.isExternal,
    }));
  }, [navItems]);

  // Top scroll progress hairline
  const { scrollYProgress } = useScroll();
  const scaleX = useSpring(scrollYProgress, {
    stiffness: 140,
    damping: 24,
    restDelta: 0.001,
  });

  useEffect(() => {
    const handleScroll = () => {
      setIsScrolled(window.scrollY > 30);
    };

    window.addEventListener('scroll', handleScroll, { passive: true });
    return () => window.removeEventListener('scroll', handleScroll);
  }, []);

  // IntersectionObserver for active section highlight
  useEffect(() => {
    const sectionIds = items.map((item) => item.id);
    const elements = sectionIds
      .map((id) => document.getElementById(id))
      .filter((el): el is HTMLElement => Boolean(el));

    if (elements.length === 0) return;

    const observer = new IntersectionObserver(
      (entries) => {
        entries.forEach((entry) => {
          if (entry.isIntersecting) {
            setActiveSection(entry.target.id);
          }
        });
      },
      {
        rootMargin: '-20% 0px -60% 0px',
        threshold: 0,
      }
    );

    elements.forEach((el) => observer.observe(el));
    return () => observer.disconnect();
  }, [items]);

  useEffect(() => {
    if (isOpen) {
      document.body.style.overflow = 'hidden';
    } else {
      document.body.style.overflow = '';
    }
    return () => {
      document.body.style.overflow = '';
    };
  }, [isOpen]);

  const toggleMenu = () => setIsOpen((prev) => !prev);
  const closeMenu = () => setIsOpen(false);

  return (
    <>
      <header
        className={`fixed top-0 left-0 right-0 z-50 transition-all duration-300 ${
          isScrolled
            ? 'border-b border-hairline bg-ink-950/85 backdrop-blur-xl py-3.5 shadow-[0_4px_30px_rgba(0,0,0,0.5)]'
            : 'bg-transparent py-5'
        }`}
      >
        {/* Scroll Progress Hairline Indicator */}
        <motion.div
          style={{ scaleX, transformOrigin: '0%' }}
          aria-hidden="true"
          className="pointer-events-none absolute top-0 left-0 right-0 h-[2px] bg-gradient-to-r from-crimson-600 via-crimson-400 to-bone z-50 shadow-[0_0_8px_rgba(179,38,74,0.8)]"
        />

        <div className="mx-auto flex max-w-7xl items-center justify-between px-6 sm:px-8">
          <Link
            href="/"
            onClick={closeMenu}
            data-cursor="link"
            className="group flex items-center gap-3.5 focus-visible:ring-2 focus-visible:ring-crimson-500 rounded-lg p-1 active:scale-[0.97] transition-transform"
            aria-label={`${ownerName} — Home`}
          >
            <div className="flex h-10 w-10 items-center justify-center rounded-xl border border-hairline bg-ink-900/90 transition-all duration-300 group-hover:border-crimson-500/50 group-hover:shadow-[0_0_20px_rgba(179,38,74,0.28)]">
              <span className="font-display text-sm font-extrabold tracking-wider text-bone">
                MA
              </span>
            </div>
            <div className="hidden flex-col sm:flex">
              <span className="font-display text-xs font-semibold text-bone tracking-wide group-hover:text-white transition-colors">
                {ownerName}
              </span>
              <span className="font-mono text-[9px] uppercase tracking-widest text-muted">
                {ownerTitle}
              </span>
            </div>
          </Link>

          {/* Desktop Nav Items with Underline Sweep and Active Section Highlight */}
          <nav
            aria-label="Main Navigation"
            className="hidden md:flex items-center gap-8 rounded-full border border-hairline bg-ink-900/60 px-6 py-2 backdrop-blur-md"
          >
            {items.map((item) => {
              const isActive = activeSection === item.id;
              return (
                <Link
                  key={`${item.label}-${item.href}`}
                  href={item.href}
                  target={item.isExternal ? '_blank' : undefined}
                  rel={item.isExternal ? 'noopener noreferrer' : undefined}
                  data-cursor="link"
                  className={`group relative py-1 font-mono text-[11px] uppercase tracking-widest transition-colors duration-200 active:scale-[0.97] ${
                    isActive ? 'text-crimson-400 font-bold' : 'text-muted hover:text-bone'
                  }`}
                >
                  <span className="relative z-10">{item.label}</span>
                  <span
                    className={`absolute bottom-0 left-0 h-[1.5px] bg-gradient-to-r from-crimson-500 to-crimson-400 transition-all duration-300 ease-out ${
                      isActive
                        ? 'w-full opacity-100'
                        : 'w-full origin-left scale-x-0 opacity-0 group-hover:scale-x-100 group-hover:opacity-100'
                    }`}
                  />
                </Link>
              );
            })}
          </nav>

          <div className="flex items-center gap-4">
            <Magnetic strength={10}>
              <Link
                href="/contact"
                data-cursor="link"
                className="group relative hidden sm:inline-flex items-center gap-2 overflow-hidden rounded-full border border-crimson-500/30 bg-gradient-to-r from-crimson-600 to-crimson-500 px-5 py-2 font-display text-xs font-semibold text-white shadow-[0_0_25px_rgba(179,38,74,0.35)] transition-all duration-300 hover:shadow-[0_0_35px_rgba(179,38,74,0.55)] hover:border-crimson-400 active:scale-[0.97]"
              >
                <span>Let&apos;s Talk</span>
                <ArrowUpRight className="h-3.5 w-3.5 transition-transform duration-300 group-hover:translate-x-0.5 group-hover:-translate-y-0.5" />
              </Link>
            </Magnetic>

            <button
              onClick={toggleMenu}
              data-cursor="link"
              aria-label={isOpen ? 'Close menu' : 'Open menu'}
              aria-expanded={isOpen}
              className="flex h-10 w-10 items-center justify-center rounded-xl border border-hairline bg-ink-900/90 text-bone transition-colors hover:border-crimson-500 active:scale-[0.97] md:hidden"
            >
              {isOpen ? <X className="h-5 w-5" /> : <Menu className="h-5 w-5" />}
            </button>
          </div>
        </div>
      </header>

      {/* Mobile Nav Overlay */}
      <AnimatePresence>
        {isOpen && (
          <motion.div
            key="mobile-nav-overlay"
            initial={{ opacity: 0, y: -20 }}
            animate={{ opacity: 1, y: 0 }}
            exit={{ opacity: 0, y: -20 }}
            transition={{ duration: 0.35, ease: [0.16, 1, 0.3, 1] }}
            className="fixed inset-0 z-40 flex flex-col justify-between bg-ink-950 px-8 pt-28 pb-12 md:hidden"
          >
            <div className="flex flex-col gap-6">
              <SectionLabel text="NAVIGATION DIRECTORY" color="crimson" />
              <nav className="flex flex-col gap-4">
                {items.map((item, idx) => {
                  const isActive = activeSection === item.id;
                  return (
                    <motion.div
                      key={`${item.label}-${item.href}`}
                      initial={{ opacity: 0, x: -20 }}
                      animate={{ opacity: 1, x: 0 }}
                      transition={{ delay: 0.05 * idx, duration: 0.3 }}
                    >
                      <Link
                        href={item.href}
                        onClick={closeMenu}
                        className={`font-display text-2xl font-bold tracking-tight transition-colors flex items-center justify-between ${
                          isActive ? 'text-crimson-400' : 'text-bone hover:text-crimson-400'
                        }`}
                      >
                        <span>{item.label}</span>
                        {isActive && (
                          <span className="font-mono text-xs uppercase tracking-widest text-crimson-500">
                            [Active]
                          </span>
                        )}
                      </Link>
                    </motion.div>
                  );
                })}
                <motion.div
                  initial={{ opacity: 0, x: -20 }}
                  animate={{ opacity: 1, x: 0 }}
                  transition={{ delay: 0.3, duration: 0.3 }}
                  className="pt-4"
                >
                  <Link
                    href="/contact"
                    onClick={closeMenu}
                    className="inline-flex w-full items-center justify-center gap-2 rounded-xl bg-crimson-500 px-6 py-3.5 font-display text-sm font-bold text-white shadow-[0_0_25px_rgba(179,38,74,0.42)] active:scale-[0.97]"
                  >
                    <span>Let&apos;s Talk</span>
                    <ArrowUpRight className="h-4 w-4" />
                  </Link>
                </motion.div>
              </nav>
            </div>

            <div className="flex items-center justify-between border-t border-hairline pt-6 text-muted font-mono text-[11px]">
              <span>{location}</span>
              <span>{email}</span>
            </div>
          </motion.div>
        )}
      </AnimatePresence>
    </>
  );
}
