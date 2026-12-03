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
   - `registry-1.docker.io` answers `403 Forbidden` from restricted networks/regions. That is a refusal, **not** a rate limit: logins, `registry-mirrors` and retry/backoff loops cannot fix it. Never build a deployment path around that assumption again.
   - `docker-compose.yml` MUST resolve every image from GHCR (`PORTFOLIO_IMAGE`, `REDIS_IMAGE`) and the `Dockerfile` base image MUST come from `ARG NODE_IMAGE`. The quality gate fails if `docker compose config` prints a Docker Hub image.
   - GHCR packages for this repository are **private**, so authentication is mandatory. `scripts/lib/credentials.sh` owns that: exactly one token, requested with hidden input, verified twice (repository read + ghcr.io pull credential), then stored in `/etc/portfolio/credentials` (`root:root`, mode `0600`) — **outside** the repository so no git operation can copy it into an image or working tree. It must never be echoed, logged, passed as `docker login` argv, or embedded in a git remote URL; `redact()` in `scripts/lib/common.sh` filters token-shaped strings out of every log line.
   - Deployment order in `resolve_images()`: login → pull app image → pull redis from GHCR → else `public.ecr.aws` → only then Docker Hub. If no image is obtainable, build locally with `NODE_IMAGE`. Failures are classified (`unauthorized` / `TLS timeout` / `403` / `manifest unknown`) and unreachable hosts are remembered for the rest of the run so no step waits on a timeout twice.
   - **Never decide a deploy path from a curl probe.** GHCR has been observed answering `404` for valid private manifests on some requests; the registry API check in `doctor` is advisory only, real `docker pull` is authoritative.
   - `scripts/ubuntu.sh` is the single source of truth for `portfolio-deploy`: the global command is a launcher that `exec`s the repository copy. Never install a copy of the script body into `/usr/local/bin`.

7. **Installer Structure (v0.5.0 rewrite — keep this shape):**
   - `scripts/ubuntu.sh` — entry point: constants, `set -euo pipefail`, sourcing, argument parsing. No business logic.
   - `scripts/lib/common.sh` — colors, `redact`, logging, `require_root`, host state file.
   - `scripts/lib/credentials.sh` — the token lifecycle (ask/validate/store/persist/forget).
   - `scripts/lib/image.sh` — docker/compose discovery and repair, authenticated pulls, classified failures.
   - `scripts/lib/deploy.sh` — config, image plan, compose start, readiness, git self-update, summary.
   - `scripts/lib/infra.sh` — apt packages, swap, UFW, Nginx, TLS, backups.
   - `scripts/lib/actions.sh` — what each menu item does (install, update, status, logs, db, net, token, rollback, containers, edit, uninstall).
   - `scripts/lib/menu.sh` — the ANSI console (numbers + arrow keys, no `dialog`/`whiptail` dependency).
   - `scripts/lib/doctor.sh` — read-only diagnostics; changes nothing.
   - `scripts/lib/selftest.sh` — offline logic checks (redaction, config round-trip, image plan strings, registry-state memory, menu arithmetic, JSON tolerance). `bash scripts/ubuntu.sh selftest` must pass without root, docker, network or a database, and CI gates on it.
   - Documentation commands are linted by `scripts/check-readme.sh` (README + generated release notes).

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
## 4. Release Model — One Branch (`main`), One Script, One Image Tag (PERMANENT)

The owner runs exactly one production server and does the testing there. There is no
staging box, no `develop`/`qa` channel and no release ceremony:

1. **`main` is the only branch.** Do not create feature branches for delivery, do not add
   release channels, do not delete `main`, and do not reintroduce a second long-lived branch.
2. **Push to `main` when a unit of work is complete** (after the Section 3 gates pass).
   `.github/workflows/ci.yml` is the only pipeline: quality gate -> mirror `redis`/`node`
   into GHCR -> build & push `ghcr.io/<owner>/<repo>:latest` (+ `:vX.Y.Z`, `:sha-<commit>`)
   -> boot the pushed image with Compose and assert `/api/readyz` -> publish a rolling
   GitHub Release for the `package.json` version.
3. **`:latest` always means "the tip of main".** Nothing else may move it. Never publish
   an image from a branch that is not `main`.
4. **Server deployment is one command, with zero manual prerequisite steps** (README "Ubuntu
   Server Deployment"): `scripts/ubuntu.sh` must clone/login/pull/build/configure/nginx/ssl
   without asking the operator to pre-create tokens, edit `.env`, or run `docker login` by
   hand. If the prebuilt image cannot be authenticated or pulled, the script falls back to
   building it locally; if that also fails it self-heals once and only then aborts with
   `portfolio-deploy doctor` output.
5. **Versioning:** bump `package.json` (and the `portfolio-deploy-version` marker when the
   installer changed) in the same commit as the change. CI derives the release tag from it.
6. **Never weaken, bypass or duplicate the gates.** The quality gate exists once, in
   `.github/workflows/_quality.yml`, and is called by CI; GitHub event values reach `run:`
   only through `env:`.

## 5. Agent Working Law — Cloud Sandbox Limits & Release Gate (PERMANENT)

This law governs automated AI coding agents working in a limited cloud sandbox:

1. **Sandbox limits are real:** the agent sandbox has no real database, no Docker daemon, no systemd, and no ability to install packages. Agents MUST NOT install anything unless the owner explicitly asks. Run ONLY the verification gates that can actually run with the existing `node_modules` (`npm run typecheck`, `npm run lint`, `npm run test`, `npm run build`) and SKIP — explicitly reporting as skipped — anything the sandbox cannot run (live app probes, Docker builds, DB migrations). Never insist on running what the sandbox cannot run.
2. **Commit and push each completed unit of work to `main` promptly (Section 4.2):** the sandbox is ephemeral, so `main` is the only durable copy. Do not park work on side branches, and do not create a `develop`/`qa` branch again — that model was rejected by the owner.
3. **The server is the QA environment:** the owner installs `main` with the README one-liner and reports the result. If a bug is confirmed, fix it on `main` and push; CI republishes `:latest` in one pipeline run. Never introduce pre-releases, candidate branches, `:stable`/`:prerelease` tags or extra channels to "protect" production.
4. **Never claim a deployment works without evidence:** report the exact commands run, their literal output, and everything skipped because the sandbox cannot execute it (Docker daemon, network, systemd).
5. **Honest reporting:** always report exactly which commands were executed and their literal results, and which checks were skipped because the sandbox cannot run them. Never claim an unexecuted check passed.
