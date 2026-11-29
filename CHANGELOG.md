# Changelog

All notable changes to this project will be documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.2.0] — Unified Portfolio CMS, Network Channels & Single Docker DevOps
### Added
- **Admin CMS Network Channels Editor:** Full CRUD management for social/contact channels with official brand vector icons (`github`, `linkedin`, `telegram`, `whatsapp`, `email`, `x`, `instagram`, `youtube`, `website`), plus footer cleanup removing the legacy static `DIRECT INQUIRIES` column.
- **Reliable JSON Admin Auth Endpoints:** Dedicated `/api/admin/auth/login`, `/setup`, and `/logout` routes for clean client auth handling under reverse proxies and iframes.
- **Unified Single Docker Architecture & `scripts/ubuntu.sh`:** Single `docker-compose.yml` compatible identically with Ubuntu Server (`sudo bash scripts/ubuntu.sh` / `update`) and Coolify GUI deployments.
- **CI/CD Pipelines:** Automated `ci.yml`, `prerelease.yml` (`develop`), and `release.yml` (`main`) workflows with GHCR container tagging and Coolify webhook support.
### Removed
- Consolidated redundant documentation and scripts into a lean, lightweight repository layout.

## [0.1.0] — Initial Stable Production Baseline (`main`)
### Added
- Full-stack Next.js 15 App Router portfolio and headless CMS with Cherry Red design tokens (`#B3264A`).
- SQLite WAL persistence via Prisma ORM, Redis caching with bounded LRU fallback, and Argon2id single-tier `/admin` authentication with immutable audit events.
- Modern Full-Stack Tech Stack section (`simple-icons` official vector logos) with full Admin CRUD and dynamic `/#projects`, `/#stack`, `/#solutions`, `/#experience`, `/#impact`, and `/contact` navigation.
- Streamed HTTP Range (`206`/`416`) media delivery, WAL-safe SQLite backup & restore verification scripts, multi-stage `Dockerfile`, and Coolify/Dokploy `docker-compose.yml`.
- Automated GitHub Actions CI/CD (`ci.yml`, `prerelease.yml`, `release.yml`) and comprehensive local, Docker, and Coolify documentation.
