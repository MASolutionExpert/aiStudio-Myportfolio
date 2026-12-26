'use client';

import { useEffect, useRef } from 'react';

/**
 * A ribbon of hairlines behind the page. It twists and travels with the scroll
 * position (both directions) and opens up while scrolling fast. Nothing runs
 * while the page is still.
 */
export function ScrollRibbon() {
  const ref = useRef<HTMLCanvasElement>(null);

  useEffect(() => {
    const canvas = ref.current;
    const ctx = canvas?.getContext('2d');
    if (!canvas || !ctx) return;

    const still = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    let width = 0;
    let height = 0;
    let line = '';
    let accent = '';
    let position = window.scrollY;
    let energy = 0;
    let frame = 0;

    const readColors = () => {
      const style = getComputedStyle(document.documentElement);
      line = style.getPropertyValue('--c-line').trim();
      accent = style.getPropertyValue('--accent').trim();
    };

    const draw = () => {
      ctx.clearRect(0, 0, width, height);
      const narrow = width < 768;
      const count = narrow ? 9 : 16;
      const spread = Math.min(width * 0.3, 320) * (1 + energy * 0.8);
      const sway = width * (narrow ? 0.34 : 0.38);
      const travel = position / 700;

      for (let i = 0; i < count; i++) {
        const offset = i / (count - 1) - 0.5;
        const lead = i === Math.floor(count / 3);
        ctx.beginPath();
        for (let y = -20; y <= height + 20; y += 10) {
          const t = y / height;
          const centre = width / 2 + Math.sin(t * 2.4 + travel) * sway;
          const twist = Math.sin(t * 3.1 - travel * 1.7 + offset * 1.2);
          ctx.lineTo(centre + offset * spread * twist, y);
        }
        ctx.strokeStyle = lead ? accent : line;
        ctx.globalAlpha = lead ? 0.45 : 0.1;
        ctx.lineWidth = lead ? 1.2 : 1;
        ctx.stroke();
      }

      // The marker on the accent line shows how far down the page you are.
      const max = document.documentElement.scrollHeight - window.innerHeight;
      const progress = max > 0 ? Math.min(1, Math.max(0, position / max)) : 0;
      const offset = Math.floor(count / 3) / (count - 1) - 0.5;
      const y = height * (0.12 + progress * 0.72);
      const t = y / height;
      const x =
        width / 2 +
        Math.sin(t * 2.4 + travel) * sway +
        offset * spread * Math.sin(t * 3.1 - travel * 1.7 + offset * 1.2);
      ctx.fillStyle = accent;
      for (const [radius, alpha] of [[9, 0.14], [2.5, 0.9]]) {
        ctx.globalAlpha = alpha;
        ctx.beginPath();
        ctx.arc(x, y, radius, 0, Math.PI * 2);
        ctx.fill();
      }
      ctx.globalAlpha = 1;
    };

    const tick = () => {
      const gap = window.scrollY - position;
      position += gap * 0.09;
      energy += (Math.min(1, Math.abs(gap) / 500) - energy) * 0.08;
      draw();
      frame = Math.abs(gap) > 0.5 || energy > 0.005 ? requestAnimationFrame(tick) : 0;
    };

    const wake = () => {
      if (!frame) frame = requestAnimationFrame(tick);
    };

    const resize = () => {
      const ratio = Math.min(window.devicePixelRatio || 1, 2);
      width = canvas.clientWidth;
      height = canvas.clientHeight;
      canvas.width = width * ratio;
      canvas.height = height * ratio;
      ctx.setTransform(ratio, 0, 0, ratio, 0, 0);
      draw();
    };

    const theme = new MutationObserver(() => {
      readColors();
      draw();
    });
    theme.observe(document.documentElement, {
      attributes: true,
      attributeFilter: ['data-theme', 'data-accent'],
    });
    const size = new ResizeObserver(resize);
    readColors();
    size.observe(canvas);
    if (!still) window.addEventListener('scroll', wake, { passive: true });

    return () => {
      theme.disconnect();
      size.disconnect();
      window.removeEventListener('scroll', wake);
      cancelAnimationFrame(frame);
    };
  }, []);

  return (
    <canvas
      ref={ref}
      aria-hidden="true"
      className="pointer-events-none fixed left-0 top-0 -z-10 h-lvh w-full"
    />
  );
}
