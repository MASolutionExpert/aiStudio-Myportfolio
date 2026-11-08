# Architectural Decisions Record (ADR)

## ADR-001: Authentication Architecture (Better Auth vs Auth.js)
- **Decision:** Better Auth with PostgreSQL Prisma adapter, database sessions, and single ADMIN role.
- **Rationale:** Native TypeScript inference, integrated cookie caching, clean server-side `requireAdmin()` hooks, zero external provider lock-in.

## ADR-002: Storage Layer (Local Disk Abstraction)
- **Decision:** Pluggable `StorageDriver` interface defaulting to `LocalStorageDriver` with metadata in PostgreSQL `MediaAsset`.
- **Rationale:** Complies with Charter §13; guarantees portability to S3/R2 in future phases without altering module services.

## ADR-003: Motion & Lenis vs GSAP
- **Decision:** `motion/react` + `lenis`.
- **Rationale:** Strict React 19 / Server Component compatibility, lightweight bundle footprint, zero licensing hazards.

## ADR-004: Primary Key & Timestamp Strategy
- **Decision:** Standard UUID primary keys with PostgreSQL native `TIMESTAMPTZ` for all temporal attributes.
- **Rationale:** Precludes enumeration attacks on administrative entities and guarantees timezone-invariant auditing.

## ADR-005: Custom Cursor Architecture & Performance
- **Decision:** React Context with decoupled rAF lerp interpolation loop (factor 0.18) and `data-cursor` attribute targeting.
- **Rationale:** Avoids React state re-renders during high-frequency pointer movements. Complete automatic fallback to native cursor on coarse touch pointers and `prefers-reduced-motion`.

## ADR-006: Preloader State & SessionStorage
- **Decision:** Preloader runs once per user session (cached in `sessionStorage`), with clip-path curtain exit (900ms expo) and minimum 900ms duration.
- **Rationale:** Balances the award-tier visual reveal on initial landing without obstructing subsequent page navigations. Instant bypass under reduced motion guarantees zero CLS.

## ADR-007: Phase 2 Completion Entry
- **Date:** 2026-11-06
- **Status:** Approved & Verified
- **Scope:** Completed tokens, atmosphere (Grain, RedGrid), cursor system, Lenis scroll, motion primitives, shell components, preloader, error boundaries, and dev-only styleguide bench.

## ADR-008: Deterministic Bilingual Seed Pack & Triple-Guard Invariant (Charter §27)
- **Date:** 2026-11-07
- **Decision:** Idempotent seed script (`scripts/seed.ts`) with hard runtime triple-guard (refuses `APP_ENV=production`), deterministic upserts keyed by slug/code, SVG placeholder generator (`scripts/media-placeholders.ts`), and bi-script copy standards (Persian digits in Persian summaries).
- **Rationale:** Ensures clean developer onboarding and demonstrability without risking production data loss or AI-generated generic filler copy. Protects Owner-edited records through non-destructive upserts.

## ADR-009: Bilingual Single-URL Architecture, ISR Caching, and Award-Tier Polish
- **Date:** 2026-11-07
- **Decision:**
  1. Single-URL mixed-language routing policy (no `/fa` sub-route, no alternating `hreflang` tags) with `inLanguage: ["en-US", "fa-IR"]` declared in Schema.org JSON-LD and CSS `unicode-bidi: isolate;` isolation for Persian blocks.
  2. Public pages `/` and `/contact` enforce ISR caching via `export const revalidate = 3600;`, coupled with on-demand invalidation via `revalidateTag('content')`.
  3. Media streaming endpoint `/api/media/[key]` provides byte-range 206 responses, ETag validation, and `Cache-Control: public, max-age=31536000, immutable`.
  4. Micro-interactions: dynamic import of `CaseStudyDialog` for low initial JS footprint, scroll progress hairline, active section tracking, card tilt ≤2deg, and button press scales.
- **Rationale:** Delivers award-tier craft and fluid responsiveness while satisfying strict search indexing, caching contracts, and bilingual typographic legibility.

## ADR-010: Security Hardening, Automated Backups, Multi-Stage Containerization, and Final Handover
- **Date:** 2026-11-08
- **Decision:**
  1. Enforced strict Content Security Policy (CSP), HSTS, and nosniff headers in `next.config.ts`, while maintaining iframe compatibility for AI Studio preview.
  2. Hardened upload handling via `verifyMagicBytes()` inspecting true binary headers (PDF, PNG, JPEG, WebP, SVG) to prevent file extension spoofing attacks.
  3. Formulated automated backup (`scripts/backup.sh`) and restore verification (`scripts/restore-test.sh`) routines meeting RPO 24h / RTO <4h contracts with SHA256 integrity checks and 14-day retention.
  4. Multi-stage Dockerfile pinned to `node:22-bookworm-slim` running as non-root user `nextjs:nodejs` (UID 1001) with internal `/api/healthz` healthchecks.
  5. Established Docker Compose orchestration with PostgreSQL 16 volume, one-shot migration runner, and Caddy reverse proxy with automated TLS.
- **Rationale:** Completes the production readiness contract defined in Universal Project Charter §24, §23, and §21 with zero external runtime dependencies and full operational transparency.



