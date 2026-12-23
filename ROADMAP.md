# Roadmap

The project is being repaired in ordered, reviewable phases. Every phase is developed on a feature branch, tested in CI, published as a versioned candidate where the release workflow supports it, and reported before the next phase begins. Stable promotion requires explicit owner approval.

## Phase 1 — Deployment and data safety

- Reliable backup and exact restore of SQLite, media and secrets.
- Mandatory checksum and archive validation.
- Pre-restore backup and automatic file rollback on failed readiness.
- Safe uninstall with data preservation by default and explicit purge confirmation.
- Release-pinned installer CLI, strict tag validation and safe runtime extraction.
- Explicit application-code rollback command.
- TLS failure must not be reported as a successful secure installation.
- Doctor must return non-zero when diagnostics fail.

## Phase 2 — CI/CD and release governance

- Feature-branch workflow compatible with the approved development process.
- Quality gate on x64 and ARM64.
- Shell contract, TypeScript, lint, Vitest, Playwright E2E and production build.
- Secret scanning, dependency review and pinned GitHub Actions.
- Candidate publication for an approved feature-branch build without changing `main`.
- Stable promotion only after owner acceptance.

## Phase 3 — Backend security and performance

- Production configuration fail-fast and session-secret validation.
- Authentication, CSRF, rate limiting, upload and audit hardening.
- Query and caching review; avoid N+1 and redundant database work.
- Server rendering and client-component boundary review.
- Image optimization, cache headers, compression and static asset delivery.
- Establish measured performance budgets and regression checks.

## Phase 4 — Dependencies and documentation

- Review all open dependency PRs against compatibility and runtime behavior.
- Keep Prisma 6 unless a separately tested Prisma 7 migration is justified.
- Update dependencies in small, independently testable groups.
- Align README, installer guide, operations runbook, security policy and agent instructions.
- Add an explicit repository license after owner confirmation of the intended terms.

## Phase 5 — Installation and operational acceptance

- Test clean installs on supported Ubuntu and Debian versions.
- Test x64 and ARM64 runtime packs.
- Exercise update, rollback, backup, restore, uninstall and recovery paths.
- Measure cold start, steady-state latency, RAM, CPU and disk use.
- Produce a verified operator report and a candidate ready for server-side acceptance testing.

## Global constraints

- Never commit secrets, real user data, server addresses or `.env` files.
- Never access or modify production servers without explicit authorization.
- Never merge a candidate into `main` or promote Stable without explicit owner approval.
- Never claim a test or operational action succeeded without inspecting its result.
