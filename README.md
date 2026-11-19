# Mohammadreza Alborzi — Portfolio & Lightweight CMS

Production-ready full-stack personal portfolio and lightweight headless CMS engineered with **Next.js 15 App Router**, **SQLite + Prisma ORM (WAL mode)**, **Redis caching**, **Cherry Red design tokens**, **streamed HTTP Range media delivery**, and **Coolify-ready Docker deployment**.

---

## Core Architecture

| Layer | Technology & Standards |
| :--- | :--- |
| **Framework** | Next.js 15 (App Router, React 19, TypeScript strict mode) |
| **Visual System** | Preserved dark Ink (`#050505` / `#0A0A0A`) + Bone (`#EDEAE6`) + **Cherry Red** (`#B3264A`, `#8F1D3A`, `#D85A78`, `#F8E9ED`) |
| **Database** | **SQLite** via **Prisma ORM** (`prisma/schema.prisma`, Prisma Migrate, WAL mode, `foreign_keys=ON`, `busy_timeout=5000`, `synchronous=NORMAL`) |
| **Caching & Rate Limiting** | **Redis 7** (`ioredis`) via `src/core/cache/index.ts` with automatic in-process LRU fallback |
| **Authentication** | Single-tier `/admin` auth using **Argon2id** (`@node-rs/argon2`), HMAC-SHA256 hashed sessions, `HttpOnly`/`SameSite=Lax`/`Secure` cookies, CSRF Origin verification, brute-force lockout, and audit logs |
| **Media & Video Delivery** | Provider-independent `StorageService` (`/data/storage/{images,videos,documents,thumbnails,generated,temp}`), binary magic-byte + SVG XSS validation, stream-only `/api/media/[...key]` with HTTP Range (`206`/`416`), `ETag`/`304`, and `MEDIA_PUBLIC_URL` CDN resolver |
| **Deployment** | Multi-stage non-root `Dockerfile` + Coolify-ready `docker-compose.yml` (`app` + internal-only `redis`) |

---

## Routes

### Public Portal
- `/` — Full portfolio showcase (Hero, Tech Stack Marquee, Featured Case Studies with modal dialogs, Capabilities Bento, Experience Timeline, Philosophy Film, Metrics & Testimonials, Final CTA). Section visibility and order are managed in `/admin`.
- `/contact` — Validated, honeypot-protected, Redis/cache rate-limited consultation pipeline (`CR-YYYY-NNNN`) + FAQ accordion.
- `/[slug]` — Dynamic CMS pages published from `/admin` (e.g., `/about`).
- `/api/media/[...key]` — Stream-based media & video endpoint with HTTP Range (`206`/`416`), `ETag`, `Last-Modified`, and immutable CDN headers.
- `/api/healthz` & `/api/readyz` — Liveness and readiness probes (SQLite WAL, storage write probe, cache status).

### Admin CMS (`/admin`)
- `/admin/login` — Rate-limited Argon2id sign-in portal (username or email).
- `/admin` — Full lightweight CMS workspace:
  - **Overview:** Content counts, storage usage, SQLite WAL & Redis status, cache flush control.
  - **Homepage & Settings:** Hero headlines, subcopy, CTA, portrait, video/poster, contact info, SEO defaults, footer note, and section visibility/order.
  - **Portfolio Projects:** Full CRUD, featured toggle, publishing workflow (`DRAFT` / `PUBLISHED` / `ARCHIVED`), tags, stack, links, cover/video keys.
  - **CMS Pages:** Full CRUD for custom `/[slug]` pages with SEO metadata and Persian companion content.
  - **Navigation Manager:** Manage Header & Footer links, ordering, and external flags.
  - **Media Library:** Upload images/videos/PDFs with magic-byte verification, search/filter, preview, copy key, orphan detection, and deletion.
  - **Consultation Inquiries:** Manage incoming leads (`NEW` → `READ` → `REPLIED` → `CLOSED`).
  - **Security & Audit:** Rotate username/email/password, revoke all active sessions, and inspect immutable security audit logs.

---

## Local Development Quick Start

1. **Copy environment variables:**
   ```bash
   cp .env.example .env
   ```
   Edit `.env` and set a strong `ADMIN_BOOTSTRAP_PASSWORD` (min 12 chars) and `SESSION_SECRET` (`openssl rand -hex 32`).

2. **Install dependencies:**
   ```bash
   npm install
   ```

3. **Run Prisma SQLite migrations & generate client:**
   ```bash
   npm run db:migrate
   npm run db:generate
   ```

4. **Seed initial portfolio data (and bootstrap initial admin from `.env` if none exists):**
   ```bash
   npm run seed
   ```

5. **Start the development server on port 3000:**
   ```bash
   npm run dev
   ```

---

## Production Deployment (Coolify / Docker)

1. Configure environment variables in Coolify using `.env.example` as reference:
   - `APP_URL` (e.g., `https://yourdomain.com`)
   - `DATABASE_URL=file:/data/database/portfolio.sqlite`
   - `STORAGE_ROOT=/data/storage`
   - `REDIS_PASSWORD` (strong random secret)
   - `SESSION_SECRET` (`openssl rand -hex 32`)
   - `ADMIN_BOOTSTRAP_USERNAME`, `ADMIN_BOOTSTRAP_EMAIL`, `ADMIN_BOOTSTRAP_PASSWORD` (used only on first boot when zero admins exist)
   - `MEDIA_PUBLIC_URL` (optional CDN origin, e.g., `https://cdn.yourdomain.com`)
2. Deploy via `docker-compose.yml`. Persistent volumes automatically mount `/data/database` and `/data/storage`.
3. Container startup runs `scripts/docker-entrypoint.sh`, which ensures storage directories exist and runs `npx prisma migrate deploy` once before starting Next.js.

---

## Backup & Restore Verification

```bash
# Create WAL-safe SQLite snapshot + media archive + SHA-256 checksum
./scripts/backup.sh

# Verify checksum, unpack into temp sandbox, and run PRAGMA integrity_check
./scripts/restore-test.sh
```

---

## Quality & Testing Scripts

| Command | Purpose |
| :--- | :--- |
| `npm run typecheck` | Strict TypeScript verification (`tsc --noEmit`) |
| `npm run lint` | ESLint static analysis |
| `npm run test` | Vitest unit & integration test suite |
| `npm run test:e2e` | Playwright end-to-end browser & API suite |
| `npm run check` | Full gate (`typecheck` + `lint` + `test`) |
| `npm run build` | Production Next.js build |

---

## Documentation Index

- `docs/architecture.md` — System topology, caching strategy, and module boundaries
- `docs/database.md` — SQLite WAL configuration, Prisma schema, and backup/restore strategy
- `docs/security.md` — OWASP ASVS 5.0.0 controls, auth, CSRF, upload validation, and headers
- `docs/deployment.md` — Coolify + Docker Compose deployment and CDN setup
- `docs/media-guide.md` — Persistent media layout, streaming Range delivery, and CDN URL resolution
- `docs/performance.md` — Caching headers, Redis TTL policy, and GPU motion budgets
- `docs/testing.md` — Unit, integration, security, and E2E testing instructions
- `docs/runbook.md` — Operational procedures, incident response, and cache/DB recovery
- `docs/decisions.md` — Architecture Decision Records (ADRs)
