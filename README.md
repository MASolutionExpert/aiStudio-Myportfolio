# Mohammadreza Alborzi — Portfolio & Lightweight CMS

Full-stack portfolio and lightweight CMS powered by **Next.js 15 App Router**, **SQLite + Prisma ORM (WAL)**, and **Redis caching (with automatic in-memory LRU fallback)** — packaged for **private GitHub repository** deployment on **Ubuntu Server (`22.04` / `24.04`)** via the interactive **`portfolio-deploy`** console (`scripts/install.sh`).

Port `3000` is **never** exposed publicly to the internet in production: containers bind strictly to `127.0.0.1`, while **Nginx** + **Let's Encrypt SSL** (or your own TLS certificate) serve HTTPS cleanly on ports `80/443`.

---

## Ubuntu Server Deployment

One command installs everything on a fresh **Ubuntu 22.04 / 24.04** server
(64-bit, root access, ports 80/443 free, DNS `A` record pointing at the server).

### Step 1 — create a GitHub token (once, ~1 minute)

The repository and its container images are private, so the installer needs one token that can
read both.

1. Click your avatar (top right) → **Settings**
2. Left sidebar, bottom: **Developer settings** → **Personal access tokens** → **Fine-grained tokens**
3. **Generate new token**
4. Under **Repository access** choose **Only select repositories** → pick
   `MASolutionExpert/aiStudio-Myportfolio`
5. Under **Permissions → Repository permissions** set:
   - **Contents**: Read-only  (to download the source)
   - **Packages**: Read-only  (to pull the Docker image from ghcr.io)
6. **Generate token** and copy it

A classic token with `repo` + `read:packages` works identically if you prefer.

### Step 2 — run this single line on the server

It prompts for the token with hidden input, downloads the app, and opens the console:

```bash
sudo install -d -m 700 /opt/portfolio && read -r -s -p "GitHub token: " GH_TOKEN && echo && curl -fsSL -H "Authorization: Bearer $GH_TOKEN" https://api.github.com/repos/MASolutionExpert/aiStudio-Myportfolio/tarball/refs/heads/main | sudo tar -xz --strip-components=1 -C /opt/portfolio && sudo GH_TOKEN="$GH_TOKEN" bash /opt/portfolio/scripts/install.sh; unset GH_TOKEN
```

### Quick one-liner (curl | bash)

```bash
curl -fsSL https://raw.githubusercontent.com/MASolutionExpert/aiStudio-Myportfolio/main/scripts/install.sh | sudo bash
```

### Step 3 — pick “Install”, answer five questions

The console asks only for things it cannot know:

| Question | Notes |
|---|---|
GitHub token | skipped automatically if `GH_TOKEN` was exported; stored once, see below |
Public domain | leave empty to use the IP address / localhost |
HTTPS | 1 = HTTP only, 2 = Let's Encrypt (recommended), 3 = your own certificate |
Let's Encrypt email | only for option 2 |
Admin username, email, password | password ≥ 12 chars; the account is created on first boot |

Everything after that is automatic and idempotent:

```
host packages → Docker + Compose → git source → SESSION_SECRET / REDIS_PASSWORD
→ image from ghcr.io (or a local build) → containers → migrations + seed
→ Nginx reverse proxy → UFW (real SSH port, 80, 443) → TLS → /api/readyz check
```

When it finishes you get a summary with the running image, commit, URL and the recovery command.

## Where your token is stored

`/etc/portfolio/credentials` — owner `root`, mode **0600**, outside the repository directory.

* read from a helper (`read -s`), never echoed, never placed in a command argument or a
  `docker login` argv, and never written into `.git/config`
* the installer redacts anything that looks like a token (PATs, JWTs, `URL://user:pass@`,
  `*_TOKEN=`) before writing to `/var/log/portfolio-deploy.log`
* verified twice before saving: repository read access, and a real ghcr.io pull credential
* manage it from the console — **menu item 8 “GitHub access”**: show status, replace, re-verify,
  or overwrite-and-delete it (`shred`)

## Everyday operations

```bash
sudo portfolio-deploy              # the console (12 items, arrow keys or number)
sudo portfolio-deploy update       # backup → git pull → pull :latest → migrate → restart
sudo portfolio-deploy doctor       # read-only report: runtime, registries, auth, endpoints, nginx, TLS
sudo portfolio-deploy status       # containers, endpoint codes, versions
sudo portfolio-deploy logs         # application / nginx / installer logs
sudo portfolio-deploy db           # backup, restore, PRAGMA integrity_check, row counts
sudo portfolio-deploy net          # domain, TLS issue/renew, firewall, DNS-vs-IP check
sudo portfolio-deploy token        # token status, replace, verify, remove
sudo portfolio-deploy rollback     # restore from last backup
sudo portfolio-deploy containers   # start / stop / restart / shell / prune
sudo portfolio-deploy edit         # edit .env and re-apply
sudo portfolio-deploy uninstall    # remove everything
```

## Why Docker Hub is never required

`registry-1.docker.io` answers **403 Forbidden** to some networks. That is a refusal, not a
rate limit, so logins, mirrors and retry loops cannot fix it. This project therefore:

- builds the image in CI and publishes it to **ghcr.io** (`:latest`, `:vX.Y.Z`)
- mirrors the `redis` and `node` base images into ghcr.io from CI as well
- has the server **pull** (no compilation on your VPS) and fall back to a local build only if
  the registry is unusable, using `public.ecr.aws` bases
- contains a CI gate that fails if `docker-compose.yml` ever references a Docker Hub image again

## Branches, tags and images

| Thing | Value | Notes |
|---|---|---|
Branch | **`main` only** | no develop/QA channels
Image tags | `:latest`, `:vX.Y.Z`, `:sha-<commit>` | `:latest` is always the tip of `main`
GitHub Release | `vX.Y.Z` | rolling, published by CI on every push
Server default | `ghcr.io/massolutionexpert/aistudio-myportfolio:latest` | change with `IMAGE_TAG` in `.env`

---

## How the console is installed

`install` writes a two-line launcher at `/usr/local/bin/portfolio-deploy` that executes
`/opt/portfolio/scripts/install.sh`. There is only one copy of the installer on the machine, so
`portfolio-deploy update` always runs the logic that is actually checked out — no stale copies,
no version drift.

Non-interactive use (CI, provisioners):

```bash
sudo bash /opt/portfolio/scripts/install.sh install
sudo bash /opt/portfolio/scripts/install.sh update
sudo bash /opt/portfolio/scripts/install.sh doctor
```

---

## First administrator

The install wizard asks for the admin username, email and password and stores them as
`ADMIN_BOOTSTRAP_*` in `/opt/portfolio/.env` (0600); the account is created by the container on
first boot. Sign in at **`https://your-domain.com/admin/login`**.

If `ADMIN_BOOTSTRAP_PASSWORD` is empty, `/admin/login` instead shows a **one-time setup form**
that stays open to the public internet until someone claims it (it locks permanently afterwards).
On a public host always set the password during install, otherwise a scanner can reach the site
before you do.

---

## Versioning & GitHub Actions CI/CD

```text
push ──▶ main ──▶ ci.yml: quality gate ──▶ GHCR :latest / :vX.Y.Z / :sha-<commit>
                                        ├─▶ compose boot + /api/readyz assertion
                                        └─▶ rolling GitHub Release vX.Y.Z
```

```bash
npm run release:bump -- 0.5.0   # Updates package.json, package-lock.json & CHANGELOG.md
npm run deploy:verify           # Runs typecheck, lint, vitest, and production build
```

---

## Local Development & Verification

**Prerequisites:** Node.js `22.x` LTS + `npm` `10+`.

```bash
cp .env.example .env
npm ci
npm run db:deploy
npm run seed
npm run dev
```

| Command | Purpose |
| :--- | :--- |
| `npm run check` | `typecheck` + `lint` + `vitest run` |
| `npm run deploy:verify` | Full pre-release verification (`check` + `build`) |
| `npm run test:e2e` | Playwright end-to-end suite |
| `docker compose exec app ./scripts/backup.sh` | Create WAL-safe SQLite + media archive in `./backups/` |
| `./scripts/restore-test.sh` | Verify SHA-256 checksum and SQLite integrity of backup |
