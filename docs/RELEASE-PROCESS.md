# Release Process — Preview → Latest

This repository publishes two kinds of releases. They are produced by CI, never by hand.

| Channel | Version form | GitHub artifact | GHCR image | Who creates it |
|---|---|---|---|---|
| **Preview** | `vX.Y.Z-rc.N` | GitHub **Pre-release** + asset `portfolio-bundle.sha256` | `ghcr.io/massolutionexpert/aistudio-myportfolio:vX.Y.Z-rc.N` | CI, automatically, on every push to `main` |
| **Stable / latest** | `vX.Y.Z` | GitHub **Release** (marked latest) + `portfolio-bundle.sha256` | `:vX.Y.Z`, `:stable`, `:latest` | CI, from an owner-approval commit |

## 1. Every change is a Preview

```
branch  →  pull request  →  CI (quality gate)  →  merge to main
                                                     │
                                                     ▼
                                    CI publishes vX.Y.Z-rc.N  +  immutable image
```

- The candidate number is computed by CI from the highest existing `-rc.N`, so two runs can never
  collide and a failed run never reuses a number.
- The image is built once and tagged with the release tag; it is never rebuilt.
- The release body records the exact commit and the immutable image reference.
- The bundle manifest `portfolio-bundle.sha256` covers the eight files the server installer needs.
  The installer refuses to install a bundle whose checksums do not match.

## 2. Stable is owner-gated

The Stable channel never moves on an ordinary push. It requires a dedicated commit that adds
`.release-approval.json` to the repository root:

```json
{
  "candidate_tag": "v0.5.3-rc.25"
}
```

That commit message must be exactly:

```
release-approve-stable
```

`stable-approval.yml` then, and only then:

1. verifies the candidate is a pre-release and that its recorded commit matches its tag,
2. refuses to overwrite an existing Stable release,
3. promotes the **exact tested image** to `:vX.Y.Z`, `:stable` and `:latest` without rebuilding,
4. creates the Stable GitHub release with the same bundle manifest.

The approval commit is suppressed from the candidate job, so it does not create a new Preview.

## 3. Rules

- `main` is the only development branch. `develop` must not be recreated.
- Releases and tags are immutable in practice: never overwrite an existing release, tag, or asset.
- The server never updates itself. The operator chooses *Update* (Preview) or *Downgrade* (Stable)
  explicitly in the `portfolio` menu.
- A Preview is a candidate for testing, not a production approval. Only the owner promotes to Stable.
- Changing `scripts/`, `docker-compose.yml` or `deploy/` changes the installer bundle and must be
  reflected in the release manifest automatically — never hand-edit a published manifest.

## 4. Verification performed on every push

`_quality.yml` runs the shared gate: installer syntax checks, the APT isolation self-test, the
Compose manifest validation (the gate fails if any image points back at Docker Hub), the Prisma
migration, the host-side backup and restore integration test, the legacy-image backup regression,
TypeScript, ESLint, the Vitest suite, a production build, and live probes of
`/api/healthz`, `/api/readyz`, `/`, `/contact`, `/robots.txt`, `/sitemap.xml`, `/styleguide` (must 404)
and the security headers.

## 5. Repository maintenance

- `.github/dependabot.yml` targets `main`, the only branch that exists.
- `CODEOWNERS` requires owner review; pair it with branch protection so the rule is enforced.
- Dependabot, code scanning and secret scanning alerts are expected to be enabled in repository settings.
