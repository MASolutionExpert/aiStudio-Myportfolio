# Portfolio — Next.js Portfolio & Lightweight CMS

Next.js 15 (App Router), SQLite + Prisma, single-tier admin CMS, deployed on a plain
`systemd` host. No container runtime is involved at any point of the deployment.

## 1. What this is

**aiStudio-Myportfolio** is the personal portfolio and lightweight content management system of
Mohammadreza Alborzi. The public side renders the home page, the contact page and a set of
CMS-driven sections — projects, experience, capabilities, stack, testimonials, FAQs, navigation
and site settings — while `/admin` provides the single authentication tier used to edit all of
it. The project is backend-first by rule: every visible element is served by real server logic
backed by SQLite through Prisma, there is no mock or decorative-only feature, and the public
design (the Cherry colour system) is treated as a fixed contract. Redis is optional — when no
`REDIS_URL` is configured the application transparently falls back to a bounded in-process cache,
so caching and rate limiting never become a hard dependency.

The repository contains:

| Path | Contents |
|---|---|
| `app/` | Next.js App Router routes: the public pages, `/admin`, and the `/api/*` endpoints |
| `src/` | Core modules: `config`, `cache`, `storage`, `auth`, `db` and the feature modules (`settings`, `projects`, `content`, `navigation`) |
| `prisma/` | `schema.prisma` (single source of truth) and the SQL migrations |
| `public/` | Static assets served by the application |
| `scripts/` | Seed script, the pack build helper and the `portfolio` management command |
| `install.sh` | The one-line server installer (also the reference for the manual install) |
| `deploy/` | The nginx site template installed by the installer |
| `docs/` | `INSTALL.md`, `OPERATIONS.md`, `ARCHITECTURE.md`, `RELEASE-PROCESS.md` |
| `.github/workflows/` | CI: quality gate, runtime pack build, candidate publication, stable approval |

## 2. Server requirements

* A Linux VPS with **systemd** as PID 1 — Ubuntu 22.04/24.04 or Debian 12/13, on `x86_64` or `arm64`.
* **512 MB RAM and 4 GB disk minimum**; **10 GB disk recommended** (the runtime pack is about
  180 MB to download and unpacks to about 700 MB, an update keeps two releases side by side, and
  the SQLite database and the uploaded media share the same volume).
* A **domain name** with an **A record** pointing at the server IP.
* **Ports 80 and 443 open** in the firewall (and in the cloud provider security group) —
  port 80 is needed for the HTTP-01 challenge and the redirect, port 443 for the site itself.
* Root access (`sudo`) for the installation.

What the server does **not** need:

* **No Docker.** The container runtime is not installed, not used and not required.
* **No Node.js and no npm.** The Node 22 runtime ships inside the runtime pack.
* No compiler, no build toolchain, no registry access.

The **only network dependency is GitHub Releases** (`github.com`). The server downloads a
prebuilt runtime pack from there and nothing else — no npm registry, no container registry.

## 3. Quick start

One command, on a freshly prepared server:

```bash
curl -fsSL https://raw.githubusercontent.com/MASolutionExpert/aiStudio-Myportfolio/main/install.sh | sudo bash
```

The bootstrap resolves the selected Candidate or Stable release and downloads that release's own deployment CLI (not the moving main branch). The CLI asks for the domain, certificate contact email, application port and first administrator credentials, then performs the installation.

### Non-interactive installation

Every flag, one command:

```bash
curl -fsSL https://raw.githubusercontent.com/MASolutionExpert/aiStudio-Myportfolio/main/install.sh | sudo bash -s -- \
  --domain=example.com \
  --email=admin@example.com \
  --admin-user=admin \
  --admin-password='change-me-now' \
  --port=3000 \
  --channel=stable \
  --release=v0.5.3 \
  --unattended
```

### Flags

| Flag | Meaning |
|---|---|
| `--domain=<name>` | Public domain name. Required for a TLS installation; it becomes `DOMAIN` and `APP_URL`. |
| `--email=<address>` | Contact address for the Let's Encrypt certificate (and the administrator e-mail). |
| `--admin-user=<name>` | Username of the first administrator. Default `admin`. |
| `--admin-password=<secret>` | Password of the first administrator. Prefer the interactive hidden prompt; command-line values may be visible in process listings. Generated and printed when omitted. |
| `--port=<port>` | Local port the application listens on. Default `3000`; it is bound to `127.0.0.1` only. |
| `--channel=candidate|stable` | Which release line to install. `candidate` = newest `vX.Y.Z-rc.N`, `stable` = newest approved `vX.Y.Z`. Default `candidate`. |
| `--release=<tag>` | Install one exact release tag (for example `v0.5.3` or `v0.5.3-rc.37`). Wins over `--channel`. |
| `--no-tls` | Do not request a certificate and do not enable the HTTPS redirect. The site is then served over plain HTTP. |
| `--unattended` | Never ask a question; every value comes from the flags. |
| `--yes` | Explicitly confirms destructive Restore/Uninstall operations in automation. Use only after reviewing the target. |
| `--help` | Print the usage and exit. |
| `--version` | Print the installer version and exit. |

## 4. What the installer does

1. **Detects the environment** — distribution (Ubuntu/Debian), CPU architecture (`x86_64` → `linux-x64`, `aarch64` → `linux-arm64`) and that systemd is running as PID 1.
2. **Installs the host packages** — `nginx`, `certbot`, `ca-certificates`, `curl`, `tar`, `coreutils` (`sha256sum`) and `sqlite3` through the distribution package manager.
3. **Creates the `portfolio` system user** — an unprivileged, non-login user and group that owns the data directories.
4. **Creates the directory layout** — `/opt/portfolio/releases`, `/etc/portfolio`, `/var/lib/portfolio/data/database`, `/var/lib/portfolio/data/storage`, `/var/lib/portfolio/backups`.
5. **Resolves the release** — the newest candidate through the release feed, the newest stable through the GitHub API, or the exact tag given with `--release`.
6. **Downloads the runtime pack** for the detected architecture — `portfolio-server-<tag>-linux-<arch>.tar.gz` — from the GitHub Release.
7. **Verifies the SHA-256 manifest** shipped with the release (`portfolio-server-<tag>-linux-<arch>.tar.gz.sha256`). A mismatch aborts the installation; nothing is unpacked and no existing installation is touched.
8. **Unpacks the pack** into `/opt/portfolio/releases/<version>/` and points the symlink `/opt/portfolio/current` at it.
9. **Writes `/etc/portfolio/portfolio.env`** (mode 640) — `SESSION_SECRET` is generated once as 64 hex characters and is never overwritten on a later run; the remaining values come from the flags.
10. **Installs the systemd unit** `/etc/systemd/system/portfolio.service`, reloads systemd and enables the service.
11. **Applies the Prisma migrations** (`prisma migrate deploy`) with the Node runtime bundled in the pack.
12. **Seeds the content and the first administrator** — the seed is idempotent, it never overwrites existing CMS records, and the administrator is created only when no administrator exists yet.
13. **Starts the service and waits for readiness** — the installer polls `GET /api/healthz` (liveness) and `GET /api/readyz` (readiness) until they answer `200`.
14. **Installs the nginx site** and issues the Let's Encrypt certificate with `certbot`, then enables the HTTP → HTTPS redirect (skipped with `--no-tls`).
15. **Prints the summary** — installed version, public URL, admin URL, data locations and the commands to use next.

## 5. Everyday commands

The `portfolio` command is installed at `/usr/local/bin/portfolio`.

| Command | What it does |
|---|---|
| `portfolio status` | Service state, installed version, `/api/healthz` and `/api/readyz` results, disk usage. |
| `portfolio update [--release=<tag>]` | Downloads a new runtime pack, takes a verified backup, migrates, health-checks and rolls back automatically on failure. |
| `portfolio rollback [--release=<tag>]` | Switches to a previously installed code release after a pre-rollback backup and readiness check; it does not reverse database migrations. |
| `portfolio logs [--follow]` | The systemd journal of the application. |
| `portfolio backup` | Consistent SQLite snapshot + media + configuration into one checksummed archive. |
| `portfolio restore <file>` | Verifies an archive, restores it, restarts the service and health-checks the result. |
| `portfolio doctor` | Diagnoses a broken installation: service, permissions, configuration, endpoints, disk. |
| `portfolio uninstall [--purge]` | Removes the service, the nginx site and the installed files. |
| `portfolio version` | The installed version. |
| `portfolio install [flags]` | First-time installation (the same work as `install.sh`). |

## 6. Where the data lives

| Path | Contents |
|---|---|
| `/var/lib/portfolio/data/database/portfolio.sqlite` | The SQLite database (WAL mode). Never touched by an update. |
| `/var/lib/portfolio/data/storage/` | Uploaded media: `images/`, `videos/`, `documents/`, `thumbnails/`, `generated/`, `temp/`. |
| `/var/lib/portfolio/backups/` | Backup archives and their SHA-256 manifests. |
| `/etc/portfolio/portfolio.env` | Configuration and secrets (mode 640, `root:portfolio`). |
| `/opt/portfolio/current` | Symlink to the active release under `/opt/portfolio/releases/<version>/`. |
| `/etc/systemd/system/portfolio.service` | The systemd unit of the application. |

The rule is simple: the release is code, the data is data. An update replaces
`/opt/portfolio/current` and nothing else.

## 7. Backup and restore

```bash
sudo portfolio backup
sudo portfolio restore /var/lib/portfolio/backups/portfolio-backup-v0.5.3-20261210T083600Z.tar.gz
```

A backup is a single `tar.gz` written to `/var/lib/portfolio/backups/`, next to a
`.sha256` manifest. It contains:

* a consistent SQLite snapshot (taken with the SQLite backup API while the service runs),
* the complete media directory,
* the configuration file `portfolio.env` (secrets included — treat the archive as sensitive).

portfolio restore requires the checksum manifest, rejects unsafe archive paths and links, validates the SQLite database, and creates a separate pre-restore backup before touching the live data. It replaces the database, media and configuration as one controlled operation, then runs a readiness check. If the restored service fails, it attempts to put the previous files back. A successful restore leaves the pre-restore backup available for recovery. See [docs/OPERATIONS.md](docs/OPERATIONS.md).

## 8. Uninstall

```bash
sudo portfolio uninstall          # removes the installation, keeps the data
sudo portfolio uninstall --purge  # also removes the data and the secrets
```

portfolio uninstall asks for confirmation, stops and disables the service, removes the systemd unit and nginx site, and deletes /opt/portfolio and /usr/local/bin/portfolio. The database, media, backups and /etc/portfolio/portfolio.env are **kept**.

--purge additionally deletes /var/lib/portfolio (database, media, backups) and /etc/portfolio. It requires typing PURGE interactively. --yes can bypass the prompt for automation, so use it only after reviewing the exact target. This is irreversible — take a backup and copy it off the server first.

## 9. Troubleshooting

| Symptom | First command | Likely cause and fix |
|---|---|---|
| The service does not start | `sudo journalctl -u portfolio -n 100 --no-pager` | A failed migration, an unwritable data directory or a missing file in the pack. Check the last error, then `sudo portfolio doctor`. |
| The domain does not resolve | `dig +short example.com` | The A record is missing, points to the old server or was not propagated. Fix the DNS; the certificate cannot be issued before it resolves. |
| The certificate fails | `sudo certbot certificates`, `sudo ss -ltnp \| grep :80` | Port 80 is closed by the firewall or the provider, or DNS does not resolve to this host. Open port 80 and re-run the installer. |
| The disk is full | `df -h` | Old release directories and backups fill the volume. Remove unused releases under `/opt/portfolio/releases/` and prune old backups. |
| Readiness reports `unready` | `curl -s http://127.0.0.1:3000/api/readyz` | The database file or the storage directory is not writable by the `portfolio` user, or the SQLite file is corrupted. The JSON body names the failing check. |
| The update failed | `sudo portfolio doctor` | The update rolls back automatically to the previous release. The failed attempt is described in the journal; fix the cause and retry. |
| The site returns 502 | `sudo systemctl status portfolio` | The application is not listening on the configured port, or the nginx site points at the wrong port. |

## 10. Security notes

* The **first administrator password** is only used when the very first administrator is created. It is never applied to an existing account — change it later from `/admin` (or reset it through the admin API).
* `SESSION_SECRET` is **generated once** and must be preserved. Losing it invalidates every administrator session and every signed token; never regenerate it casually.
* `/etc/portfolio/portfolio.env` **holds secrets** (`SESSION_SECRET`, the bootstrap password, a possible `REDIS_URL`). Its mode is 640 and it is owned by `root:portfolio`. Backups inherit that sensitivity — store them encrypted off the server.
* The service runs as the **unprivileged** `portfolio` user. The application never runs as root and never needs write access outside `/var/lib/portfolio`.
* **HTTPS is mandatory** unless the installation was created with `--no-tls`. Let's Encrypt certificates are renewed automatically by the `certbot` timer; check the renewal in `sudo certbot certificates`.
* **Redis is optional.** With an empty `REDIS_URL` the application falls back to its bounded in-process cache. Adding Redis later is transparent and requires no restart of the release model — see [docs/OPERATIONS.md](docs/OPERATIONS.md).
* The application binds to `127.0.0.1`; only nginx reaches it. Keep the port closed in the firewall.

## 11. Development

```bash
cp .env.example .env
npm ci
npm run db:deploy     # apply the migrations to the local SQLite file
npm run seed          # idempotent content + first administrator
npm run dev           # http://localhost:3000
```

| Command | Purpose |
|---|---|
| `npm run dev` | Development server on port 3000 (`0.0.0.0` bound, so it is reachable from a phone on the same network). |
| `npm run check` | `typecheck` + `lint` + `test` — the full local gate. |
| `npm run build` | `prisma generate` + `next build` — the production build used by CI. |
| `npm run seed` | `tsx scripts/seed.ts` — idempotent seed of the CMS content. |
| `npm run db:deploy` | `prisma migrate deploy` — applies `prisma/migrations/` to the local database. |
| `npm run db:studio` | Prisma Studio. |

The local database lives in `data/database/portfolio.sqlite` and the local media in
`data/storage/` (see `.env.example`). Port 3000 is the development port; the production
service listens on the configured port, bound to `127.0.0.1`, behind nginx.

## 12. Documentation

* [docs/INSTALL.md](docs/INSTALL.md) — the manual, step-by-step installation, the exact files written, and the migration from the previous Docker-based deployment.
* [docs/OPERATIONS.md](docs/OPERATIONS.md) — the runbook: updates, backups, certificates, monitoring, scaling and incidents.
* [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) — the application architecture.
* [docs/RELEASE-PROCESS.md](docs/RELEASE-PROCESS.md) — the candidate → approval → stable release model.
* [ROADMAP.md](ROADMAP.md) — the ordered repair and performance roadmap.
* [STATUS.md](STATUS.md) — current implementation and verification status.

Releases: https://github.com/MASolutionExpert/aiStudio-Myportfolio/releases
