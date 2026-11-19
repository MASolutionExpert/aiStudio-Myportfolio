# Database Architecture — SQLite + Prisma ORM

## Engine & Runtime Pragmas

This application uses **SQLite** exclusively via **Prisma ORM** (`prisma/schema.prisma`). On startup, `src/lib/db.ts` configures:

- `PRAGMA journal_mode = WAL;` — Enables concurrent reads alongside safe serialized writes.
- `PRAGMA foreign_keys = ON;` — Enforces referential integrity (e.g., cascading `AdminSession` deletions).
- `PRAGMA busy_timeout = 5000;` — Prevents `SQLITE_BUSY` errors under short write bursts.
- `PRAGMA synchronous = NORMAL;` — Optimal durability/throughput balance under WAL mode.

## Persistence & Migrations

- **Local Development:** `file:./data/database/portfolio.sqlite`
- **Production (Docker/Coolify):** `file:/data/database/portfolio.sqlite` (mounted on named persistent volume `portfolio_database`)
- **Development migrations:** `npm run db:migrate`
- **Production migrations:** `npx prisma migrate deploy` (executed once automatically by `scripts/docker-entrypoint.sh`)

## Backup & Restore

- Never copy a live WAL-mode SQLite file naively while under write load.
- Use `./scripts/backup.sh`, which uses `sqlite3 .backup` for a WAL-consistent online snapshot, validates `PRAGMA integrity_check`, archives `/data/storage`, and writes a `.sha256` checksum.
- Validate backups regularly with `./scripts/restore-test.sh`.
