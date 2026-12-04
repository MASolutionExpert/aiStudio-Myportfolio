# AGENTS.md — Engineering Constitution & Ubuntu Server Deployment Rules

This repository implements the **Mohammadreza Alborzi Portfolio & Lightweight CMS**. Every contributor and automated AI coding agent working in this repository MUST treat these rules as permanent, non-negotiable engineering invariants.

---

## 1. Non-Negotiable Architecture Invariants

0. **Backend-First, Real Persistence & Zero-Fake Rule (MANDATORY):**
   - For EVERY requested feature, change, or fix, you MUST design and build the **real backend logic, database schema/migrations (`prisma/schema.prisma`), repository/service layer, Zod validation, cache invalidation, and OWASP security controls FIRST** — and ONLY THEN wire the frontend UI to that real backend.
   - **Zero Fake, Mocked, or Decorative-Only Features:** Never ship placeholder buttons, dead/mismatched navigation links, client-only fake state for persisted features, hardcoded mock responses, or UI shells without working backend persistence.
   - Every mutation MUST enforce server-side authentication (`requireAdmin()` where applicable), CSRF origin verification (`verifyRequestOrigin()`), strict Zod input validation, parameterized Prisma queries, rate limiting where appropriate, and immutable `AuditEvent` logging.

1. **Preserve the Public Frontend Design:**
   - Do NOT redesign, simplify, or strip the visual hierarchy, typography, spacing, layout proportions, or interactive components of `/` and `/contact`.
   - Maintain the **Cherry Color System** centralized in `app/globals.css`:
     - Primary Cherry: `#B3264A`
     - Cherry Dark: `#8F1D3A`
     - Cherry Accent: `#D85A78`
     - Cherry Light: `#F8E9ED`
     - Deep Cherry Tint: `#290913`
   - Hydration safety: Never use `<style jsx>`, locale-dependent `toLocaleString()` without explicit `timeZone: 'UTC'`, or SSR-unsafe `window.matchMedia` reads during render. Use `useSafeReducedMotion()` (`src/shared/motion/useSafeReducedMotion.ts`).

2. **Database — SQLite + Prisma ORM ONLY:**
   - Schema single source of truth: `prisma/schema.prisma` (`provider = "sqlite"`).
   - Persistent path: `file:/data/database/portfolio.sqlite` in production (`file:./data/database/portfolio.sqlite` locally), configured exclusively via `DATABASE_URL`.
   - Runtime PRAGMAs enforced in `src/lib/db.ts`: `journal_mode = WAL`, `foreign_keys = ON`, `busy_timeout = 5000`, `synchronous = NORMAL`.
   - Never add PostgreSQL, MySQL, Drizzle, or secondary database engines.
   - Always create and commit migrations via Prisma Migrate (`npx prisma migrate dev` locally, `npx prisma migrate deploy` automatically on container boot). Never use `prisma db push` in production.

3. **Redis — First-Class Cache & Rate-Limiting Infrastructure (Graceful Fallback):**
   - All caching and rate-limiting go through `src/core/cache/index.ts` (`cacheService`).
   - Public CMS reads (`settings`, `projects`, `pages`, `navigation`, `content`) use namespaced keys with TTL and targeted invalidation on CMS mutations.
   - Graceful degradation: when `REDIS_URL` is empty or Redis is offline, `cacheService` MUST transparently fall back to its bounded in-process LRU cache so requests never fail.
   - In `docker-compose.yml`, Redis runs as an internal-only service (`128mb`, `allkeys-lru`, persistence disabled, no published port, password-protected).

4. **Single-Tier Admin Authentication (`/admin`):**
   - There is NO `/platform` portal or Platform Owner tier. Never reintroduce `/platform` routes or scripts.
   - Initial admin account is bootstrapped once from `ADMIN_BOOTSTRAP_USERNAME`, `ADMIN_BOOTSTRAP_EMAIL`, and `ADMIN_BOOTSTRAP_PASSWORD` ONLY when zero `AdminUser` records exist; existing admins are NEVER overwritten.
   - Passwords use Argon2id (`@node-rs/argon2`). Session tokens are stored as HMAC-SHA256 digests (`AdminSession.tokenHash`) keyed by `SESSION_SECRET`.
   - Never hardcode plaintext passwords, API tokens, or fallback secrets in source code or committed files.

5. **Storage, Media & Video Streaming:**
   - Persistent root configured via `STORAGE_ROOT` (`/data/storage` in Docker, `./data/storage` locally) with physical subdirectories: `images/`, `videos/`, `documents/`, `thumbnails/`, `generated/`, `temp/`.
   - All uploads pass size limits (`UPLOAD_MAX_SIZE`), extension/MIME whitelisting, binary magic-byte inspection, SVG script/event-handler sanitization, and path-traversal guards in `src/core/storage/index.ts`.
   - Public media delivery (`app/api/media/[...key]/route.ts`) is strictly stream-based (`fs.createReadStream`), supporting HTTP Range (`206 Partial Content`, `416`), `ETag`/`304`, `Last-Modified`, and `Cache-Control: public, max-age=31536000, immutable`.
   - All media URLs resolve through `src/core/storage/media-url.ts` (`MEDIA_PUBLIC_URL` CDN-ready).

6. **Security Baseline (OWASP ASVS 5.0.0 Level 2-Aligned):**
   - Server-side `requireAdmin()` + `verifyRequestOrigin()` CSRF checks (supporting `X-Forwarded-Host` behind host Nginx reverse proxy) on all admin mutations and `/api/admin/*`.
   - Strict Zod validation at every Server Action and API boundary.
   - Security headers (CSP, HSTS, `X-Content-Type-Options: nosniff`, `Referrer-Policy`, `Permissions-Policy`) in `next.config.mjs`, plus `Cache-Control: private, no-store` on `/admin/*` and `/api/admin/*`.
   - All security and CMS mutations persist an immutable `AuditEvent`.

---

## 2. Permanent Ubuntu Server Docker & GitHub Deployment Contract

Every code change MUST preserve **zero-touch deployment** on Ubuntu Server via `scripts/install.sh` and `docker-compose.yml`:

1. **Zero Live Services Required at Build Time (`npm run build`):**
   - `Dockerfile` runs `npx prisma generate && npm run build` with `DATABASE_URL="file:/tmp/build-placeholder.sqlite"` and NO running Redis or SQLite file.
   - Every Server Component, `generateMetadata()`, `sitemap.ts`, and repository function MUST gracefully handle an uninitialized/empty database during static analysis or build without crashing.

2. **Strict Dependency Hygiene (`package.json`):**
   - **Runtime `dependencies` ONLY**: packages required at runtime OR during container startup (`next`, `react`, `react-dom`, `prisma`, `@prisma/client`, `tsx`, `@node-rs/argon2`, `ioredis`, `zod`, `motion`, `lenis`, `lucide-react`, UI utilities). Because `Dockerfile` executes `npm prune --omit=dev` before copying `node_modules` into the runtime stage, ANY package imported by `app/`, `src/`, `next.config.mjs`, or `scripts/seed.ts` MUST be in `dependencies`.
   - **Build/test-only `devDependencies`**: TypeScript, ESLint, Tailwind build plugins, Vitest, Playwright, and `@types/*`. Never import `devDependencies` from runtime code or startup scripts.
   - Native modules (such as `@node-rs/argon2` and Prisma engines) MUST remain compatible with `node:22-bookworm` (glibc + OpenSSL) without requiring `apt-get` inside `Dockerfile`.
   - Keep `"postinstall": "prisma generate"` and `"build": "prisma generate && next build"` in `package.json`.

3. **Container Startup & Volume Permissions (`Dockerfile` + `scripts/docker-entrypoint.sh`):**
   - `.dockerignore` MUST exclude `node_modules`, `.next`, `.git`, `data`, `backups`, `uploads`, `.env*` (except `!.env.example`), `*.sqlite*`, and test artifacts.
   - Fresh Docker volumes mounted at `/data/database` and `/data/storage` start owned by `root`. `scripts/docker-entrypoint.sh` MUST create subdirectories, `chown -R nextjs:nodejs` on the data directories, and drop privileges via built-in `setpriv` BEFORE executing migrations, seeding, or Next.js.
   - On every container boot (as non-root `nextjs`), the entrypoint runs:
     1. `npx --no-install prisma migrate deploy`
     2. `npx --no-install tsx scripts/seed.ts` (when `AUTO_SEED=true`; MUST remain 100% idempotent and NEVER overwrite existing CMS records or admin accounts)
     3. `exec "$@"` (`npm run start`, listening on `0.0.0.0:3000`)

4. **Environment Variable & Reverse Proxy Contract:**
   - Every new `process.env.*` variable MUST be validated in `src/core/config/index.ts`, documented in `.env.example`, and wired into `docker-compose.yml`.
   - Never expose server secrets with `NEXT_PUBLIC_`.
   - Reverse proxy headers (`X-Forwarded-Host`, `X-Forwarded-Proto`, `X-Forwarded-For`) from host Nginx MUST always be respected for CSRF origin validation and `Secure` cookie attributes.
   - Health endpoints MUST remain unauthenticated and lightweight:
     - Liveness: `GET /api/healthz` → `200 OK`
     - Readiness: `GET /api/readyz` → `200 OK` (checks SQLite WAL + persistent storage write probe + cache backend)

5. **Repository Cleanliness:**
   - Never leave temporary files, debug scripts, unused `/platform` files, duplicate test files, `.env`, or local SQLite artifacts tracked in Git.

6. **Registry Policy — Zero Docker Hub Dependency at Deploy Time (MANDATORY):**
   - `registry-1.docker.io` answers `403 Forbidden` from restricted networks/regions. That is a refusal, **not** a rate limit: logins, `registry-mirrors` and retry/backoff loops cannot fix it. Never build a deployment path around that assumption again.
   - `docker-compose.yml` MUST resolve every image from GHCR (`PORTFOLIO_IMAGE`, `REDIS_IMAGE`) and the `Dockerfile` base image MUST come from `ARG NODE_IMAGE`. The quality gate fails if `docker compose config` prints a Docker Hub image.
   - Deployment order: CI builds an immutable SHA-tagged app image and publishes a pre-release for each main commit. A stable tag is created only after owner approval and promotes that exact image; no server-side build is required.
   - `scripts/install.sh install --channel prerelease|stable` selects the release channel. The server pulls immutable images from GHCR; no build occurs on the server.

7. **Installer (`scripts/install.sh`):** a single-file, zero-dependency installer that ships inside the clone, together with `deploy/nginx/portfolio.conf.template`. Commands: install, list [all|prerelease|stable], update [--version TAG], status, logs, doctor, backup, rollback, selftest, --version and --help. Install supports --channel prerelease|stable, --version TAG, --domain, --email, --no-tls and --port. No unsupported --build, --yes or uninstall options. No ANSI menus, no `/dev/fd/9`, no `scripts/ubuntu.sh` or `scripts/lib/*`, no `portfolio-deploy` launcher, no state files outside the repo.

---

## 3. Mandatory Pre-Release Verification Workflow

Before completing any task or pushing to GitHub:
1. Run `npm run typecheck` (strict TypeScript, 0 errors).
2. Run `npm run lint` (ESLint, 0 errors).
3. Run `npm run test` (Vitest unit & integration suite, all passing).
4. Run `npm run build` (`prisma generate && next build`, 0 errors without requiring live Redis).
   *(Shorthand: `npm run deploy:verify` runs all four gates in sequence.)*
5. Verify live probes (`/api/healthz`, `/api/readyz`, `/`, `/admin` redirect) whenever runtime or server code changes.
6. Report exact commands executed and literal observed results—never claim unexecuted checks passed.

---
## 4. Release Model — Single Branch, Owner-Gated Stable Promotion

1. `main` is the only branch used for delivery. Do not create a develop/staging branch.
2. Every push to `main` must pass the quality gate, build an immutable GHCR image tagged `sha-<12-char-commit>`, and publish a GitHub pre-release named `pre-<short-sha>`.
3. A pre-release is for the owner's test environment only. Never publish `:latest` or move the stable tag on a main push.
4. Only after explicit owner approval may a stable version tag such as `v0.6.0` be created on the exact tested commit.
5. The stable workflow promotes the existing SHA image to version, `:stable` and `:latest` tags without rebuilding it.
6. Test installs/updates resolve only GitHub pre-releases, including exact older tags. Production installs/updates resolve only stable GitHub releases.
7. Installer updates preserve `.env`, secrets, SQLite database, media, backups and custom host configuration. Back up before migration/update and verify readiness afterwards.
8. Image rollback alone is not a database rollback. For incompatible migrations, restore the matching pre-update database and media backup.
9. Never claim a test, deployment, backup or rollback succeeded unless the corresponding command/workflow completed and its result was inspected.

## 5. Agent Working Law

1. Run the available quality gates and report exact outcomes. Do not claim unexecuted tests passed.
2. Keep delivery single-branch and owner-gated: main push => pre-release; owner approval => stable tag.
3. Do not publish a stable release, move the stable image tag, or change production channel without explicit owner approval.
4. Preserve production data and secrets during installation and update. Never overwrite an existing `.env` or administrator account.
5. Report runtime actions that cannot be executed from the current cloud environment as unverified, and provide only the minimum manual action needed from the owner.
