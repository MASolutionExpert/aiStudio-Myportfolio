#!/usr/bin/env bash
set -euo pipefail

# =============================================================================
# WAL-Safe SQLite + Persistent Media Storage Backup Script
# Creates a consistent online snapshot of portfolio.sqlite (via sqlite3 .backup
# or Prisma VACUUM INTO) plus compressed /data/storage archive with SHA-256.
# =============================================================================

DB_PATH="${SQLITE_DB_PATH:-./data/database/portfolio.sqlite}"
if [ ! -f "$DB_PATH" ] && [ -n "${DATABASE_URL:-}" ] && [[ "${DATABASE_URL}" == file:* ]]; then
  RAW_DB="${DATABASE_URL#file:}"
  RAW_DB="${RAW_DB%%\?*}"
  [ -f "$RAW_DB" ] && DB_PATH="$RAW_DB"
fi

STORAGE_PATH="${STORAGE_ROOT:-./data/storage}"
BACKUP_DIR="${BACKUP_DIR:-./backups}"
TIMESTAMP="$(date -u +%Y%m%dT%H%M%SZ)"
WORK_DIR="$(mktemp -d)"

cleanup() {
  rm -rf "$WORK_DIR"
}
trap cleanup EXIT

mkdir -p "$BACKUP_DIR"

if [ ! -f "$DB_PATH" ]; then
  echo "[backup] ERROR: SQLite database file not found at $DB_PATH" >&2
  echo "[backup] DATABASE_URL=${DATABASE_URL:-<unset>}" >&2
  echo "[backup] Expected persistent database directory contents:" >&2
  ls -la "$(dirname "$DB_PATH")" >&2 2>/dev/null || true
  exit 1
fi

echo "[backup] Creating WAL-safe SQLite snapshot..."
if command -v sqlite3 >/dev/null 2>&1; then
  sqlite3 "$DB_PATH" ".timeout 5000" ".backup '${WORK_DIR}/portfolio.sqlite'"
  sqlite3 "${WORK_DIR}/portfolio.sqlite" "PRAGMA integrity_check;" | grep -qx "ok"
elif command -v node >/dev/null 2>&1 && [ -f "./node_modules/@prisma/client/index.js" ]; then
  DATABASE_URL="file:${DB_PATH}" BACKUP_OUT="${WORK_DIR}/portfolio.sqlite" node -e '
    import("./node_modules/@prisma/client/index.js").then(async ({ PrismaClient }) => {
      const out = process.env.BACKUP_OUT.replace(/\x27/g, "\x27\x27");
      const src = new PrismaClient();
      try {
        await src.$queryRawUnsafe("PRAGMA busy_timeout = 5000;");
        await src.$executeRawUnsafe(`VACUUM INTO \x27${out}\x27;`);
      } finally {
        await src.$disconnect();
      }
      const dst = new PrismaClient({ datasources: { db: { url: `file:${process.env.BACKUP_OUT}` } } });
      try {
        const res = await dst.$queryRawUnsafe("PRAGMA integrity_check;");
        if (!Array.isArray(res) || res[0]?.integrity_check !== "ok") {
          throw new Error("SQLite integrity_check failed");
        }
      } finally {
        await dst.$disconnect();
      }
    }).catch((err) => { console.error(err); process.exit(1); });
  '
else
  echo "[backup] ERROR: No safe SQLite online-backup tool is available (sqlite3 or generated Prisma Client required)." >&2
  exit 1
fi

echo "[backup] Archiving media storage from $STORAGE_PATH..."
if [ -d "$STORAGE_PATH" ]; then
  tar -czf "${WORK_DIR}/storage.tar.gz" -C "$STORAGE_PATH" .
else
  mkdir -p "${WORK_DIR}/empty_storage"
  tar -czf "${WORK_DIR}/storage.tar.gz" -C "${WORK_DIR}/empty_storage" .
fi

ARCHIVE_PATH="${BACKUP_DIR}/portfolio-backup-${TIMESTAMP}.tar.gz"
tar -czf "$ARCHIVE_PATH" -C "$WORK_DIR" portfolio.sqlite storage.tar.gz

if command -v sha256sum >/dev/null 2>&1; then
  (cd "$BACKUP_DIR" && sha256sum "$(basename "$ARCHIVE_PATH")" > "$(basename "$ARCHIVE_PATH").sha256")
else
  (cd "$BACKUP_DIR" && shasum -a 256 "$(basename "$ARCHIVE_PATH")" > "$(basename "$ARCHIVE_PATH").sha256")
fi

echo "[backup] SUCCESS: Created ${ARCHIVE_PATH}"
echo "[backup] Checksum: $(cat "${ARCHIVE_PATH}.sha256")"
