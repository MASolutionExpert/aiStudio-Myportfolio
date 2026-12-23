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
- Phase-1 CI run 51422761827 passed on x64 and arm64, including migration, typecheck, lint, Vitest, production build, shell contract and live HTTP probes.\n- Phase-2 additions (Playwright E2E, Gitleaks, dependency review) have been committed but their CI result is pending.
- No clean-host install, live backup/restore drill, TLS issuance, or uninstall drill has been run.
- Performance has not yet been benchmarked; no performance claim is made.

## Acceptance gate
Do not merge to `main` or promote to stable until CI passes and restore/uninstall behavior
has been exercised on a disposable test host. Preserve all user data and secrets during testing.


## Phase 2 additions
- Updated AGENTS.md to require feature branches and pull requests, with owner approval before merge to main.
- Added Playwright production contract tests to the required quality gate.
- Added Gitleaks secret scanning and GitHub dependency review (high-severity threshold).
- Candidate publication remains limited to successful pushes to main after PR merge; stable promotion remains owner-gated.
