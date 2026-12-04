# Mohammadreza Alborzi — Portfolio & Lightweight CMS

Next.js, SQLite + Prisma ORM, and Redis. Deployment target: Ubuntu Server with Docker Compose.

## Install

On a fresh Ubuntu 22.04 / 24.04 or Debian 12 / 13 server, run this single command:

```bash
# public-repo-ok: public repository bootstrap script
curl -fsSL https://raw.githubusercontent.com/MASolutionExpert/aiStudio-Myportfolio/main/install.sh -o /tmp/portfolio-install.sh && sudo bash /tmp/portfolio-install.sh
```

This one-line command downloads the public bootstrap entrypoint. It finds the latest CI-passed candidate release, downloads the versioned deployment bundle and verifies its SHA-256 manifest **before installing it**. It installs and verifies the core server prerequisites (Docker Engine, Docker Compose v2, curl, jq, OpenSSL and sudo) before opening the main menu. Supported systems are Ubuntu and Debian on amd64 and arm64.

Choose **Install** from the menu to enter the domain (optional for local-only HTTP), HTTPS choice, certificate email when needed, application port, and initial administrator email/password. Nginx and Certbot are installed only when a domain-based deployment needs them. The initial administrator password must be 8–128 characters and is entered twice. Letters, numbers, and common punctuation are supported; spaces, quotes, backslashes, and `# Mohammadreza Alborzi — Portfolio & Lightweight CMS

Next.js, SQLite + Prisma ORM, and Redis. Deployment target: Ubuntu Server with Docker Compose.

## Install

On a fresh Ubuntu 22.04 / 24.04 or Debian 12 / 13 server, run this single command:

```bash
# public-repo-ok: public repository bootstrap script
curl -fsSL https://raw.githubusercontent.com/MASolutionExpert/aiStudio-Myportfolio/main/install.sh -o /tmp/portfolio-install.sh && sudo bash /tmp/portfolio-install.sh
```

This one-line command downloads the public bootstrap entrypoint. It finds the latest CI-passed candidate release, downloads the versioned deployment bundle and verifies its SHA-256 manifest **before installing it**. It installs and verifies the core server prerequisites (Docker Engine, Docker Compose v2, curl, jq, OpenSSL and sudo) before opening the main menu. Supported systems are Ubuntu and Debian on amd64 and arm64.

Choose **Install** from the menu to enter the domain (optional for local-only HTTP), HTTPS choice, certificate email when needed, application port, and initial administrator email/password. Nginx and Certbot are installed only when a domain-based deployment needs them.  are excluded to prevent Docker Compose `.env` interpolation issues.

The bootstrap prepares the server and opens the menu; it does not install or update the application until you choose an action.

## Manage the server

Run `portfolio` to open the TUI menu. The command is installed before the first menu appears and requests sudo internally for privileged operations.

- **Install** — guided first-time installation. If an earlier attempt stopped midway, Install detects the incomplete state and attempts a safe recovery without deleting persistent data.
- **Repair** — restart and verify the exact configured release after an interrupted or stopped deployment.
- **Update** — install the latest CI-passed candidate. The server does not update until you select this.
- **Downgrade** — switch to the latest owner-approved Stable application image. A backup is created first.
- **Status / Health** — container state and application readiness.
- **Live Logs** — follow application and service logs.
- **Diagnostics Report** — collect health checks, container status, recent logs, Docker journal, disk/memory information and a redacted environment summary.
- **Backup** — create a database and media backup in an isolated one-off container, verify its checksum and test restore, then save it on the host under `/var/lib/portfolio/backups`.
- **Release List** — see available candidates and Stable versions.
- **Rollback** — restore the previous image/configuration snapshot.

Diagnostic archives are saved under `/var/lib/portfolio/reports`. Review the archive before sharing it. Environment secrets are redacted; logs may still contain operational or personal information.

## Release policy

There is only one development branch: `main`. Every successful push runs the quality gate, builds a numbered immutable candidate image and publishes a retained GitHub Pre-release (for example `v0.5.3-rc.1`, then `v0.5.3-rc.2`). Older candidates remain available.

The server stays on its current version until Update is explicitly selected. After the owner approves a tested candidate, the maintainer promotes that exact image to a green Latest Stable release. Promotion does not rebuild the image. No server operator needs to use Git, create tags, select branches/channels, or manually publish a GitHub Release.

Releases: https://github.com/MASolutionExpert/aiStudio-Myportfolio/releases

## Data safety

Database and uploaded media use persistent Docker volumes. Verified update/downgrade backups are also copied to the host under `/var/lib/portfolio/backups` before switching the application image. Downgrading the image does not automatically reverse Prisma/SQLite schema migrations. If the older application is incompatible with the migrated schema, restore the matching pre-update database and media backup.

## Local development

```bash
cp .env.example .env
npm ci
npm run db:deploy
npm run seed
npm run dev
```

Run `npm run deploy:verify` for typecheck, lint, tests and production build.
