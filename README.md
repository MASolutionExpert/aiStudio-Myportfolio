# Mohammadreza Alborzi — Portfolio & Lightweight CMS

Full-stack portfolio and lightweight CMS powered by **Next.js 15 App Router**, **SQLite + Prisma ORM (WAL)**, and **Redis caching (with automatic in-memory LRU fallback)** — packaged for **private GitHub repository** deployment on **Ubuntu Server (`22.04` / `24.04`)** via the interactive **`portfolio-deploy`** console (`scripts/ubuntu.sh`).

Port `3000` is **never** exposed publicly to the internet in production: containers bind strictly to `127.0.0.1`, while **Nginx** + **Let's Encrypt SSL** (or your own TLS certificate) serve HTTPS cleanly on ports `80/443`.

---

## Ubuntu Server Deployment (Private GitHub Repo + `portfolio-deploy`)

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
2. Clone and launch the interactive deploy console:
   ```bash
   git clone git@github.com:MASolutionExpert/aiStudio-Myportfolio.git /opt/portfolio
   cd /opt/portfolio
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
   Select **`1) Install / Reconfigure Portfolio`** — the wizard asks for your target folder (`/opt/portfolio`), authenticates with your **SSH Deploy Key** *(auto-generated)* or **Fine-Grained PAT**, clones the private repo, and configures Docker, Nginx, and SSL automatically.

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
 2. **🔄 Update from Private GitHub:** Fetches `origin/main` (or `develop`) using an in-memory credential helper (**the token is never written to `.git/config`**), creates a **WAL-safe SQLite + media backup**, checks out the commit, **re-executes the updated installer** so new logic actually applies, pulls the image and verifies `/api/readyz` with **zero data loss**.
 3. **♻️ Restart Containers & Reload Nginx:** Clean restart + readiness probe.
 4. **⚙️ Edit Settings (`.env`):** Guided quick editor (`DOMAIN`, `CACHE_TTL`, `UPLOAD_MAX_SIZE`, `MEDIA_PUBLIC_URL`, `AUTO_SEED`, `MODE`, `RELEASE_CHANNEL`) or full `nano`/`vi` editor with automatic container apply and Nginx domain/port sync.
 5. **🗃️ Database & Backups Menu:** Inspect SQLite table counts & media storage size, create SHA-256 verified backups in `./backups/`, verify integrity, restore cleanly from an archive, or run Prisma migrations/seed.
 6. **🌐 Network, SSL & Server Resources Menu:** Issue/renew Let's Encrypt SSL (preserving `www.` SAN when configured), check/create a 2 GB swapfile, prune unused Docker cache, and audit UFW/listening ports.
 7. **📋 Logs Menu:** View installer log (`/var/log/portfolio-deploy.log`), Next.js app logs, **live follow (`Ctrl+C` returns cleanly to menu)**, Redis logs, and Nginx access/error logs.
 8. **🩺 System Health & Diagnostics:** Live `/api/healthz`, `/api/readyz`, HTTPS probe, listening port audit (confirms `:3000` is NOT bound publicly), SSL certificate expiry, and RAM/disk usage.
 9. **🗑️ Remove Portfolio Stack:** Safe teardown (with optional final backup and explicit confirmation before removing persistent Docker volumes).
 10. **🔬 Doctor (read-only):** Registry reachability with an explicit `docker.io: 403 = BLOCKED, not rate-limited` verdict, GHCR token scope check, daemon/compose state, container + local image inventory, endpoint probes, Nginx `configtest`, UFW and cert list, git/launcher drift check. **Run this before reporting an install failure.**

 #### Release channels & container images (QA happens on THIS server)

 There is no staging environment, so `main` carries the QA candidate as a **pre-release**
 (the bootstrap below only reads `main`), and stable is published afterwards by request.

 | Stage | Branch / ref | GitHub | GHCR tags | Meaning |
 |---|---|---|---|---|
| Snapshot | `develop` | — | — | Agent work in progress, CI-gated, published nothing |
| **QA candidate** | `main` | `vX.Y.Z-pre.N` (`prerelease: true`) | `:prerelease`, `:sha-<commit>` | Install/upgrade this and test it |
| **Stable** | tag `vX.Y.Z` on `main` | Release `vX.Y.Z` (Latest) | `:stable`, `:latest` | Only after the owner confirms the pre-release works |

 CI also mirrors upstream `redis` and `node` into GHCR, so a host that cannot reach
 Docker Hub (HTTP 403 from `registry-1.docker.io`) still deploys. Nothing in
 `docker-compose.yml` or the installer resolves `docker.io`, and `_quality.yml` fails CI
 if that ever regresses.

 ```bash
 # Test the current QA build on main
 sudo portfolio-deploy doctor
 sudo portfolio-deploy update --branch main
 # Back to the last approved production build
 sudo portfolio-deploy update --branch main   # with RELEASE_CHANNEL=stable
 ```

 #### Direct CLI Mode (Optional / Automation)
 ```bash
 sudo bash scripts/ubuntu.sh install                   # Direct guided install
 sudo bash scripts/ubuntu.sh install --non-interactive # Unattended install reading ./.env
 sudo bash scripts/ubuntu.sh update                    # Direct zero-downtime update
 sudo bash scripts/ubuntu.sh update --branch develop   # Update from staging pre-release branch
 sudo bash scripts/ubuntu.sh doctor                    # Read-only diagnostics
 sudo bash scripts/ubuntu.sh status                    # Containers + health endpoints
 ```

 ---

 ## First-Run Admin Access
 1. Visit **`https://yourdomain.com/admin/login`**.
 2. If `ADMIN_BOOTSTRAP_PASSWORD` is set in `.env`, the administrator account is created automatically on container boot — sign in with those credentials.
 3. If it is **empty**, `/admin/login` shows a **First-Run Setup** form that stays open to the public internet until somebody claims it (then locks permanently). On a public host, prefer step 2: any scanner reaching the site before you do becomes the administrator.
 4. The installer does **not** currently prompt for an initial admin password — set `ADMIN_BOOTSTRAP_*` in `.env` (see `.env.example`) instead.


---

## Versioning & GitHub Actions CI/CD

```text
feature/* or fix/* ──(PR + ci.yml)──▶ develop (prerelease.yml → vX.Y.Z-pre.N) ──▶ main (release.yml → vX.Y.Z)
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
