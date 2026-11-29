# Mohammadreza Alborzi — Portfolio & Lightweight CMS

Full-stack portfolio and lightweight CMS powered by **Next.js 15 App Router**, **SQLite + Prisma ORM (WAL)**, and **Redis caching (with automatic in-memory LRU fallback)** — packaged in **one unified Docker Compose architecture (`Dockerfile` + `docker-compose.yml`)** for **private GitHub repository** deployment on both **Ubuntu Server (Nginx + Let's Encrypt SSL)** and **Coolify (Traefik + SSL)**.

Port `3000` is **never** exposed publicly to the internet in production:
- **Method 1 (Ubuntu Server):** Container binds privately to `127.0.0.1`, while **Nginx** serves your custom domain on ports `80` / `443` with automatic **Let's Encrypt SSL**.
- **Method 2 (Coolify):** Container exposes port `3000` internally on Docker's network (`SERVICE_URL_APP_3000`), while **Traefik** serves your custom domain on ports `80` / `443` with automatic **Let's Encrypt SSL**.

---

## Method 1: Ubuntu Server Deployment (Private Repo + Nginx + Auto SSL)

Works on any fresh Ubuntu `22.04` / `24.04` VPS. Point your domain's `A` record to your server IP first.

### Step 1 — Authorize Server to Clone This Private Repository
Choose **Option A (SSH Deploy Key — Recommended)** or **Option B (Fine-Grained PAT)**.

#### Option A: SSH Deploy Key (One-Time Setup)
```bash
ssh-keygen -t ed25519 -C "ubuntu-portfolio-deploy" -f ~/.ssh/github_portfolio -N ""
cat <<'EOF' >> ~/.ssh/config
Host github.com
  HostName github.com
  User git
  IdentityFile ~/.ssh/github_portfolio
  IdentitiesOnly yes
EOF
chmod 600 ~/.ssh/config
cat ~/.ssh/github_portfolio.pub
```
1. Copy the printed public key.
2. In GitHub: open `MASolutionExpert/aiStudio-Myportfolio` → **Settings → Deploy keys → Add deploy key** → paste key (Read-only access is enough) → **Add key**.
3. Clone via SSH:
   ```bash
   git clone git@github.com:MASolutionExpert/aiStudio-Myportfolio.git
   cd aiStudio-Myportfolio
   ```

#### Option B: HTTPS with Fine-Grained Personal Access Token
1. In GitHub → **Settings → Developer settings → Personal access tokens → Fine-grained tokens**, create a token scoped to `aiStudio-Myportfolio` with **Contents: Read-only**.
2. Configure git credential cache and clone:
   ```bash
   git config --global credential.helper store
   git clone https://github.com/MASolutionExpert/aiStudio-Myportfolio.git
   # Enter your GitHub username and paste the token as password when prompted
   cd aiStudio-Myportfolio
   ```

### Step 2 — Run Automated Installer (Docker + Nginx + SSL)
```bash
sudo bash scripts/ubuntu.sh
```

The installer automatically:
1. Installs Docker Engine, Docker Compose v2, **Nginx**, and **Certbot (`python3-certbot-nginx`)**.
2. Asks for your **Domain Name** (e.g. `portfolio.example.com`), optional `www.` alias, **Email** (SSL + Admin), and **Admin Username / Password**.
3. Generates `SESSION_SECRET` & `REDIS_PASSWORD`, sets `DOCKER_BUILD_NETWORK=host` (and auto-detects a fast `APT_MIRROR` if `deb.debian.org` is throttled).
4. Builds & starts containers bound strictly to `127.0.0.1`.
5. Configures `/etc/nginx/sites-available/<domain>.conf` (`32MB` uploads, unbuffered Range streaming, forwarded headers) and obtains a **Let's Encrypt SSL certificate** on `80/443`.

#### Alternative: Manual `./.env` Setup (Zero Prompts)
```bash
cp .env.example .env
nano .env   # Set DOMAIN=yourdomain.com, APP_URL=https://yourdomain.com, ADMIN_BOOTSTRAP_USERNAME, ADMIN_BOOTSTRAP_EMAIL
sudo bash scripts/ubuntu.sh --non-interactive
```

### Verify & Update on Ubuntu Server
- Verify live site: `curl -s https://yourdomain.com/api/readyz`
- Update cleanly after pushing changes to GitHub (automatically uses your repo owner's SSH Deploy Key / git credentials, backs up SQLite + media, pulls commits, rebuilds while keeping `.env`, volumes, Nginx & SSL intact):
  ```bash
  cd aiStudio-Myportfolio
  sudo bash scripts/ubuntu.sh update
  ```
  *(Use `sudo bash scripts/ubuntu.sh update --branch develop` for staging.)*

---

## Method 2: Coolify Deployment (Private Repo + Traefik + Auto SSL)

Because Coolify runs Docker Compose behind **Traefik**, you deploy the **exact same `docker-compose.yml`**.

### Step 1 — Connect Private GitHub Repository in Coolify
Choose either method in Coolify (`+ New Resource`):
- **Option A — Private Repository (with GitHub App) *(Recommended)*:**
  1. Coolify → **Sources → + Add → GitHub App** → authorize `MASolutionExpert/aiStudio-Myportfolio`.
  2. In your Project → **+ New Resource → Private Repository (with GitHub App)** → pick `aiStudio-Myportfolio`.
- **Option B — Private Repository (with Deploy Key):**
  1. Coolify → **+ New Resource → Private Repository (with Deploy Key)**.
  2. Copy Coolify's generated public SSH key → add it in GitHub repo **Settings → Deploy keys**.
  3. Paste the **SSH URL**: `git@github.com:MASolutionExpert/aiStudio-Myportfolio.git`.

Then configure:
- **Build Pack:** `Docker Compose` (`/docker-compose.yml`)
- **Branch:** `main` *(Production)* or `develop` *(Staging)*

### Step 2 — Assign Your Domain (Traefik Auto-Routing)
1. Under **Configuration → General → Services → `app` → Domains**, enter:
   `https://yourdomain.com`
2. Coolify reads `${SERVICE_URL_APP_3000}` and `expose: ["3000"]` from `docker-compose.yml`, automatically configures **Traefik** (`80/443` + Let's Encrypt SSL), and sets `APP_URL`.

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
| `HOST_PORT` | `3000` *(change only if another stack on the same host uses `3000`)* | Optional |
| `APT_MIRROR` | Custom Debian mirror URL *(only if server cannot reach `deb.debian.org`)* | Optional |
| `MEDIA_PUBLIC_URL` | Empty *(unless serving media from an external CDN)* | Optional |

3. Persistent volumes (`portfolio_database` → `/data/database`, `portfolio_storage` → `/data/storage`) attach automatically.
4. Click **Deploy** → visit `https://yourdomain.com` and `https://yourdomain.com/admin/login`.

### How to Update in Coolify
- **Manual:** Click **Redeploy** in Coolify (pulls latest private commit, preserves SQLite & media volumes).
- **Automatic Webhook:** Copy the **Deploy Webhook URL** from Coolify (**Resource → Webhooks**) and add it in GitHub **Settings → Secrets → Actions** as `COOLIFY_PROD_WEBHOOK_URL` *(or `COOLIFY_STAGING_WEBHOOK_URL` for `develop`)*.

---

## Versioning & GitHub Actions CI/CD

```text
feature/* or fix/* ──(PR + ci.yml)──▶ develop (prerelease.yml → vX.Y.Z-pre.N) ──▶ main (release.yml → vX.Y.Z)
```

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
