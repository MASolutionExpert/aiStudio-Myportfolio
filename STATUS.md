# Project Status

## Current branch
`perf/overhaul` (built on `repair/phase-2-ci-validation`, supersedes PR #41).

## Done, awaiting CI
- Removed preloader, custom cursor, smooth-scroll, grain, `motion`, styleguide and unused files/packages.
- Installer: admin password quoting, admin input validation, DNS check, ufw rules, stale SQLite WAL on restore, stable as default channel.
- CI: committed lockfile is used as is; a candidate is published only after the clean-host drill passes.

- Fixed a blank page: the CSP blocked Next.js inline scripts (also on `main`). A browser test now covers it.
- Redis removed; nginx serves build assets with gzip and HTTP/2; one installer command installs or updates.

## Not verified yet
- Production build and the 3 database tests (CI only).
- TLS issuance and a real server.
- Page speed has not been measured.

No merge to `main` or stable release without owner approval.
