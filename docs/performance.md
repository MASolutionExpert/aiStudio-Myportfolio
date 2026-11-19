# Performance, Caching & Motion Budget

## Multi-Layer Caching
1. **CDN Edge (`MEDIA_PUBLIC_URL`):** Media routes emit `Cache-Control: public, max-age=31536000, immutable` + `ETag` + `Last-Modified`.
2. **Redis (`CacheService`):** Public CMS queries (`settings`, `projects`, `pages`, `navigation`, `content`) are cached with configurable `CACHE_TTL` (default 300s) and invalidated selectively upon CMS mutations.
3. **Next.js ISR:** `/` and `/[slug]` use ISR (`revalidate = 300`) combined with targeted `revalidatePath` calls from `/admin/actions.ts`.
4. **Private Admin Isolation:** `/admin/*` and `/api/admin/*` strictly emit `Cache-Control: private, no-store, max-age=0, must-revalidate`.

## Motion Performance
- Centralized presets in `src/shared/motion/presets.ts`.
- All animations animate GPU-composited properties (`transform`, `opacity`, `clip-path`).
- Full `prefers-reduced-motion` support in both CSS (`app/globals.css`) and Motion hooks.
