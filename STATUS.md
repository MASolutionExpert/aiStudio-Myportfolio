# Project Status

## Current repair branch
`repair/phase-1-operations-safety`

## Current phase
Phase 1 — Operational safety.

## Changes committed on this branch
- Hardened backup creation so source-copy, database validation, archive, and checksum failures abort.
- Made checksum sidecars mandatory for restore.
- Added archive path validation and required payload checks.
- Added SQLite integrity validation before restore.
- Added pre-restore backup and a recovery attempt if the restored service fails readiness.
- Changed media restore from merge to exact replacement.
- Preserved configuration and secrets during normal uninstall; added confirmation and an explicit `--yes` option for unattended uninstall.
- Made TLS certificate issuance failure stop installation instead of reporting an HTTP fallback as complete.
- Added release tag validation and production configuration fail-fast behavior.
- Updated the production build CI environment with a build-only session secret.
- Corrected `portfolio doctor` to return a failing exit status when checks fail.

## Not yet verified
- GitHub Actions on this branch has not yet been observed to complete successfully.
- No clean-host install, live backup/restore drill, TLS issuance, or uninstall drill has been run.
- Performance has not yet been benchmarked; no performance claim is made.

## Acceptance gate
Do not merge to `main` or promote to stable until CI passes and restore/uninstall behavior
has been exercised on a disposable test host. Preserve all user data and secrets during testing.
