# Mohammadreza Alborzi — Portfolio & Lightweight CMS

Full-stack portfolio and lightweight CMS powered by **Next.js 15 App Router**, **SQLite + Prisma ORM (WAL)**, and **Redis caching (with automatic in-memory LRU fallback)** — packaged for **private GitHub repository** deployment on **Ubuntu Server (`22.04` / `24.04`)** via the interactive **`portfolio-deploy`** console (`scripts/ubuntu.sh`).

Port `3000` is **never** exposed publicly to the internet in production: containers bind strictly to `127.0.0.1`, while **Nginx** + **Let's Encrypt SSL** (or your own TLS certificate) serve HTTPS cleanly on ports `80/443`.

---

## Ubuntu Server Deployment — two steps, as root

Written for Ubuntu `22.04` / `24.04` (run the commands as `root`). Point your domain `A` record at the server first.
The script then does everything: Docker, image, Nginx, SSL, firewall, backups, first admin.

### 1. Create a deploy key and add it to the repository

```bash
ssh-keygen -t ed25519 -C "portfolio-deploy" -f /root/.ssh/github_portfolio -N ""
cat /root/.ssh/github_portfolio.pub
```

Copy the printed line, then open **`MASolutionExpert/aiStudio-Myportfolio` → Settings →
Deploy keys → Add deploy key**, paste it, keep **“Allow write access” OFF**, click **Add key**.

### 2. Clone and install (one command)

```bash
GIT_SSH_COMMAND="ssh -i /root/.ssh/github_portfolio -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new" git clone git@github.com:MASolutionExpert/aiStudio-Myportfolio.git /opt/portfolio && cd /opt/portfolio && bash scripts/ubuntu.sh install
```

The wizard then asks a few questions — public domain (or blank for IP only), SSL mode and the
Let's Encrypt e-mail, then the admin username, e-mail and password. Everything else is automatic.
Re-running the same command later upgrades the app; `bash /opt/portfolio/scripts/ubuntu.sh` opens
the menu.

### On networks where Docker Hub is blocked, one token is required

Deploy keys can read the repository but **not** GitHub Packages, and if `registry-1.docker.io`
answers 403 and `public.ecr.aws` times out, GHCR is the only reachable registry — so every base
image (and the app image) must be authenticated. Give the installer a token with **Packages: Read**
(classic PAT with `read:packages`, or a fine-grained token) once:

```bash
cd /opt/portfolio && bash scripts/ubuntu.sh login --token PASTE_YOUR_TOKEN_HERE
cd /opt/portfolio && bash scripts/ubuntu.sh install
```

`login` stores the credentials in `/opt/portfolio/.env` (mode 0600) and proves them with a real
`docker login ghcr.io`; every later run needs no token. Prefer no token at all? Make the three
packages public instead: your GitHub profile -> **Packages** -> `aistudio-myportfolio`,
`aistudio-myportfolio-redis`, `aistudio-myportfolio-base` -> **Package settings** ->
**Change visibility** -> Public. Note that the app image contains the application source, so this
publishes it in practice.

Already installed? Then just:

```bash
portfolio-deploy update      # pulls :latest, or rebuilds if no registry access
portfolio-deploy doctor      # read-only report when something looks wrong
```

### Why Docker Hub never appears in this flow

`registry-1.docker.io` answers **403 Forbidden** to some hosts (a refusal, not a rate limit —
retries and mirrors cannot fix it). So:

- CI builds the app image and mirrors `redis` + `node` into **GHCR**; the server only pulls, it
  does not compile (`MODE=registry`).
- If GHCR authentication is impossible, the installer falls back to **`public.ecr.aws`** base
  images and builds locally; Docker Hub is a last resort only if it actually answers.
- `docker-compose.yml` contains no `docker.io` image, and CI fails if one is introduced.

### Branches, tags and images

| Thing | Value | Notes |
|---|---|---|
Branch | **`main` only** | one branch, no develop/qa/stable channels
Image tags | `:latest`, `:vX.Y.Z`, `:sha-<commit>` | `:latest` is always the tip of `main`
GitHub Release | `vX.Y.Z` from `package.json` | rolling, updated by CI on each push
Server default | `PORTFOLIO_IMAGE=ghcr.io/…:latest` | override with `IMAGE_TAG` / `IMAGE_PIN` in `.env`

---

### Interactive `portfolio-deploy` Operations Console

Once started, **`portfolio-deploy`** is installed globally to `/usr/local/bin/portfolio-deploy`, so you can open the management console anytime from **any directory**:

```bash
portfolio-deploy
```

 **Console Options (`0-9`, plus `10` Diagnostics):**
 1. **📥 Install / Reconfigure Portfolio:**
    - Checks available RAM and offers a **2 GB `/swapfile`** on low-RAM VPSs (`< 2.4 GB`) so Next.js production builds never stall or OOM-freeze.
    - Uses **IPv4-forced APT with DPkg lock timeouts** to install Docker Engine, Compose v2, Nginx, Certbot, UFW, and SQLite3 reliably.
    - Stops conflicting port-80 daemons (such as default `apache2`) if detected before starting Nginx.
    - Prompts cleanly for **Domain Name** (verifies DNS `A` record against public server IP), optional `www.`, **SSL Mode** (`Let's Encrypt Automatic HTTPS`, `Custom TLS cert files`, or `HTTP Only`), **SSL Email**, and **GHCR credentials** so private images can be pulled (`MODE=build` is offered if you skip it).
    - Generates `SESSION_SECRET` & `REDIS_PASSWORD`, **pulls the prebuilt image from GHCR** (no Docker Hub, no build on the VPS), binds strictly to `127.0.0.1`, configures Nginx (`32MB` uploads + unbuffered HTTP Range media streaming), opens UFW on the *actual* sshd port + `80/443`, and issues HTTPS SSL.
 2. **🔄 Update from Private GitHub:** Fetches `origin/main` using an in-memory credential helper (**the token is never written to `.git/config`**), creates a **WAL-safe SQLite + media backup**, checks out the commit, **re-executes the updated installer** so new logic actually applies, pulls the image and verifies `/api/readyz` with **zero data loss**.
 3. **♻️ Restart Containers & Reload Nginx:** Clean restart + readiness probe.
 4. **⚙️ Edit Settings (`.env`):** Guided quick editor (`DOMAIN`, `CACHE_TTL`, `UPLOAD_MAX_SIZE`, `MEDIA_PUBLIC_URL`, `AUTO_SEED`, `MODE`, `IMAGE_TAG`) or full `nano`/`vi` editor with automatic container apply and Nginx domain/port sync.
 5. **🗃️ Database & Backups Menu:** Inspect SQLite table counts & media storage size, create SHA-256 verified backups in `./backups/`, verify integrity, restore cleanly from an archive, or run Prisma migrations/seed.
 6. **🌐 Network, SSL & Server Resources Menu:** Issue/renew Let's Encrypt SSL (preserving `www.` SAN when configured), check/create a 2 GB swapfile, prune unused Docker cache, and audit UFW/listening ports.
 7. **📋 Logs Menu:** View installer log (`/var/log/portfolio-deploy.log`), Next.js app logs, **live follow (`Ctrl+C` returns cleanly to menu)**, Redis logs, and Nginx access/error logs.
 8. **🩺 System Health & Diagnostics:** Live `/api/healthz`, `/api/readyz`, HTTPS probe, listening port audit (confirms `:3000` is NOT bound publicly), SSL certificate expiry, and RAM/disk usage.
 9. **🗑️ Remove Portfolio Stack:** Safe teardown (with optional final backup and explicit confirmation before removing persistent Docker volumes).
 10. **🔬 Doctor (read-only):** Registry reachability with an explicit `docker.io: 403 = BLOCKED, not rate-limited` verdict, GHCR token scope check, daemon/compose state, container + local image inventory, endpoint probes, Nginx `configtest`, UFW and cert list, git/launcher drift check. **Run this before reporting an install failure.**

 #### Direct CLI Mode (Optional / Automation)
 ```bash
 sudo bash scripts/ubuntu.sh install                   # Direct guided install
 sudo bash scripts/ubuntu.sh install --non-interactive # Unattended install reading ./.env
 sudo bash scripts/ubuntu.sh update                    # pull the newest :latest from GHCR
 sudo bash scripts/ubuntu.sh doctor                    # Read-only diagnostics
 sudo bash scripts/ubuntu.sh status                    # Containers + health endpoints
 ```

 ---

 ## First-Run Admin Access
 1. During `portfolio-deploy install` the wizard asks for the **admin username, email and password** and stores them as `ADMIN_BOOTSTRAP_*` in `/opt/portfolio/.env` (0600). The account is then created by the container on boot — sign in at **`https://yourdomain.com/admin/login`**.
 2. If you leave the password blank (or pre-set `ADMIN_BOOTSTRAP_PASSWORD` yourself), the same bootstrap applies.
 3. **Security note:** if no bootstrap password exists, `/admin/login` exposes a **First-Run Setup** form to the public internet until somebody claims it (it locks permanently afterwards). On a public host always use step 1, otherwise an automated scanner can reach the site before you do and become the administrator.


---

## Versioning & GitHub Actions CI/CD

```text
push ──▶ main ──▶ ci.yml: quality gate ──▶ GHCR :latest / :vX.Y.Z / :sha-<commit>
                                        ├─▶ compose boot + /api/readyz assertion
                                        └─▶ rolling GitHub Release vX.Y.Z
```

```bash
npm run release:bump -- 0.4.0   # Updates package.json, package-lock.json & CHANGELOG.md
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
