# System Architecture (V2)

## Topology

```
[ Browser / CDN (Cloudflare / Bunny) ]
                 │ HTTPS
                 ▼
       [ Coolify Proxy / TLS ]
                 │
                 ▼
┌────────────────────────────────────────┐
│  app container (Next.js 15 / Node 22)  │
│  ├── Public Routes: /, /contact, /[slug]
│  ├── Admin CMS: /admin, /admin/login   │
│  ├── Media Streamer: /api/media/[...key]
│  ├── Admin Media API: /api/admin/media │
│  └── Health: /api/healthz, /api/readyz │
└───────┬────────────────────────┬───────┘
        │                        │
        ▼ (Persistent Volumes)   ▼ (Internal Docker Network)
┌──────────────────────┐  ┌─────────────────────────────┐
│ /data/database       │  │ redis:7-alpine              │
│   portfolio.sqlite   │  │ maxmemory 128mb allkeys-lru │
│ /data/storage        │  │ NO persistence, NO pub port │
│   images/ videos/    │  └─────────────────────────────┘
│   documents/ temp/   │
└──────────────────────┘
```

## Module Boundaries

- `src/core/config/` — Zod-validated environment configuration & SQLite path normalization.
- `src/lib/db.ts` — PrismaClient singleton, SQLite WAL PRAGMA initialization, transaction helper (`withTransaction`), health probe.
- `src/core/cache/` — `CacheService` backed by `ioredis` with automatic bounded LRU fallback, namespaced keys, TTLs, invalidation, and rate-limit counters.
- `src/core/auth/` — Argon2id hashing, first-boot env admin bootstrapping, HMAC-hashed `AdminSession` tokens, brute-force lockout, credential rotation.
- `src/core/security/` — CSRF Origin validation, HMAC digests, safe URL & slug validators.
- `src/core/storage/` — Provider-independent `StorageProvider`, `LocalStorageDriver`, magic-byte + SVG XSS validator, and `MediaUrlService`.
- `src/modules/` — Domain repositories & UI modules (`settings`, `projects`, `pages`, `navigation`, `content`, `contact`).
