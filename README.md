# Mohammadreza Alborzi — Portfolio & Lightweight CMS

Production-ready full-stack personal portfolio and lightweight headless CMS engineered with **Next.js 15 App Router**, **SQLite + Prisma ORM (WAL mode)**, **Redis caching (with automatic LRU fallback)**, **Cherry Red design tokens**, **streamed HTTP Range media delivery**, and **automated GitHub Actions CI/CD (GHCR + Pre-Release Staging + Stable Main Releases)**.

---

## Core Architecture

| Layer | Technology & Standards |
| :--- | :--- |
| **Framework** | Next.js 15 (App Router, React 19, strict TypeScript) |
| **Visual System** | Dark Ink (`#050505` / `#0A0A0A`) + Bone (`#EDEAE6`) + **Cherry Red** (`#B3264A`, `#8F1D3A`, `#D85A78`, `#F8E9ED`) |
| **Database** | **SQLite** via **Prisma ORM** (`prisma/schema.prisma`, Prisma Migrate, WAL mode, `foreign_keys=ON`, `busy_timeout=5000`, `synchronous=NORMAL`) |
| **Caching & Rate Limiting** | **Redis 7** (`ioredis`) via `src/core/cache/index.ts` with transparent in-process LRU fallback when Redis is unset or offline |
| **Authentication** | Single-tier `/admin` auth using **Argon2id** (`@node-rs/argon2`), HMAC-SHA256 hashed sessions, proxy-aware `HttpOnly`/`SameSite=Lax`/`Secure` cookies, CSRF Origin checks, brute-force lockout, and immutable audit logs |
| **Media & Video Delivery** | Persistent `StorageService` (`/data/storage/{images,videos,documents,thumbnails,generated,temp}`), magic-byte + SVG sanitization, stream-only `/api/media/[...key]` with HTTP Range (`206`/`416`), `ETag`/`304`, and `MEDIA_PUBLIC_URL` CDN resolver |
| **Deployment & CI/CD** | Multi-stage `Dockerfile`, Coolify/Dokploy-ready `docker-compose.yml`, and GitHub Actions (`ci.yml`, `prerelease.yml`, `release.yml`) |

---

## 1. Local Development Setup

**Prerequisites:** Node.js `22.x` LTS and `npm` `10+`.

```bash
# 1. Clone the repository
git clone https://github.com/MASolutionExpert/aiStudio-Myportfolio.git
cd aiStudio-Myportfolio

# 2. Configure local environment variables
cp .env.example .env
```

Edit `.env` for local development (for local `/admin/login` testing, set a 12+ char `ADMIN_BOOTSTRAP_PASSWORD` and random `SESSION_SECRET`):
```env
NODE_ENV=development
APP_URL=http://localhost:3000
DATABASE_URL=file:./data/database/portfolio.sqlite
STORAGE_ROOT=./data/storage
AUTO_SEED=true
SESSION_SECRET=local-dev-session-secret-change-in-prod-32chars
ADMIN_BOOTSTRAP_USERNAME=admin
ADMIN_BOOTSTRAP_EMAIL=miladalefbusiness@gmail.com
ADMIN_BOOTSTRAP_PASSWORD=YourLocalDevPassword123!
```

```bash
# 3. Install dependencies (automatically runs `prisma generate` via postinstall)
npm ci

# 4. Apply SQLite migrations & seed initial portfolio + admin account
npm run db:deploy
npm run seed

# 5. Start the development server at http://localhost:3000
npm run dev
```

### Local Quality & Pre-Commit Checks

| Command | Purpose |
| :--- | :--- |
| `npm run typecheck` | Strict TypeScript verification (`tsc --noEmit`) |
| `npm run lint` | ESLint static analysis |
| `npm run test` | Vitest unit & integration test suite |
| `npm run check` | Runs `typecheck` + `lint` + `test` |
| `npm run build` | Generates Prisma Client and compiles Next.js production bundle |
| `npm run deploy:verify` | Complete release gate (`typecheck` + `lint` + `test` + `build`) |
| `npm run test:e2e` | Playwright end-to-end suite |

---

## 2. Server Deployment with Docker & Docker Compose

No manual SSH migrations or seeding are required in Docker. On every container boot, `scripts/docker-entrypoint.sh` automatically initializes persistent directories, fixes mounted volume permissions, drops privileges to non-root `nextjs`, applies pending Prisma SQLite migrations (`prisma migrate deploy`), executes idempotent first-boot seeding (`AUTO_SEED=true`), and starts Next.js on port `3000`.

**Prerequisites on Linux VPS:** Docker Engine `24+` and Docker Compose v2 (`docker compose version`).

### Step 1 — Clone and configure `.env`
```bash
git clone https://github.com/MASolutionExpert/aiStudio-Myportfolio.git
cd aiStudio-Myportfolio
cp .env.example .env
```

Generate strong secrets (`openssl rand -hex 32`) and update `.env`:
```env
NODE_ENV=production
APP_URL=https://yourdomain.com
HOST_PORT=3000

# Required cryptographic & Redis secrets (generate via: openssl rand -hex 32)
SESSION_SECRET=paste_64_char_random_hex_here
REDIS_PASSWORD=paste_strong_random_redis_password_here

# Initial Admin Account (used ONLY once on first boot when zero admins exist)
ADMIN_BOOTSTRAP_USERNAME=admin
ADMIN_BOOTSTRAP_EMAIL=miladalefbusiness@gmail.com
ADMIN_BOOTSTRAP_PASSWORD=YourStrongProductionPassword123!

# Safe idempotent first-boot seeding (never overwrites existing CMS edits or admin accounts)
AUTO_SEED=true
```

### Step 2 — Build & start containers
```bash
docker compose up -d --build
```
This launches two services on a private isolated Docker network:
- **`app`** — Next.js 15 + SQLite WAL + persistent storage (`portfolio_database` → `/data/database`, `portfolio_storage` → `/data/storage`)
- **`redis`** — Internal-only Redis 7 cache (`128MB`, `allkeys-lru`, persistence disabled, password-protected, **zero public ports**)

### Step 3 — Verify deployment health
```bash
docker compose ps
curl -s http://127.0.0.1:3000/api/healthz
curl -s http://127.0.0.1:3000/api/readyz
```
Expected `/api/readyz` response:
```json
{"status":"ready","checks":{"liveness":"ok","database":"ok","storage":"ok","cache":"redis"}}
```

### Maintenance, Updates & WAL Backups
```bash
# Live container logs
docker compose logs -f app

# Zero-data-loss upgrade from GitHub (volumes remain intact)
git pull origin main
docker compose up -d --build

# Run a WAL-safe SQLite snapshot + media archive backup
docker compose exec app ./scripts/backup.sh

# Verify backup SHA-256 checksum & SQLite integrity_check
docker compose exec app ./scripts/restore-test.sh
```

*(Pre-built container images are also published automatically to GitHub Container Registry at `ghcr.io/masolutionexpert/aistudio-myportfolio:latest` for stable releases and `:prerelease` for staging.)*

---

## 3. Server Deployment with Coolify (GitHub Direct)

You can deploy on Coolify using **Option A (Docker Compose — Recommended, includes internal Redis)** or **Option B (Single-Container Dockerfile — Lightweight, automatic in-memory LRU cache)**.

### Option A — Coolify with Docker Compose (Recommended)
1. In Coolify, open your Project → **+ New Resource** → **Private Repository (GitHub App / Deploy Key)** and select `MASolutionExpert/aiStudio-Myportfolio`.
2. **Branch Strategy:**
   - **Production Resource:** point to **`main`** (stable releases only).
   - **Staging / QA Resource:** create a second resource pointing to **`develop`** (pre-releases).
3. **Build Pack:** Select **Docker Compose** (Compose file: `/docker-compose.yml`).
4. **Domain & HTTPS:** Under the **`app`** service, set your domain (e.g., `https://yourdomain.com:3000` or `https://yourdomain.com` with Container Port `3000`). Coolify Traefik issues Let's Encrypt SSL automatically.
   > **Port Note:** If host port `3000` is already in use on your VPS, set `HOST_PORT` to a free port (or remove the `ports:` mapping in Coolify's compose editor so Traefik routes directly to `expose: 3000`).
5. **Environment Variables:**

   | Variable | Example / Requirement | Notes |
   | :--- | :--- | :--- |
   | `APP_URL` | `https://yourdomain.com` | Must match your live HTTPS URL |
   | `SESSION_SECRET` | *(32+ random hex chars)* | Run `openssl rand -hex 32` |
   | `REDIS_PASSWORD` | *(strong random password)* | Shared automatically by `app` & `redis` |
   | `ADMIN_BOOTSTRAP_USERNAME` | `admin` | Initial `/admin` username |
   | `ADMIN_BOOTSTRAP_EMAIL` | `miladalefbusiness@gmail.com` | Initial admin email |
   | `ADMIN_BOOTSTRAP_PASSWORD` | *(min 12 chars)* | Used once when DB has 0 admins |
   | `AUTO_SEED` | `true` | Idempotent initial content seed |
   | `MEDIA_PUBLIC_URL` | *(optional)* | Set only if serving media via CDN |

6. **Persistent Volumes:** Coolify automatically preserves `portfolio_database` (`/data/database`) and `portfolio_storage` (`/data/storage`) declared in `docker-compose.yml`.
7. Click **Deploy** and verify `https://yourdomain.com/api/readyz` returns `{"status":"ready",...}`.

### Option B — Coolify Single-Container (`Dockerfile` Only, No Redis Required)
1. Select **Build Pack: Dockerfile** (`Port: 3000`).
2. Under **Storages / Persistent Volumes**, attach **two** volume mounts (mandatory):
   - `/data/database`
   - `/data/storage`
3. Set Environment Variables:
   - `APP_URL=https://yourdomain.com`
   - `DATABASE_URL=file:/data/database/portfolio.sqlite`
   - `STORAGE_ROOT=/data/storage`
   - `SESSION_SECRET=<openssl rand -hex 32>`
   - `ADMIN_BOOTSTRAP_USERNAME=admin`
   - `ADMIN_BOOTSTRAP_EMAIL=miladalefbusiness@gmail.com`
   - `ADMIN_BOOTSTRAP_PASSWORD=<min 12 chars>`
   - `AUTO_SEED=true`
   - *(Leave `REDIS_URL` empty — `cacheService` automatically uses its bounded in-memory LRU fallback.)*
4. Enable **Healthcheck** on path `/api/healthz` (Port `3000`) and click **Deploy**.

*(Deploying on **Dokploy** uses the identical steps via **Compose Service** with `./docker-compose.yml` or **Application → Dockerfile** with `/data/database` and `/data/storage` mounts. See `docs/deployment.md`.)*

---

## 4. GitHub Actions CI/CD, Versioning & Release Lifecycle

Every change follows a strict **Pre-Release → Owner QA Approval → Stable `main` Release** DevOps workflow:

```text
feature/* or fix/* ──(PR + CI)──▶ develop ──(Auto Pre-Release vX.Y.Z-pre.N)──▶ Owner QA Approval ──▶ main (Stable vX.Y.Z)
```

| Workflow | Trigger | Actions Executed |
| :--- | :--- | :--- |
| `.github/workflows/ci.yml` | PRs to `develop`/`main` & pushes to `feature/**`, `fix/**`, `chore/**` | Shell syntax check (`sh -n`), Prisma SQLite migration check, `typecheck`, `lint`, `test`, `next build` (zero live services), `Dockerfile` build verification |
| `.github/workflows/prerelease.yml` | Push/merge to **`develop`** (or manual dispatch) | Full CI gate → builds & pushes GHCR image (`:vX.Y.Z-pre.<run>` & `:prerelease`) → publishes **GitHub Pre-Release** (`prerelease: true`) → optional Coolify Staging webhook + `/api/readyz` probe |
| `.github/workflows/release.yml` | Approved merge into **`main`** (or manual dispatch on `main`) | Main-branch guard + full CI gate → builds & pushes immutable GHCR images (`:vX.Y.Z`, `:latest`, `:sha-<commit>`) → publishes **Stable GitHub Release** (`Latest`) → optional Coolify Production webhook + `/api/readyz` probe |

See **`docs/ci-cd.md`** for GitHub secrets (`COOLIFY_STAGING_WEBHOOK_URL`, `COOLIFY_PROD_WEBHOOK_URL`, `COOLIFY_API_TOKEN`, `STAGING_APP_URL`, `PROD_APP_URL`) and release promotion steps.

---

## Routes

### Public Portal
- `/` — Portfolio showcase (Hero, Modern Tech Stack Marquee with official vector logos, Featured Case Studies, Capabilities Bento, Experience Timeline, Philosophy Film, Metrics & Testimonials, Final CTA)
- `/contact` — Validated, honeypot-protected, rate-limited consultation pipeline (`CR-YYYY-NNNN`) + FAQ accordion
- `/[slug]` — Dynamic CMS pages published from `/admin` (e.g., `/about`)
- `/api/media/[...key]` — Stream-based media & video endpoint with HTTP Range (`206`/`416`), `ETag`, `Last-Modified`, and immutable CDN headers
- `/api/healthz` & `/api/readyz` — Liveness and readiness probes

### Admin CMS (`/admin`)
- `/admin/login` — Rate-limited Argon2id sign-in portal (username or email)
- `/admin` — Complete CMS workspace (Overview, Homepage & Settings, Portfolio Projects, Tech Stack Manager, CMS Pages, Navigation Manager, Media Library, Consultation Inquiries, and Security & Audit Trail)

---

## Documentation Index

- **`AGENTS.md`** — Permanent engineering constitution, Backend-First rule, Coolify/Dokploy rules, and CI/CD governance
- `docs/ci-cd.md` — GitHub Actions CI/CD pipeline, GHCR images, Coolify webhooks, and release promotion guide
- `docs/deployment.md` — Coolify, Dokploy & Docker deployment guide
- `docs/architecture.md` — System topology, caching strategy, and module boundaries
- `docs/database.md` — SQLite WAL configuration, Prisma schema, and backups
- `docs/security.md` — OWASP ASVS 5.0.0 controls, auth, CSRF, uploads, and headers
- `docs/media-guide.md` — Persistent storage layout, streaming Range delivery, and CDN config
- `docs/performance.md` — Caching headers, Redis TTL policy, and motion budgets
- `docs/testing.md` — Unit, integration, and E2E testing instructions
- `docs/runbook.md` — Operational procedures and incident recovery
- `docs/decisions.md` — Architecture Decision Records (ADRs)
