# Operations Runbook

Day-two operations for a portfolio installation running as the `portfolio` systemd service
behind nginx. Every command in this document is meant to be copy-pasteable on the server.

| Reference | Value |
|---|---|
| Service | `portfolio.service` |
| Application | `127.0.0.1:3000` (loopback only) |
| Reverse proxy | nginx, `/etc/nginx/sites-available/portfolio` |
| Configuration | `/etc/portfolio/portfolio.env` (mode 640, `root:portfolio`) |
| Database | `/var/lib/portfolio/data/database/portfolio.sqlite` |
| Media | `/var/lib/portfolio/data/storage/` |
| Backups | `/var/lib/portfolio/backups/` |
| Releases | `/opt/portfolio/releases/<version>/`, active one via `/opt/portfolio/current` |
| Logs | `journalctl -u portfolio` |
| Command | `/usr/local/bin/portfolio` (`install`, `update`, `status`, `logs`, `backup`, `restore`, `doctor`, `uninstall`, `version`) |

---

## 1. Daily operations

### 1.1 Morning check

```bash
sudo portfolio status
```

It reports the service state, the installed version, both health endpoints, the disk usage and
the age of the newest backup. A healthy installation answers:

```text
service    active (running)
version    v0.5.3
healthz    200 (0.02s)
readyz     200 ready (0.03s)
disk       38% used (612 MB of 1.6 GB)
last backup 2 hours ago
```

If `readyz` does not answer `200`, run `sudo portfolio doctor` (section 8).

### 1.2 Reading the logs

```bash
sudo portfolio logs                 # last 200 lines
sudo portfolio logs --follow        # live
sudo journalctl -u portfolio -n 100 --no-pager
sudo journalctl -u portfolio --since "1 hour ago" --no-pager
```

The journal is the only log source. There is no log file to rotate and nothing to ship
off the host unless you add it to your monitoring agent.

### 1.3 Routine maintenance

```bash
sudo systemctl restart portfolio    # ~1s downtime, no data impact
sudo systemctl reload nginx         # after editing the site
sudo nginx -t                      # always test before reloading
```

Never restart the service while a backup is running.

---

## 2. Update procedure and rollback semantics

### 2.1 Updating

```bash
sudo portfolio update                       # newest candidate
sudo portfolio update --release=v0.5.3      # one exact release
```

The update is transactional and never leaves the server in a half-updated state. The sequence is:

1. **Backup first.** A verified backup (database + media + configuration) is created and its
   SHA-256 is checked. If the backup fails, the update stops and nothing is changed.
2. **Download.** The runtime pack for the server architecture is fetched from GitHub Releases and
   verified against the SHA-256 manifest that travels with the release. A mismatch aborts.
3. **Unpack.** The pack is unpacked into a new directory `/opt/portfolio/releases/<new-version>/`.
   The previous release directory is left untouched.
4. **Migrate.** `prisma migrate deploy` is applied with the bundled Node runtime.
5. **Switch.** The symlink `/opt/portfolio/current` is moved to the new release and the service
   is restarted.
6. **Health check.** The updater polls `/api/readyz` until it answers `200`.

### 2.2 Rollback semantics

* **Automatic.** If any step after the backup fails — checksum mismatch, failed migration, a
  service that does not come up, a readiness probe that never turns green — the updater restores
  the previous symlink, restarts the service and verifies readiness again. The failed release
  directory is removed.
* **Manual.** A previous release directory is kept, so a rollback is a symlink move:

  ```bash
  ls -1 /opt/portfolio/releases/
  sudo ln -sfn /opt/portfolio/releases/v0.5.2 /opt/portfolio/current
  sudo systemctl restart portfolio
  curl -fsS http://127.0.0.1:3000/api/readyz
  ```

  Update `APP_URL`, `DOMAIN` or anything else that changed in `/etc/portfolio/portfolio.env`
  by hand if the two releases differ in configuration.
* **Schema caveat.** A rollback does **not** reverse Prisma migrations. If the old application
  cannot use the migrated schema, restore the database from the backup taken before the update
  (section 4) — that is the only safe way back.
* **The server never updates itself.** There is no timer, no cron job and no auto-update. An
  update only happens when an operator runs the command.

### 2.3 What an update never touches

```text
/var/lib/portfolio/data/database/   never
/var/lib/portfolio/data/storage/    never
/var/lib/portfolio/backups/         never
/etc/portfolio/portfolio.env         never (except new keys appended by the installer)
```

---

## 3. Backup policy

### 3.1 What a backup contains

`portfolio backup` writes one archive plus one checksum file:

```text
/var/lib/portfolio/backups/
  portfolio-backup-v0.5.3-20261210T083600Z.tar.gz
  portfolio-backup-v0.5.3-20261210T083600Z.tar.gz.sha256
```

The archive contains:

* a **consistent SQLite snapshot** (taken with the SQLite backup API while the service runs, so
  it is safe against a live database),
* the complete **media tree** (`/var/lib/portfolio/data/storage`),
* the **configuration** `/etc/portfolio/portfolio.env` — secrets included.

Because it contains the secrets and the session key, a backup archive is sensitive: keep it
encrypted wherever it is stored off the server, and restrict the permissions on the copy
(`chmod 0600`).

### 3.2 Recommended policy

| Frequency | Action |
|---|---|
| Every update | Automatic — the updater always backs up first. |
| Daily | `sudo portfolio backup` (cron at a low-traffic hour). |
| Weekly | Copy the newest archive to an off-site location, encrypted. |
| Monthly | Run a restore drill (section 4.2). |

A minimal daily cron entry (`/etc/cron.d/portfolio-backup`):

```cron
17 3 * * * root /usr/local/bin/portfolio backup >> /var/log/portfolio-backup.log 2>&1
```

Retention is manual — the archives accumulate. Keep at least the last seven daily backups and
every weekly one, and prune the rest:

```bash
ls -lh /var/lib/portfolio/backups/
find /var/lib/portfolio/backups -name 'portfolio-backup-*.tar.gz' -mtime +30 -delete
```

### 3.3 Disk pressure

```bash
df -h /var/lib/portfolio
du -sh /var/lib/portfolio/backups /var/lib/portfolio/data/storage /opt/portfolio/releases
```

Old release directories are pure code and can be deleted at any time (keep the current one and
the previous one). Backups can only be deleted after an off-site copy exists.

---

## 4. Restore and the restore drill

### 4.1 Restoring

```bash
sudo portfolio restore /var/lib/portfolio/backups/portfolio-backup-v0.5.3-20261210T083600Z.tar.gz
```

The command requires the adjacent SHA-256 sidecar and refuses an archive with a missing or
mismatched checksum. Before stopping the service it validates the archive structure, requires
the database, media tree and configuration payload, and runs SQLite `PRAGMA integrity_check`.
It also creates a fresh pre-restore backup of the current installation.

After validation, the command stages the restore payload, replaces the database, media and
configuration, restarts the service and waits for `/api/readyz`. Media is replaced exactly;
it is not merged with files left from the newer installation. If the restored service does not
become ready, the command attempts to return to the state captured immediately before restore.
The restored database is the one from the selected backup, so changes made after that backup
are intentionally lost. Keep both the selected archive and the pre-restore backup until the
result has been checked.

### 4.2 The monthly drill

A backup that was never restored is not a backup. Once a month:

```bash
sudo portfolio backup
ls -t /var/lib/portfolio/backups/*.tar.gz | head -n1
sha256sum -c /var/lib/portfolio/backups/portfolio-backup-*.tar.gz.sha256
```

Then restore it into the running installation and verify the content:

```bash
sudo portfolio restore /var/lib/portfolio/backups/portfolio-backup-<latest>.tar.gz
curl -fsS http://127.0.0.1:3000/api/readyz
sudo sqlite3 /var/lib/portfolio/data/database/portfolio.sqlite 'PRAGMA integrity_check;'
```

Record the date and the result in the operations log. A drill that ends with a restored site and
a signed-off checklist is what proves the backups work.

---

## 5. Certificate renewal

The certificate is issued by Let's Encrypt with the `certbot` nginx plugin. The `certbot.timer`
on the host renews it automatically.

```bash
sudo certbot certificates              # expiry dates and renewal state
sudo systemctl list-timers | grep certbot
sudo certbot renew --dry-run           # simulate a renewal, no rate limit consumed
```

Renewal is only possible if:

* port 80 is reachable from the internet,
* the DNS A record still points at this server,
* the nginx site for the domain is still enabled.

If the certificate expired, re-issue it:

```bash
sudo certbot --nginx -d <domain> --email <email> --agree-tos --no-eff-email --redirect
sudo systemctl reload nginx
```

Alert when the expiry date is less than 14 days away. A failed renewal attempt is visible in
`journalctl -u certbot.service`.

---

## 6. Monitoring

### 6.1 The health contract

| Endpoint | Meaning | Expected |
|---|---|---|
| `GET /api/healthz` | Liveness — the process answers. | `200` |
| `GET /api/readyz` | Readiness — SQLite and the storage directory are usable. The cache backend is reported but never fails the probe. | `200` |

Both are unauthenticated, lightweight and must never be made slow by an external call. They are
the only endpoints a monitor needs.

```bash
curl -fsS -o /dev/null -w '%{http_code} %{time_total}s
' http://127.0.0.1:3000/api/readyz
```

### 6.2 What to alert on

| Signal | Threshold | Severity |
|---|---|---|
| `/api/healthz` | not answering `200` for 2 minutes | critical |
| `/api/readyz` | not answering `200` for 5 minutes | critical |
| Disk usage on the data volume | > 80% | warning |
| Disk usage on the data volume | > 92% | critical |
| Memory | the service restarts repeatedly | warning |
| Certificate expiry | < 14 days | warning |
| No new backup | > 26 hours | warning |
| `journalctl` | `FATAL`/`unhandled` entries | warning |

A minimal external check (any uptime monitor is fine):

```bash
curl -fsS --max-time 5 -o /dev/null -w '%{http_code}
' https://<domain>/api/readyz
```

### 6.3 Logs to ship

```bash
sudo journalctl -u portfolio -n 500 --no-pager
sudo journalctl -u portfolio -p err --since "24 hours ago" --no-pager
```

The journal rotates with the host's `systemd-journald` configuration. Nothing else is written
to disk by the application.

---

## 7. Adding Redis later

Redis is optional. With an empty `REDIS_URL` the application uses its bounded in-process LRU
cache, and everything works. Adding Redis is a transparent improvement, not a migration.

### 7.1 Install a local Redis

```bash
sudo apt-get install -y redis-server
sudoedit /etc/redis/redis.conf
```

Recommended settings for a small host:

```text
bind 127.0.0.1 ::1
protected-mode yes
requirepass <a long random password>
maxmemory 128mb
maxmemory-policy allkeys-lru
save ""
appendonly no
```

```bash
sudo systemctl restart redis-server
redis-cli -a '<password>' ping
```

### 7.2 Point the application at it

```bash
sudoedit /etc/portfolio/portfolio.env
```

```ini
REDIS_URL=redis://:<password>@127.0.0.1:6379
```

```bash
sudo systemctl restart portfolio
curl -fsS http://127.0.0.1:3000/api/readyz | jq .checks.cache     # "redis"
```

### 7.3 Rules

* Redis is reachable over TCP only; never expose port 6379 to the internet.
* The password lives in `/etc/portfolio/portfolio.env` (mode 640) and in every backup — protect
  the archives accordingly.
* If Redis goes down, the application **keeps serving** from the in-process cache. A Redis outage
  is a performance event, not an outage.
* `CACHE_TTL` (default 300 s) controls the entry lifetime.

---

## 8. Diagnosing a broken installation

```bash
sudo portfolio doctor
```

It checks the service state, the symlink, the pack contents, the configuration file and its
permissions, the ownership of the data directories, the health endpoints, the nginx
configuration and the disk usage, and prints one line per check.

Manual fallbacks:

```bash
sudo systemctl status portfolio --no-pager
sudo journalctl -u portfolio -n 100 --no-pager
sudo nginx -t
sudo ss -ltnp | grep 3000
sudo -u portfolio test -w /var/lib/portfolio/data/database && echo "database writable"
sudo -u portfolio test -w /var/lib/portfolio/data/storage && echo "storage writable"
sqlite3 /var/lib/portfolio/data/database/portfolio.sqlite 'PRAGMA integrity_check;'
```

Common findings:

| Finding | Cause | Fix |
|---|---|---|
| `current` is a dangling symlink | the release directory was deleted | restore the directory or point the symlink at an existing release |
| `portfolio.env` is world-readable | wrong mode | `sudo chown root:portfolio /etc/portfolio/portfolio.env && sudo chmod 640 /etc/portfolio/portfolio.env` |
| the data directory is not writable by `portfolio` | ownership lost | `sudo chown -R portfolio:portfolio /var/lib/portfolio` |
| readyz returns `"storage": "failed"` | the storage tree is not writable | same as above |
| readyz returns `"database": "failed"` | the SQLite file is missing or corrupt | restore the database from the newest backup |

---

## 9. Moving the domain

The domain is stored in three places: the nginx site, `/etc/portfolio/portfolio.env`
(`DOMAIN` and `APP_URL`) and the certificate.

```bash
# 1. the DNS A record -> the new server (or the new IP), wait for the TTL
# 2. the nginx site
sudo sed -i 's/server_name old.example.com;/server_name new.example.com;/' /etc/nginx/sites-available/portfolio
sudo nginx -t && sudo systemctl reload nginx

# 3. the application configuration
sudoedit /etc/portfolio/portfolio.env     # DOMAIN= and APP_URL=https://new.example.com
sudo systemctl restart portfolio

# 4. the certificate
sudo certbot --nginx -d new.example.com --email <email> --agree-tos --no-eff-email --redirect
sudo certbot delete --cert-name old.example.com   # optional, removes the old certificate
```

`APP_URL` drives CSRF origin validation, so it must be changed together with the DNS and the
nginx site — otherwise the admin forms are rejected.

---

## 10. Scaling up to a bigger server

The application is a single process bound to the loopback interface. Scaling options, in order
of effort:

1. **More RAM/disk on the same host.** The runtime is identical; move the data directory, change
   the port if needed and re-issue the certificate. Nothing else changes.
2. **A bigger volume.** The media tree grows with uploads. `df -h` and prune old backups and
   old releases.
3. **Moving the media to another disk.** `STORAGE_ROOT` is a plain path; point it at a mounted
   volume (`/mnt/media`), `chown` it to `portfolio` and restart the service.
4. **Several app instances.** Supported by the architecture (the cache is externalised, the
   session key is shared) but it requires a shared `SESSION_SECRET`, a Redis instance instead
   of the in-process cache, and a load balancer that sets `X-Forwarded-Host`,
   `X-Forwarded-Proto` and `X-Forwarded-For`. **SQLite remains the database** — it must stay
   on one host with a local file. Do not put the SQLite file on NFS.
5. **Static media off the box.** `MEDIA_PUBLIC_URL` points the media URLs at a CDN or an object
   store; the files still live in `STORAGE_ROOT` unless the storage backend is changed.

---

## 11. Incident checklist

Print it and keep it next to the console.

```text
1. What is broken?      curl -fsS http://127.0.0.1:3000/api/readyz
                        curl -fsS -o /dev/null -w '%{http_code}
' https://<domain>/
2. Is the app running?  systemctl status portfolio
3. What does it say?    journalctl -u portfolio -n 200 --no-pager
4. Is the proxy sane?   nginx -t && ss -ltnp | grep -E ':(80|443|3000)'
5. Is the data sane?    df -h /var/lib/portfolio
                        sqlite3 /var/lib/portfolio/data/database/portfolio.sqlite 'PRAGMA integrity_check;'
6. Diagnose:            sudo portfolio doctor
7. Last known good:     sudo portfolio backup
8. Roll back:           ln -sfn /opt/portfolio/releases/<previous> /opt/portfolio/current
                        systemctl restart portfolio
9. Restore (last resort):
                        sudo portfolio restore /var/lib/portfolio/backups/<file>.tar.gz
10. Document:           version, symptom, cause, action, time
```

Rules during an incident:

* **Never delete production data.** `/var/lib/portfolio/data` is the source of truth; a backup
  that was never copied off the host is not a safety net.
* Take a backup **before** any change, not only before an update.
* A rollback is always preferable to a hand-edited fix.
* Report what was verified and what was not. An unverified claim is worse than an open question.
