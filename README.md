# Mohammadreza Alborzi — Portfolio & Lightweight CMS

Full-stack portfolio and lightweight CMS powered by **Next.js 15 App Router**, **SQLite + Prisma ORM (WAL)**, and **Redis caching (with automatic in-memory LRU fallback)** — deployed on **Ubuntu Server (`22.04` / `24.04`)** via **`scripts/install.sh`**.

Port `3000` is **never** exposed publicly to the internet in production: containers bind strictly to `127.0.0.1`, while **Nginx** + **Let's Encrypt SSL** (or your own TLS certificate) serve HTTPS cleanly on ports `80/443`.

Repository and GHCR container images are **public** — no tokens required.

---

## Ubuntu Server Deployment

Simple workflow on a fresh **Ubuntu 22.04 / 24.04** server
(64-bit, root access, ports 80/443 free, DNS `A` record pointing at the server).

Clone and install on a fresh **Ubuntu 22.04 / 24.04** server
(64-bit, root access, ports 80/443 free, DNS `A` record pointing at the server).

```bash
git clone https://github.com/MASolutionExpert/aiStudio-Myportfolio.git
cd aiStudio-Myportfolio
sudo bash scripts/install.sh install --domain example.com --email admin@example.com --port 3000
```

Flags: `--domain` (public hostname, default `localhost`), `--email` (Let's Encrypt contact), `--no-tls` (plain HTTP nginx, no certbot), `--port` (host port, default `3000`), `--build` (build images locally instead of pulling from GHCR), `--yes` (non-interactive).

Everything needed ships inside the clone: `docker-compose.yml`, `.env.example`, `deploy/nginx/portfolio.conf.template`, `scripts/docker-entrypoint.sh`.

## Everyday operations

```bash
sudo bash scripts/install.sh status      # containers and exposed ports
sudo bash scripts/install.sh logs        # recent container logs
sudo bash scripts/install.sh doctor      # environment prerequisites
sudo bash scripts/install.sh update      # pull new images and restart
sudo bash scripts/install.sh selftest    # installer self-checks
sudo bash scripts/install.sh uninstall   # remove stack, data and nginx site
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
Server default | `ghcr.io/masolutionexpert/aistudio-myportfolio:latest` | change with `IMAGE_TAG` in `.env`

---

## First administrator

The container bootstraps the admin account from `ADMIN_BOOTSTRAP_USERNAME`,
`ADMIN_BOOTSTRAP_EMAIL` and `ADMIN_BOOTSTRAP_PASSWORD` (set in `.env`) when zero `AdminUser`
records exist; existing admins are never overwritten. Sign in at **`https://your-domain.com/admin/login`**.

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
```
