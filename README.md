# Mohammadreza Alborzi — Portfolio & Lightweight CMS

Full-stack portfolio and lightweight CMS built with Next.js, SQLite + Prisma, and Redis. Deployed on Ubuntu with Docker Compose.

## Release and deployment model

This is intentionally a **single-branch project**. All development happens on `main`.

1. Every push to `main` runs the quality gate, builds an immutable image tagged with the commit SHA, and publishes a GitHub **Pre-release**.
2. Install/update the **test** instance using the pre-release channel.
3. After the owner tests and approves that exact commit, create a stable version tag such as `v0.6.0` on that commit in GitHub.
4. The tag workflow promotes the already-built SHA image to the stable tags. It does not rebuild the application.
5. The production instance only follows the stable channel.

Never use `:latest` as a deployment channel. Pre-release and stable images are separate.

## Install

On Ubuntu 22.04/24.04, run the installer directly from the repository:

```bash
curl -fsSL https://raw.githubusercontent.com/MASolutionExpert/aiStudio-Myportfolio/main/scripts/install.sh | sudo bash -s -- install --channel prerelease --domain example.com --email admin@example.com
```

For a stable production installation, use `--channel stable`.

## Update and operations

```bash
sudo portfolio update
sudo portfolio status
sudo portfolio logs
sudo portfolio doctor
sudo portfolio backup
sudo portfolio rollback
```

The selected channel is stored on the server. Test updates resolve the latest GitHub pre-release; stable updates resolve the latest stable GitHub release. The installer must preserve the existing `.env`, database, media and backup data across updates.

## Release verification

CI runs typecheck, lint, unit/integration tests, production build and installer checks before publishing a pre-release image. A stable tag is only a promotion request; it must point to a commit that already has a successful pre-release build and has been tested by the owner.

## Local development

```bash
cp .env.example .env
npm ci
npm run db:deploy
npm run seed
npm run dev
```

`npm run deploy:verify` runs typecheck, lint, tests and production build.
