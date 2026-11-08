# Performance Architecture & Optimization Guide

This document records the performance targets, caching contract, and bundle budget strategies for the Mohammadreza Alborzi senior portfolio and headless CMS.

---

## 1. Core Web Vitals Targets

| Metric | Target | Verification Method |
| :--- | :--- | :--- |
| **LCP** (Largest Contentful Paint) | `< 1.2s` | High-priority eager load on hero portrait, zero client-side layout shifts |
| **FID / INP** (Interaction to Next Paint) | `< 50ms` | Leaf-only interactive components (`'use client'`), zero heavy runtime recalculations |
| **CLS** (Cumulative Layout Shift) | `0.00` | Aspect ratios reserved on cards, font metric overrides via next/font |
| **FCP** (First Contentful Paint) | `< 0.8s` | Server Components streaming, minimal critical CSS |
| **TTFB** (Time to First Byte) | `< 120ms` | Edge caching and ISR |

---

## 2. Caching Contract

### 2.1 Public Pages (`/` and `/contact`)
- **Strategy:** Incremental Static Regeneration (ISR).
- **TTL:** `export const revalidate = 3600;` (1 hour background revalidation).
- **On-Demand Invalidation:** Admin CMS mutations trigger `revalidateTag('content')`, immediately purging stale edge caches and serving fresh database records.

### 2.2 Media Serving (`/api/media/[key]`)
- **HTTP 200 & HTTP 206 Support:** Full support for byte range streaming (`Accept-Ranges: bytes`), allowing seamless seeking and video chunk buffering.
- **Cache-Control:** `public, max-age=31536000, immutable` with `ETag` generation based on file modification timestamps and byte sizes.

### 2.3 Image Optimization
- Next.js Image component with modern AVIF and WebP delivery (`formats: ['image/avif', 'image/webp']`).
- Preload on above-the-fold hero portrait (`priority`, `fetchPriority="high"`).

---

## 3. Bundle Size Discipline

- **Total First Load JS:** `< 200 kB` per route.
- **Code Splitting & Dynamic Imports:**
  - `CaseStudyDialog` overlay is dynamically imported via `next/dynamic` (`ssr: false`) to avoid shipping heavy modal trees on initial page load.
  - Interactive leaf nodes (`ConsultationForm`, `FaqAccordion`, `SiteNav`) isolate hooks and state to the leaves of the render tree.
