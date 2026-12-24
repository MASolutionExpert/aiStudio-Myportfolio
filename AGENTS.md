# AGENTS.md — Engineering Constitution & Runtime Pack Deployment Rules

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
   - Performance first: no preloader, custom cursor, JavaScript smooth scrolling or animation library. Use CSS.
   - Hydration safety: Never use `<style jsx>`, locale-dependent `toLocaleString()` without explicit `timeZone: 'UTC'`, or SSR-unsafe `window.matchMedia` reads during render. Use `useSafeReducedMotion()` (`src/shared/motion/useSafeReducedMotion.ts`).

2. **Database — SQLite + Prisma ORM ONLY:**
   - Schema single source of truth: `prisma/schema.prisma` (`provider = "sqlite"`).
   - Persistent path: `file:/var/lib/portfolio/data/database/portfolio.sqlite` in production (`file:./data/database/portfolio.sqlite` locally), configured exclusively via `DATABASE_URL`.
   - Runtime PRAGMAs enforced in `src/lib/db.ts`: `journal_mode = WAL`, `foreign_keys = ON`, `busy_timeout = 5000`, `synchronous = NORMAL`.
   - Never add PostgreSQL, MySQL, Drizzle, or secondary database engines.
   - Always create and commit migrations via Prisma Migrate (`npx prisma migrate dev` locally, `prisma migrate deploy` on the production service start). Never use `prisma db push` in production.

3. **Redis — First-Class Cache & Rate-Limiting Infrastructure (Graceful Fallback):**
   - All caching and rate-limiting go through `src/core/cache/index.ts` (`cacheService`).
   - Public CMS reads (`settings`, `projects`, `pages`, `navigation`, `content`) use namespaced keys with TTL and targeted invalidation on CMS mutations.
   - Graceful degradation: when `REDIS_URL` is empty or Redis is offline, `cacheService` MUST transparently fall back to its bounded in-process LRU cache so requests never fail.
   - Redis is **optional infrastructure, never a hard dependency**. When it is used it MUST be reachable over TCP only, MUST require authentication, and MUST NOT be exposed to the public internet. An empty `REDIS_URL` is a supported, fully functional configuration — not a degraded one.

4. **Single-Tier Admin Authentication (`/admin`):**
   - There is NO `/platform` portal or Platform Owner tier. Never reintroduce `/platform` routes or scripts.
   - Initial admin account is bootstrapped once from `ADMIN_BOOTSTRAP_USERNAME`, `ADMIN_BOOTSTRAP_EMAIL`, and `ADMIN_BOOTSTRAP_PASSWORD` ONLY when zero `AdminUser` records exist; existing admins are NEVER overwritten.
   - Passwords use Argon2id (`@node-rs/argon2`). Session tokens are stored as HMAC-SHA256 digests (`AdminSession.tokenHash`) keyed by `SESSION_SECRET`.
   - Never hardcode plaintext passwords, API tokens, or fallback secrets in source code or committed files.

5. **Storage, Media & Video Streaming:**
   - Persistent root configured via `STORAGE_ROOT` (`/var/lib/portfolio/data/storage` in production, `./data/storage` locally) with physical subdirectories: `images/`, `videos/`, `documents/`, `thumbnails/`, `generated/`, `temp/`.
   - All uploads pass size limits (`UPLOAD_MAX_SIZE`), extension/MIME whitelisting, binary magic-byte inspection, SVG script/event-handler sanitization, and path-traversal guards in `src/core/storage/index.ts`.
   - Public media delivery (`app/api/media/[...key]/route.ts`) is strictly stream-based (`fs.createReadStream`), supporting HTTP Range (`206 Partial Content`, `416`), `ETag`/`304`, `Last-Modified`, and `Cache-Control: public, max-age=31536000, immutable`.
   - All media URLs resolve through `src/core/storage/media-url.ts` (`MEDIA_PUBLIC_URL` CDN-ready).

6. **Security Baseline (OWASP ASVS 5.0.0 Level 2-Aligned):**
   - Server-side `requireAdmin()` + `verifyRequestOrigin()` CSRF checks (supporting `X-Forwarded-Host` behind the nginx reverse proxy) on all admin mutations and `/api/admin/*`.
   - Strict Zod validation at every Server Action and API boundary.
   - Security headers (CSP, HSTS, `X-Content-Type-Options: nosniff`, `Referrer-Policy`, `Permissions-Policy`) in `next.config.mjs`, plus `Cache-Control: private, no-store` on `/admin/*` and `/api/admin/*`.
   - All security and CMS mutations persist an immutable `AuditEvent`.

---

## 2. Permanent Server Deployment Contract — Runtime Pack & systemd

Every code change MUST preserve the Docker-free delivery model. The rules below are hard: a
change that breaks one of them is not releasable.

1. **No container runtime on the server.**
   - The production server MUST NOT install, require or talk to Docker, Compose, a container
     registry or any image format. A 512 MB – 1 GB VPS must be able to run the application.
   - The only network dependency of a deployed server is `github.com` (GitHub Releases). No npm
     registry, no mirror, no registry API.

2. **The runtime pack is the only artifact the server downloads.**
   - A release attaches `portfolio-server-<tag>-linux-x64.tar.gz`,
     `portfolio-server-<tag>-linux-arm64.tar.gz` and one `.tar.gz.sha256` manifest per pack.
   - The server MUST verify the SHA-256 manifest BEFORE unpacking and MUST abort on a mismatch.
     A failed verification MUST leave the existing installation untouched.
   - The pack is content-addressed and immutable: the same pack bytes are reused when a
     candidate is promoted to stable. Nothing is rebuilt during a promotion.

3. **The server never builds.**
   - `next build`, `npm ci`, `npm install` and `prisma migrate dev` MUST only run in CI.
   - The server executes exactly two package scripts at runtime, both with the Node runtime
     bundled in the pack: `prisma migrate deploy` and the idempotent seed
     (`scripts/seed.ts`). Nothing else may be executed from the pack's `node_modules`.

4. **The runtime pack layout is a contract.**
   - The unpacked tree MUST contain `VERSION`, `ARCH`, `node/bin/node`, the application tree
     (`app/`, `src/`, `prisma/`, `public/`, `.next/`, production `node_modules/`,
     `scripts/seed.ts`) and `bin/portfolio-start.sh` (migrate → seed → exec next start).
   - `node_modules` in the pack contains **production dependencies only**
     (`npm prune --omit=dev`). Any package imported by `app/`, `src/`, `next.config.mjs` or
     `scripts/seed.ts` MUST be in `dependencies` in `package.json`. TypeScript, ESLint, the
     Tailwind plugins, Vitest, Playwright and `@types/*` stay in `devDependencies` and MUST
     never be imported from runtime code or from the start script.
   - Native modules (`@node-rs/argon2`, the Prisma engines) MUST stay compatible with the
     bundled Node 22 runtime (glibc + OpenSSL) without a compiler on the server.
   - Keep `"postinstall": "prisma generate"` and `"build": "prisma generate && next build"` in
     `package.json`.

5. **The service is a systemd unit running as an unprivileged user.**
   - The unit is `/etc/systemd/system/portfolio.service`, it runs as `User=portfolio`
     (`Group=portfolio`) and starts `/opt/portfolio/current/bin/portfolio-start.sh`.
   - The management command is `/usr/local/bin/portfolio` with the surface `install`, `update`,
     `status`, `logs`, `backup`, `restore`, `doctor`, `uninstall`, `version`. `update` MUST take a
     verified backup first and MUST roll back automatically on failure.
   - The application MUST bind to the loopback interface only (`HOST=127.0.0.1`); nginx is the
     only public entry point.
   - The unit MUST set `Restart=always`, `NoNewPrivileges=true` and MUST restrict the
     writable filesystem to `/var/lib/portfolio` (plus the Next.js cache).

6. **Data, media, backups and secrets live outside the release — and must survive every update.**
   - `/var/lib/portfolio/data/database/portfolio.sqlite`, `/var/lib/portfolio/data/storage/`
     and `/var/lib/portfolio/backups/` are owned by `portfolio` and MUST NOT be touched,
     moved, truncated or recreated by an installation or an update.
   - `/etc/portfolio/portfolio.env` holds the configuration and the secrets (mode 640,
     `root:portfolio`). It MUST NOT be overwritten on a re-run: `SESSION_SECRET` is generated
     once and preserved for the lifetime of the installation.
   - An update only replaces `/opt/portfolio/current` (a symlink into
     `/opt/portfolio/releases/<version>/`). The previous release directory is kept so a
     rollback is a symlink move.
   - The database and the media MUST be part of every backup, and the backup MUST be verified
     (SHA-256) before it is accepted.

7. **The health contract is public, cheap and stable.**
   - Liveness: `GET /api/healthz` → `200 OK`.
   - Readiness: `GET /api/readyz` → `200 OK` (SQLite + persistent storage write probe +
     cache backend).
   - Both MUST stay unauthenticated, MUST NOT be cached, MUST NOT perform slow or external
     calls, and MUST NOT change their response shape. The installer, the updater and
     `portfolio doctor` depend on them.

8. **Every new environment variable is validated and documented.**
   - Every new `process.env.*` variable MUST be validated in `src/core/config/index.ts`
     (Zod schema, with a safe default) and documented in `.env.example`.
   - Never expose a server secret with `NEXT_PUBLIC_`.
   - Production values that point at the filesystem MUST be absolute paths under
     `/var/lib/portfolio`; relative paths are for local development only.

9. **The reverse proxy contract.**
   - The nginx site MUST forward `X-Forwarded-Host`, `X-Forwarded-Proto` and
     `X-Forwarded-For`. The application relies on them for CSRF origin validation and for the
     `Secure` attribute of the session cookie.
   - The site MUST raise `client_max_body_size` to at least `UPLOAD_MAX_SIZE`.
   - HTTPS is mandatory. The plain-HTTP site exists only to serve the ACME challenge and the
     redirect to HTTPS.

10. **The release discipline.**
    - Every push to `main` produces a numbered candidate (`vX.Y.Z-rc.N`) with the runtime
      packs attached to a GitHub prerelease. Promotion to a stable release (`vX.Y.Z`) requires
      an explicit owner approval and reuses the same packs.
    - The server MUST NOT update itself: no timer, no cron job, no auto-update, no release
      channel selection on the server. An update happens only when an operator runs
      `portfolio update`.

11. **Every update takes a verified backup first and rolls back automatically on failure.**
    - The order is: backup → verify → download → verify the SHA-256 → unpack → migrate →
      switch the symlink → restart → health check.
    - If any step fails, the previous symlink is restored, the service is restarted and
      readiness is checked again. A failed update MUST NOT leave a half-migrated database.

12. **Repository cleanliness.**
    - Never leave temporary files, debug scripts, unused `/platform` files, duplicate test
      files, `.env`, local SQLite artifacts or release artifacts tracked in Git.
    - The removed deployment system (container stack, interactive menu, the helper scripts and
      the old multi-file release bundle) MUST NOT be reintroduced. There is exactly one delivery
      model: the runtime pack plus systemd.

---

## 3. Mandatory Pre-Release Verification Workflow

Before completing any task or pushing to GitHub:
1. Run `npm run typecheck` (strict TypeScript, 0 errors).
2. Run `npm run lint` (ESLint, 0 errors).
3. Run `npm run test` (Vitest unit & integration suite, all passing).
4. Run `npm run build` (`prisma generate && next build`, 0 errors without requiring live Redis).
   *(Shorthand: `npm run deploy:verify` runs all four gates in sequence.)*
5. Verify the **shell contract** — every shell script must parse, and the entry points must behave:
   - `bash -n <script>` on every shell script in the repository (`install.sh`, `scripts/*.sh`, the workflow helpers).
   - `bash install.sh --version` — prints the installer version and exits 0.
   - `bash install.sh --help` — prints the usage, lists every flag and exits 0.
   - `bash install.sh selftest` — the offline self-test of the installer (checks, resolutions and the self-contained rules) exits 0.
   - `bash scripts/portfolio.sh --version` — the management command reports its version and exits 0.
6. Verify live probes (`/api/healthz`, `/api/readyz`, `/`, `/admin` redirect) whenever runtime or server code changes.
7. Report exact commands executed and literal observed results — never claim unexecuted checks passed.

---

## 4. Release Model — Feature Branches, Pull Requests, Numbered Candidates, Owner-Gated Stable

1. Do all development on a task-specific feature or repair branch. Never push task changes directly to `main`.
2. Open or update a pull request targeting `main`. Keep it draft while implementation or required checks are incomplete. Do not merge it until the owner has reviewed the report and explicitly approved the merge.
3. Pull requests must pass the complete quality gate on both `linux-x64` and `linux-arm64`, including shell contract checks, Prisma migrations, typecheck, lint, Vitest, production build, live HTTP probes, and Playwright production end-to-end tests. Secret scanning must pass; dependency review must reject high-severity dependency changes.
4. After the owner approves and merges the PR, every successful push to `main` runs the release pipeline, builds runtime packs for both architectures, verifies their SHA-256 manifests and attaches them to a numbered retained GitHub Pre-release. The candidate must identify the exact tested commit.
5. A server never changes automatically. The operator selects the update explicitly: `portfolio update` installs the newest candidate, `portfolio update --release=<tag>` installs one exact release.
6. Only explicit owner approval permits promotion. The maintainer records the approved candidate tag in `.release-approval.json` in a dedicated commit whose exact message is `release-approve-stable`; the approval workflow creates the Stable release and reuses the candidate pack bytes without rebuilding.
7. Keep all older candidates and Stable releases available. Never move Stable on an ordinary main push, and never overwrite an existing release, tag or asset.
8. A downgrade selects an older release, takes a verified backup first and switches the symlink. SQLite/Prisma schema rollback is not automatic; restore a matching backup if the old application cannot use the migrated schema.
9. Updates preserve `/etc/portfolio/portfolio.env`, the secrets, the database, the media, the backups and the host configuration. Verify readiness after every deployment.
10. Never claim a test, a deployment, a backup, a downgrade or a restore succeeded unless its workflow/command completed and the result was inspected.

---

## 5. Agent Working Law

1. Run the available quality gates and report exact outcomes. Do not claim unexecuted tests passed. Report the literal command and its literal output.
2. Keep delivery single-branch and owner-gated: main push => candidate; owner approval => stable release.
3. Do not publish a stable release, promote a candidate, or change the production channel without explicit owner approval.
4. Preserve production data and secrets during installation and update. Never overwrite an existing environment file, session secret or administrator account.
5. **Never delete production data.** No command, script or change may remove, truncate or move `/var/lib/portfolio/data`, `/var/lib/portfolio/backups` or `/etc/portfolio/portfolio.env` without an explicit, confirmed instruction.
6. Take a verified backup before any operation that can change the database or the media, and verify its checksum.
7. Report runtime actions that cannot be executed from the current environment as unverified, and provide only the minimum manual action needed from the owner. State explicitly what could not be checked (a live server, a real certificate, a real DNS record, a real release) instead of implying it was tested.
8. Stay inside the scope you were given. Do not modify, create or delete files outside it. The owner has authorized the repair workflow: work on the existing repair branch, commit and push changes there, and update its pull request. Never merge to main, create a stable release, or change production without separate explicit owner approval.
9. Do not reintroduce the removed deployment system. The delivery model is the runtime pack plus systemd — one artifact, one command, one health contract.
