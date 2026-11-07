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
