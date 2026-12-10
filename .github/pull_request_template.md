## Summary
<!-- What changed and why. Reference the issue if there is one. -->

## Release Track Checklist
- [ ] **Backend-First:** real persistence, Prisma schema/migrations, Zod validation and OWASP security controls verified
- [ ] **Local Verification:** `npm run deploy:verify` passed (`typecheck`, `lint`, `test`, `build`)
- [ ] **Shell Contract:** `bash -n` over every `*.sh` in the repository, plus `bash install.sh --version`, `bash install.sh --help`, `bash install.sh selftest`, `bash scripts/portfolio.sh --version` and `bash scripts/portfolio.sh selftest` pass
- [ ] **Runtime Pack:** when `scripts/build-pack.sh`, the application or the pack layout changed, the pack still boots (`bash scripts/build-pack.sh --version <tag> --arch <arch>`)
- [ ] **Data Safety:** the database, the media, the backups and `/etc/portfolio/portfolio.env` are untouched by this change

## Preview -> Stable
- [ ] Merging to `main` publishes the next numbered Preview (`vX.Y.Z-rc.N`) with one runtime pack per architecture. No manual tag or release is created.
- [ ] The **Stable** release is *not* created by this PR. It is published only from a separate `.release-approval.json` commit whose message is exactly `release-approve-stable`, after owner approval.
- [ ] No existing release, tag or pack asset was modified.

## Verification Evidence
<!-- Paste the exact commands you ran and their literal results. Never claim an unexecuted check passed. -->
