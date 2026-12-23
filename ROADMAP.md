# Roadmap

This roadmap describes the intended repair and release sequence. A phase is not complete
until its acceptance checks pass in GitHub Actions and the relevant runtime environment.

## Phase 1 — Operational safety
- [x] Make backup creation fail on database, media, configuration, or archive errors.
- [x] Require and verify backup SHA-256 sidecars.
- [x] Validate restore payload and SQLite integrity before stopping the service.
- [x] Restore database, media, and configuration together; replace media exactly.
- [x] Create a pre-restore backup and attempt recovery if the restored service is unhealthy.
- [x] Preserve configuration and secrets during ordinary uninstall; require explicit confirmation.
- [x] Fail installation when requested TLS issuance fails.
- [x] Reject unsafe release tags and archive paths.
- [x] Fail fast on invalid production environment and require an explicit session secret.
- [x] Verify the phase-1 branch commit with CI on x64 and arm64 (run 51422761827 passed all listed steps).\n- [ ] Run clean-host install, backup/restore, TLS and uninstall drills.

## Phase 2 — CI/CD and release governance
- [ ] Align repository guidance with feature-branch development.
- [ ] Add end-to-end browser tests to the required quality gate.
- [ ] Add dependency review and secret scanning.
- [ ] Make candidate releases reproducible from the exact tested commit.
- [ ] Keep stable promotion behind explicit approval.

## Phase 3 — Application security and backend quality
- [ ] Review authentication, CSRF, rate limiting, uploads, audit events, and session lifecycle.
- [ ] Add negative security tests for sensitive API and admin actions.
- [ ] Verify cache behavior and SQLite concurrency limits.

## Phase 4 — Dependency and documentation maintenance
- [ ] Review all open dependency PRs and major-version compatibility.
- [ ] Decide Prisma 6 versus a separately tested Prisma 7 migration.
- [ ] Reconcile deployment documentation and environment examples.
- [ ] Add an explicit repository license after owner confirmation.

## Phase 5 — Performance and production validation
- [ ] Establish repeatable baseline measurements for TTFB, LCP, INP, bundle size, and API latency.
- [ ] Profile database queries, caching, image delivery, and server resource use.
- [ ] Test installation, TLS, update, backup, restore, rollback, and recovery on clean Ubuntu/Debian hosts.
- [ ] Publish a verified candidate with a test report.
