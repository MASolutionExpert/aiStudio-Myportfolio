# Site Operations & Disaster Recovery Runbook

This runbook provides actionable operational procedures for maintenance, automated backups, recovery drills, and database migration lifecycles.

---

## 1. Disaster Recovery & Backup Contract (Charter §23)

- **Recovery Point Objective (RPO):** 24 hours.
- **Recovery Time Objective (RTO):** `< 4 hours` (Drill simulation achieved in `< 10 seconds`).
- **Retention Schedule:** 14 days of encrypted/checksummed archives.

### 1.1 Automated Crontab Configuration
To run automated daily backups at 03:00 UTC, install the following crontab entry on the host:

```bash
# Edit crontab
crontab -e

# Daily backup at 03:00 UTC with 14-day rotation
0 3 * * * cd /opt/portfolio && ./scripts/backup.sh >> /var/log/portfolio_backup.log 2>&1
```

### 1.2 Manual Backup Execution
```bash
# Execute backup
./scripts/backup.sh

# Verify output archive and SHA256 checksum
ls -la ./backups/
```

### 1.3 Disaster Recovery Verification Drill
```bash
# Run automated restore drill against an isolated scratch sandbox
./scripts/restore-test.sh
```

---

## 2. Database Migrations & Schema Drift Check

### 2.1 Applying Production Migrations
```bash
# Apply pending Prisma migrations
docker compose run --rm migrate
```

### 2.2 Drift Check
```bash
# Ensure local schema matches the database without uncommitted changes
npx prisma migrate status
```

---

## 3. Seed Reset (Development & Staging Only)

Per Charter §27, the database seed script contains a strict runtime guard preventing execution when `APP_ENV=production`.

```bash
# Reset database in development
npm run seed
```

---

## 4. Emergency Administrative Recovery

If the administrator password or session is compromised:
1. Connect to the database:
   ```bash
   docker compose exec db psql -U postgres -d portfolio
   ```
2. Reset administrator credentials or invalidate all active sessions:
   ```sql
   DELETE FROM session WHERE "userId" = (SELECT id FROM "user" WHERE role = 'ADMIN');
   ```
3. Issue a fresh login token or update password hash via Better Auth CLI.
