'use client';

import React, { useEffect, useState } from 'react';
import { useInViewOnce } from './useInViewOnce';

export interface ScrambleTextProps {
  text: string;
  className?: string;
  characters?: string;
  speed?: number;
  scrambleDuration?: number;
  delay?: number;
  as?: 'span' | 'div' | 'p' | 'h1' | 'h2' | 'h3' | 'h4';
}

const DEFAULT_CHARS = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789!<>-_\\/[]{}—=+*^?#_';

export function ScrambleText({
  text,
  className = '',
  characters = DEFAULT_CHARS,
  speed = 30,
  scrambleDuration = 700,
  delay = 0,
  as: Component = 'span',
}: ScrambleTextProps) {
  const { ref, isInView } = useInViewOnce();
  const [displayText, setDisplayText] = useState(text);
  const [hasCompleted, setHasCompleted] = useState(false);

  useEffect(() => {
    if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) {
      queueMicrotask(() => {
        setHasCompleted(true);
      });
      return;
    }

    if (!isInView || hasCompleted) return;

    let intervalId: ReturnType<typeof setInterval>;
    let timeoutId: ReturnType<typeof setTimeout>;

    timeoutId = setTimeout(() => {
      const length = text.length;
      const startTime = Date.now();

      intervalId = setInterval(() => {
        const elapsed = Date.now() - startTime;
        const progress = Math.min(elapsed / scrambleDuration, 1);
        const revealedCount = Math.floor(progress * length);

        if (progress >= 1) {
          setDisplayText(text);
          setHasCompleted(true);
          clearInterval(intervalId);
          return;
        }

        let result = text.slice(0, revealedCount);
        for (let i = revealedCount; i < length; i++) {
          if (text[i] === ' ') {
            result += ' ';
          } else {
            result += characters[Math.floor(Math.random() * characters.length)];
          }
        }

        setDisplayText(result);
      }, speed);
    }, delay);

    return () => {
      clearTimeout(timeoutId);
      clearInterval(intervalId);
    };
  }, [isInView, text, characters, speed, scrambleDuration, delay, hasCompleted]);

  return (
    <Component ref={ref} suppressHydrationWarning className={className}>
      {hasCompleted ? text : displayText}
    </Component>
  );
}
