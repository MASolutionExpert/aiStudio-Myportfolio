# Operational Runbook

## Daily Operations
- **Verify Health:** `curl -fsS https://yourdomain.com/api/readyz`
- **Flush Public Cache:** Use the **Flush Cache** button in `/admin` top bar after bulk imports.
- **Inspect Security Audit Logs:** Open `/admin` → **Security & Audit**.

## Backup & Restore Procedure
1. Run backup:
   ```bash
   SQLITE_DB_PATH=/data/database/portfolio.sqlite STORAGE_ROOT=/data/storage ./scripts/backup.sh
   ```
2. Verify restore integrity:
   ```bash
   ./scripts/restore-test.sh ./backups/portfolio-backup-<timestamp>.tar.gz
   ```
3. To restore in an incident: stop the `app` container, replace `/data/database/portfolio.sqlite` (removing stale `-wal`/`-shm` files) and `/data/storage`, then start `app`.

## Admin Password Recovery
If locked out, reset the admin password only with direct host access via a one-off Prisma/Argon2id maintenance command, never by exposing a public reset backdoor.
