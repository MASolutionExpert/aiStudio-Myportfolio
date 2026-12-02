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

## 2. Permanent Ubuntu Server Docker & Private GitHub Deployment Contract

Every code change MUST preserve **zero-touch deployment** on Ubuntu Server via `scripts/ubuntu.sh` (`portfolio-deploy`) and `docker-compose.yml`:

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
   - `registry-1.docker.io` answers `403 Forbidden` from restricted networks/regions; this is a refusal, **not** a rate limit, so logins, mirrors and retry/backoff loops cannot fix it.
   - `docker-compose.yml` MUST resolve every image from GHCR (`PORTFOLIO_IMAGE`, `REDIS_IMAGE`) and the `Dockerfile` base image MUST come from `ARG NODE_IMAGE`. Never reintroduce bare `redis:*`, `node:*`, or `alpine` references in compose, the installer, or backup scripts. A CI check in `.github/workflows/_quality.yml` fails the build if `docker compose config` prints a Docker Hub image.
   - CI owns image creation: `prerelease.yml` mirrors upstream `redis`/`node` into GHCR (`vendor-base-images`), builds and pushes the app image, and smoke-boots the stack with `up -d --no-build`. The server MUST pull, not build (`MODE=registry` is the default; `MODE=build` remains for air-gapped hosts).
   - The installer MUST NOT delete or overwrite operator host config (`/etc/docker/daemon.json`) — mirror config is opt-in via `REGISTRY_MIRROR_URL` and merged key-by-key.
   - `scripts/ubuntu.sh` is the single source of truth for the `portfolio-deploy` command: `/usr/local/bin/portfolio-deploy` is a launcher that `exec`s the repository copy, so a repo-side change is live on the next invocation. Never copy the script body to `/usr/local/bin` again (that is what caused installed-version drift). Keep `bash -n scripts/ubuntu.sh`, `portfolio-deploy --version`, and `--help` green, and prefer `portfolio-deploy doctor` (read-only) before any install/update step.
   - Git/GHCR credentials MUST reach the host in memory only (`GIT_ASKPASS` helper, `docker login --password-stdin`, `$ENV_FILE` at `0600`) and MUST NOT be embedded in remote URLs, `.git/config`, the process list, or committed files.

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
## 4. Mandatory Release Lifecycle — Owner's Model (Snapshot `develop` → Pre-Release `main` → Stable `main`)

There is **no staging environment**: the only real test target is the owner's Ubuntu server, and the README bootstrap always downloads `…/raw/main/scripts/ubuntu.sh`. Therefore the build under test MUST live on `main` as a **pre-release**. Follow this exact lifecycle:

1. **`develop` = fast snapshot branch (safety net for sandbox work).**
   - Push every completed unit of work to `develop` immediately (it is the durable copy of the session's changes), ideally via a PR so history is reviewable, but direct pushes are permitted when the owner asks for a snapshot quickly.
   - `ci.yml` gates `develop`. It publishes **nothing** (no releases, no `:stable`/`:latest`).
2. **When the task is finished, cut a PRE-RELEASE from `main`.**
   - Merge/promote `develop` into **`main`**. Pushing to `main` triggers `prerelease.yml`, which runs the shared quality gate (`_quality.yml`), mirrors upstream images into GHCR, builds & pushes the app image (`:prerelease`, `:vX.Y.Z-pre.<run>`, `:sha-<commit>`), smoke-boots the stack with `up -d --no-build`, and creates a GitHub **Pre-Release** (`prerelease: true`).
   - Untested-ness is acceptable **only** because it is a pre-release: never label a `main` pre-release build "stable", and never tag it `vX.Y.Z`.
3. **Owner tests on the production server using the README install/update commands**, then reports the result.
4. **Stable `main` release ONLY after explicit owner approval.**
   - When (and only when) the owner says the pre-release is good (e.g. "تست شد" / "publish stable"), publish the aggregation of all changes: make sure `package.json` holds the target SemVer `X.Y.Z`, push the clean tag `vX.Y.Z` on `main` (or run `release.yml` with the approval checkbox). `release.yml` verifies the gate, promotes `:stable` / `:latest` in GHCR, and creates the **Stable GitHub Release**.
   - `release.yml` refuses: pre-release-suffixed tags, tags not on `main`, a commit that has no pre-release tag, and a manual dispatch without the owner-approval checkbox.
5. **CI/CD Workflow Integrity:**
   - Never weaken, bypass, or delete required checks in `.github/workflows/ci.yml`, `.github/workflows/prerelease.yml`, or `.github/workflows/release.yml`; the quality gate lives in exactly one place, `.github/workflows/_quality.yml`, and all three call it.
   - Never interpolate untrusted GitHub event inputs directly inside `run:` shell commands; always pass inputs through `env:` variables.
   - Only `release.yml` may move `:stable` / `:latest`. A pre-release may move `:prerelease` only.

---

## 5. Agent Working Law — Cloud Sandbox Limits & Release Gate (PERMANENT)

This law governs automated AI coding agents working in a limited cloud sandbox:

1. **Sandbox limits are real:** the agent sandbox has no real database, no Docker daemon, no systemd, and no ability to install packages. Agents MUST NOT install anything unless the owner explicitly asks. Run ONLY the verification gates that can actually run with the existing `node_modules` (`npm run typecheck`, `npm run lint`, `npm run test`, `npm run build`) and SKIP — explicitly reporting as skipped — anything the sandbox cannot run (live app probes, Docker builds, DB migrations). Never insist on running what the sandbox cannot run.
2. **Commit each completed operation promptly to `develop`:** every finished, self-contained unit of work MUST be committed and pushed to **`develop`** as soon as its runnable gates pass — the sandbox is ephemeral, so `develop` is the only durable copy.
3. **Cut the pre-release on `main` when the task is complete (Section 4.2).** Agents may promote `develop` → `main` for a QA pre-release, but MUST NOT create stable tags (`vX.Y.Z`) or move `:stable`/`:latest` — that requires the owner's explicit post-testing approval.
4. **Stable release on `main` ONLY after owner approval:** wait for the owner to test the pre-release on the real server and explicitly confirm (e.g. "tested" / "تست شده" / "نسخه پایدار را منتشر کن"). Only then, the SemVer bump, clean tag, and stable GitHub Release.
5. **Honest reporting:** always report exactly which commands were executed and their literal results, and which checks were skipped because the sandbox cannot run them. Never claim an unexecuted check passed.
