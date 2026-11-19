# Testing Strategy

## Unit & Integration Tests (Vitest)
```bash
npm run test
```
Covers:
- SQLite + Prisma WAL connectivity and CRUD persistence
- `CacheService` TTL, namespaced invalidation, rate limiting, and Redis-offline LRU fallback
- Argon2id password hashing, first-boot admin bootstrap idempotency, HMAC session verification, lockout, and CSRF origin validation
- Storage magic-byte verification (JPEG, PNG, WebP, MP4, WebM, PDF, safe SVG), SVG XSS rejection, path traversal blocking, and `MediaUrlService` CDN resolution
- Consultation form Zod validation

## End-to-End Tests (Playwright)
```bash
npm run test:e2e
```
Covers:
- Public routes (`/`, `/contact`, dynamic CMS pages)
- Protected `/admin` redirect to `/admin/login`
- Health probes (`/api/healthz`, `/api/readyz`)
- Security headers & `no-store` admin headers
- Media Range streaming (`206 Partial Content` & `416 Range Not Satisfiable`)
