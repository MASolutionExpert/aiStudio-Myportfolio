## Summary
<!-- What changed and why. Reference the issue if there is one. -->

## Release Track Checklist
- [ ] **Backend-First:** Real persistence, Prisma schema/migrations, Zod validation, and OWASP security controls verified
- [ ] **Local Verification:** `npm run deploy:verify` passed (`typecheck`, `lint`, `test`, `build`)
- [ ] **Zero-Touch Docker Build:** `Dockerfile` and `docker-compose.yml` build cleanly with zero live DB/Redis services required
- [ ] **Installer Bundle:** if `scripts/` or `docker-compose.yml` or `deploy/` changed, the release bundle manifest (`portfolio-bundle.sha256`) still matches the files in this PR

## Preview -> Latest
- [ ] Merging to `main` is expected to publish the **next numbered Preview** (`vX.Y.Z-rc.N`). No manual tag or release is created.
- [ ] The **Stable / latest** release is *not* created by this PR. It is published only from a separate `.release-approval.json` commit whose message is exactly `release-approve-stable`, after owner approval.
- [ ] Do not modify an existing release, tag, or the `portfolio-bundle.sha256` asset.

## Verification Evidence
<!-- Paste the exact commands you ran and their literal results. Never claim an unexecuted check passed. -->
