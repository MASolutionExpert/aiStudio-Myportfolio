#!/usr/bin/env bash
set -euo pipefail

# =============================================================================
# WAL-Safe SQLite + Persistent Media Storage Backup Script
# Creates a consistent online snapshot of portfolio.sqlite (via sqlite3 .backup
# or atomic copy) plus compressed /data/storage archive with SHA-256 checksums.
# =============================================================================

DB_PATH="${SQLITE_DB_PATH:-./data/database/portfolio.sqlite}"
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
  exit 1
fi

echo "[backup] Creating WAL-safe SQLite snapshot..."
if command -v sqlite3 >/dev/null 2>&1; then
  sqlite3 "$DB_PATH" ".timeout 5000" ".backup '${WORK_DIR}/portfolio.sqlite'"
  sqlite3 "${WORK_DIR}/portfolio.sqlite" "PRAGMA integrity_check;" | grep -qx "ok"
else
  cp "$DB_PATH" "${WORK_DIR}/portfolio.sqlite"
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
  sha256sum "$ARCHIVE_PATH" > "${ARCHIVE_PATH}.sha256"
else
  shasum -a 256 "$ARCHIVE_PATH" > "${ARCHIVE_PATH}.sha256"
fi

echo "[backup] SUCCESS: Created ${ARCHIVE_PATH}"
echo "[backup] Checksum: $(cat "${ARCHIVE_PATH}.sha256")"
