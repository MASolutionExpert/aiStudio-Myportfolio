# Mohammadreza Alborzi — Portfolio & Lightweight CMS

Full-stack portfolio and lightweight CMS powered by **Next.js 15 App Router**, **SQLite + Prisma ORM (WAL)**, and **Redis caching (with automatic in-memory LRU fallback)** — packaged for **private GitHub repository** deployment on **Ubuntu Server (`22.04` / `24.04`)** via the interactive **`portfolio-deploy`** console (`scripts/ubuntu.sh`).

Port `3000` is **never** exposed publicly to the internet in production: containers bind strictly to `127.0.0.1`, while **Nginx** + **Let's Encrypt SSL** (or your own TLS certificate) serve HTTPS cleanly on ports `80/443`.

---

## Ubuntu Server Deployment — One Command (Private GitHub Repo + `portfolio-deploy`)

Works on a fresh Ubuntu `22.04` / `24.04` VPS. Point your domain `A` record at the server first.
Everything below is done by the script: Docker, the image, Nginx, SSL, firewall, backups,
initial admin. No manual `docker login`, no hand-edited `.env`.

### The command

This repository is **private**, so `raw.githubusercontent.com` answers **404** (GitHub hides
private files instead of returning 401). Every bootstrap must therefore send a token — exactly
one token, reused later for `git clone` and `docker login ghcr.io`:

```bash
read -rs "GH?GitHub token (Contents: Read-only + Packages: Read): " && echo
curl -fsSL -H "Authorization: Bearer $GH" \
  https://raw.githubusercontent.com/MASolutionExpert/aiStudio-Myportfolio/main/scripts/ubuntu.sh \
  -o /tmp/pd.sh && sudo bash /tmp/pd.sh install --token "$GH"; unset GH
```

<details>
<summary>Alternative: clone the repo instead of downloading one file</summary>

```bash
read -rs "GH?GitHub token (Contents: Read-only + Packages: Read): " && echo
sudo git -c credential.helper= -c "credential.helper=!f(){ echo username=x-access-token; echo password=\"$GH\"; };f" \
  clone --depth 1 https://github.com/MASolutionExpert/aiStudio-Myportfolio.git /opt/portfolio
cd /opt/portfolio && sudo bash scripts/ubuntu.sh install --token "$GH"; unset GH
```
The helper is passed with `-c`, so the token is never written to `.git/config`.

Already installed? Upgrade with:

```bash
sudo portfolio-deploy update      # pulls the newest image built from main
sudo portfolio-deploy doctor      # read-only report if anything fails
```

### The one thing you provide: a GitHub token

The repository is private and so is the container image, so the installer needs one token.
It uses it for **both** the git clone and `docker login ghcr.io` — you are never asked twice.

Create it at **GitHub → Settings → Developer settings → Personal access tokens → Fine-grained tokens**,
scoped to `aiStudio-Myportfolio` only, with:

| Permission | Why |
|---|---|
| **Contents: Read-only** | clone the repo |
| **Packages: Read** | pull `ghcr.io/massolutionexpert/aistudio-myportfolio` |

A classic PAT with `repo` + `read:packages` works identically. You can also `export GH_TOKEN=...`
before running the command so it is never typed, or pass an SSH deploy key instead — in that case
there is no package token, so the script automatically **builds the image on the server** instead
(slower, still zero manual steps; use `MODE=build`).

<details>
<summary>Option A — SSH deploy key only (image is built on the server)</summary>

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
cat ~/.ssh/github_portfolio.pub        # add as a read-only Deploy key in GitHub
git clone git@github.com:MASolutionExpert/aiStudio-Myportfolio.git /opt/portfolio
cd /opt/portfolio && sudo bash scripts/ubuntu.sh install
```
</details>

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
