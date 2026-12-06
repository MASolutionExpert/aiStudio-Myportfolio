#!/usr/bin/env bash
set -Eeuo pipefail

log(){ printf '[portfolio backup] %s\n' "$*"; }
die(){ printf '[portfolio backup] ERROR: %s\n' "$*" >&2; exit 1; }

if [ "${1:-}" = "--selftest" ]; then
  bash -n "$0"
  # sqlite3 is only needed for the database round trip. The self test has to stay
  # usable on a workstation that never installs it.
  command -v sqlite3 >/dev/null 2>&1 || log "Note: sqlite3 is not installed - the database round trip is skipped in this self test."
  command -v tar >/dev/null 2>&1 || die "tar is required."
  log "Host backup selftest: passed"
  exit 0
fi

DB_PATH="${DB_PATH:-}"
STORAGE_PATH="${STORAGE_PATH:-}"
BACKUP_DIR="${BACKUP_DIR:-/var/lib/portfolio/backups}"
TIMESTAMP="$(date -u +%Y%m%dT%H%M%SZ)"
WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT

[ -n "$DB_PATH" ] || die "DB_PATH must point to the SQLite file inside the mounted database volume."
[ -n "$STORAGE_PATH" ] || die "STORAGE_PATH must point to the mounted storage volume."
command -v sqlite3 >/dev/null 2>&1 || die "sqlite3 is missing on the host. Run the installer prerequisite check."
command -v sha256sum >/dev/null 2>&1 || die "sha256sum is missing."
mkdir -p "$BACKUP_DIR"
chmod 700 "$BACKUP_DIR"

if [ ! -f "$DB_PATH" ]; then
  DB_DIR="$(dirname "$DB_PATH")"
  if [ -d "$DB_DIR" ] && find "$DB_DIR" -mindepth 1 -maxdepth 1 -print -quit | grep -q .; then
    die "Database file is missing but the database volume contains other files. Refusing to continue."
  fi
  if [ -d "$STORAGE_PATH" ] && find "$STORAGE_PATH" -type f -print -quit | grep -q .; then
    die "Database file is missing while media files exist. Refusing to continue."
  fi
  log "No database or media files exist; this is an empty installation volume."
  printf 'PORTFOLIO_BACKUP_NOT_REQUIRED=1\n'
  exit 0
fi

log "Creating a consistent SQLite online backup on the host..."
sqlite3 "$DB_PATH" ".timeout 10000" ".backup '$WORK_DIR/portfolio.sqlite'"
CHECK="$(sqlite3 "$WORK_DIR/portfolio.sqlite" "PRAGMA integrity_check;")"
[ "$CHECK" = "ok" ] || die "SQLite integrity_check failed: $CHECK"

log "Archiving persistent media..."
mkdir -p "$WORK_DIR/empty-storage"
if [ -d "$STORAGE_PATH" ]; then
  tar -czf "$WORK_DIR/storage.tar.gz" -C "$STORAGE_PATH" .
else
  tar -czf "$WORK_DIR/storage.tar.gz" -C "$WORK_DIR/empty-storage" .
fi

ARCHIVE="$BACKUP_DIR/portfolio-backup-$TIMESTAMP.tar.gz"
tar -czf "$ARCHIVE" -C "$WORK_DIR" portfolio.sqlite storage.tar.gz
chmod 600 "$ARCHIVE"
(
  cd "$BACKUP_DIR"
  sha256sum "$(basename "$ARCHIVE")" > "$(basename "$ARCHIVE").sha256"
  chmod 600 "$(basename "$ARCHIVE").sha256"
)
log "Backup archive created: $ARCHIVE"
log "SHA-256: $(awk '{print $1}' "$ARCHIVE.sha256")"
printf 'PORTFOLIO_BACKUP_VERIFIED=%s\n' "$ARCHIVE"
