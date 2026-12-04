# Mohammadreza Alborzi — Portfolio & Lightweight CMS

Next.js, SQLite + Prisma ORM, and Redis. Deployment target: Ubuntu Server with Docker Compose.

## Install

On a fresh Ubuntu 22.04 / 24.04 server, run this single command:

```bash
# public-repo-ok: public repository bootstrap script
sudo apt-get update && sudo apt-get install -y ca-certificates curl && curl -fsSL https://raw.githubusercontent.com/MASolutionExpert/aiStudio-Myportfolio/main/scripts/bootstrap.sh -o /tmp/portfolio-bootstrap.sh && sudo bash /tmp/portfolio-bootstrap.sh
```

The installer opens an interactive terminal menu. On first installation it asks for the domain (optional for local-only HTTP), TLS choice, certificate email when HTTPS is enabled, application port, and initial administrator email/password. The initial administrator password must be 8–64 characters using English letters and numbers only; it is entered twice for confirmation. It installs and configures Docker, Compose, Nginx and TLS as needed, generates application secrets, applies migrations and checks application readiness.

The bootstrap downloads the installer from the latest CI-passed candidate release, not directly from an unverified development commit.

## Manage the server

Run `sudo portfolio` to open the TUI menu.

- **Install** — guided first-time installation.
- **Update** — install the latest CI-passed candidate. The server does not update until you select this.
- **Downgrade** — switch to the latest owner-approved Stable application image. A backup is created first.
- **Status / Health** — container state and application readiness.
- **Live Logs** — follow application and service logs.
- **Diagnostics Report** — collect health checks, container status, recent logs, Docker journal, disk/memory information and a redacted environment summary.
- **Backup** — create a database and media backup.
- **Release List** — see available candidates and Stable versions.
- **Rollback** — restore the previous image/configuration snapshot.

Diagnostic archives are saved under `/var/lib/portfolio/reports`. Review the archive before sharing it. Environment secrets are redacted; logs may still contain operational or personal information.

## Release policy

There is only one development branch: `main`. Every successful push runs the quality gate, builds a numbered immutable candidate image and publishes a retained GitHub Pre-release (for example `v0.5.3-rc.1`, then `v0.5.3-rc.2`). Older candidates remain available.

The server stays on its current version until Update is explicitly selected. After the owner approves a tested candidate, the maintainer promotes that exact image to a green Latest Stable release. Promotion does not rebuild the image. No server operator needs to use Git, create tags, select branches/channels, or manually publish a GitHub Release.

Releases: https://github.com/MASolutionExpert/aiStudio-Myportfolio/releases

## Data safety

Database, uploaded media and backups use persistent Docker volumes. Updates and downgrades create a backup before switching the application image. Downgrading the image does not automatically reverse Prisma/SQLite schema migrations. If the older application is incompatible with the migrated schema, restore the matching pre-update database and media backup.

## Local development

```bash
cp .env.example .env
npm ci
npm run db:deploy
npm run seed
npm run dev
```

Run `npm run deploy:verify` for typecheck, lint, tests and production build.
