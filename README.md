# Mohammadreza Alborzi — Portfolio & Lightweight CMS

Full-stack portfolio and lightweight CMS powered by **Next.js 15 App Router**, **SQLite + Prisma ORM (WAL)**, and **Redis caching (with automatic in-memory LRU fallback)** — packaged in **one unified Docker Compose architecture (`Dockerfile` + `docker-compose.yml`)** for **private GitHub repository** deployment on both **Ubuntu Server (Nginx + Let's Encrypt SSL)** and **Coolify (Traefik + SSL)**.

Port `3000` is **never** exposed publicly to the internet in production:
- **Method 1 (Ubuntu Server):** Interactive **`portfolio-deploy`** console (`scripts/ubuntu.sh`) binds containers privately to `127.0.0.1`, configures **Nginx** + **Let's Encrypt SSL** (`80/443`), and gives you one-click updates, WAL-safe backups/restore, live logs, mirror selection, and health checks.
- **Method 2 (Coolify):** Uses the exact same `docker-compose.yml` (`expose: ["3000"]` + `SERVICE_URL_APP_3000`), while **Traefik** routes your custom domain on ports `80/443` with automatic **Let's Encrypt SSL**.

---

## Method 1: Ubuntu Server Deployment (Interactive `portfolio-deploy` Console)

Works on any fresh Ubuntu `22.04` / `24.04` VPS. Point your domain's `A` record to your server IP first.

### Quick Start (Choose Option A or Option B for Private Repo)

#### Option A — Clone with SSH Deploy Key *(Recommended)*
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
1. Copy the printed public key and add it in GitHub: **`MASolutionExpert/aiStudio-Myportfolio` → Settings → Deploy keys → Add deploy key** *(Read-only is enough)*.
2. Clone and open the interactive deploy console:
   ```bash
   git clone git@github.com:MASolutionExpert/aiStudio-Myportfolio.git
   cd aiStudio-Myportfolio
   sudo bash scripts/ubuntu.sh
   ```

#### Option B — One-Command Bootstrap with Fine-Grained PAT *(No manual `git clone` needed)*
1. In GitHub → **Settings → Developer settings → Personal access tokens → Fine-grained tokens**, create a token scoped **only** to `aiStudio-Myportfolio` with **Contents: Read-only**.
2. Run on your Ubuntu server (replace `YOUR_GITHUB_PAT`):
   ```bash
   curl -fsSL -H "Authorization: Bearer YOUR_GITHUB_PAT" \
     https://raw.githubusercontent.com/MASolutionExpert/aiStudio-Myportfolio/main/scripts/ubuntu.sh \
     -o /tmp/portfolio-install.sh && sudo bash /tmp/portfolio-install.sh && rm -f /tmp/portfolio-install.sh
   ```
   Choose **`1) Install / Reconfigure Portfolio`** — the wizard asks where to install (`/opt/portfolio`), lets you authenticate via **SSH Deploy Key** *(auto-generated)* or **Fine-Grained PAT**, clones the private repo, and configures everything automatically.

---

### What `portfolio-deploy` Does Automatically
Once started, **`portfolio-deploy`** is installed globally to `/usr/local/bin/portfolio-deploy`, so you can reopen the interactive console anytime from **any directory** simply by running:

```bash
portfolio-deploy
```

**Interactive Console Features (`0-9`):**
1. **📥 Install / Reconfigure Portfolio:**
   - Checks memory & offers a **2 GB swapfile** on low-RAM VPSs (`<2.4 GB`) so `next build` never stalls or OOM-freezes.
   - Installs Docker Engine, Compose v2, Nginx, Certbot, UFW, and SQLite3 using **IPv4-forced APT with timeouts** (prevents `apt-get` IPv6 hangs).
   - Prompts cleanly for **Domain Name** (verifies DNS A record against server IP), optional `www.`, **SSL Mode** (`Let's Encrypt`, `Custom TLS cert files`, or `HTTP only`), **Email**, and **Admin Username / Password**.
   - Generates `SESSION_SECRET` & `REDIS_PASSWORD`, enables `DOCKER_BUILD_NETWORK=host`, auto-detects a fast `APT_MIRROR` if `deb.debian.org` HTTP is throttled, builds containers bound strictly to `127.0.0.1`, configures Nginx (`32MB` uploads + unbuffered Range streaming), opens UFW `22/80/443`, and issues SSL.
2. **🔄 Update from Private GitHub:** Fetches `origin/main` (or `develop`) using the repo owner's SSH key / Git credentials, takes a **WAL-safe SQLite + media backup**, pulls commits, syncs `portfolio-deploy`, rebuilds containers, and verifies `/api/readyz` with **zero data loss**.
3. **♻️ Restart Containers & Reload Nginx:** Clean restart + readiness probe.
4. **⚙️ Edit Settings (`.env`):** Guided setting editor or `nano`/`vi` with automatic container apply and Nginx SSL-preserving port updates.
5. **🗃️ Database & Backups Menu:** Inspect SQLite table counts & media disk usage, create SHA-256 verified backups in `./backups/`, verify integrity, restore from an archive cleanly, or run migrations/seed.
6. **🌐 Mirrors, Network & SSL Menu:** Re-probe fastest Debian `APT_MIRROR`, toggle `DOCKER_BUILD_NETWORK`, renew/issue Let's Encrypt SSL, or add 2 GB swap.
7. **📋 Logs Menu:** View installer log (`/var/log/portfolio-deploy.log`), Next.js app logs, **live follow (`Ctrl+C` returns cleanly to menu)**, Redis logs, and Nginx access/error logs.
8. **🩺 System Health & Diagnostics:** Live `/api/healthz`, `/api/readyz`, HTTPS probe, listening port audit (confirms `:3000` is NOT public), SSL expiry dates, and RAM/disk usage.
9. **🗑️ Remove Portfolio Stack:** Safe teardown (with optional final backup and explicit confirmation before touching persistent volumes).

#### Direct CLI Mode (Optional / Automation)
```bash
sudo bash scripts/ubuntu.sh install                   # Direct guided install
sudo bash scripts/ubuntu.sh install --non-interactive # Unattended install reading ./.env
sudo bash scripts/ubuntu.sh update                    # Direct zero-downtime update
sudo bash scripts/ubuntu.sh update --branch develop   # Update from staging pre-release branch
```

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

Configure:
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

## Local Development & Verification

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
