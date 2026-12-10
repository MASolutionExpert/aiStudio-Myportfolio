# Deployment architecture

The previous deployment stack (Docker Compose + GHCR images + a 1200-line bash
manager + an interactive TUI + apt-safe/prerequisites/backup/restore helper
scripts + a release "bundle manifest") is REMOVED from the repository root.
It is replaced by a single, self-contained, Docker-free delivery model.

## 1. Principles

1. **No Docker on the server.** A 512 MB - 1 GB VPS must be able to run it.
2. **One network dependency: GitHub Releases.** No registry, no npm registry,
   no ECR mirror, no Docker Hub. The server only downloads from
   `github.com` (proven reachable) — the runtime pack is prebuilt by CI.
3. **One command to install.** `curl -fsSL .../install.sh | sudo bash`.
4. **Data lives outside the release.** The database, uploaded media, backups
   and secrets are never touched by an update.
5. **Every release is immutable and content-addressed** by its SHA-256.
6. **The rules of the repository are rewritten to match this model.**

## 2. Runtime pack (the only artifact the server downloads)

CI builds one tarball per architecture and attaches it to the release:

- `portfolio-server-<tag>-linux-x64.tar.gz`
- `portfolio-server-<tag>-linux-arm64.tar.gz`
- `portfolio-server-<tag>-linux-<arch>.tar.gz.sha256` (the manifest, one line)

Layout inside the tarball (single top-level directory `portfolio/`):

```
portfolio/
  VERSION            # the release tag, e.g. v0.5.3-rc.37
  ARCH               # linux-x64 | linux-arm64
  node/              # Node.js 22 runtime (bin/node, lib/, …)
  app/               # application tree
    .next/           # production build (next build)
    node_modules/    # production dependencies only (npm prune --omit=dev)
    app/ src/ prisma/ public/ scripts/seed.ts
    package.json next.config.mjs tsconfig.json
  bin/
    portfolio-start.sh   # migrate -> seed -> exec next start
```

The pack is self-contained: the server needs no Node installation, no npm and
no compiler. Everything that only exists for the build (the webpack cache, the
SWC binary, the musl variants of the native libraries) is removed again, so the
download is about 180 MB instead of 340 MB. `node/` is the runtime for the exact target architecture.

## 3. Server layout

```
/opt/portfolio/releases/<version>/   # unpacked packs (immutable)
/opt/portfolio/current -> releases/<version>   # symlink to the active pack
/etc/portfolio/portfolio.env         # configuration + secrets (mode 640)
/etc/systemd/system/portfolio.service
/var/lib/portfolio/data/database/portfolio.sqlite
/var/lib/portfolio/data/storage/    # uploaded media
/var/lib/portfolio/backups/
```

The service runs as the unprivileged system user `portfolio`.

## 4. Command surface (installed at /usr/local/bin/portfolio)

```
portfolio install [flags]     # first-time installation
portfolio update [--version]  # download a new pack, migrate, health check, rollback on failure
portfolio status              # service, version, health endpoints, disk usage
portfolio logs [--follow]     # journal of the service
portfolio backup              # sqlite backup + media + config -> tar.gz + sha256
portfolio restore <file>      # verify, restore, restart, health check
portfolio doctor              # diagnose a broken installation
portfolio uninstall [--purge] # remove service, nginx site, files (data kept unless --purge)
portfolio version             # installed version
```

Flags for `install`: `--domain`, `--email`, `--admin-user`,
`--admin-password`, `--port`, `--channel=candidate|stable`,
`--release=<tag>`, `--no-tls`, `--unattended`, `--help`, `--version`.

## 5. Environment written to /etc/portfolio/portfolio.env

```

==> status
  version        : not installed
  readiness      : unreachable
# Managed by portfolio.sh - do not edit by hand.
# Every value here ends up in the service environment. Keep the file readable
# by root and the service user only.
NODE_ENV=production
PORT=3000
HOST=127.0.0.1
APP_URL=https://example.com
DOMAIN=example.com
DATABASE_URL=file:/var/lib/portfolio/data/database/portfolio.sqlite
STORAGE_ROOT=/var/lib/portfolio/data/storage
SESSION_SECRET=0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef
ADMIN_BOOTSTRAP_USERNAME=admin
ADMIN_BOOTSTRAP_EMAIL=
ADMIN_BOOTSTRAP_PASSWORD=\"secretpassword\"
AUTO_SEED=true
CACHE_TTL=300
UPLOAD_MAX_SIZE=26214400
REDIS_URL=
```

## 6. Health contract

- liveness  `GET /api/healthz` -> 200
- readiness `GET /api/readyz`  -> 200 (sqlite + storage + cache backend)

Both are used by the installer, the updater and `portfolio doctor`.

## 7. Release model

- every push to `main` -> quality gate -> numbered candidate
  (`vX.Y.Z-rc.N`) with the two runtime packs attached
- explicit owner approval -> stable release (`vX.Y.Z`) reusing the SAME packs
- the server never builds anything and never talks to a registry
