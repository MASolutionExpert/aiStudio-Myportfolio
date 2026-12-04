# Mohammadreza Alborzi — Portfolio & Lightweight CMS

Full-stack portfolio and lightweight CMS powered by Next.js, SQLite + Prisma ORM, and Redis. Deployment target: Ubuntu Server with Docker Compose.

## Deployment and release model

This is a deliberately simple **single-branch** project: all code changes go to `main`.

- Every push to `main` runs the quality gate, builds an immutable container image identified by the commit SHA, and publishes a GitHub **Pre-release**.
- The owner installs that pre-release on the test instance and verifies it.
- Only after explicit approval is a stable version tag (for example `v0.6.0`) created on the exact tested commit.
- GitHub Actions promotes the existing SHA image to the stable version tag and `:stable` tag. It does not rebuild the application.
- Test servers follow pre-releases. Production follows stable releases. Do not deploy `:latest`.

## Fresh Ubuntu installation

Ubuntu 22.04/24.04, 64-bit, root access, and DNS pointed at the server:

```bash
git clone https://github.com/MASolutionExpert/aiStudio-Myportfolio.git
cd aiStudio-Myportfolio
sudo bash scripts/install.sh install --channel prerelease --domain example.com --email admin@example.com
```

For production, select `--channel stable`. For HTTP without Let's Encrypt, use `--no-tls`. The installer installs Docker/Compose prerequisites, generates secrets, configures persistent volumes, and waits for the application readiness endpoint.

The first administrator password is generated once and saved in `/root/portfolio-admin-credentials.txt` with root-only permissions. Existing administrator accounts are never overwritten by an update.

## Everyday server commands

```bash
sudo portfolio update
sudo portfolio status
sudo portfolio logs
sudo portfolio doctor
sudo portfolio backup
sudo portfolio rollback
```

The selected channel is stored in the server's `.env`; `portfolio update` does not switch channels. It preserves the environment file, database and media volumes, and creates a backup before updating.

## CI verification

The quality workflow runs installer syntax/self-checks, documentation command checks, Compose validation, Prisma migrations against an ephemeral database, TypeScript, ESLint, Vitest, production build, and HTTP readiness/security probes.

## Local development

```bash
cp .env.example .env
npm ci
npm run db:deploy
npm run seed
npm run dev
```

Run `npm run deploy:verify` for typecheck, lint, tests and production build.
