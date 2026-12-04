# Mohammadreza Alborzi — Portfolio & Lightweight CMS

Next.js, SQLite + Prisma ORM, and Redis. Deployment target: Ubuntu Server with Docker Compose.

## Release workflow

One development branch: main. Every successful push to main passes CI, builds an immutable image (sha-<commit>) and publishes a retained GitHub Pre-release (pre-<12-char-sha>). Older Pre-releases remain visible and installable. After the owner tests and approves a specific build, a version tag is created on that exact commit. Stable promotion reuses the exact tested image without rebuilding, publishes version/stable/latest container tags, and marks the GitHub release as Latest.

Releases: https://github.com/MASolutionExpert/aiStudio-Myportfolio/releases

## Fresh installation — Ubuntu 22.04 / 24.04

Clone the public repository first. No GitHub token or manual Docker setup is required:

```bash
sudo apt-get update && sudo apt-get install -y git
git clone --depth 1 https://github.com/MASolutionExpert/aiStudio-Myportfolio.git
cd aiStudio-Myportfolio
sudo bash scripts/install.sh install --channel prerelease --domain example.com --email admin@example.com
```

For HTTP-only testing, use --no-tls and omit --email. For production, select --channel stable. The installer installs Docker/Compose prerequisites, generates secrets, configures persistent volumes and (when a domain is supplied) Nginx/Let's Encrypt. It downloads deployment files from the selected immutable release tag, not moving main.

To pin an older test build during installation, add --version pre-<12-char-sha> to the install command. The initial administrator password is saved in /root/portfolio-admin-credentials.txt with root-only permissions. Keep it private. Updates preserve .env, administrator credentials, database, media and backup volumes.

## Release selection and updates

```bash
sudo portfolio list
sudo portfolio list prerelease
sudo portfolio list stable
sudo portfolio update
sudo portfolio update --version pre-0123456789ab
sudo portfolio update --version v0.7.0
```

update follows the channel selected at installation. It does not switch channels: Pre-release servers stay on Pre-release; Stable servers stay on Stable. --version pins a release within that channel.

## Publishing Stable (owner approval required)

1. Open Releases and select the exact Pre-release tested on the server.
2. Copy its full commit SHA from the release notes.
3. From a local clone, create and push a version tag on that exact SHA:

```bash
git fetch origin main --tags
git tag -a v0.7.0 FULL_TESTED_COMMIT_SHA -m "Release v0.7.0"
git push origin v0.7.0
```

4. Actions reruns CI, verifies the matching Pre-release image, promotes it without rebuilding, and publishes the green Latest Stable release.

Never tag the newest main commit unless it is the exact tested commit. Never publish Stable without explicit owner approval.

## Server commands

```bash
sudo portfolio status
sudo portfolio logs
sudo portfolio doctor
sudo portfolio backup
sudo portfolio rollback
```

rollback restores the previous image/configuration snapshot. If a release ran a database migration, restoring the old image alone may not reverse it; a matching database backup may also be required.

## CI verification

The quality workflow validates installer syntax/self-checks, documented command examples, Compose configuration, Prisma migrations against an ephemeral database, TypeScript, ESLint, Vitest, production build, and HTTP readiness/security probes. Image publication runs only after CI succeeds.

## Local development

```bash
cp .env.example .env
npm ci
npm run db:deploy
npm run seed
npm run dev
```

Run npm run deploy:verify for typecheck, lint, tests and production build.
