# Deployment Guide — Coolify, Dokploy & Docker

This repository is engineered for **zero-touch GitHub deployment** on **Coolify** and **Dokploy** (both full **Docker Compose** stack with internal Redis and single-container **Dockerfile** mode).

No manual SSH commands are required on first deploy: container startup automatically fixes mounted volume permissions, drops privileges to non-root `nextjs`, applies Prisma SQLite migrations, seeds initial portfolio content (idempotently), and bootstraps the initial admin account when `ADMIN_BOOTSTRAP_PASSWORD` is provided.

---

## Option A: Full Stack Deployment (`docker-compose.yml` — Recommended)

Runs two services on an isolated internal Docker network:
- `app`: Next.js 15 + SQLite (WAL mode) + persistent media storage (`/data/database`, `/data/storage`)
- `redis`: Redis 7 Alpine (`128MB`, `allkeys-lru`, no persistence, password-protected, **zero public ports**)

### Deploy on Coolify (GitHub → Docker Compose)
1. Create a new **Resource → Public/Private Git Repository** connected to your GitHub repo.
2. Select **Build Pack: Docker Compose** (`docker-compose.yml`).
3. In **Domains**, assign your HTTPS domain (e.g., `https://alborzi.dev`) mapped to service `app` on container port `3000`.
4. In **Environment Variables**, set:
   - `APP_URL=https://alborzi.dev`
   - `SESSION_SECRET=<output of openssl rand -hex 32>`
   - `REDIS_PASSWORD=<strong random password>`
   - `ADMIN_BOOTSTRAP_USERNAME=admin`
   - `ADMIN_BOOTSTRAP_EMAIL=miladalefbusiness@gmail.com`
   - `ADMIN_BOOTSTRAP_PASSWORD=<strong password, min 12 chars>`
   - *(Optional)* `MEDIA_PUBLIC_URL=https://cdn.alborzi.dev`
   - *(Optional)* `HOST_PORT=3000` (or remove host `ports` mapping if Coolify Traefik routes directly to container port `3000`)
5. Click **Deploy**. Coolify automatically builds `Dockerfile`, creates persistent volumes (`portfolio_database` & `portfolio_storage`), waits for Redis health, runs migrations + first-boot seed, and routes HTTPS traffic once `/api/healthz` passes.

### Deploy on Dokploy (GitHub → Compose)
1. Create a **Compose Service** connected to your GitHub repository and branch (`main`).
2. Set **Compose Path** to `./docker-compose.yml`.
3. Add the same **Environment Variables** listed above (`APP_URL`, `SESSION_SECRET`, `REDIS_PASSWORD`, `ADMIN_BOOTSTRAP_USERNAME`, `ADMIN_BOOTSTRAP_EMAIL`, `ADMIN_BOOTSTRAP_PASSWORD`).
4. Under **Domains**, add your domain pointing to service `app`, **Container Port `3000`**, with **HTTPS (Let's Encrypt)** enabled.
5. *(Tip)* If multiple Dokploy services share one server, remove or comment out the `ports:` block in Dokploy's compose override (or set unique `HOST_PORT`) so Traefik routes directly to `expose: ["3000"]`.
6. Click **Deploy**.

---

## Option B: Single-Container Deployment (`Dockerfile` Only)

Both Coolify (**Build Pack: Dockerfile**) and Dokploy (**Application → Build Type: Dockerfile**) can deploy the app as a single container without Redis (`cacheService` automatically uses its bounded in-process LRU cache when `REDIS_URL` is unset):

1. Connect your GitHub repo and select **Build Pack / Build Type: Dockerfile** (Port `3000`).
2. Attach **two persistent mounts** (critical so data survives redeploys):
   - `/data/database` — SQLite database + WAL files
   - `/data/storage` — Uploaded images, videos, thumbnails, and documents
3. Set **Environment Variables**:
   - `APP_URL=https://yourdomain.com`
   - `DATABASE_URL=file:/data/database/portfolio.sqlite`
   - `STORAGE_ROOT=/data/storage`
   - `SESSION_SECRET=<output of openssl rand -hex 32>`
   - `ADMIN_BOOTSTRAP_USERNAME=admin`
   - `ADMIN_BOOTSTRAP_EMAIL=miladalefbusiness@gmail.com`
   - `ADMIN_BOOTSTRAP_PASSWORD=<strong password, min 12 chars>`
   - *(Optional)* `REDIS_URL=redis://:password@your-redis-host:6379`
   - *(Optional)* `MEDIA_PUBLIC_URL=https://cdn.yourdomain.com`
4. Configure **Healthcheck Path**: `/api/healthz` (Port `3000`).
5. Click **Deploy**.

---

## Environment Variables Reference

| Variable | Required | Default | Description |
| :--- | :--- | :--- | :--- |
| `APP_URL` | Yes | `http://localhost:3000` | Public HTTPS origin (used for SEO metadata, sitemap, CSRF origin check, secure cookies) |
| `DATABASE_URL` | Yes | `file:/data/database/portfolio.sqlite` | SQLite file URI inside persistent volume |
| `STORAGE_ROOT` | Yes | `/data/storage` | Persistent directory for uploaded media assets |
| `SESSION_SECRET` | Yes | *(ephemeral if unset)* | 32+ char random secret for HMAC session digests (`openssl rand -hex 32`) |
| `REDIS_PASSWORD` | Compose only | — | Password shared between `app` and internal `redis` in `docker-compose.yml` |
| `REDIS_URL` | Optional | *(empty → LRU fallback)* | Redis connection URI (auto-wired in `docker-compose.yml`) |
| `AUTO_SEED` | Optional | `true` | Runs idempotent `scripts/seed.ts` on boot (never overwrites existing CMS data or admins) |
| `ADMIN_BOOTSTRAP_USERNAME` | First boot | `admin` | Initial admin username (used only when zero admins exist) |
| `ADMIN_BOOTSTRAP_EMAIL` | First boot | `miladalefbusiness@gmail.com` | Initial admin email (used only when zero admins exist) |
| `ADMIN_BOOTSTRAP_PASSWORD` | First boot | — | Initial admin password (min 12 chars; ignored once an admin exists) |
| `MEDIA_PUBLIC_URL` | Optional | — | CDN origin prefix for `/api/media/*` delivery |
| `CACHE_TTL` | Optional | `300` | Default cache TTL in seconds |
| `UPLOAD_MAX_SIZE` | Optional | `26214400` | Max upload size in bytes (25 MB default) |
| `HOST_PORT` | Local Compose | `3000` | Host port mapped to container port `3000` in `docker-compose.yml` |

---

## Health Checks & Post-Deploy Verification

- **Liveness Probe:** `GET /api/healthz` → `200 OK` (`{"status":"ok"}`)
- **Readiness Probe:** `GET /api/readyz` → `200 OK` (`{"status":"ready","checks":{"liveness":"ok","database":"ok","storage":"ok","cache":"redis|memory-fallback"}}`)
- **Admin Portal:** Visit `https://yourdomain.com/admin/login` and sign in with your `ADMIN_BOOTSTRAP_*` credentials, then rotate credentials anytime under **Security & Audit**.

---

## Backups & Restore Verification

Run inside the container (or via a Coolify/Dokploy scheduled task):
```sh
./scripts/backup.sh        # WAL-safe SQLite snapshot + media archive + SHA-256
./scripts/restore-test.sh  # Verifies checksum + SQLite PRAGMA integrity_check
```
