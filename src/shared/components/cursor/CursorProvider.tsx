'use client';

import React, { createContext, useContext, useEffect, useRef, useState } from 'react';

export type CursorMode = 'default' | 'link' | 'view' | 'drag' | 'hidden';

interface CursorContextType {
  mode: CursorMode;
  setMode: (mode: CursorMode) => void;
  label: string;
  setLabel: (label: string) => void;
}

const CursorContext = createContext<CursorContextType>({
  mode: 'default',
  setMode: () => {},
  label: '',
  setLabel: () => {},
});

export function useCursor() {
  return useContext(CursorContext);
}

export function CursorProvider({ children }: { children: React.ReactNode }) {
  const [mode, setMode] = useState<CursorMode>('default');
  const [label, setLabel] = useState<string>('');
  const [mounted, setMounted] = useState(false);
  const [isEnabled, setIsEnabled] = useState(false);
  const [isVisible, setIsVisible] = useState(false);

  const mousePos = useRef({ x: -100, y: -100 });
  const dotPos = useRef({ x: -100, y: -100 });
  const ringPos = useRef({ x: -100, y: -100 });
  const rAFRef = useRef<number | null>(null);

  const dotRef = useRef<HTMLDivElement>(null);
  const ringRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    queueMicrotask(() => {
      setMounted(true);
      const hasCoarsePointer = window.matchMedia('(pointer: coarse)').matches;
      const prefersReducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
      const enabled = !hasCoarsePointer && !prefersReducedMotion;
      setIsEnabled(enabled);

      if (enabled) {
        document.body.classList.add('custom-cursor-active');
      }
    });

    const handleMouseMove = (e: MouseEvent) => {
      mousePos.current = { x: e.clientX, y: e.clientY };
      if (!isVisible) setIsVisible(true);

      const target = e.target as HTMLElement | null;
      if (!target) return;

      const cursorTarget = target.closest('[data-cursor]') as HTMLElement | null;
      if (cursorTarget) {
        const customMode = cursorTarget.getAttribute('data-cursor') as CursorMode;
        const customLabel = cursorTarget.getAttribute('data-cursor-label') || '';
        setMode(customMode || 'link');
        setLabel(customLabel);
      } else {
        const isInteractive = target.closest('a, button, [role="button"], input, textarea, select');
        if (isInteractive) {
          setMode('link');
          setLabel('');
        } else {
          setMode('default');
          setLabel('');
        }
      }
    };

    const handleMouseLeave = () => {
      setIsVisible(false);
    };

    const handleMouseEnter = () => {
      setIsVisible(true);
    };

    window.addEventListener('mousemove', handleMouseMove, { passive: true });
    document.addEventListener('mouseleave', handleMouseLeave);
    document.addEventListener('mouseenter', handleMouseEnter);

    const lerpFactor = 0.18;
    const animate = () => {
      dotPos.current.x = mousePos.current.x;
      dotPos.current.y = mousePos.current.y;

      ringPos.current.x += (mousePos.current.x - ringPos.current.x) * lerpFactor;
      ringPos.current.y += (mousePos.current.y - ringPos.current.y) * lerpFactor;

      if (dotRef.current) {
        dotRef.current.style.transform = `translate3d(${dotPos.current.x}px, ${dotPos.current.y}px, 0) translate(-50%, -50%)`;
      }
      if (ringRef.current) {
        ringRef.current.style.transform = `translate3d(${ringPos.current.x}px, ${ringPos.current.y}px, 0) translate(-50%, -50%)`;
      }

      rAFRef.current = requestAnimationFrame(animate);
    };

    rAFRef.current = requestAnimationFrame(animate);

    return () => {
      document.body.classList.remove('custom-cursor-active');
      window.removeEventListener('mousemove', handleMouseMove);
      document.removeEventListener('mouseleave', handleMouseLeave);
      document.removeEventListener('mouseenter', handleMouseEnter);
      if (rAFRef.current) cancelAnimationFrame(rAFRef.current);
    };
  }, [isEnabled, isVisible]);

  let ringSize = 34;
  let ringBg = 'transparent';
  let ringBorder = 'border-bone/80';
  let showLabel = false;
  let text = label;

  switch (mode) {
    case 'link':
      ringSize = 56;
      ringBorder = 'border-crimson-500/80';
      break;
    case 'view':
      ringSize = 96;
      ringBg = 'bg-crimson-500/20';
      ringBorder = 'border-crimson-500';
      showLabel = true;
      text = label || 'VIEW';
      break;
    case 'drag':
      ringSize = 96;
      ringBg = 'bg-crimson-500/20';
      ringBorder = 'border-crimson-500';
      showLabel = true;
      text = label || 'DRAG';
      break;
    case 'hidden':
      ringSize = 0;
      break;
    default:
      ringSize = 34;
      break;
  }

  return (
    <CursorContext.Provider value={{ mode, setMode, label, setLabel }}>
      {children}

      {mounted && isEnabled && (
        <div
          aria-hidden="true"
          className={`pointer-events-none fixed inset-0 z-[9999] overflow-hidden transition-opacity duration-300 ${
            isVisible && mode !== 'hidden' ? 'opacity-100' : 'opacity-0'
          }`}
        >
          <div
            ref={dotRef}
            className="fixed top-0 left-0 h-1.5 w-1.5 rounded-full bg-bone mix-blend-difference pointer-events-none will-change-transform"
          />

          <div
            ref={ringRef}
            style={{
              width: `${ringSize}px`,
              height: `${ringSize}px`,
            }}
            className={`fixed top-0 left-0 flex items-center justify-center rounded-full border border-solid ${ringBorder} ${ringBg} mix-blend-difference pointer-events-none transition-[width,height,background-color,border-color] duration-300 ease-out will-change-transform`}
          >
            {showLabel && (
              <span className="font-mono text-[10px] font-bold tracking-[0.25em] text-bone uppercase select-none">
                {text}
              </span>
            )}
          </div>
        </div>
      )}
    </CursorContext.Provider>
  );
}
