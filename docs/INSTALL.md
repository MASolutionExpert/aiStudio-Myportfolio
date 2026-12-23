# Installation guide

The complete, step by step guide to putting the Portfolio & Lightweight CMS on a
server. The automated path is one command; every step it performs is written
out below, so you can also do it by hand.

```bash
curl -fsSL https://raw.githubusercontent.com/MASolutionExpert/aiStudio-Myportfolio/main/install.sh | sudo bash
```

---

## 1. What you need

| Requirement | Detail |
|---|---|
| Server | A Debian or Ubuntu machine with systemd as PID 1 (Debian 12/13, Ubuntu 22.04/24.04). |
| Size | 512 MB RAM and 4 GB disk are enough; 1 GB RAM and 10 GB disk are comfortable. |
| Domain | A domain with an A/AAAA record pointing at the server's public IP. |
| Ports | 80 and 443 open inbound. Nothing else has to be open - the application listens on 127.0.0.1 only. |
| Root | The installer needs root (it writes to /opt, /etc and /var/lib). |

**Not needed:** Docker, a container registry, a Node.js installation, npm, a
compiler, a package manager for Node. The application and its Node.js runtime
arrive as one prebuilt runtime pack, and the only host package the installer
adds is `nginx` plus `certbot` for TLS.

---

## 2. The one command

```bash
curl -fsSL https://raw.githubusercontent.com/MASolutionExpert/aiStudio-Myportfolio/main/install.sh | sudo bash
```

The bootstrap resolves the selected Candidate or Stable release and downloads `scripts/portfolio.sh` from that exact release tag. It does not fetch the moving `main` branch. The CLI asks for the domain, certificate contact address, application port and first administrator credentials, then performs the steps in section 4.

### Unattended

```bash
curl -fsSL https://raw.githubusercontent.com/MASolutionExpert/aiStudio-Myportfolio/main/install.sh | sudo bash \
  --domain=portfolio.example.com \
  --email=you@example.com \
  --admin-user=admin \
  --admin-password='a-long-passphrase' \
  --channel=stable \
  --unattended
```

| Flag | Meaning |
|---|---|
| `--domain=NAME` | Public domain name. Enables nginx and TLS. |
| `--email=ADDRESS` | Certificate contact address (Let's Encrypt requires it). |
| `--admin-user=NAME` | First administrator user name. Default `admin`. |
| `--admin-password=SECRET` | First administrator password. Prefer the hidden interactive prompt; command-line values may be visible in process listings. Generated when omitted. |
| `--port=PORT` | Local port the application binds to. Default `3000`. |
| `--channel=candidate\|stable` | Which release line to install. Default `candidate`. |
| `--release=TAG` | Install one exact release, e.g. `v0.5.3-rc.37`. |
| `--no-tls` | Serve plain HTTP only (no certificate is requested). |
| `--unattended` | Never ask a question; missing values fall back to their defaults. |
| `--yes` | Explicitly confirms Restore/Uninstall in automation; use only after reviewing the target. |

---

## 3. What the installer produces

```text
/opt/portfolio/releases/<version>/   the unpacked runtime pack (immutable)
/opt/portfolio/current -> releases/<version>   symlink to the active release
/opt/portfolio/bin/portfolio        the deployment CLI
/etc/portfolio/portfolio.env        configuration and secrets (mode 640)
/etc/systemd/system/portfolio.service
/etc/nginx/sites-available/portfolio
/var/lib/portfolio/data/database/portfolio.sqlite   the database
/var/lib/portfolio/data/storage/    uploaded media
/var/lib/portfolio/backups/         backup archives
/usr/local/bin/portfolio            the command you type
```

The service runs as the unprivileged system user `portfolio`. Only the data
directory is writable by it; the rest of the system is protected by systemd.

---

## 4. What the installer does, step by step

### 4.1 Detect the system and the architecture

```bash
. /etc/os-release            # must be debian or ubuntu
uname -m                      # x86_64 -> linux-x64, aarch64 -> linux-arm64
```

### 4.2 Install the host packages

```bash
sudo apt-get update
sudo apt-get install -y --no-install-recommends nginx certbot python3-certbot-nginx sqlite3
```

`nginx` terminates TLS and proxies to the application. `certbot` issues and
renews the certificate. `sqlite3` is used for consistent, online-safe backups.

### 4.3 Create the user and the directories

```bash
sudo useradd --system --home-dir /var/lib/portfolio --shell /usr/sbin/nologin portfolio
sudo install -d -m 0755 /opt/portfolio/releases
sudo install -d -m 0750 -o root -g portfolio /etc/portfolio
sudo install -d -m 0750 -o portfolio -g portfolio /var/lib/portfolio \
  /var/lib/portfolio/data/database /var/lib/portfolio/data/storage
sudo install -d -m 0700 -o portfolio -g portfolio /var/lib/portfolio/backups
```

### 4.4 Resolve the release

The newest candidate is read from the release feed (no API key, no rate limit):

```bash
curl -fsSL https://github.com/MASolutionExpert/aiStudio-Myportfolio/releases.atom \
  | tr '<' '\n' | grep -o 'releases/tag/[^"]*' | sed 's|.*/||' \
  | grep -E '^v[0-9][0-9.]*-rc\.[0-9]+$' | head -n 1
```

The newest stable release is read from the API, with the `releases/latest`
redirect as a fallback when the API is rate limited.

### 4.5 Download and verify the runtime pack

```bash
curl -fL -o portfolio-server-<tag>-linux-x64.tar.gz \
  https://github.com/MASolutionExpert/aiStudio-Myportfolio/releases/download/<tag>/portfolio-server-<tag>-linux-x64.tar.gz
curl -fL -o portfolio-server-<tag>-linux-x64.tar.gz.sha256 \
  https://github.com/MASolutionExpert/aiStudio-Myportfolio/releases/download/<tag>/portfolio-server-<tag>-linux-x64.tar.gz.sha256
sha256sum -c portfolio-server-<tag>-linux-x64.tar.gz.sha256
```

The checksum comes from the same release, so a truncated or tampered download
is rejected before anything is unpacked.

### 4.6 Unpack

```bash
sudo tar -xzf portfolio-server-<tag>-linux-x64.tar.gz -C /opt/portfolio/releases
sudo mv /opt/portfolio/releases/portfolio /opt/portfolio/releases/<tag>
sudo chown -R portfolio:portfolio /opt/portfolio/releases/<tag>
sudo ln -sfnT /opt/portfolio/releases/<tag> /opt/portfolio/current
```

The pack contains `portfolio/VERSION`, `portfolio/ARCH`, `portfolio/node/` (the
Node.js runtime), `portfolio/app/` (the built application with its production
dependencies) and `portfolio/bin/portfolio-start.sh`.

The download is about 180 MB and unpacks to about 700 MB. Everything that is
only needed while building (the webpack cache, the SWC compiler, the musl
variants of the native libraries) is removed from the pack - the server never
compiles anything.

### 4.7 Write the configuration

`/etc/portfolio/portfolio.env` (mode 640, owned by `root:portfolio`):

```bash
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
ADMIN_BOOTSTRAP_PASSWORD="secretpassword"
AUTO_SEED=true
CACHE_TTL=300
UPLOAD_MAX_SIZE=26214400
REDIS_URL=
```

`SESSION_SECRET` is generated once and must survive every update: it keys the
admin session cookies. `REDIS_URL` may stay empty - the application then uses
its bounded in-process cache.

### 4.8 Write the systemd unit

```ini
[Unit]
Description=Portfolio & Lightweight CMS
Documentation=https://github.com/MASolutionExpert/aiStudio-Myportfolio
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=portfolio
Group=portfolio
WorkingDirectory=/opt/portfolio/current/app
EnvironmentFile=/etc/portfolio/portfolio.env
ExecStart=/opt/portfolio/current/bin/portfolio-start.sh
Restart=on-failure
RestartSec=5
TimeoutStopSec=30
KillSignal=SIGTERM
StandardOutput=journal
StandardError=journal
SyslogIdentifier=portfolio

# hardening: the service may only write into the data directory
NoNewPrivileges=true
PrivateTmp=true
ProtectHome=true
ProtectSystem=full
ProtectKernelTunables=true
ProtectKernelModules=true
ProtectControlGroups=true
RestrictSUIDSGID=true
LockPersonality=true
ReadWritePaths=/var/lib/portfolio

[Install]
WantedBy=multi-user.target
```

### 4.9 Start the service

```bash
sudo systemctl daemon-reload
sudo systemctl enable --now portfolio
```

`bin/portfolio-start.sh` applies the Prisma migrations, runs the idempotent
seed (default content plus the first administrator) and then starts the
application. The seed never overwrites existing records or accounts.

### 4.10 Wait for readiness

```bash
curl -fsS http://127.0.0.1:3000/api/readyz
```

The installer waits up to three minutes for this endpoint. If it never becomes
ready the journal of the service is printed and the installation stops.

### 4.11 Configure nginx

`/etc/nginx/sites-available/portfolio`:

```nginx
# Managed by portfolio.sh - do not edit by hand.
server {
    listen 80;
    listen [::]:80;
    server_name example.com;

    ssl_certificate     /etc/letsencrypt/live/example.com/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/example.com/privkey.pem;
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_session_cache shared:SSL:10m;
    ssl_session_timeout 1d;

    client_max_body_size 26m;

    location / {
        proxy_pass http://127.0.0.1:3000;
        proxy_http_version 1.1;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Host $host;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";
        proxy_read_timeout 60s;
    }
}
```

### 4.12 Request the certificate

```bash
sudo certbot --nginx -d example.com -m you@example.com --non-interactive --agree-tos --redirect
```

Afterwards the site is rewritten with the TLS block and the HTTP to HTTPS
redirect. If DNS does not resolve or Certbot cannot issue the certificate, the installer stops and reports failure. It does not report an HTTP-only deployment as a successful TLS installation. Fix DNS/firewall access and rerun the certificate command before treating the site as production-ready.

### 4.13 Install the command

```bash
sudo install -m 0755 portfolio.sh /opt/portfolio/bin/portfolio
sudo ln -sfn /opt/portfolio/bin/portfolio /usr/local/bin/portfolio
```

---

## 5. Verify the installation

```bash
sudo portfolio status
curl -fsS https://example.com/api/healthz
curl -fsS https://example.com/api/readyz
systemctl is-active portfolio
sudo portfolio doctor
```

Checklist:

- [ ] `portfolio.service` is active and enabled.
- [ ] `/api/healthz` returns `200`.
- [ ] `/api/readyz` returns `200` and `"status": "ready"`.
- [ ] The public domain redirects to HTTPS and returns `200`.
- [ ] Port 3000 is not reachable from the internet.
- [ ] `/admin` shows the login page and the first administrator can sign in.

---

## 6. Moving to a new server

The data lives outside the release, so a move is a copy plus a fresh install.

1. On the **old** server: `sudo portfolio backup`.
2. Copy the archive to the new server.
3. Install on the new server with the one command.
4. `sudo portfolio restore /tmp/portfolio-backup-<timestamp>.tar.gz`.

---

## 7. Migrating from the old Docker deployment

*** DESTRUCTIVE steps are marked. Take a backup of the old stack first. ***

1. Stop the old stack and keep its volumes:
   ```bash
   cd /opt/portfolio
   docker compose stop app      # or: sudo systemctl stop the old unit, if any
   ```
2. Read the location of the old database and media:
   ```bash
   DB_SRC=$(docker volume inspect portfolio_database --format '{{ .Mountpoint }}')
   echo "$DB_SRC"
   ```
3. *** DESTRUCTIVE *** Remove the old containers and volumes. The database and
   the media must be copied out first (steps 4 and 5).
   ```bash
   sudo apt-get purge -y docker-ce docker-ce-cli containerd.io docker-compose
   ```
4. Copy the database into the new layout:
   ```bash
   sudo install -d -m 0750 -o portfolio -g portfolio /var/lib/portfolio/data/database
   sudo cp "$DB_SRC/portfolio.sqlite" /var/lib/portfolio/data/database/portfolio.sqlite
   sudo chown portfolio:portfolio /var/lib/portfolio/data/database/portfolio.sqlite
   ```
5. Copy the media directory into `/var/lib/portfolio/data/storage`.
6. Run the new installer.
7. Remove the leftovers of the old deployment (the old manager and its compose file):
   ```bash
   sudo rm -rf /opt/portfolio/scripts /opt/portfolio/docker-compose.yml /opt/portfolio/.env
   ```
8. Apply the migrations and start the service:
   ```bash
   sudo systemctl start portfolio
   sudo portfolio doctor
   ```

The old `.env` file of the Docker deployment is not reused: the new installer
writes a fresh, complete `portfolio.env`. Copy `SESSION_SECRET` over if you
want the existing administrator sessions to survive the migration.

---

## 8. Uninstall

```bash
sudo portfolio uninstall          # asks for confirmation; keeps data and secrets
sudo portfolio uninstall --purge  # asks you to type PURGE; removes data and secrets
```

The uninstall removes the systemd unit, nginx site, `/opt/portfolio` and the CLI. A normal uninstall keeps the database, media, backups and `/etc/portfolio/portfolio.env`. Only `--purge` removes the data and secrets. For unattended operations, `--yes` bypasses confirmation and must be used cautiously.
