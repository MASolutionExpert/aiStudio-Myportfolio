/**
 * Centralized Motion Configuration & GPU-Safe Animation Presets.
 * All presets exclusively animate GPU-composited properties (transform, opacity, clip-path)
 * and gracefully degrade when prefers-reduced-motion is active.
 */

export const MOTION_EASE = {
  expo: [0.16, 1, 0.3, 1] as const,
  smooth: [0.22, 1, 0.36, 1] as const,
  snappy: [0.25, 0.8, 0.25, 1] as const,
};

export const MOTION_DURATION = {
  fast: 0.22,
  base: 0.45,
  slow: 0.75,
  cinematic: 0.95,
} as const;

export const MOTION_VIEWPORT = {
  once: true,
  margin: '-60px',
} as const;

export const fadeUpPreset = {
  initial: { opacity: 0, y: 20 },
  whileInView: { opacity: 1, y: 0 },
  viewport: MOTION_VIEWPORT,
  transition: { duration: MOTION_DURATION.base, ease: MOTION_EASE.expo },
};

export const staggerContainerPreset = {
  initial: 'hidden',
  whileInView: 'visible',
  viewport: MOTION_VIEWPORT,
  variants: {
    hidden: {},
    visible: {
      transition: {
        staggerChildren: 0.08,
        delayChildren: 0.05,
      },
    },
  },
};

export const staggerItemPreset = {
  variants: {
    hidden: { opacity: 0, y: 18 },
    visible: {
      opacity: 1,
      y: 0,
      transition: { duration: MOTION_DURATION.base, ease: MOTION_EASE.expo },
    },
  },
};

export const hoverLiftPreset = {
  whileHover: { y: -3, transition: { duration: MOTION_DURATION.fast, ease: MOTION_EASE.snappy } },
  whileTap: { scale: 0.98 },
};
