# Changelog

All notable changes to this project will be documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.2.0-pre] — Staging (`develop`)
### Added
- Automated Pre-Release staging pipeline (`prerelease.yml`) targeting `develop` with GHCR `:prerelease` tagging and QA release checklist.
- Automated Dependabot updates (npm & GitHub Actions) targeting `develop`, plus PR template and `CODEOWNERS`.

## [0.1.0] — Initial Stable Production Baseline (`main`)
### Added
- Full-stack Next.js 15 App Router portfolio and headless CMS with Cherry Red design tokens (`#B3264A`).
- SQLite WAL persistence via Prisma ORM, Redis caching with bounded LRU fallback, and Argon2id single-tier `/admin` authentication with immutable audit events.
- Modern Full-Stack Tech Stack section (`simple-icons` official vector logos) with full Admin CRUD and dynamic `/#projects`, `/#stack`, `/#solutions`, `/#experience`, `/#impact`, and `/contact` navigation.
- Streamed HTTP Range (`206`/`416`) media delivery, WAL-safe SQLite backup & restore verification scripts, multi-stage `Dockerfile`, and Coolify/Dokploy `docker-compose.yml`.
- Automated GitHub Actions CI/CD (`ci.yml`, `prerelease.yml`, `release.yml`) and comprehensive local, Docker, and Coolify documentation.
