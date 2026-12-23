# Project Status

Last updated: 2026-12-23

## Current state

- Active repair branch: `repair/phase-1-operations`
- Target base: `main`
- Current work: Phase 1 — deployment and data-safety repair
- Stable branch: unchanged
- Production servers: not accessed or modified

## Phase 1 changes in progress

- [x] Pin installer CLI download to the selected Candidate/Stable release tag.
- [x] Validate release tags and runtime archive paths before extraction.
- [x] Make backup creation fail if database, media or configuration copy fails.
- [x] Require and verify backup checksum manifests.
- [x] Validate archive structure and SQLite integrity before restore.
- [x] Add pre-restore backup and replacement of database, media and configuration.
- [x] Add rollback of the restore file swap if readiness fails.
- [x] Preserve secrets and user data on normal uninstall; require confirmation.
- [x] Add explicit code-release rollback command with pre-rollback backup.
- [x] Make doctor return a failing exit status when checks fail.
- [x] Fail closed when TLS issuance fails; validate domain, port and config directory permissions.
- [ ] Run CI shell, typecheck, lint, Vitest and production build on the repair branch.
- [ ] Review CI logs and fix any regression.
- [ ] Open/verify a Candidate artifact for operator testing (depends on release workflow support).
- [ ] Final Phase 1 report and approval to proceed.

## Performance requirement

This is a public portfolio and showcase. Performance is a release requirement, not a cosmetic enhancement. Later phases must establish repeatable baselines and measure:
- public route TTFB and server render latency,
- client JavaScript and CSS transfer size,
- image format, dimensions and loading strategy,
- database query count/latency and cache effectiveness,
- memory, CPU and cold-start behavior on the target runtime.

Do not add heavyweight dependencies or introduce unnecessary client-side rendering. Performance changes must be backed by before/after measurements.

## Verification caveat

No production server has been accessed. Local container network access to GitHub is unavailable in this session; branch-level GitHub Actions is the required execution environment for repository tests. No change is considered verified until its CI result and logs have been inspected.
