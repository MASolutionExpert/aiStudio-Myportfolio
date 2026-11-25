# CI/CD & Release Governance Guide (GitHub Actions + Coolify)

This repository follows a strict **Pre-Release First → Owner QA Approval → Stable `main` Release** lifecycle powered by GitHub Actions.

---

## 1. Branching & Release Model

```text
feature/* or fix/*  ──(PR + CI)──▶  develop  ──(Auto Pre-Release vX.Y.Z-pre.N + Staging)──▶  Owner QA Test
                                                                                                    │
                                                                                          Owner says "OK"
                                                                                                    ▼
                                                                    main  ◀──(PR Merge + Bump Version)──┘
                                                                      │
                                                    Auto Stable Release vX.Y.Z + GHCR :latest + Coolify Prod
```

| Branch | Purpose | GitHub Actions Trigger | Output |
| :--- | :--- | :--- | :--- |
| `feature/*`, `fix/*`, `chore/*` | Active development work | `ci.yml` on push & PR | Quality gates + Docker dry-run build |
| `develop` | Integration & QA staging branch | `prerelease.yml` on push | **GitHub Pre-Release** (`vX.Y.Z-pre.<run>`), GHCR `:prerelease`, optional Coolify Staging webhook |
| `main` | **Production-only stable branch** | `release.yml` on approved merge | **Stable GitHub Release** (`vX.Y.Z`), GHCR `:latest`, optional Coolify Production webhook + `/api/readyz` probe |

---

## 2. Pipeline Architecture (`.github/workflows/`)

### A. `ci.yml` — Pull Request & Branch Verification
Runs automatically on every PR into `develop` or `main` and pushes to `feature/*`, `fix/*`, `chore/*`:
1. Installs dependencies (`npm ci` when lockfile exists, otherwise `npm install`).
2. Validates shell script syntax (`sh -n` on `docker-entrypoint.sh`, `backup.sh`, `restore-test.sh`).
3. Generates Prisma Client and applies SQLite migrations against an ephemeral `/tmp` database.
4. Runs `npm run typecheck`, `npm run lint`, `npm run test`, and `npm run build` (without any live DB or Redis).
5. Executes a `Dockerfile` build dry-run via Docker Buildx to guarantee container builds never break.

### B. `prerelease.yml` — Automated Pre-Release (`develop`)
Runs automatically on every push to `develop` (or manually via **Actions → Pre-Release → Run workflow**):
1. Runs the complete CI quality gate (`typecheck`, `lint`, `test`, `build`).
2. Computes a unique semantic pre-release tag from `package.json`: `v<version>-pre.<run_number>` (e.g., `v0.2.0-pre.14`).
3. Builds and pushes the container image to GitHub Container Registry (`ghcr.io/<owner>/<repo>:v0.2.0-pre.14` and `:prerelease`).
4. Publishes a **GitHub Pre-Release** (`prerelease: true`) with an auto-generated changelog and QA checklist.
5. If `COOLIFY_STAGING_WEBHOOK_URL` is configured, triggers an automatic staging deployment in Coolify for live QA testing.

### C. `release.yml` — Approved Stable Release (`main`)
Runs ONLY after the owner approves the pre-release and merges `develop` → `main`:
1. Verifies the workflow is running strictly on `main` and re-runs the full quality gate.
2. Reads the SemVer version `X.Y.Z` from `package.json` (or manual `release_version` input) and creates tag `vX.Y.Z`.
3. Builds and pushes immutable production Docker images to GHCR (`:vX.Y.Z`, `:latest`, `:sha-<commit>`).
4. Publishes a **Stable GitHub Release** (`prerelease: false`, marked `Latest`).
5. If `COOLIFY_PROD_WEBHOOK_URL` is set, triggers Coolify production deployment.
6. If `PROD_APP_URL` repository variable is set, polls `${PROD_APP_URL}/api/readyz` until `"status":"ready"` confirms a healthy live rollout.

---

## 3. Recommended GitHub Repository Settings (One-Time Setup)

### A. Branch Protection for `main`
In **GitHub → Settings → Branches → Add branch protection rule** for `main`:
- [x] **Require a pull request before merging**
- [x] **Require approvals** (1 approval — repository owner)
- [x] **Require status checks to pass before merging**: select `Typecheck, Lint, Unit Tests & Next.js Build` and `Docker Image Build Verification`
- [x] **Do not allow bypassing the above settings** / block force-pushes

### B. Optional Secrets & Variables for Automated Coolify CD
In **GitHub → Settings → Secrets and variables → Actions**:

| Type | Name | Required | Purpose |
| :--- | :--- | :--- | :--- |
| Secret | `COOLIFY_STAGING_WEBHOOK_URL` | Optional | Coolify deploy webhook URL for your Staging (`develop`) resource |
| Secret | `COOLIFY_PROD_WEBHOOK_URL` | Optional | Coolify deploy webhook URL for your Production (`main`) resource |
| Secret | `COOLIFY_API_TOKEN` | Optional | Coolify API Bearer token (if your Coolify webhook requires authentication) |
| Variable | `STAGING_APP_URL` | Optional | Public HTTPS staging URL (e.g. `https://staging.yourdomain.com`) for post-deploy `/api/readyz` check |
| Variable | `PROD_APP_URL` | Optional | Public HTTPS production URL (e.g. `https://yourdomain.com`) for post-deploy `/api/readyz` check |

*(Note: `GITHUB_TOKEN` is provisioned automatically by GitHub Actions for GHCR image publishing and GitHub Releases—no PAT is required.)*

---

## 4. Standard Step-by-Step Release Process

1. **Develop & Ship Pre-Release:**
   - Bump `version` in `package.json` to the upcoming release (e.g., `0.2.0`) on `develop` (or feature PR into `develop`).
   - Push/merge to `develop`.
   - GitHub Actions automatically runs CI, publishes **Pre-Release `v0.2.0-pre.<N>`**, and deploys Staging (if webhook configured).
2. **Owner QA Testing:**
   - Test the pre-release live (or locally with Docker).
   - If issues are found, push fixes to `develop` → a new pre-release (`v0.2.0-pre.<N+1>`) is generated automatically.
3. **Promote to Stable `main` (Only After Owner Approval):**
   - Open & merge PR `develop` → `main`.
   - GitHub Actions automatically publishes **Stable Release `v0.2.0`**, updates `ghcr.io/<owner>/<repo>:latest`, triggers Production deploy in Coolify, and verifies `/api/readyz`.
