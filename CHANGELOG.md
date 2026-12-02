# Changelog

All notable changes to this project will be documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.4.3] — 2026-12-02
### Changed
- Release v0.4.3 promoted after staging QA verification.

## [0.4.2] — 2026-11-30 — Fix `seed.ts` Event-Loop Hang with Live Redis & Full Compose Smoke Tests
### Fixed
- **Root-Cause Fix for Entrypoint Hanging After `[seed] Completed successfully` (`scripts/seed.ts` + `src/core/cache/index.ts`):** When Redis is running via `docker-compose.yml`, importing `src/core/auth` in `scripts/seed.ts` initializes `cacheService` and opens a live `ioredis` TCP connection (`Redis cache connected`). Previously `seed.ts` only called `prisma.$disconnect()` without closing `cacheService`'s Redis socket, leaving an active handle in the Node.js event loop so `tsx scripts/seed.ts` never exited and `docker-entrypoint.sh` never reached `exec next start` (causing `/api/readyz` to time out after 120s). Added `cacheService.disconnect()` (`quit()` + timeout fallback `disconnect(false)`), wired `shutdown()` in `scripts/seed.ts` to disconnect both Prisma and Redis before exiting (`process.exit(0)` / `1`), and added explicit `-u 1001:1001` on `docker compose exec` seed/migration commands in `scripts/ubuntu.sh`.
- **Full `docker-compose.yml` (App + Redis) Smoke Test Across CI, Pre-Release & Stable Release:** Added `image: ${PORTFOLIO_IMAGE:-portfolio-app:local}` on `app` in `docker-compose.yml` and upgraded `.github/workflows/ci.yml`, `.github/workflows/prerelease.yml`, and `.github/workflows/release.yml` to boot the full Compose stack with live Redis, verify `/api/readyz` (`"status":"ready"` + `"cache":"redis"`) and `GET /` (`200 OK`), and verify `timeout 15 docker compose exec -T -u 1001:1001 app ./node_modules/.bin/tsx scripts/seed.ts` exits cleanly.

## [0.4.1] — 2026-11-30 — Fix Production Container Boot (`next.config.mjs` + `setpriv` HOME)
### Fixed
- **Root-Cause Fix for `/api/readyz` Startup Failure in Docker (`next.config.ts` -> `next.config.mjs`):** `Dockerfile` runs `npm prune --omit=dev`, which removes `typescript`. `next start` previously attempted to transpile `next.config.ts` at container boot and install `typescript` as non-root `nextjs`, causing container startup failure and `/api/readyz` timeouts. Converted configuration to native ESM `next.config.mjs` so Next.js boots immediately with zero runtime `typescript` dependency.
- **Hardened `scripts/docker-entrypoint.sh` & `Dockerfile` Startup:** Exported `HOME=/home/nextjs` and `USER=nextjs` prior to `setpriv` privilege drop, invoked `./node_modules/.bin/prisma` and `./node_modules/.bin/tsx` directly without `npx`, regenerated Prisma client cleanly after `npm prune --omit=dev`, and switched container `CMD` to direct `./node_modules/.bin/next start`.
- **Enhanced `portfolio-deploy` Failure Diagnostics & CI Boot Smoke Test:** `wait_for_local_readyz()` now logs `docker compose ps`, raw `/api/readyz` response, and container logs into `/var/log/portfolio-deploy.log` if readiness fails; `.github/workflows/ci.yml` and `.github/workflows/prerelease.yml` now actually boot the built Docker image and verify `/api/readyz` (`200 OK`) and `GET /` (`200 OK`).

## [0.4.0] — 2026-11-30 — Hardened Ubuntu Server Deployment & Complete Coolify Removal
### Removed
- **Removed All Coolify Support & Documentation:** Removed Coolify deployment instructions from `README.md` and `AGENTS.md`, removed `COOLIFY_*` deploy webhook steps from `.github/workflows/prerelease.yml` and `.github/workflows/release.yml`, removed Coolify `SERVICE_URL_APP*` / `SERVICE_FQDN_APP` env vars from `docker-compose.yml` and `next.config.ts`, and removed Traefik `expose: ["3000"]`.

### Fixed & Hardened (`scripts/ubuntu.sh` / `portfolio-deploy`)
- **Non-Root `sudo` Logging Bug:** Fixed `run_logged()` and `build_and_start_stack()` failing on root-owned `/var/log/portfolio-deploy.log` when invoked via a non-root `sudo` user (now pipes through `run_as_root tee -a` cleanly).
- **Fresh VPS `apt` & Port 80 Conflicts:** Added `-o DPkg::Lock::Timeout=60` to `run_apt_get` to avoid unattended-upgrades lock failures, and added automatic detection/cleanup of conflicting `apache2` listeners on ports `80/443` before Nginx startup.
- **Private Repo Clone & Branch Switch Reliability:** Added non-empty directory guard before `git clone`, prepending/per-repo `core.sshCommand` pinning for SSH Deploy Keys when `~/.ssh/config` already defines `Host github.com`, and `FETCH_HEAD` support in `update_portfolio()` for reliable branch switching (`main <-> develop`).
- **Nginx, SSL Reconfigure & `.env` Sync:** Wired `DOMAIN`, `AUTO_SEED`, `CACHE_TTL`, `UPLOAD_MAX_SIZE`, and `MEDIA_PUBLIC_URL` in `docker-compose.yml` + `next.config.ts`; preserved `www.` SAN domains in Network Menu Certbot renewals; synced `HOST_PORT` / `www.` changes cleanly on SSL reconfigures; and removed stale Nginx site configs when changing domains in Settings Editor.

## [0.3.1] — 2026-11-30 — Zero-APT Dockerfile & Clean Coolify Environment Variables
### Fixed
- **Eliminated `apt-get` Completely from `Dockerfile`:** Switched base image to `node:22-bookworm` (with `libssl3`, `ca-certificates`, `openssl`, and `setpriv` pre-installed), replaced `gosu` with built-in `setpriv` in `scripts/docker-entrypoint.sh`, and added a Prisma `VACUUM INTO` snapshot fallback in `scripts/backup.sh`. Builds now require **zero** Debian APT network requests during Coolify or Ubuntu container builds.
- **Clean Minimal Coolify Environment Variables:** Removed all pre-filled admin credentials (`ADMIN_BOOTSTRAP_USERNAME`, `ADMIN_BOOTSTRAP_EMAIL`, `ADMIN_BOOTSTRAP_PASSWORD`) and fixed container internals from `docker-compose.yml` and `.env.example`. Importing into Coolify now exposes only the minimal required secrets (`SESSION_SECRET`, `REDIS_PASSWORD`) while initial admin setup happens securely in the `/admin/login` first-run UI (or transiently in `scripts/ubuntu.sh`).

## [0.3.0] — 2026-11-29 — Interactive `portfolio-deploy` Console & Private Repo Automation
### Added
- **Interactive Cherry Deploy Console (`scripts/ubuntu.sh` / `portfolio-deploy`):** Replaced plain CLI flow with a Songbird-inspired interactive menu automatically installed globally to `/usr/local/bin/portfolio-deploy`, featuring guided Install, Private GitHub Update, Service Restart, Settings Editor (`.env`), Database & Backup/Restore menu, Mirrors/Network/SSL menu, Live Logs viewer, System Health & Port Binding audit, and Safe Uninstall.
- **Private Repository Clone & Credential Assistant:** Supports one-time SSH Deploy Key generation/verification as well as Fine-Grained PAT HTTPS cloning and owner-safe updates (`run_git`).
- **Zero-Hang VPS Hardening:** Added IPv4-enforced host APT flags with timeouts/retries, automatic `APT_MIRROR` detection, `DOCKER_BUILD_NETWORK=host`, and low-RAM (`<2.4 GB`) 2 GB swapfile safeguard.
- **Updated `README.md`:** Step-by-step Private Repo setup guides for both Ubuntu (`portfolio-deploy`) and Coolify (`docker-compose.yml` + Traefik).

## [0.2.2] — 2026-11-29 — Docker apt-get IPv4/Mirror Resilience & Private Repo Deployment
### Fixed
- **Eliminated `apt-get` Hangs During Docker Builds (`Dockerfile`):** Removed redundant `apt-get` runs from `deps` and `builder` stages, replaced `curl` healthcheck with native Node `fetch()`, enforced `Acquire::ForceIPv4=true` with short timeouts + retries, and added `DOCKER_BUILD_NETWORK=host` + automatic `APT_MIRROR` detection in `scripts/ubuntu.sh`.
- **Private GitHub Repository Support:** Updated `scripts/ubuntu.sh` to execute Git operations as the repository owner (`runuser`) so SSH Deploy Keys work cleanly under `sudo`, and updated `README.md` with step-by-step Private Repo setup guides for Ubuntu (SSH Deploy Key / Fine-Grained PAT) and Coolify (GitHub App / Deploy Key).

## [0.2.1] — 2026-11-29 — Domain HTTPS, Nginx + Certbot & Coolify Traefik Auto-Routing
### Changed
- **Zero Public `:3000` Exposure:** Bound container host port strictly to `127.0.0.1:${HOST_PORT:-3000}:3000` in `docker-compose.yml` so port `3000` is never exposed on public interfaces.
- **Automated Ubuntu Nginx + Let's Encrypt SSL (`scripts/ubuntu.sh`):** Installer now prompts for your custom domain, installs `nginx` and `certbot`, configures reverse-proxy headers + `32MB` uploads + unbuffered Range streaming, opens ports `80/443`, and issues HTTPS SSL certificates automatically.
- **Coolify Traefik Auto-Routing:** Wired `${SERVICE_URL_APP_3000}` and `SERVICE_FQDN_APP` across `docker-compose.yml` and `next.config.ts` so setting a domain in Coolify UI configures Traefik TLS and Server Action origins automatically.

## [0.2.0] — Unified Portfolio CMS, Network Channels & Single Docker DevOps
### Added
- **Admin CMS Network Channels Editor:** Full CRUD management for social/contact channels with official brand vector icons (`github`, `linkedin`, `telegram`, `whatsapp`, `email`, `x`, `instagram`, `youtube`, `website`), plus footer cleanup removing the legacy static `DIRECT INQUIRIES` column.
- **Reliable JSON Admin Auth Endpoints:** Dedicated `/api/admin/auth/login`, `/setup`, and `/logout` routes for clean client auth handling under reverse proxies and iframes.
- **Unified Single Docker Architecture & `scripts/ubuntu.sh`:** Single `docker-compose.yml` compatible identically with Ubuntu Server (`sudo bash scripts/ubuntu.sh` / `update`) and Coolify GUI deployments.
- **CI/CD Pipelines:** Automated `ci.yml`, `prerelease.yml` (`develop`), and `release.yml` (`main`) workflows with GHCR container tagging and Coolify webhook support.
### Removed
- Consolidated redundant documentation and scripts into a lean, lightweight repository layout.

## [0.1.0] — Initial Stable Production Baseline (`main`)
### Added
- Full-stack Next.js 15 App Router portfolio and headless CMS with Cherry Red design tokens (`#B3264A`).
- SQLite WAL persistence via Prisma ORM, Redis caching with bounded LRU fallback, and Argon2id single-tier `/admin` authentication with immutable audit events.
- Modern Full-Stack Tech Stack section (`simple-icons` official vector logos) with full Admin CRUD and dynamic `/#projects`, `/#stack`, `/#solutions`, `/#experience`, `/#impact`, and `/contact` navigation.
- Streamed HTTP Range (`206`/`416`) media delivery, WAL-safe SQLite backup & restore verification scripts, multi-stage `Dockerfile`, and Coolify/Dokploy `docker-compose.yml`.
- Automated GitHub Actions CI/CD (`ci.yml`, `prerelease.yml`, `release.yml`) and comprehensive local, Docker, and Coolify documentation.
