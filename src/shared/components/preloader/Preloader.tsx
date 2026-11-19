'use client';

import React, { useEffect, useState, useSyncExternalStore, useRef } from 'react';
import { motion, AnimatePresence } from 'motion/react';

interface PreloaderProps {
  forceReplay?: boolean;
  onComplete?: () => void;
}

const emptySubscribe = () => () => {};

const checkHasSeenOrReduced = () => {
  if (typeof window === 'undefined') return false;
  try {
    const hasSeen = sessionStorage.getItem('portfolio_preloader_seen');
    const prefersReducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    return Boolean(hasSeen || prefersReducedMotion);
  } catch {
    return false;
  }
};

export function Preloader({ forceReplay = false, onComplete }: PreloaderProps) {
  const mounted = useSyncExternalStore(emptySubscribe, () => true, () => false);
  const alreadySeen = useSyncExternalStore(
    emptySubscribe,
    checkHasSeenOrReduced,
    () => false
  );

  const [progress, setProgress] = useState(0);
  const [animationFinished, setAnimationFinished] = useState(false);
  const [isExiting, setIsExiting] = useState(false);
  const completedRef = useRef(false);

  const isBypassed = !forceReplay && alreadySeen;
  const isFinished = isBypassed || animationFinished;

  useEffect(() => {
    if (isBypassed) {
      if (!completedRef.current) {
        completedRef.current = true;
        onComplete?.();
      }
      return;
    }

    const startTime = performance.now();
    const duration = 1200;
    let rafId: number;

    const animateProgress = (now: number) => {
      const elapsed = now - startTime;
      const rawProgress = Math.min(elapsed / duration, 1);
      const current = Math.floor(rawProgress * 100);
      setProgress(current);

      if (rawProgress < 1) {
        rafId = requestAnimationFrame(animateProgress);
      } else {
        setProgress(100);
        setTimeout(() => {
          setIsExiting(true);
          try {
            sessionStorage.setItem('portfolio_preloader_seen', 'true');
          } catch {
            //
          }
          setTimeout(() => {
            setAnimationFinished(true);
            if (!completedRef.current) {
              completedRef.current = true;
              onComplete?.();
            }
          }, 900);
        }, 150);
      }
    };

    rafId = requestAnimationFrame(animateProgress);

    return () => {
      cancelAnimationFrame(rafId);
    };
  }, [forceReplay, isBypassed, onComplete]);

  // Client-mount guard: prevents any SSR vs Client tree difference
  if (!mounted || isFinished) {
    return null;
  }

  const easeExpo = [0.16, 1, 0.3, 1] as const;

  return (
    <AnimatePresence>
      {!isFinished && (
        <motion.div
          key="preloader-overlay"
          suppressHydrationWarning
          initial={{ clipPath: 'inset(0% 0% 0% 0%)' }}
          animate={{
            clipPath: isExiting ? 'inset(0% 0% 100% 0%)' : 'inset(0% 0% 0% 0%)',
          }}
          transition={{
            duration: 0.9,
            ease: easeExpo,
          }}
          className="fixed inset-0 z-[10000] flex flex-col items-center justify-between bg-ink-950 p-8 sm:p-12 select-none"
        >
          <div className="flex w-full items-center justify-between text-muted">
            <span className="font-mono text-[10px] tracking-[0.35em] uppercase">
              {'// ARCHITECTURAL PORTFOLIO'}
            </span>
            <span className="font-mono text-[10px] tracking-[0.35em] uppercase">
              EST. 2026
            </span>
          </div>

          <div className="flex flex-col items-center gap-6">
            <div className="flex h-20 w-20 items-center justify-center rounded-2xl border border-hairline bg-ink-900/90 shadow-[0_0_50px_rgba(179,38,74,0.15)]">
              <span className="font-display text-3xl font-extrabold tracking-wider text-bone">
                MA
              </span>
            </div>
            <div className="flex flex-col items-center text-center">
              <span className="font-display text-sm font-medium tracking-wide text-bone">
                MOHAMMADREZA ALBORZI
              </span>
              <span className="font-mono text-[11px] tracking-widest text-muted uppercase mt-0.5">
                Senior Full-Stack Engineer
              </span>
            </div>
          </div>

          <div className="flex w-full flex-col gap-3">
            <div className="flex items-baseline justify-between">
              <span className="font-mono text-[10px] tracking-[0.3em] uppercase text-muted">
                INITIALIZING CORE ASSETS
              </span>
              <span className="font-mono text-3xl font-bold tabular-nums tracking-tight text-bone">
                {String(progress).padStart(3, '0')}
                <span className="text-crimson-500 text-lg">%</span>
              </span>
            </div>
            <div className="h-[2px] w-full overflow-hidden bg-white/5 rounded-full">
              <div
                className="h-full bg-crimson-500 transition-all duration-75 ease-out"
                style={{ width: `${progress}%` }}
              />
            </div>
          </div>
        </motion.div>
      )}
    </AnimatePresence>
  );
}
