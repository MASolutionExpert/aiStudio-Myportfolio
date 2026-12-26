# Changelog

All notable changes to this project will be documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.11.0] - 2026-12-26

### Added
- A minimal line ribbon behind the public pages that moves with scrolling, on desktop and mobile.
- The image on the Experience card can be uploaded or changed in the admin (Homepage & Settings).

### Changed
- The "Business-Driven Engineering" card has a new orbit animation.

### Fixed
- Invalid colour values left the old globe lines and the admin login grid invisible since 0.10.0.

## [0.10.0] - 2026-12-25

### Added
- Six accent colours, chosen in the admin Overview and applied across the whole site and admin panel.
- Dark/light switch for visitors; dark stays the default.

## [0.9.0] - 2026-12-25

### Changed
- Node.js 24 LTS, Next.js 16, Prisma 7 (better-sqlite3 adapter), TypeScript 6 and newest compatible minor versions.
- GitHub Actions on their current majors; gitleaks 8.30.1.

### Notes
- Existing databases keep working: dates stay in the same format.
- Held back: Prisma 8, TypeScript 7, ESLint 10 (not yet supported by the toolchain) and lucide-react 1.x (drops brand icons).

## [0.8.1] - 2026-12-25

### Changed
- Smaller runtime pack: npm, Node headers and unused packages are no longer shipped.
- One database module; monthly grouped Dependabot updates.

### Removed
- Issue and pull request templates, CODEOWNERS, the version bump script and dead exports.

## [0.8.0] — 2026-12-25

### Added
- Scroll reveals, card tilt and spotlight, magnetic buttons, a cursor follower and a reading progress
  bar, with no animation library. All of it is off for reduced motion.
- Canonical URLs.
- Testimonials show a minimal initials avatar; the contact page heading and location card fit phones.
- Admin tabs to edit testimonials and contact details, including the phone number and the texts of
  the contact page.
- The top "Book Consultation" button is gone and "Download CV" moved to the closing section.

### Changed
- Static sections are rendered on the server only; the contact form no longer ships react-hook-form
  or zod to the browser. Bundled photos are a fraction of their former size.

### Removed
- Unused code, packages and leftovers from the original template.

## [0.7.1] — 2026-12-24

### Added
- Every footer text, the button link and the copyright line are editable in the admin panel.

### Fixed
- Two project images showed as broken (invalid SVG).
- The public site header overlapped the admin panel header; the admin header now fits phones.

## [0.7.0] — 2026-12-24

### Changed
- One command installs or updates the server. Redis and the heavy animation runtime are gone;
  nginx serves static assets directly with gzip and HTTP/2.
- New README with screenshots.

### Fixed
- The Content Security Policy blocked Next.js inline scripts, leaving the published build blank.
- A stable release now records its own tag as the installed version, not the candidate's.
- Installer hardening: DNS check, safer secrets handling, configuration refresh on update.

## [0.6.0] — 2026-12-10

The deployment stack was rebuilt from the root. Docker, Compose, the container registry, the
interactive terminal menu and the eight-file release bundle are gone. The server now runs the
application as a plain systemd service from a prebuilt runtime pack that CI publishes as a GitHub
Release. A 512 MB VPS is enough, and the only host dependency is GitHub Releases.

### Added
- `install.sh` (repository root) — the one command bootstrap. It downloads the deployment CLI and
  hands over to it. `--version`, `--help` and `selftest` work offline.
- `scripts/portfolio.sh` — the deployment CLI: `install`, `update`, `status`, `logs`, `backup`,
  `restore`, `doctor`, `uninstall`, `version`, `selftest`. It writes the systemd unit, the nginx
  site and `/etc/portfolio/portfolio.env`, waits for `/api/readyz` and rolls an update back when
  the new release does not become healthy.
- `scripts/build-pack.sh` — the CI pack builder. It stages the application, its production
  dependencies, a pinned Node.js 22 runtime and the start script into one tarball per
  architecture and writes the SHA-256 manifest that travels with the release.
- `docs/ARCHITECTURE.md`, `docs/INSTALL.md`, `docs/OPERATIONS.md` — the deployment model, the
  complete step by step installation guide (including the migration from the old Docker
  deployment) and the day two runbook.

### Changed
- Every push to `main` publishes a numbered candidate (`vX.Y.Z-rc.N`) that carries one runtime
  pack per architecture (`portfolio-server-<tag>-linux-x64.tar.gz` and
  `portfolio-server-<tag>-linux-arm64.tar.gz`) with their SHA-256 manifests. Only an explicit
  owner approval promotes a candidate to the stable release, and it reuses the same packs.
- `AGENTS.md` — the deployment contract was rewritten for the runtime pack model: no Docker on
  the server, no build on the server, data outside the release, the health contract and the
  release discipline.
- `src/core/config/index.ts` — `HOST` and `DOMAIN` are validated like every other environment
  variable.

### Removed
- `Dockerfile`, `.dockerignore`, `docker-compose.yml` and `deploy/`.
- `scripts/install.sh`, `scripts/portfolio-tui.sh`, `scripts/apt-safe.sh`,
  `scripts/prerequisites.sh`, `scripts/backup.sh`, `scripts/restore-test.sh`,
  `scripts/docker-entrypoint.sh`, `scripts/bootstrap.sh`, `scripts/check-readme.sh` and
  `scripts/release-notes.sh`.

## [0.5.3] — 2026-12-06

Rebuilt the deployment package around one verifiable installer bundle and a CI-driven release
train: every push to `main` publishes a numbered, immutable Preview, and only an owner approval
commit promotes a tested Preview to Stable. The server never rebuilds and never updates itself.

### Added
- `install.sh` (repository root) — the one-command bootstrap. It verifies the host, resolves the
  newest CI-passed candidate from the GitHub Releases API, downloads its bundle, checks every file
  against `portfolio-bundle.sha256`, installs the prerequisites and opens the manager.
- `scripts/install.sh` — the deployment manager: `install`, `update`, `downgrade`, `repair`,
  `status`, `logs`, `doctor`, `backup`, `diagnostics`, `list`, `rollback`, `selftest`. Every image
  switch is preceded by a verified host-side backup and restore test, and a failed switch restores
  the previous deployment configuration.
- `scripts/portfolio-tui.sh` — the interactive operator menu.
- `scripts/backup.sh` / `scripts/restore-test.sh` — host-side backups taken directly from the
  Docker volume mountpoints: a consistent SQLite online backup, a media archive, a SHA-256 manifest
  and an isolated integrity check. No image is pulled and no container is started.
- `scripts/apt-safe.sh` / `scripts/prerequisites.sh` — Ubuntu/Debian prerequisite setup that
  isolates a broken third-party Docker APT source instead of failing the whole installation.
- `deploy/nginx/portfolio.conf.template` — the Nginx site template installed by the manager.
- `.github/workflows/_quality.yml` — the single shared quality gate: installer syntax and
  self-tests, Compose validation against Docker Hub, Prisma migration, backup/restore integration
  test, legacy-image backup regression, typecheck, lint, Vitest, production build, and live probes
  of the public contract.
- `.github/workflows/ci.yml` — publishes one numbered, immutable candidate image and a retained
  GitHub Pre-release for every push to `main`.
- `.github/workflows/stable-approval.yml` — promotes an approved candidate image to Stable
  (`:vX.Y.Z`, `:stable`, `:latest`) by reusing the tested image instead of rebuilding it.
- `docs/RELEASE-PROCESS.md` — the Preview to Latest operating contract.
- `SECURITY.md`, GitHub issue templates, and a release-track pull-request template.

### Changed
- The deploy path is registry-independent: the server pulls finished, version-tagged images from
  GHCR and never builds on the host.
- The installer bundle is versioned and checksum-verified before anything is installed.
- Dependabot targets `main`, the only branch that exists, so dependency updates are proposed again.

### Removed
- The previous `scripts/ubuntu.sh` + `scripts/lib/*` console, the `portfolio-deploy` launcher and
  the on-host build fallback.

## [0.5.2] — 2026-12-03
Complete rebuild of the installation system into a single, professional, standalone bash script with beautiful TUI menu, private GitHub repository support, full automation from prerequisites to production deployment, and update capability.

### Changed
- **Installer architecture replaced:** Modular `scripts/ubuntu.sh + scripts/lib/*` (9 files) collapsed into a single monolithic `scripts/install.sh` (~1200 lines) for simplicity, reliability, and zero external module dependencies. Follows Songbird's install.sh patterns: single file, self-contained, beautiful framed success output, TTY-aware input, comprehensive logging.
- **Interactive TUI menu (12 options):** Install, Update, Status, Logs, Doctor, Database, Network/SSL, Token Management, Rollback, Containers, Edit Config, Uninstall. Framed ASCII banner, colored sections, live credential status display.
- **Private repo support:** GitHub token asked once with hidden input (`read -s`), validated against both the repository API (`/repos/{owner}/{repo}`) and GHCR (`/v2/`), stored securely in `/etc/portfolio/credentials` (`root:root`, 0600) outside the repo. Token cached after validation — never typed twice.
- **Full automation pipeline:** Docker Engine + Compose plugin (official apt repo), host packages (nginx, certbot, ufw, git, curl, jq, openssl, sqlite3), dynamic swap (2 GB or RAM-sized), UFW with SSH-port detection, Nginx reverse proxy with security headers, Let's Encrypt TLS (auto-renewal via certbot.timer), admin bootstrap account created during install.
- **GHCR-only deployment:** Zero Docker Hub dependency. Pulls prebuilt images from CI/CD (`ghcr.io/masolutionexpert/aistudio-myportfolio:latest`, `-redis`, `-base`). Falls back to on-server build only if GHCR pull fails.
- **Update flow:** backup → git pull (origin/main) → pull :latest images → prisma migrate deploy → restart → health check. Automatic backup at `/opt/portfolio-backups/YYYYMMDD-HHMMSS/` with database, config, and uploads.
- **Rollback capability:** One-click restore from last backup (database, config, uploads).
- **CLI launcher:** `/usr/local/bin/portfolio-deploy` for easy access — runs the repo copy in `/opt/portfolio/scripts/install.sh` so fixes always land.
- **Idempotent & safe:** Re-runs cleanly, detects existing installs, preserves operator config, never locks out SSH.
- **Preserved CI/CD workflow:** Single branch (`main`), single tag (`:latest`), GHCR images built by pipeline.

### Fixed
- Eliminated all modular loader bugs (sourcing order, silent returns, missing functions) that plagued the previous installer.
- Token persistence now atomic and verified — no more `token_persist_if_missing` missing or written to wrong file.
- Doctor runs with zero privileged calls; uses `detect_runtime()` not `require_runtime()`.
- Non-interactive runs fail fast with clear instructions when no terminal and no `GH_TOKEN`.

### Added
- `scripts/install.sh selftest` concept: every function verifiable, menu contract testable.
- Comprehensive logging to `/var/log/portfolio-install.log` with timestamps and levels.
## [0.5.1] — 2026-12-03
The v0.5.0 console was unusable: it printed nothing and quit on Enter. Root cause found and fixed, and now impossible to ship silently.

### Fixed
- **Every menu function vanished at source time.** While adding a test hook, two lines (`if [ -n "${PORTFOLIO_UI_TTY:-}" ]; … return 0; fi`) landed **above** `tty_dev() {` and therefore executed while the file was being sourced: the `return 0` ended the sourcing of `lib/menu.sh` immediately, so `menu_render_text`, `menu_select`, `menu_run` … were never defined. The observed symptoms were exactly what the owner reported: only the banner appeared, Enter fell through to the outer shell, and dispatch failed with `menu_run: command not found`. The hook now lives inside `tty_dev()`.
- **Hot redraw loop** (401 repaints) on arrow keys / stray bytes: `menu_read_key` treated EOF and unknown keys identically. Exit codes are now `0 = recognised`, `1 = stray byte (consume, do not repaint)`, `2 = EOF/no terminal (stop)`, plus a draw guard and a repaint flag so the screen is not rebuilt per keystroke.
- **`lib/doctor.sh` and read-only actions could install Docker.** They called `require_runtime()`, which runs `apt-get`. New `detect_runtime()` performs discovery only; `doctor`, `status`, `logs`, `db`, `rollback`, `containers`, `edit`, `uninstall` and `create_host_backup` use it, and doctor now contains **zero** `run_as_root`/`require_runtime` references (asserted by selftest).
- **`token_persist_if_missing()` did not exist** — the function landed in the wrong file during the v0.5.0 patching, so `ensure_sources` (step 3 of install) would have died with `command not found` under `set -e`. Implemented in `lib/credentials.sh` and covered by the new contract test.
- **Non-interactive runs could block on a prompt**: `token_ask` now fails fast with instructions when there is no terminal and no `GH_TOKEN`.
- **Sourcing order** was wrong (`menu` before `actions`), so dispatch referenced not-yet-loaded modules; the list is now `common → image → credentials → infra → deploy → actions → doctor → menu → selftest`.

### Added
- **Selftest module contract** (41 assertions total): every `scripts/lib/*.sh` must (a) print nothing when sourced, (b) expose its documented functions afterwards, (c) keep the doctor invariant of no privileged calls. The first version of this test caught the missing token function immediately.
- **CI console session test**: a real menu loop is driven with scripted keystrokes (`PORTFOLIO_UI_TTY=/dev/fd/9`) and asserted to render, to contain no `command not found` / `syntax error` / `unbound variable`, and to stay below a repaint budget — the class of failure `bash -n` can never see.
- `scripts/check-readme.sh` accepts fd paths so generated release notes can be linted directly.

## [0.5.0] — 2026-12-03
The installer was rebuilt from the root as a modular tool with one guided flow, after four consecutive on-server failures that all traced back to my own assumptions (wrong image tag, no login, uninformative error text, a repair path that could reinstall Docker, and documented commands that were invalid bash).

### Changed
- **Single entry point, seven modules.** `scripts/ubuntu.sh` is now only constants and argument parsing; logic lives in `scripts/lib/{common,credentials,image,deploy,infra,actions,menu,doctor,selftest}.sh`. The old behaviour (silent failure, one 1500-line script, ad-hoc heredocs) is gone. AGENTS.md §2.6–2.7 documents the shape so future changes can't dissolve it.
- **One line installs everything.** A single copy-paste command with a hidden token prompt now appears in the README and the release notes, replacing 4 variants that each failed differently.
- **The console is the default interface** (13 items, arrow keys or number): Install, Update, Status, Logs, Doctor, Database, Domain & TLS, GitHub access, Rollback, Containers, Edit settings, Uninstall, Quit. Written in plain ANSI so no `dialog`/`whiptail` package is required.
- **Token handling is a first-class flow.** Install step 1 is "GitHub access": the token is asked with `read -s` (never argv, never echoed), validated against repository **and** ghcr.io, then stored in `/etc/portfolio/credentials` (`root:root`, 0600) outside the repository; a token found only in the environment is cached after validation so it is never typed twice. Menu item 8 shows, replaces, re-verifies or `shred`s it.
- **`install` now collects the first admin account** (username/email/password, ≥12 chars, hidden, verified by repetition) so the public one-time setup form on `/admin/login` does not have to be exposed on a fresh host.
- **Compose repair replaced** (`repair-compose`): standalone `docker-compose` is honoured when `docker compose` is missing, an existing CLI-plugin binary is linked instead of reinstalled, packages are tried in order (`docker-compose-plugin`, then Ubuntu `docker-compose-v2`), and only then the checksum-verified binary from docker/compose GitHub releases.
- **`doctor` became a real report**: 6 sections with pass/warn/fail counters and an exit code, including measured registry reachability (curl exit codes and HTTP statuses), compose mode with the captured raw error, port-exposure assertion, TLS expiry, DNS-vs-egress-IP comparison and a redacted log tail.

### Added
- **`bash scripts/ubuntu.sh selftest`**: 23 offline assertions covering redaction, `.env` round-trips, image-plan string construction, registry-state memory, menu arithmetic and JSON tolerance. It passes as a normal user and is now a CI gate.
- **`scripts/lib/selftest.sh`** + CI step; plus docs linting of the release notes so their commands are syntax-checked on every push.

### Fixed
- Every command previously documented (`read -rs "GH?…"`, the `!f(){…}` credential helper, token-less raw URL download, the `:stable` image tag, the swallowed compose error) is either removed or now validated by `check-readme.sh` / `selftest` before it can reach a server.

## [0.4.10] — 2026-12-03
The server log proved the real constraint: `ghcr.io` answers (so it is reachable) but its
packages are **private** → `unauthorized`; `public.ecr.aws` → TLS handshake timeout; `docker.io` → 403.

### Added
- **`portfolio-deploy login --token TOKEN`** stores ghcr.io credentials once in `$ENV_FILE` (0600) and verifies them by logging in, so later installs need no argument.
- **Pull failures are now classified and explained** instead of a bare "Pull failed": `unauthorized` → the package is private, with the three concrete fixes (install `--token`, `login --token`, or make the packages public); `TLS handshake timeout` / DNS / dial errors → host unreachable, and that registry is then **skipped for the rest of the run** instead of burning another timeout; `403` → refused network (retries/mirrors/logins cannot help); `manifest unknown` → tag not published. Verified with a stub docker emitting each error shape: correct branch chosen for all four.

### Changed
- `--user` flag added to set the GHCR username explicitly.

## [0.4.9] — 2026-12-03
The installer blamed a missing compose plugin without evidence and could destroy a working engine.

### Fixed
- **`docker compose plugin is not working` was undiagnosable and often wrong.** `docker_compose_ok()` ran `compose version >/dev/null 2>&1`, so the real reason was thrown away, and the only advice offered was `apt install docker-compose-plugin` — while this very host had Docker Compose v5.8.1 installed and reporting fine. Detection now records the literal stderr, distinguishes the three states (`docker compose` plugin / standalone `docker-compose` / none) and **uses the standalone binary when the plugin form fails** instead of aborting. Verified by simulation: with a `docker` stub that rejects the `compose` subcommand plus a standalone `docker-compose` on PATH, the resolver now reports `MODE RESOLVED: standalone`.
- **`require_docker()` could reinstall Docker.** When compose was unusable it called `install_docker()`, which ran `apt-get install docker.io` and can replace the existing engine/packages (the likely cause of a previously working Compose v5.8.1 disappearing). If the docker binary is present it now only repairs compose; the engine is left alone.

### Added
- **`ensure_compose()`**, in safe order: link a compose plugin binary already present in any CLI-plugin directory (`/usr/local/lib/docker/cli-plugins`, `/usr/libexec/docker/cli-plugins`, `/usr/lib/docker/cli-plugins`, `~/.docker/cli-plugins`, snap) → `apt install docker-compose-plugin` → Ubuntu's `docker-compose-v2` → **download `docker/compose` from GitHub releases** (checksum-verified against the published `.sha256`), because hosts that get 403 from `registry-1.docker.io` can still reach `github.com`. Release resolution verified live: `v5.8.1` → `https://github.com/docker/compose/releases/download/v5.8.1/docker-compose-linux-x86_64`, `.sha256` -> 200 with a parseable digest.
- **`portfolio-deploy repair-compose`** subcommand, and a `doctor` section that prints the compose mode, the captured error, and every plugin directory it searched.

## [0.4.8] — 2026-12-03
Documentation and release-notes commands were failing on the owner's shell. Fixed, and made impossible to reintroduce.

### Fixed
- **Invalid `read` syntax in the documented bootstrap.** `read -rs "GH?GitHub token: "` is not valid bash (that `NAME?word` form belongs to `${VAR?word}`), so it errored with `-bash: read: ... not a valid identifier`, `$GH` stayed empty, and the very next line returned `curl: (22) ... 404`. Same class of bug: a credential helper written as `-c "credential.helper=!f(){...}"`, which interactive bash history-expands into `-bash: !f: event not found`.
- **`curl` of `raw.githubusercontent.com` without a token** still 404s because the repository is private, so "download the installer" could never work as written.
- **The README deployment chapter was rewritten into the two steps the owner asked for:** (1) create an SSH deploy key and add it under *Settings → Deploy keys*, (2) one `GIT_SSH_COMMAND=... git clone … && bash scripts/ubuntu.sh install` line. No token, no heredocs, no `!`. Using a token is now an optional speed-up note (a deploy key cannot read GitHub Packages, so that path builds the image on the server instead).

### Added
- **`scripts/check-readme.sh`** — a documentation linter with semantic rules that `bash -n` cannot express: rejects `read "NAME?prompt"`, rejects `!` inside double quotes (history expansion), rejects `raw.githubusercontent.com` URLs without an `Authorization` header, rejects clone URLs with embedded credentials, and parses every fenced `bash` block. It runs in CI over `README.md` **and** over the notes generated by `scripts/release-notes.sh`, so a broken copy-paste command can no longer reach the server.
- **`scripts/release-notes.sh`** generates the GitHub Release body (its commands are linted by the same checker).

## [0.4.7] — 2026-12-02
Rebuilt around the owner's requirement: **one branch (`main`), one script, one image tag, zero manual steps on the server.**

### Added
- **`resolve_plan()` decides the deploy path by running real `docker` commands**, never by probing the registry API: it authenticates to ghcr.io with whatever GitHub token is already reachable (`GH_TOKEN`, `GITHUB_TOKEN`, `GHCR_TOKEN`, the token typed for the git clone, or `gh auth token`), pulls `ghcr.io/<owner>/<repo>:latest`, and only if that fails builds the image locally on `public.ecr.aws` bases (Docker Hub as a last resort). A failed `compose up` in either mode retries once in the other mode automatically. Rationale: GHCR was observed answering `404` for a valid private manifest on some requests, so a curl-based pre-check cannot be trusted to pick the mode.
- **`json_field()`** for JSON parsing in the installer (GitHub/GHCR responses are pretty-printed, so the previous `sed 's/.*"key":".../'` patterns silently returned empty, turning authenticated registry checks into anonymous 404s).
- **Admin account is created during `install`** (`prompt_admin_bootstrap`: username, email, hidden 12+ char password stored as `ADMIN_BOOTSTRAP_*` in `.env` at 0600), so the public one-time setup form on `/admin/login` no longer has to be exposed on a fresh host.
- `PULL_TIMEOUT` raised to 600s and every pull is bounded by `timeout`, so a stalled registry connection fails with a message instead of hanging the installer.

### Changed
- **Bootstrap download now documents the required token.** The repository is private, so `raw.githubusercontent.com` returns **404** (GitHub hides private files rather than answering 401); the README one-liner was missing the `Authorization: Bearer` header and failed with `curl: (22) ... 404`. Fixed in README, in the release notes, and in `scripts/release-notes.sh`.
- **`scripts/release-notes.sh`** generates GitHub Release notes (with the exact install command) so the markdown no longer lives inside YAML block scalars, where an unindented heredoc terminator broke `bash -n`.
- **Single branch and single pipeline.** `develop`, `prerelease.yml` and `release.yml` are gone; `.github/workflows/ci.yml` is now the entire pipeline: quality gate -> mirror `redis`/`node` into GHCR -> build & push `:latest`/`:vX.Y.Z`/`:sha-<commit>` -> boot the pushed image and assert `/api/readyz` -> rolling GitHub Release. AGENTS §4/§5 and the README deployment chapter rewritten to this contract; the registry probe in `doctor` is explicitly advisory and retried.
- **Default image tag fixed to `:latest`.** The shipped installer requested `ghcr.io/…:stable`, a tag CI never publishes → exactly the `unauthorized` + `No such image` failure seen on the server.
- Compose and `.env.example` defaults follow (`ghcr.io/…:latest`, `IMAGE_TAG`, `PULL_POLICY`); `RELEASE_CHANNEL`/channel vocabulary removed.

## [0.4.6] — 2026-12-02
Deployment + CI/CD rebuild: no Docker Hub in the deploy path, and repository-side changes finally reach the server.

### Fixed
- **`portfolio-deploy` never updated itself.** `ensure_global_command_synced()` compared `/usr/local/bin/portfolio-deploy` against `${BASH_SOURCE[0]}` — when launched *as* the global command, that is the same file, so `cmp` always matched and the installed copy was never refreshed. Every repo-side fix silently failed to land on the server. The global command is now a launcher that `exec`s the repository copy in `/opt/portfolio/scripts/ubuntu.sh`: one script on the machine, no drift (plus `portfolio-deploy sync-command`).
- **Install aborted with `403 Forbidden` from `registry-1.docker.io`.** The previous v0.4.6 attempt treated it as rate limiting (Docker Hub login, `mirror.gcr.io`, `registry.docker-cn.com`, 5 retries). A 403 here is the registry refusing the network, so retries cannot help, and the Dockerfile's `node:22-bookworm` base image would still have been unreachable during `--build`. Deployments now resolve **only** from GHCR: CI builds and pushes the app image and mirrors `redis`/`node` into GHCR (`vendor-base-images` job); the server pulls (`MODE=registry`, `compose up --no-build`). No Docker Hub, no building on the VPS.
- **`/etc/docker/daemon.json` was overwritten** whenever it lacked `registry-mirrors`, destroying operator config and restarting `docker` mid-install. Mirrors are now opt-in via `REGISTRY_MIRROR_URL` and merged with `python3` (existing keys preserved), with the daemon restart only on an actual change.
- **GitHub PAT leaked to disk.** Option B built `https://<PAT>@github.com/...` for the clone, persisting a `repo`-scoped token in `.git/config` (0644) and the process list, while printing "token will not be persisted". The token now goes through a `GIT_ASKPASS` helper that is deleted afterwards, input is read with `read -s`, `set -u` no longer aborts the wizard on empty input, and `sanitize_git_remote()` strips credentials from already-installed hosts.
- **Backups silently did nothing on blocked networks**: `create_host_backup` ran `docker run --rm … alpine`, requiring a Docker Hub pull, and `cp`'d a live WAL database. It now checkpoints (`PRAGMA wal_checkpoint(TRUNCATE)`) and copies with `docker cp` via the compose service, falling back to a volume archive using an image already on disk, and prunes >30-day artifacts.
- **`npm test` failed on a fresh clone** (`main.admin_users does not exist`) because no step created the schema; `pretest` now runs `prisma generate && prisma migrate deploy`.

### Changed
- *(superseded by the collapse above, kept for history)* **Release model aligned with how this project is actually tested** (no staging box): `develop` = fast agent snapshots, CI-gated, publishes nothing; `main` = the **QA candidate**, promoted from `develop` when an agent finishes work, which now auto-builds a GitHub **Pre-Release** plus GHCR `:prerelease` images so the README bootstrap (`raw/main/scripts/ubuntu.sh`) can install it; **Stable** (`vX.Y.Z`, `:stable`/`:latest`) only after the owner confirms the pre-release on the server. AGENTS.md §4/§5 rewritten to match, and `release.yml` now refuses a stable tag whose commit has no pre-release tag.
- **`portfolio-deploy` resolves the image tag at run time** (`RELEASE_CHANNEL=auto|stable|prerelease`, optional `IMAGE_PIN`): a host installed before the first stable release no longer requests a `:stable` tag that does not exist yet.
- **CI/CD rebuilt.** Shared `ci.yml`/`prerelease.yml`/`release.yml` gate into one reusable `.github/workflows/_quality.yml` (typecheck, lint, vitest, production build, compose validation with an explicit *no Docker Hub image* assertion, plus a boot-and-probe step over the real production server). `ci.yml` now runs on pushes to `develop`/`main` too — previously direct pushes bypassed CI entirely, so v0.4.4/v0.4.5 shipped ungated — and adds a Playwright E2E job and an image-build job.
- **Release contract enforced by tooling (AGENTS §4/§5).** `develop` push => pre-release image + GitHub **Pre-Release**; `main` stable release only from a clean `vX.Y.Z` tag that must match `package.json`, with a guard refusing pre-release-suffixed tags and requiring the owner-approval checkbox on manual dispatch.
- **Compose hardening**: pinned GHCR images with `pull_policy`, `no-new-privileges`, `cap_drop: ALL` (app keeps `SETUID/SETGID/CHOWN/FOWNER/DAC_OVERRIDE` for the `setpriv` drop), Redis runs as `user: redis` with memory cap, log rotation on both services, and the Redis healthcheck switched to `REDISCLI_AUTH` so the password no longer appears in `docker inspect`/`ps`.
- `Dockerfile` base image is now `ARG NODE_IMAGE` (GHCR mirror → `public.ecr.aws` fallback), documented for air-gapped builds.
- Installer gained `doctor` (read-only registry/auth/container/nginx/firewall report), `status`, `logs`, menu entry 10, GHCR credential bootstrap during install, `update` re-executes the updated script instead of running old logic against new files, and a deployment summary printing the running image, commit and launcher target.

## [0.4.5] — 2026-12-02
- Release v0.4.5 promoted to `main` as the stable release after owner testing and approval (تست شد, 2026-12-02).
### Fixed
- **`scripts/ubuntu.sh` rebuilt from the root** (same README commands, same Docker + Nginx + SSL method): the recurring `/usr/local/bin/portfolio-deploy: line N: docker: command not found` during compose validate/pull/build is impossible now — the script resolves the docker binary (PATH + `/usr/local/bin` + `/usr/bin` + `/snap/bin`), auto-installs Docker when missing (official signed-by apt repo → Ubuntu `docker.io` fallback → `get.docker.com` last resort), and verifies `docker compose version` and `docker info` in an idempotent `require_docker` preflight that every `run_docker`/`compose_cmd` call goes through, failing fast with an actionable message instead of a raw "command not found".

### Changed
- **Installer speed:** exactly one `apt-get update` per run (flag + lock file), and apt is skipped entirely on re-runs when all host packages and Docker are already present; fewer apt retries/timeouts, no long sleeps.
- **Installer hardening:** UFW rules now detect the real sshd port (`ss`/`sshd_config`) before enabling so SSH is never locked out; swap is created only when RAM < 2GB and no swap exists; repo clone wizard keeps README Option A (SSH deploy key) and Option B (HTTPS PAT, token never persisted); global `portfolio-deploy` command is re-synced on every run; version markers stay at `0.4.4` (bump happens at release time).

## [0.4.4] — 2026-12-02
### Security
- **Contact form race & enumeration fixes (`src/modules/contact/actions.ts`):** consultation creation now runs inside a single `prisma.$transaction` with a P2002 retry loop on the unique `code` (max 5 attempts), eliminating the code-generation race; duplicate submissions are deduplicated case-insensitively over the last 10 minutes; the honeypot field now fails silently (`{ success: true }`, no code) so bots cannot learn whether they were detected.
- **CSRF origin & client-IP hardening (`src/core/security/index.ts`):** an empty `Origin` header is now rejected; `extractClientIp()` uses the LAST `X-Forwarded-For` entry (host nginx appends the real peer last), validated as IPv4/IPv6, with `X-Real-IP` fallback.
- **CSP hardening (`next.config.mjs`, `app/api/media/[...key]/route.ts`):** removed `'unsafe-inline' 'unsafe-eval'` from `script-src` and added `object-src 'none'`; inline-SVG media responses now carry a locked-down CSP (`default-src 'none'; style-src 'unsafe-inline'; img-src 'self' data:; font-src 'self' data:`).
- **Server-action origins & cookies (`next.config.mjs`, `src/core/auth/cookie-options.ts`):** removed wildcard `*.run.app` / `*.googleusercontent.com` allowed-action origins (exact `APP_URL` host only); `SameSite=None` + `Partitioned` cookies are now applied only on those hosts.
- **Upload body limit (`next.config.mjs`):** `bodySizeLimit` lowered from `30mb` to `26mb` to match `UPLOAD_MAX_SIZE` (25 MB); `eslint.ignoreDuringBuilds` set to `false` so lint errors fail builds.
- **Session secret observability (`src/core/config/index.ts`, `app/api/readyz/route.ts`):** falling back to an ephemeral `SESSION_SECRET` now logs a loud startup error and `/api/readyz` reports `sessionSecret: "env" | "ephemeral"`.
- **SVG sanitizer blocklist extended (`src/core/storage/index.ts`):** additionally rejects `<set`, `<animate*`, `attributename=`, `<handler`, `<listener`, dangerous `data:` URIs and `vbscript:`.
- **Auth hardening (`src/core/auth/index.ts`, new `instrumentation.ts`):** constant-time dummy Argon2 verify on unknown usernames to equalize login timing; shared Zod schemas for admin username/email/password reused by the first-run claim flow with uniqueness pre-check + P2002 handling; hourly `purgeExpiredAuthArtifacts()` (expired sessions, sessions revoked >7d, rate-limit buckets older than 24h) registered via Next.js `instrumentation.ts`.
- **DB-fallback visibility (`src/core/logging/index.ts` + 5 public CMS repositories):** new `warnDbFallback(source, error)` logger wired into all 14 cache-fallback catch sites.
- **`app/sitemap.ts`:** uses `env.APP_URL` instead of a hardcoded domain.

### Fixed
- **`scripts/ubuntu.sh`:** Docker Engine is now installed from the official Docker apt repository with a `signed-by` keyring (`/etc/apt/keyrings/docker.asc`, `docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin`) instead of piping `get.docker.com` into `sh` (clear-error fallback to the convenience installer retained); non-interactive mode refuses `rm -rf` of a non-empty target directory unless `FORCE_CLEAR_DIR=1`; UFW now allows the actual configured sshd port (read from `sshd -T`) before enabling, instead of only 22; the swapfile is sized dynamically (enough to reach ~2.5 GB RAM+Swap, minimum 2 GB, capped at 8 GB) instead of a fixed 2 GB.

### Changed
- **`AGENTS.md`:** new permanent Section 5 "Agent Working Law — Cloud Sandbox Limits & Release Gate": agents run only the gates the sandbox can run (no installs), commit each completed operation promptly to `develop`, and promote to `main`/stable release only after the owner explicitly confirms testing.
- Release v0.4.4 promoted to `main` as the stable release after owner testing and approval (2026-12-02).

## [0.4.3] — 2026-12-02
### Changed
- Release v0.4.3 promoted after staging QA verification.

## [0.4.2] — 2026-11-30 — Fix `seed.ts` Event-Loop Hang with Live Redis & Full Compose Smoke Tests
### Fixed
- **Root-Cause Fix for Entrypoint Hanging After `[seed] Completed successfully` (`scripts/seed.ts` + `src/core/cache/index.ts`):** When Redis is running via `docker-compose.yml`, importing `src/core/auth` in `scripts/seed.ts` initializes `cacheService` and opens a live `ioredis` TCP connection (`Redis cache connected`). Previously `seed.ts` only called `prisma.$disconnect()` without closing `cacheService`'s Redis socket, leaving an active handle in the Node.js event loop so `tsx scripts/seed.ts` never exited and `docker-entrypoint.sh` never reached `exec next start` (causing `/api/readyz` to time out after 120s). Added `cacheService.disconnect()` (`quit()` + timeout fallback `disconnect(false)`), wired `shutdown()` in `scripts/seed.ts` to disconnect both Prisma and Redis before exiting (`process.exit(0)` / `1`), and added explicit `-u 1001:1001` on `docker compose exec` seed/migration commands in `scripts/ubuntu.sh`.
- **Full `docker-compose.yml` (App + Redis) Smoke Test Across CI, Pre-Release & Stable Release:** Added `image: ${PORTFOLIO_IMAGE:-portfolio-app:local}` on `app` in `docker-compose.yml` and upgraded `.github/workflows/ci.yml`, `.github/workflows/prerelease.yml`, and `.github/workflows/release.yml` to boot the full Compose stack with live Redis, verify `/api/readyz` (`"status":"ready"` + `"cache":"redis"`) and `GET /` (`200 OK`), and verify `timeout 15 docker compose exec -T -u 1001:1001 app ./node_modules/.bin/tsx scripts/seed.ts` exits cleanly.

## [0.4.1] — 2026-11-30 — Fix Production Container Boot (`next.config.mjs` + `setpriv` HOME)
### Fixed
- **Root-Cause Fix for `/api/readyz` Startup Failure in Docker (`next.config.ts` -> `next.config.mjs`):** `Dockerfile` runs `npm prune --omit=dev`, which removes `typescript`. `next start` previously attempted to transpile `next.config.ts` at container boot and install `typescript` as non-root `nextjs`, causing container startup failure and `/api/readyz` timeouts. Converted configuration to native ESM `next.config.mjs` so Next.js boots immediately with zero runtime `typescript` dependency.
- **Hardened `scripts/docker-entrypoint.sh` & `Dockerfile` Startup:** Exported `HOME=/home/nextjs` and `USER=nextjs` prior to `setpriv` privilege drop, invoked `./node_modules/.bin/prisma` and `./node_modules/.bin/tsx` directly without `npx`, regenerated Prisma client cleanly after `npm prune --omit=dev`, and switched container `CMD` to direct `./node_modules/.bin/next start`.
- **Enhanced `portfolio-deploy` Failure Diagnostics & CI Boot Smoke Test:** `wait_for_local_readyz()` now logs `docker compose ps`, raw `/api/readyz` response, and container logs into `/var/log/portfolio-deploy.log` if readiness fails; `.github/workflows/ci.yml` and `.github/workflows/prerelease.yml` now actually boot the built Docker image and verify `/api/readyz` (`200 OK`) and `GET /` (`200 OK`).

## [0.4.0] — 2026-11-30 — Hardened Ubuntu Server Deployment & Complete Coolify Removal
### Removed
- **Removed All Coolify Support & Documentation:** Removed Coolify deployment instructions from `README.md` and `AGENTS.md`, removed `COOLIFY_*` deploy webhook steps from `.github/workflows/prerelease.yml` and `.github/workflows/release.yml`, removed Coolify `SERVICE_URL_APP*` / `SERVICE_FQDN_APP` env vars from `docker-compose.yml` and `next.config.ts`, and removed Traefik `expose: ["3000"]`.

### Fixed & Hardened (`scripts/ubuntu.sh` / `portfolio-deploy`)
- **Non-Root `sudo` Logging Bug:** Fixed `run_logged()` and `build_and_start_stack()` failing on root-owned `/var/log/portfolio-deploy.log` when invoked via a non-root `sudo` user (now pipes through `run_as_root tee -a` cleanly).
- **Fresh VPS `apt` & Port 80 Conflicts:** Added `-o DPkg::Lock::Timeout=60` to `run_apt_get` to avoid unattended-upgrades lock failures, and added automatic detection/cleanup of conflicting `apache2` listeners on ports `80/443` before Nginx startup.
- **Private Repo Clone & Branch Switch Reliability:** Added non-empty directory guard before `git clone`, prepending/per-repo `core.sshCommand` pinning for SSH Deploy Keys when `~/.ssh/config` already defines `Host github.com`, and `FETCH_HEAD` support in `update_portfolio()` for reliable branch switching (`main <-> develop`).
- **Nginx, SSL Reconfigure & `.env` Sync:** Wired `DOMAIN`, `AUTO_SEED`, `CACHE_TTL`, `UPLOAD_MAX_SIZE`, and `MEDIA_PUBLIC_URL` in `docker-compose.yml` + `next.config.ts`; preserved `www.` SAN domains in Network Menu Certbot renewals; synced `HOST_PORT` / `www.` changes cleanly on SSL reconfigures; and removed stale Nginx site configs when changing domains in Settings Editor.

## [0.3.1] — 2026-11-30 — Zero-APT Dockerfile & Clean Coolify Environment Variables
### Fixed
- **Eliminated `apt-get` Completely from `Dockerfile`:** Switched base image to `node:22-bookworm` (with `libssl3`, `ca-certificates`, `openssl`, and `setpriv` pre-installed), replaced `gosu` with built-in `setpriv` in `scripts/docker-entrypoint.sh`, and added a Prisma `VACUUM INTO` snapshot fallback in `scripts/backup.sh`. Builds now require **zero** Debian APT network requests during Coolify or Ubuntu container builds.
- **Clean Minimal Coolify Environment Variables:** Removed all pre-filled admin credentials (`ADMIN_BOOTSTRAP_USERNAME`, `ADMIN_BOOTSTRAP_EMAIL`, `ADMIN_BOOTSTRAP_PASSWORD`) and fixed container internals from `docker-compose.yml` and `.env.example`. Importing into Coolify now exposes only the minimal required secrets (`SESSION_SECRET`, `REDIS_PASSWORD`) while initial admin setup happens securely in the `/admin/login` first-run UI (or transiently in `scripts/ubuntu.sh`).

## [0.3.0] — 2026-11-29 — Interactive `portfolio-deploy` Console & Private Repo Automation
### Added
- **Interactive Cherry Deploy Console (`scripts/ubuntu.sh` / `portfolio-deploy`):** Replaced plain CLI flow with a Songbird-inspired interactive menu automatically installed globally to `/usr/local/bin/portfolio-deploy`, featuring guided Install, Private GitHub Update, Service Restart, Settings Editor (`.env`), Database & Backup/Restore menu, Mirrors/Network/SSL menu, Live Logs viewer, System Health & Port Binding audit, and Safe Uninstall.
- **Private Repository Clone & Credential Assistant:** Supports one-time SSH Deploy Key generation/verification as well as Fine-Grained PAT HTTPS cloning and owner-safe updates (`run_git`).
- **Zero-Hang VPS Hardening:** Added IPv4-enforced host APT flags with timeouts/retries, automatic `APT_MIRROR` detection, `DOCKER_BUILD_NETWORK=host`, and low-RAM (`<2.4 GB`) 2 GB swapfile safeguard.
- **Updated `README.md`:** Step-by-step Private Repo setup guides for both Ubuntu (`portfolio-deploy`) and Coolify (`docker-compose.yml` + Traefik).

## [0.2.2] — 2026-11-29 — Docker apt-get IPv4/Mirror Resilience & Private Repo Deployment
### Fixed
- **Eliminated `apt-get` Hangs During Docker Builds (`Dockerfile`):** Removed redundant `apt-get` runs from `deps` and `builder` stages, replaced `curl` healthcheck with native Node `fetch()`, enforced `Acquire::ForceIPv4=true` with short timeouts + retries, and added `DOCKER_BUILD_NETWORK=host` + automatic `APT_MIRROR` detection in `scripts/ubuntu.sh`.
- **Private GitHub Repository Support:** Updated `scripts/ubuntu.sh` to execute Git operations as the repository owner (`runuser`) so SSH Deploy Keys work cleanly under `sudo`, and updated `README.md` with step-by-step Private Repo setup guides for Ubuntu (SSH Deploy Key / Fine-Grained PAT) and Coolify (GitHub App / Deploy Key).

## [0.2.1] — 2026-11-29 — Domain HTTPS, Nginx + Certbot & Coolify Traefik Auto-Routing
### Changed
- **Zero Public `:3000` Exposure:** Bound container host port strictly to `127.0.0.1:${HOST_PORT:-3000}:3000` in `docker-compose.yml` so port `3000` is never exposed on public interfaces.
- **Automated Ubuntu Nginx + Let's Encrypt SSL (`scripts/ubuntu.sh`):** Installer now prompts for your custom domain, installs `nginx` and `certbot`, configures reverse-proxy headers + `32MB` uploads + unbuffered Range streaming, opens ports `80/443`, and issues HTTPS SSL certificates automatically.
- **Coolify Traefik Auto-Routing:** Wired `${SERVICE_URL_APP_3000}` and `SERVICE_FQDN_APP` across `docker-compose.yml` and `next.config.ts` so setting a domain in Coolify UI configures Traefik TLS and Server Action origins automatically.

## [0.2.0] — Unified Portfolio CMS, Network Channels & Single Docker DevOps
### Added
- **Admin CMS Network Channels Editor:** Full CRUD management for social/contact channels with official brand vector icons (`github`, `linkedin`, `telegram`, `whatsapp`, `email`, `x`, `instagram`, `youtube`, `website`), plus footer cleanup removing the legacy static `DIRECT INQUIRIES` column.
- **Reliable JSON Admin Auth Endpoints:** Dedicated `/api/admin/auth/login`, `/setup`, and `/logout` routes for clean client auth handling under reverse proxies and iframes.
- **Unified Single Docker Architecture & `scripts/ubuntu.sh`:** Single `docker-compose.yml` compatible identically with Ubuntu Server (`sudo bash scripts/ubuntu.sh` / `update`) and Coolify GUI deployments.
- **CI/CD Pipelines:** Automated `ci.yml`, `prerelease.yml` (`develop`), and `release.yml` (`main`) workflows with GHCR container tagging and Coolify webhook support.
### Removed
- Consolidated redundant documentation and scripts into a lean, lightweight repository layout.

## [0.1.0] — Initial Stable Production Baseline (`main`)
### Added
- Full-stack Next.js 15 App Router portfolio and headless CMS with Cherry Red design tokens (`#B3264A`).
- SQLite WAL persistence via Prisma ORM, Redis caching with bounded LRU fallback, and Argon2id single-tier `/admin` authentication with immutable audit events.
- Modern Full-Stack Tech Stack section (`simple-icons` official vector logos) with full Admin CRUD and dynamic `/#projects`, `/#stack`, `/#solutions`, `/#experience`, `/#impact`, and `/contact` navigation.
- Streamed HTTP Range (`206`/`416`) media delivery, WAL-safe SQLite backup & restore verification scripts, multi-stage `Dockerfile`, and Coolify/Dokploy `docker-compose.yml`.
- Automated GitHub Actions CI/CD (`ci.yml`, `prerelease.yml`, `release.yml`) and comprehensive local, Docker, and Coolify documentation.
