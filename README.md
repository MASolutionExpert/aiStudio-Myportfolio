# Mohammadreza Alborzi — Portfolio & Lightweight CMS

Full-stack portfolio and lightweight CMS powered by **Next.js 15 App Router**, **SQLite + Prisma ORM (WAL)**, and **Redis caching (with automatic in-memory LRU fallback)** — packaged into **one unified Docker architecture (`Dockerfile` + `docker-compose.yml`)** for both **Ubuntu Server** and **Coolify**.

---

## Deployment Architecture (Single Unified Stack)

Both deployment methods run the **exact same `docker-compose.yml`** (`app` + internal password-protected `redis` + persistent `portfolio_database` and `portfolio_storage` volumes). Coolify is simply a graphical runner around that same Docker Compose stack.

- **Method 1 — Ubuntu Server (CLI):** 3 commands using `scripts/ubuntu.sh`
- **Method 2 — Coolify (GUI):** Paste GitHub link → set Environment Variables → Deploy

---

## Method 1: Deploy on Ubuntu Server (Docker CLI)

Works on any fresh Ubuntu `22.04` / `24.04` VPS. `scripts/ubuntu.sh` automatically installs Docker Engine + Compose v2 (if missing), configures `.env`, builds & starts containers, runs Prisma migrations + initial seed, and verifies `/api/readyz`.

### A. Quick Guided Install (3 Commands)
```bash
git clone https://github.com/MASolutionExpert/aiStudio-Myportfolio.git
cd aiStudio-Myportfolio
sudo bash scripts/ubuntu.sh
```

During setup you will be asked 5 quick values (press **Enter** for defaults):
1. **Public Site URL (`APP_URL`)** — e.g. `https://yourdomain.com` or `http://SERVER_IP:3000`
2. **Host Port (`HOST_PORT`)** — default `3000`
3. **Admin Username** — default `admin`
4. **Admin Email** — default `miladalefbusiness@gmail.com`
5. **Initial Admin Password** — *(Optional: press Enter to skip and set your password safely in the `/admin/login` web UI)*

`SESSION_SECRET` and `REDIS_PASSWORD` are auto-generated with `openssl rand -hex`.

### B. Manual `.env` Setup (Without Terminal Prompts)
If you prefer entering variables directly in a file instead of answering prompts:

1. **Exact `.env` location:** `./.env` inside the cloned folder (e.g. `/root/aiStudio-Myportfolio/.env`).
2. Copy and edit `.env`:
   ```bash
   git clone https://github.com/MASolutionExpert/aiStudio-Myportfolio.git
   cd aiStudio-Myportfolio
   cp .env.example .env
   nano .env
   ```
3. Set `NODE_ENV=production`, `APP_URL`, `HOST_PORT`, `ADMIN_BOOTSTRAP_USERNAME`, `ADMIN_BOOTSTRAP_EMAIL` (leave `SESSION_SECRET` / `REDIS_PASSWORD` blank to auto-generate, or fill your own `openssl rand -hex 32` values).
4. Start non-interactively:
   ```bash
   sudo bash scripts/ubuntu.sh --non-interactive
   ```

### Verify & Optional HTTPS (Caddy)
```bash
curl -s http://127.0.0.1:3000/api/readyz
```
Expected: `{"status":"ready","checks":{"liveness":"ok","database":"ok","storage":"ok","cache":"redis"}}`.

To serve HTTPS on a custom domain (`80`/`443` → `127.0.0.1:3000`):
```bash
sudo apt-get install -y caddy
# Put inside /etc/caddy/Caddyfile:
# yourdomain.com {
#   reverse_proxy 127.0.0.1:3000
# }
sudo systemctl reload caddy
```

### How to Update on Ubuntu Server
After pushing new commits to GitHub, run **one command** inside the project folder:
```bash
cd aiStudio-Myportfolio
sudo bash scripts/ubuntu.sh update
```
*(Or `sudo bash scripts/ubuntu.sh update --branch develop` to pull staging.)*

This automatically backs up SQLite + media (`./scripts/backup.sh`), pulls latest commits (`git pull --ff-only`), rebuilds containers while keeping `.env` and persistent volumes untouched, and verifies `/api/readyz`.

---

## Method 2: Deploy on Coolify (GitHub + Docker Compose)

Because Coolify runs Docker Compose directly, you use the **exact same `docker-compose.yml`** with zero extra setup files.

### Step 1 — Connect Repository
1. Coolify → **Projects** → **+ New Resource** → **Public Repository** *(or Private via GitHub App)*.
2. Paste repository URL: `https://github.com/MASolutionExpert/aiStudio-Myportfolio`
3. Set **Build Pack** to **`Docker Compose`** (Compose file: `/docker-compose.yml`).
4. Select branch: **`main`** (Production) or **`develop`** (Staging).

### Step 2 — Enter Environment Variables in Coolify (Before Clicking Deploy)
Open your resource's **Environment Variables** tab in Coolify and add:

| Variable | Value to Enter | Required |
| :--- | :--- | :--- |
| `APP_URL` | `https://yourdomain.com` *(exact HTTPS domain you assign)* | **Yes** |
| `SESSION_SECRET` | 64-char hex (`openssl rand -hex 32`) | **Yes** |
| `REDIS_PASSWORD` | 48-char hex (`openssl rand -hex 24`) | **Yes** |
| `ADMIN_BOOTSTRAP_USERNAME` | `admin` | **Yes** |
| `ADMIN_BOOTSTRAP_EMAIL` | `miladalefbusiness@gmail.com` | **Yes** |
| `ADMIN_BOOTSTRAP_PASSWORD` | 12+ char password *(or leave empty to claim on `/admin/login`)* | Optional |
| `HOST_PORT` | `3000` *(change only if another host service already uses `3000`)* | Optional |
| `AUTO_SEED` | `true` | Recommended |
| `MEDIA_PUBLIC_URL` | Empty *(unless serving media from a CDN)* | Optional |

### Step 3 — Assign Domain & Deploy
1. Under **Services → `app` → Domains**, set `https://yourdomain.com:3000` (Coolify's Traefik proxy issues Let's Encrypt SSL and routes cleanly to port `3000`).
2. Persistent volumes (`portfolio_database` → `/data/database`, `portfolio_storage` → `/data/storage`) are attached automatically from `docker-compose.yml`.
3. Click **Deploy**, then open `https://yourdomain.com/api/readyz` and `https://yourdomain.com/admin/login`.

### How to Update in Coolify
- **Manual:** Click **Redeploy** on the resource in Coolify. It pulls the latest GitHub commit and preserves your SQLite database + uploaded media volumes.
- **Automatic via GitHub Actions Webhook:**
  1. Copy the **Deploy Webhook URL** from Coolify (**Resource → Webhooks**).
  2. Add it to GitHub (**Settings → Secrets and variables → Actions → Secrets**) as `COOLIFY_PROD_WEBHOOK_URL` *(or `COOLIFY_STAGING_WEBHOOK_URL` for `develop`, plus `COOLIFY_API_TOKEN` if required)*.

---

## Versioning & GitHub Actions CI/CD

```text
feature/* or fix/* ──(PR + ci.yml)──▶ develop (prerelease.yml → vX.Y.Z-pre.N) ──▶ main (release.yml → vX.Y.Z)
```

- **`.github/workflows/ci.yml`** — Validates shell scripts, `docker-compose.yml`, Prisma migrations, TypeScript, ESLint, Vitest, `next build`, and Docker Buildx.
- **`.github/workflows/prerelease.yml`** — Triggers on `develop`; publishes GHCR image (`:prerelease`, `:vX.Y.Z-pre.<run>`) and GitHub Pre-Release for QA.
- **`.github/workflows/release.yml`** — Triggers on `main`; publishes GHCR image (`:vX.Y.Z`, `:latest`), Stable GitHub Release, and triggers `COOLIFY_PROD_WEBHOOK_URL` (if set).

### Preparing a New Version
```bash
npm run release:bump -- 0.3.0   # Updates package.json, package-lock.json & CHANGELOG.md
npm run deploy:verify           # Runs typecheck, lint, vitest, and production build
```

---

## Local Development & Backups

**Prerequisites:** Node.js `22.x` LTS + `npm` `10+`.

```bash
cp .env.example .env
npm ci
npm run db:deploy
npm run seed
npm run dev
```

| Command | Purpose |
| :--- | :--- |
| `npm run check` | `typecheck` + `lint` + `vitest run` |
| `npm run deploy:verify` | Full pre-release verification (`check` + `build`) |
| `npm run test:e2e` | Playwright end-to-end suite |
| `docker compose exec app ./scripts/backup.sh` | Create WAL-safe SQLite + media archive in `./backups/` |
| `./scripts/restore-test.sh` | Verify SHA-256 checksum and SQLite integrity of backup |
