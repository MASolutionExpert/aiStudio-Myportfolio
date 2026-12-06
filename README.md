# Portfolio — Next.js Portfolio & Lightweight CMS

Next.js App Router, SQLite + Prisma ORM, Redis, Docker Compose. Production deployment targets Ubuntu and Debian servers.

## Install

Supported: Ubuntu 22.04/24.04 and Debian 12/13, amd64 or arm64.

Run the installer from an interactive terminal:

```bash
# public-repo-ok: public repository bootstrap script
curl -fsSL https://raw.githubusercontent.com/MASolutionExpert/aiStudio-Myportfolio/main/install.sh | sudo bash
```

The installer installs the host prerequisites (Docker + Compose v2, nginx, certbot, jq, sqlite3), downloads the newest CI-passed candidate bundle, verifies every bundled file against its SHA-256 manifest, installs the `portfolio` command, and opens the menu. It does not install or update the application until you choose an action.

**No access token is required.** The application image is pulled anonymously from GHCR. When the container package is private, the installer builds the released source tree on the server instead, so a deployment never depends on a personal access token.

Choose **Install** and answer the prompts for domain (optional), HTTPS, certificate email when needed, application port, and initial administrator email/password. The password is entered twice. Nginx and Certbot are installed only for a domain-based deployment.

### Installer options

```bash
# Provision a server without a single question
PORTFOLIO_DOMAIN=example.com PORTFOLIO_ADMIN_PASSWORD=change-me sudo -E bash install.sh --unattended

# Build the application image on this server instead of pulling it
sudo portfolio update --mode=source

# Switch the image source of an existing installation
sudo portfolio mode
```

## Manage the server

Run:

```bash
portfolio
```

The interactive menu provides:

- **Install** — guided first install; detects and safely resumes an interrupted setup.
- **Update** — install the latest tested candidate only when explicitly selected.
- **Downgrade** — switch to the latest owner-approved Stable release.
- **Status / Health** — inspect containers and application readiness.
- **Live Logs** — follow application logs.
- **Diagnostics** — create a redacted diagnostic archive.
- **Backup** — create and verify a SQLite and media backup.
- **Release List** — list retained candidates and Stable releases.
- **Rollback** — restore the previous deployment configuration.
- **Repair** — restart the currently configured image without pulling a replacement image.
- **Image source** — choose between pulling the image CI built and building the released source on the server.

The bootstrap command can be run again when the installer itself needs to be refreshed. It updates the manager scripts without deleting the application's `.env` file or Docker data volumes.

## Backup and data safety

Backups run on the **host**, directly against the Docker volume mountpoints. The process uses the host's SQLite `.backup` command to take a consistent snapshot while the application is running, archives persistent media, calculates SHA-256, and performs an isolated restore/integrity check.

The backup process does not start an application container, does not use the configured application image, and does not pull from Docker Hub. Therefore a legacy local image such as `portfolio-app:latest` cannot block backup or update.

Verified backups are stored under:

```text
/var/lib/portfolio/backups
```

Application data remains in persistent Docker volumes. Update and downgrade stop before changing the deployment if backup or restore verification fails. Changing an application image does not automatically reverse Prisma/SQLite schema migrations; a database restore may be needed if an older application is incompatible with a newer schema.

## Release policy

There is one development branch: `main`. Each successful push runs the quality gate, builds an immutable candidate image, and publishes a numbered GitHub Pre-release. Older candidates remain available.

The server never updates automatically. After the owner approves a tested candidate, the exact candidate image is promoted to Stable without rebuilding it. No server operator needs Git, branches, tags, or a personal access token.

Releases: https://github.com/MASolutionExpert/aiStudio-Myportfolio/releases

## Local development

```bash
cp .env.example .env
npm ci
npm run db:deploy
npm run seed
npm run dev
```

Run `npm run deploy:verify` for typecheck, lint, tests, and production build.
