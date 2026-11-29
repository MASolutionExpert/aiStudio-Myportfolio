# Mohammadreza Alborzi — Portfolio & Lightweight CMS

Full-stack portfolio and lightweight CMS powered by **Next.js 15 App Router**, **SQLite + Prisma ORM (WAL)**, and **Redis caching (with automatic in-memory LRU fallback)** — packaged in **one unified Docker Compose architecture (`Dockerfile` + `docker-compose.yml`)** for both **Ubuntu Server (Nginx + Let's Encrypt SSL)** and **Coolify (Traefik + SSL)**.

Port `3000` is **never** exposed publicly to the internet in production:
- **Method 1 (Ubuntu Server):** Container binds privately to `127.0.0.1`, while **Nginx** serves your custom domain on ports `80` / `443` with automatic **Let's Encrypt SSL**.
- **Method 2 (Coolify):** Container exposes port `3000` internally on Docker's network (`SERVICE_URL_APP_3000`), while **Traefik** serves your custom domain on ports `80` / `443` with automatic **Let's Encrypt SSL**.

---

## Method 1: Ubuntu Server Deployment (Nginx + Auto SSL)

Works on any fresh Ubuntu `22.04` / `24.04` VPS. Point your domain's `A` record to your server IP first, then run 3 commands:

```bash
git clone https://github.com/MASolutionExpert/aiStudio-Myportfolio.git
cd aiStudio-Myportfolio
sudo bash scripts/ubuntu.sh
```

During setup, the installer configures everything automatically:
1. Installs Docker Engine, Docker Compose v2, **Nginx**, and **Certbot (`python3-certbot-nginx`)**.
2. Asks for:
   - **Domain Name** (e.g. `portfolio.example.com`, plus optional `www.` alias)
   - **Email** (used for Let's Encrypt SSL + Admin)
   - **Admin Username** & optional **Initial Admin Password** *(or leave empty to claim on `/admin/login`)*
3. Generates `SESSION_SECRET` and `REDIS_PASSWORD` automatically.
4. Starts the app bound strictly to `127.0.0.1` + internal Redis.
5. Writes `/etc/nginx/sites-available/<domain>.conf` (HTTP/1.1 upgrade headers, `X-Forwarded-*`, `32MB` upload body limit, unbuffered Range streaming) and obtains a **Let's Encrypt HTTPS certificate** with automatic HTTP → HTTPS redirect and renewal (`certbot.timer`).

### Alternative: Manual `.env` Setup (Zero Terminal Prompts)
1. **Exact `.env` location:** `./.env` inside the cloned directory.
2. Copy and edit `.env`:
   ```bash
   git clone https://github.com/MASolutionExpert/aiStudio-Myportfolio.git
   cd aiStudio-Myportfolio
   cp .env.example .env
   nano .env
   ```
3. Set `NODE_ENV=production`, `DOMAIN=portfolio.example.com`, `APP_URL=https://portfolio.example.com`, `ADMIN_BOOTSTRAP_USERNAME`, and `ADMIN_BOOTSTRAP_EMAIL`.
4. Run non-interactive setup:
   ```bash
   sudo bash scripts/ubuntu.sh --non-interactive
   ```

### Verify & Update on Ubuntu Server
- Verify live site: `curl -s https://yourdomain.com/api/readyz`
- Update cleanly after pushing new code to GitHub (auto-backups SQLite + media, pulls commits, rebuilds containers while keeping `.env`, volumes, Nginx config, and SSL certificates intact):
  ```bash
  cd aiStudio-Myportfolio
  sudo bash scripts/ubuntu.sh update
  ```
  *(Use `sudo bash scripts/ubuntu.sh update --branch develop` for staging.)*

---

## Method 2: Coolify Deployment (Traefik + Auto SSL)

Because Coolify runs Docker Compose behind **Traefik**, you deploy the **exact same `docker-compose.yml`**.

### Step 1 — Connect GitHub Repository
1. Coolify → **Projects** → **+ New Resource** → **Public Repository** *(or Private via GitHub App)*.
2. Paste: `https://github.com/MASolutionExpert/aiStudio-Myportfolio`
3. Set **Build Pack** to **`Docker Compose`** (Compose file: `/docker-compose.yml`).
4. Choose branch: **`main`** (Production) or **`develop`** (Staging).

### Step 2 — Assign Your Domain (Traefik Auto-Routing)
1. Under **Configuration → General → Services → `app` → Domains**, enter your HTTPS domain:
   `https://yourdomain.com`
2. Coolify detects `${SERVICE_URL_APP_3000}` and `expose: ["3000"]` inside `docker-compose.yml`, automatically configures **Traefik** (`80`/`443`), issues **Let's Encrypt SSL**, and injects `APP_URL=https://yourdomain.com` cleanly.

### Step 3 — Enter Environment Variables (Before Clicking Deploy)
Open **Environment Variables** in Coolify and add:

| Variable | Value to Enter | Required |
| :--- | :--- | :--- |
| `SESSION_SECRET` | 64-char hex (`openssl rand -hex 32`) | **Yes** |
| `REDIS_PASSWORD` | 48-char hex (`openssl rand -hex 24`) | **Yes** |
| `ADMIN_BOOTSTRAP_USERNAME` | `admin` | **Yes** |
| `ADMIN_BOOTSTRAP_EMAIL` | `miladalefbusiness@gmail.com` | **Yes** |
| `ADMIN_BOOTSTRAP_PASSWORD` | 12+ char password *(or leave empty to claim on `/admin/login`)* | Optional |
| `AUTO_SEED` | `true` | Recommended |
| `HOST_PORT` | `3000` *(only change if running multiple stacks on the same host)* | Optional |
| `MEDIA_PUBLIC_URL` | Empty *(unless serving media from a CDN)* | Optional |

3. Persistent volumes (`portfolio_database` → `/data/database`, `portfolio_storage` → `/data/storage`) attach automatically.
4. Click **Deploy** → visit `https://yourdomain.com` and `https://yourdomain.com/admin/login`.

### How to Update in Coolify
- **Manual:** Click **Redeploy** in Coolify (pulls latest commit, rebuilds cleanly, keeps SQLite & media volumes intact).
- **Automatic Webhook:** Copy the **Deploy Webhook URL** from Coolify (**Resource → Webhooks**) and save it in GitHub Repository **Settings → Secrets → Actions** as `COOLIFY_PROD_WEBHOOK_URL` *(or `COOLIFY_STAGING_WEBHOOK_URL` for `develop`)*.

---

## Versioning & GitHub Actions CI/CD

```text
feature/* or fix/* ──(PR + ci.yml)──▶ develop (prerelease.yml → vX.Y.Z-pre.N) ──▶ main (release.yml → vX.Y.Z)
```

- **`.github/workflows/ci.yml`** — Validates shell scripts, `docker-compose.yml`, Prisma migrations, TypeScript, ESLint, Vitest, `next build`, and Docker Buildx.
- **`.github/workflows/prerelease.yml`** — Runs on `develop`; publishes GHCR `:prerelease` image and GitHub Pre-Release.
- **`.github/workflows/release.yml`** — Runs on `main`; publishes GHCR `:vX.Y.Z` + `:latest`, Stable GitHub Release, and triggers `COOLIFY_PROD_WEBHOOK_URL` (if set).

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
