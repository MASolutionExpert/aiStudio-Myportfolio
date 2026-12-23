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


## CI failure analysis (2026-12-23)
- The initial Playwright gate started a second production server and invoked the `test:e2e` npm script, whose `pretest` hook re-ran Prisma migrations against SQLite while the first server was already using the same database. Both architecture jobs consequently failed with `database is locked`.
- The production server is already started and probed in the preceding step. The E2E step now runs `npx playwright test` directly, avoiding a concurrent migration and duplicate server.
- GitHub Dependency Review was unsupported because the repository does not have the required dependency-graph / Advanced Security support. It has been replaced with `npm audit --audit-level=high`.
- Gitleaks completed successfully in the subsequent run.
- The corrected workflow still requires a fresh complete CI run before this phase can be marked passed.
