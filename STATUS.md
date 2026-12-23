# Project Status

## Current repair branch
`repair/phase-2-ci-validation`

## Current pull request
PR #41 — open, Draft, targeting `main`.
No merge, stable release, or production-server change has been performed.

## Current phase
Phase 2 — CI/CD and release governance. The complete CI quality run is green; runtime acceptance and release-pack verification remain open.

## Latest verified commit
`448822fda7bfaa32d37d5bc178a1246ae5722406`

## Latest CI result
Run [51431955978](https://github.com/MASolutionExpert/aiStudio-Myportfolio/actions/runs/51431955978) completed successfully for the exact commit above.

Passed jobs:
- Dependency vulnerability audit — success.
- Full-history Gitleaks scan — success.
- Quality gate x64 — success, including shell contract, Prisma migration, deterministic seed, TypeScript, ESLint, Vitest, production build, live HTTP probes, and Playwright E2E.
- Quality gate arm64 — success, including the same checks.

The dependency audit job generated, installed, and audited a refreshed `package-lock.json`. The workflow then committed that exact artifact to the repair branch as `dfa950584c350f2b91059602b8c6f20cfeb705db`; the checked-in lockfile now contains Tailwind/PostCSS 4.3.5 and no longer contains the vulnerable transitive `tar` package.

## Implemented repair work
- Backup now fails closed on missing source data, database validation, archive, or checksum errors.
- Restore requires a checksum sidecar, validates archive paths and payload files, and checks SQLite integrity before stopping the service.
- Restore takes a pre-restore backup, replaces media exactly, health-checks the restored service, and attempts recovery on failure.
- Ordinary uninstall preserves data, backups, configuration, and secrets; destructive purge requires explicit confirmation.
- Requested TLS issuance failure aborts installation.
- Release tags and runtime archive paths are validated.
- Production configuration requires an explicit session secret of sufficient length.
- CI includes full-history Gitleaks scanning, npm audit, x64/arm64 quality gates, production HTTP probes, and Playwright E2E.
- The Tailwind/PostCSS toolchain was updated to 4.3.5 to eliminate the vulnerable transitive tar dependency from the audited lockfile.
- Added isolated temporary-root integration drills for backup creation, checksum and archive traversal rejection, exact storage restore, rollback after failed readiness, and safe uninstall/purge. These drills are now part of the x64/arm64 quality workflow and await their first CI result.

## Remaining acceptance work
- Commit the audited lockfile from the successful CI artifact.
- Produce a numbered prerelease from the exact latest tested commit and inspect both architecture-specific runtime packs and SHA-256 manifests.
- Run install, TLS, backup, restore, update/rollback, and uninstall drills on a disposable clean host.
- Do not use an existing host assigned to another project for destructive deployment tests.
- No performance claims have been made; performance baselines are still pending.

## Release and merge policy
Do not merge PR #41 or promote a stable release until the runtime recovery drills have passed and the candidate has been installed and verified on a disposable host. Preserve all user data and secrets during testing.
