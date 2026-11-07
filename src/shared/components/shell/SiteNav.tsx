'use client';

import React, { useState, useEffect } from 'react';
import Link from 'next/link';
import { motion, AnimatePresence } from 'motion/react';
import { Magnetic } from '@/src/shared/motion/Magnetic';
import { Menu, X, ArrowUpRight } from 'lucide-react';
import { SectionLabel } from '@/src/shared/motion/SectionLabel';

interface NavItem {
  label: string;
  href: string;
  isExternal?: boolean;
}

const NAV_ITEMS: NavItem[] = [
  { label: 'Work', href: '/#projects' },
  { label: 'Solutions', href: '/#solutions' },
  { label: 'Stack', href: '/#stack' },
  { label: 'Experience', href: '/#experience' },
  { label: 'Impact', href: '/#impact' },
];

export function SiteNav() {
  const [isOpen, setIsOpen] = useState(false);
  const [isScrolled, setIsScrolled] = useState(false);

  useEffect(() => {
    const handleScroll = () => {
      setIsScrolled(window.scrollY > 30);
    };

    window.addEventListener('scroll', handleScroll, { passive: true });
    return () => window.removeEventListener('scroll', handleScroll);
  }, []);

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
            ? 'border-b border-hairline bg-ink-950/80 backdrop-blur-xl py-3.5'
            : 'bg-transparent py-5'
        }`}
      >
        <div className="mx-auto flex max-w-7xl items-center justify-between px-6 sm:px-8">
          <Link
            href="/"
            onClick={closeMenu}
            data-cursor="link"
            className="group flex items-center gap-3.5 focus-visible:ring-2 focus-visible:ring-crimson-500 rounded-lg p-1"
            aria-label="Mohammadreza Alborzi — Home"
          >
            <div className="flex h-10 w-10 items-center justify-center rounded-xl border border-hairline bg-ink-900/90 transition-all duration-300 group-hover:border-crimson-500/50 group-hover:shadow-[0_0_20px_rgba(226,55,43,0.25)]">
              <span className="font-display text-sm font-extrabold tracking-wider text-bone">
                MA
              </span>
            </div>
            <div className="hidden flex-col sm:flex">
              <span className="font-display text-xs font-semibold text-bone tracking-wide group-hover:text-white transition-colors">
                Mohammadreza Alborzi
              </span>
              <span className="font-mono text-[9px] uppercase tracking-widest text-muted">
                Senior Full-Stack Engineer
              </span>
            </div>
          </Link>

          <nav
            aria-label="Main Navigation"
            className="hidden md:flex items-center gap-8 rounded-full border border-hairline bg-ink-900/60 px-6 py-2 backdrop-blur-md"
          >
            {NAV_ITEMS.map((item) => (
              <Link
                key={item.label}
                href={item.href}
                data-cursor="link"
                className="font-mono text-[11px] uppercase tracking-widest text-muted transition-colors duration-200 hover:text-bone focus-visible:text-bone"
              >
                {item.label}
              </Link>
            ))}
          </nav>

          <div className="flex items-center gap-4">
            <Magnetic strength={10}>
              <Link
                href="/contact"
                data-cursor="link"
                className="group relative hidden sm:inline-flex items-center gap-2 overflow-hidden rounded-full border border-crimson-500/30 bg-gradient-to-r from-crimson-600 to-crimson-500 px-5 py-2 font-display text-xs font-semibold text-white shadow-[0_0_25px_rgba(226,55,43,0.3)] transition-all duration-300 hover:shadow-[0_0_35px_rgba(226,55,43,0.5)] hover:border-crimson-400"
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
              className="flex h-10 w-10 items-center justify-center rounded-xl border border-hairline bg-ink-900/90 text-bone transition-colors hover:border-crimson-500 md:hidden"
            >
              {isOpen ? <X className="h-5 w-5" /> : <Menu className="h-5 w-5" />}
            </button>
          </div>
        </div>
      </header>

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
                {NAV_ITEMS.map((item, idx) => (
                  <motion.div
                    key={item.label}
                    initial={{ opacity: 0, x: -20 }}
                    animate={{ opacity: 1, x: 0 }}
                    transition={{ delay: 0.05 * idx, duration: 0.3 }}
                  >
                    <Link
                      href={item.href}
                      onClick={closeMenu}
                      className="font-display text-2xl font-bold tracking-tight text-bone hover:text-crimson-400 transition-colors"
                    >
                      {item.label}
                    </Link>
                  </motion.div>
                ))}
                <motion.div
                  initial={{ opacity: 0, x: -20 }}
                  animate={{ opacity: 1, x: 0 }}
                  transition={{ delay: 0.3, duration: 0.3 }}
                  className="pt-4"
                >
                  <Link
                    href="/contact"
                    onClick={closeMenu}
                    className="inline-flex w-full items-center justify-center gap-2 rounded-xl bg-crimson-500 px-6 py-3.5 font-display text-sm font-bold text-white shadow-[0_0_25px_rgba(226,55,43,0.4)]"
                  >
                    <span>Let&apos;s Talk</span>
                    <ArrowUpRight className="h-4 w-4" />
                  </Link>
                </motion.div>
              </nav>
            </div>

            <div className="flex items-center justify-between border-t border-hairline pt-6 text-muted font-mono text-[11px]">
              <span>San Francisco, CA</span>
              <span>miladalefbusiness@gmail.com</span>
            </div>
          </motion.div>
        )}
      </AnimatePresence>
    </>
  );
}
