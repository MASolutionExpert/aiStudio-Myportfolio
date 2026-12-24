'use client';

import { useEffect } from 'react';
import { usePathname } from 'next/navigation';

/**
 * The whole animation "engine": scroll reveal, card spotlight and tilt, magnetic buttons and a
 * cursor follower. Plain DOM APIs, one delegated listener, and nothing runs for reduced motion.
 * Components opt in with data attributes; the looks live in app/globals.css.
 */
const REVEAL = '[data-reveal], main section h2, main section .hairline-card';
const INTERACTIVE = 'a, button, [role="button"], input, textarea, select, label, [data-cursor]';

export function MotionEngine() {
  const pathname = usePathname();

  // Scroll reveal and off-screen marquee pause: redone for every page.
  useEffect(() => {
    if (matchMedia('(prefers-reduced-motion: reduce)').matches) return;

    const reveal = new IntersectionObserver(
      (entries) => {
        let order = 0;
        for (const { isIntersecting, target } of entries) {
          if (!isIntersecting) continue;
          const el = target as HTMLElement;
          el.style.setProperty('--reveal-delay', `${Math.min(order++, 5) * 70}ms`);
          el.dataset.revealed = '';
          reveal.unobserve(el);
          // Drop the reveal styles afterwards so they never compete with hover transitions.
          setTimeout(() => {
            delete el.dataset.revealPending;
            delete el.dataset.revealed;
          }, 1200);
        }
      },
      { rootMargin: '0px 0px -8% 0px' }
    );

    // Only what is still below the fold gets hidden, so nothing visible ever flashes.
    for (const el of document.querySelectorAll<HTMLElement>(REVEAL)) {
      if (el.getBoundingClientRect().top < innerHeight) continue;
      el.dataset.revealPending = '';
      reveal.observe(el);
    }

    const pause = new IntersectionObserver((entries) => {
      for (const { isIntersecting, target } of entries) {
        target.toggleAttribute('data-offscreen', !isIntersecting);
      }
    });
    document.querySelectorAll('[data-marquee]').forEach((el) => pause.observe(el));

    return () => {
      reveal.disconnect();
      pause.disconnect();
      document.querySelectorAll<HTMLElement>('[data-reveal-pending]').forEach((el) => {
        delete el.dataset.revealPending;
      });
    };
  }, [pathname]);

  // Pointer effects: mouse only.
  useEffect(() => {
    if (!matchMedia('(pointer: fine) and (prefers-reduced-motion: no-preference)').matches) return;

    const dot = document.createElement('div');
    const ring = document.createElement('div');
    dot.className = 'cursor-dot';
    ring.className = 'cursor-ring';
    dot.setAttribute('aria-hidden', 'true');
    ring.setAttribute('aria-hidden', 'true');
    document.body.append(dot, ring);

    let x = -100;
    let y = -100;
    let ringX = x;
    let ringY = y;
    let target: Element | null = null;
    let magnet: HTMLElement | null = null;
    let frame = 0;

    const render = () => {
      ringX += (x - ringX) * 0.18;
      ringY += (y - ringY) * 0.18;
      dot.style.translate = `${x}px ${y}px`;
      ring.style.translate = `${ringX}px ${ringY}px`;

      const card = target?.closest<HTMLElement>('[data-tilt]');
      if (card) {
        const r = card.getBoundingClientRect();
        const px = (x - r.left) / r.width;
        const py = (y - r.top) / r.height;
        card.style.setProperty('--mx', `${px * 100}%`);
        card.style.setProperty('--my', `${py * 100}%`);
        card.style.setProperty('--rx', `${(0.5 - py) * 4}deg`);
        card.style.setProperty('--ry', `${(px - 0.5) * 4}deg`);
      }
      if (magnet) {
        const r = magnet.getBoundingClientRect();
        magnet.style.translate = `${(x - r.left - r.width / 2) * 0.12}px ${(y - r.top - r.height / 2) * 0.2}px`;
      }
      // Sleep once the ring has caught up; the next pointer move wakes the loop again.
      frame = Math.abs(x - ringX) + Math.abs(y - ringY) > 0.3 ? requestAnimationFrame(render) : 0;
    };

    const move = (event: PointerEvent) => {
      x = event.clientX;
      y = event.clientY;
      target = event.target instanceof Element ? event.target : null;

      const nextMagnet = target?.closest<HTMLElement>('[data-magnetic]') ?? null;
      if (magnet && magnet !== nextMagnet) magnet.style.translate = '';
      magnet = nextMagnet;

      ring.toggleAttribute('data-active', !!target?.closest(INTERACTIVE));
      ring.dataset.label = target?.closest<HTMLElement>('[data-cursor-label]')?.dataset.cursorLabel ?? '';
      document.documentElement.dataset.pointer = '';
      if (!frame) frame = requestAnimationFrame(render);
    };

    const leave = () => delete document.documentElement.dataset.pointer;

    addEventListener('pointermove', move, { passive: true });
    document.documentElement.addEventListener('pointerleave', leave);

    return () => {
      removeEventListener('pointermove', move);
      document.documentElement.removeEventListener('pointerleave', leave);
      cancelAnimationFrame(frame);
      dot.remove();
      ring.remove();
      leave();
    };
  }, []);

  return <div aria-hidden="true" className="scroll-progress" />;
}
