# Release Process — Candidate, Owner Approval, Stable

This repository publishes two kinds of releases. Both are produced by CI, never by hand, and
both ship **runtime packs** — prebuilt, self-contained server bundles. The server downloads a
pack and never builds anything.

| Channel | Version form | GitHub artifact | Who creates it |
|---|---|---|---|
| **Candidate** | `vX.Y.Z-rc.N` | GitHub **Pre-release** + assets `portfolio-server-<tag>-linux-x64.tar.gz`, `portfolio-server-<tag>-linux-arm64.tar.gz` and the matching `.sha256` manifests | CI, automatically, on every push to `main` |
| **Stable** | `vX.Y.Z` | GitHub **Release** (marked latest) + **the same pack assets**, copied unchanged | CI, from an owner-approval commit |

The asset names are stable across channels: the architecture is part of the name, the tag is
part of the name, and the SHA-256 manifest of each pack travels with the release.

---

## 1. A successful PR can produce a pre-merge test candidate

Development happens on feature branches and is reviewed through pull requests. A successful
same-repository PR run may publish a numbered test candidate from the exact PR merge ref, after
both architecture quality gates pass. Fork PRs do not receive release credentials and do not
publish candidates. A successful push to `main` also produces a candidate through the same gate.

```text
feature branch → pull request
          │
          ▼
quality gate (x64 + arm64) ──fail──▶ nothing is published
          │ pass
          ▼
numbered candidate  vX.Y.Z-rc.N   (GitHub Pre-release)
          │
          ├── runtime pack  linux-x64
          ├── runtime pack  linux-arm64
          └── SHA-256 manifest for each pack
```

The PR candidate is intended for installation and recovery drills before merge. It is not a
stable release and does not authorize production deployment.

* The candidate number is computed by CI from the highest existing `-rc.N`, so two runs can
  never collide and a failed run never reuses a number.
* The packs are built **once** and attached to the release. They are never rebuilt, and the
  stable release reuses the very same files.
* The release body records the exact commit, the base version and the candidate number.
* The SHA-256 manifest is a single line per pack. The installer verifies it before unpacking and
  aborts on a mismatch — a corrupted or tampered pack is never executed.

### What a runtime pack contains

```text
portfolio/
  VERSION            # the release tag, e.g. v0.5.3-rc.37
  ARCH               # linux-x64 | linux-arm64
  node/              # Node.js 22 runtime for the target architecture
  app/               # .next/ (production build), node_modules/ (production dependencies),
                     # app/ src/ prisma/ public/ scripts/seed.ts, package.json, …
  bin/
    portfolio-start.sh   # migrate -> seed -> exec next start
```

The pack is self-contained: the server needs no Node installation, no npm, no compiler and no
build step. CI is the only place where `next build` ever runs.

---

## 2. Stable is owner-gated

The Stable channel never moves on an ordinary push. Promotion requires an explicit owner
approval, expressed by a dedicated commit that adds `.release-approval.json` to the repository
root:

```json
{
  "candidate_tag": "v0.5.3-rc.25"
}
```

That commit message must be exactly:

```text
release-approve-stable
```

The approval workflow then, and only then:

1. verifies that the referenced candidate exists, is a **pre-release**, and that the commit
   recorded in its body matches its tag,
2. refuses to overwrite an existing Stable release,
3. publishes `vX.Y.Z` as a stable release and attaches **the same runtime packs and the same
   SHA-256 manifests** — no rebuild, no re-publish of the artifacts,
4. marks the release as latest.

The approval commit is suppressed from the candidate job, so it never creates a new candidate.

Promotion is therefore a **pointer move**, not a build: the bytes a server downloads for
`v0.5.3` are exactly the bytes that were tested as `v0.5.3-rc.N`.

---

## 3. What the server does with a release

The server is a consumer of the release feed and nothing else.

* It resolves the **newest candidate** through the GitHub release feed
  (`https://github.com/<repo>/releases.atom`).
* It resolves the **newest stable** through the GitHub releases API.
* It downloads the pack for its own CPU architecture (`linux-x64` or `linux-arm64`) from
  `github.com`.
* It verifies the SHA-256 manifest, unpacks the pack into
  `/opt/portfolio/releases/<version>/` and moves the `/opt/portfolio/current` symlink.

What the server **never** does:

* it never builds the application (`next build` runs in CI only),
* it never installs or uses a container runtime,
* it never talks to a container registry or to the npm registry,
* it never updates itself — an update only happens when an operator runs `portfolio update`.

The only network dependency of a deployed server is `github.com`.

---

## 4. Rules

* Use short-lived feature/repair branches and pull requests for development. `main` is the
  integration and stable-promotion branch; do not recreate a long-lived `develop` branch.
* Releases, tags and assets are immutable in practice: never overwrite an existing release, tag
  or asset. A correction is a new candidate.
* Stable is never moved by an ordinary push. Promotion requires the approval commit above.
* Keep all older candidates and all stable releases available. A server may be pinned to any
  retained tag with `--release=<tag>`.
* The server never updates itself. The operator chooses the target explicitly:
  `portfolio update` (newest candidate) or `portfolio update --release=vX.Y.Z` (pinned).
* A candidate from a PR is a testing candidate, not an approval to merge or deploy to production.
  The owner reviews the runtime test report and explicitly approves merge/promotion.
* Every update takes a verified backup first and rolls back automatically on failure. See
  [OPERATIONS.md](OPERATIONS.md).
* Never claim a release, a promotion, an installation or a rollback succeeded unless the
  workflow completed and its output was inspected.

---

## 5. Verification performed on every push

The quality gate must pass before a candidate is published:

* the shell contract — `bash -n` on every shell script, `bash install.sh --version`,
  `bash install.sh --help`, `bash install.sh selftest`, `bash scripts/portfolio.sh --version`;
* `npm run typecheck` (strict TypeScript, 0 errors);
* `npm run lint` (ESLint, 0 errors);
* `npm run test` (Vitest suite, all passing);
* `npm run build` (`prisma generate` + `next build`, without any live Redis);
* the Prisma migration applied to a fresh SQLite file;
* the runtime pack built and its contents checked (`VERSION`, `ARCH`, `node/bin/node`,
  `app/.next`, `app/node_modules`, `app/prisma/migrations`, `bin/portfolio-start.sh`);
* live probes of `/api/healthz`, `/api/readyz`, `/`, `/contact`, `/robots.txt`,
  `/sitemap.xml`, `/styleguide` (must 404) and the security headers.

A failing gate publishes nothing.

---

## 6. Repository maintenance

* `.github/dependabot.yml` targets `main`, the only branch that exists.
* `CODEOWNERS` requires owner review; pair it with branch protection so the rule is enforced.
* Dependabot, code scanning and secret scanning alerts are expected to be enabled in the
  repository settings.
* The approval file `.release-approval.json` is added once per promotion; the workflow
  consumes it and it stays in the history as the record of what was approved.
