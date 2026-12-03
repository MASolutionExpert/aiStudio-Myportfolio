# Mohammadreza Alborzi — Portfolio & Lightweight CMS

Full-stack portfolio and lightweight CMS powered by **Next.js 15 App Router**, **SQLite + Prisma ORM (WAL)**, and **Redis caching (with automatic in-memory LRU fallback)** — deployed on **Ubuntu Server (`22.04` / `24.04`)** via the interactive **`portfolio-deploy`** console (`scripts/install.sh`).

Port `3000` is **never** exposed publicly to the internet in production: containers bind strictly to `127.0.0.1`, while **Nginx** + **Let's Encrypt SSL** (or your own TLS certificate) serve HTTPS cleanly on ports `80/443`.

Repository and GHCR container images are **public** — no tokens required.

---

## Ubuntu Server Deployment

Simple workflow on a fresh **Ubuntu 22.04 / 24.04** server
(64-bit, root access, ports 80/443 free, DNS `A` record pointing at the server).

### Option A — Quick one-liner (non-interactive)

```bash
# public-repo-ok
curl -fsSL https://raw.githubusercontent.com/MASolutionExpert/aiStudio-Myportfolio/main/scripts/install.sh | sudo bash -s -- --one-liner
```

Optional environment variables:

```bash
# public-repo-ok
curl -fsSL https://raw.githubusercontent.com/MASolutionExpert/aiStudio-Myportfolio/main/scripts/install.sh | sudo DOMAIN=example.com SSL_EMAIL=admin@example.com ADMIN_PASSWORD=yourpassword bash -s -- --one-liner
```

### Option B — Interactive install (recommended for first time)

```bash
git clone https://github.com/MASolutionExpert/aiStudio-Myportfolio.git
cd aiStudio-Myportfolio
sudo bash scripts/install.sh install
```

The console asks for domain, Let's Encrypt email, admin account, then does everything:
host packages, Docker + Compose, source, secrets, domain and TLS, admin account, container image (pulled from public ghcr.io), Nginx, firewall, migrations and health check.

## Everyday operations

```bash
sudo portfolio-deploy                  # the menu again
sudo portfolio-deploy update           # backup → git pull → pull :latest → migrate → restart
sudo portfolio-deploy doctor           # read-only diagnostics report
sudo portfolio-deploy status           # containers, endpoints, versions
sudo portfolio-deploy logs             # application / nginx / installer logs
sudo portfolio-deploy backup           # create backup
sudo portfolio-deploy rollback         # restore from last backup
sudo portfolio-deploy uninstall        # remove everything
```

Non-interactive use (CI, provisioners):

```bash
sudo bash /opt/portfolio/scripts/install.sh install
sudo bash /opt/portfolio/scripts/install.sh update
sudo bash /opt/portfolio/scripts/install.sh doctor
```

## Why Docker Hub is never required

`registry-1.docker.io` answers **403 Forbidden** to some networks. That is a refusal, not a
rate limit, so logins, mirrors and retry loops cannot fix it. This project therefore:

- builds the image in CI and publishes it to **ghcr.io** (`:latest`, `:vX.Y.Z`, `:sha-<commit>`)
- mirrors the `redis` and `node` base images into ghcr.io from CI as well
- has the server **pull** (no compilation on your VPS) and fall back to a local build only if
  the registry is unusable, using `public.ecr.aws` bases
- contains a CI gate that fails if `docker-compose.yml` ever references a Docker Hub image again

## Branches, tags and images

| Thing | Value | Notes |
|---|---|---|
Branch | **`main` only** | no develop/QA channels
Image tags | `:latest`, `:vX.Y.Z`, `:sha-<commit>` | `:latest` is always the tip of `main`
GitHub Release | `vX.Y.Z` | rolling, published by CI on every push
Server default | `ghcr.io/massolutionexpert/aistudio-myportfolio:latest` | change with `IMAGE_TAG` in `.env`

---

## How the console is installed

`install` writes a two-line launcher at `/usr/local/bin/portfolio-deploy` that executes
`/opt/portfolio/scripts/install.sh`. There is only one copy of the installer on the machine, so
`portfolio-deploy update` always runs the logic that is actually checked out — no stale copies,
no version drift.

---

## First administrator

The install wizard asks for the admin username, email and password and stores them as
`ADMIN_BOOTSTRAP_*` in `/opt/portfolio/.env` (0600); the account is created by the container on
first boot. Sign in at **`https://your-domain.com/admin/login`**.

If `ADMIN_BOOTSTRAP_PASSWORD` is empty, `/admin/login` instead shows a **one-time setup form**
that stays open to the public internet until someone claims it (it locks permanently afterwards).
On a public host always set the password during install, otherwise a scanner can reach the site
before you do.

---

## Versioning & GitHub Actions CI/CD

```text
push ──▶ main ──▶ ci.yml: quality gate ──▶ GHCR :latest / :vX.Y.Z / :sha-<commit>
                                        ├─▶ compose boot + /api/readyz assertion
                                        └─▶ rolling GitHub Release vX.Y.Z
```

```bash
npm run release:bump -- 0.5.0   # Updates package.json, package-lock.json & CHANGELOG.md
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
