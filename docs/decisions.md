# Architecture Decision Records (ADRs)

## ADR-001: SQLite (WAL Mode) + Prisma ORM as Single Database Engine
- **Decision:** Use SQLite exclusively via Prisma ORM with `WAL`, `foreign_keys=ON`, `busy_timeout=5000`, `synchronous=NORMAL` persisted at `/data/database/portfolio.sqlite`.
- **Rationale:** Zero external database operational overhead on single-node Coolify deployments, sub-millisecond local reads, atomic WAL-safe backups, and clean Prisma Migrate version history.

## ADR-002: Internal Redis CacheService with Automatic LRU Fallback
- **Decision:** Run an internal-only 128MB `allkeys-lru` Redis container (`--save "" --appendonly no`) behind `src/core/cache/index.ts`, with transparent fallback to an in-process LRU cache when Redis is offline.
- **Rationale:** Accelerates public CMS reads and rate-limiting counters while ensuring Redis unavailability never degrades site availability.

## ADR-003: Single-Tier Admin Auth (`/admin`)
- **Decision:** Consolidate administration into `/admin` using Argon2id, HMAC-hashed session tokens, env-driven first-boot bootstrap (`ADMIN_BOOTSTRAP_*`), and CSRF Origin checks; remove legacy `/platform` tier.
- **Rationale:** Eliminates unnecessary complexity and attack surface for a single-owner portfolio CMS while meeting OWASP ASVS 5.0.0 Level 2 controls.

## ADR-004: Cherry Color System Tokenization
- **Decision:** Centralize Cherry Red (`#B3264A`, `#8F1D3A`, `#D85A78`, `#F8E9ED`) in `app/globals.css` while preserving all existing Ink/Bone surfaces, typography, and layout compositions.
- **Rationale:** Delivers the requested Cherry brand identity cleanly with zero visual layout drift.
