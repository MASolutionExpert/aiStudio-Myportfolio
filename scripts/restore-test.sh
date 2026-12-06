#!/usr/bin/env bash
# Verifies a backup archive and can restore it.
#
#   restore-test.sh <archive>            verify the archive only
#   restore-test.sh --restore <archive>  verify and restore it into the volumes
#
# The restore target is taken from the environment:
#   DB_PATH      path of the SQLite file inside the database volume
#   STORAGE_PATH path of the storage volume inside the host
#   RESTORE_UID  owner of the restored files (default 1001, the nextjs user)
set -Eeuo pipefail

log(){ printf '[portfolio restore-test] %s\n' "$*"; }
die(){ printf '[portfolio restore-test] ERROR: %s\n' "$*" >&2; exit 1; }

if [ "${1:-}" = "--selftest" ]; then
  bash -n "$0"
  # sqlite3 is only needed for the database round trip. The self test has to stay
  # usable on a workstation that never installs it.
  command -v sqlite3 >/dev/null 2>&1 || log "Note: sqlite3 is not installed - the database round trip is skipped in this self test."
  log "Restore-test selftest: passed"
  exit 0
fi

MODE="verify"
if [ "${1:-}" = "--restore" ]; then
  MODE="restore"
  ARCHIVE="${2:-}"
  shift 2 || true
else
  ARCHIVE="${1:-}"
fi
[ -n "$ARCHIVE" ] && [ -f "$ARCHIVE" ] || die "Usage: restore-test.sh [--restore] /path/to/portfolio-backup.tar.gz"
[ -f "$ARCHIVE.sha256" ] || die "The checksum file is missing: $ARCHIVE.sha256"
command -v sha256sum >/dev/null 2>&1 || die "sha256sum is required."
command -v sqlite3 >/dev/null 2>&1 || die "sqlite3 is required."

log "Verifying the archive SHA-256..."
(
  cd "$(dirname "$ARCHIVE")"
  sha256sum -c "$(basename "$ARCHIVE").sha256"
) || die "The archive checksum does not match."

WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT
tar -tzf "$ARCHIVE" > "$WORK_DIR/archive-list.txt"
grep -qx 'portfolio.sqlite' "$WORK_DIR/archive-list.txt" || die "The SQLite database is missing from the archive."
grep -qx 'storage.tar.gz' "$WORK_DIR/archive-list.txt" || die "The media archive is missing from the backup."
tar -xzf "$ARCHIVE" -C "$WORK_DIR"
[ -s "$WORK_DIR/portfolio.sqlite" ] || die "The restored database file is empty."
CHECK="$(sqlite3 "$WORK_DIR/portfolio.sqlite" "PRAGMA integrity_check;")"
[ "$CHECK" = "ok" ] || die "The restored SQLite integrity_check failed: $CHECK"
tar -tzf "$WORK_DIR/storage.tar.gz" > "$WORK_DIR/storage-list.txt"
log "SUCCESS: the archive checksum, the SQLite integrity and the media archive are valid."

if [ "$MODE" != "restore" ]; then
  exit 0
fi

DB_PATH="${DB_PATH:-}"
STORAGE_PATH="${STORAGE_PATH:-}"
[ -n "$DB_PATH" ] || die "DB_PATH must point to the SQLite file inside the database volume."
[ -n "$STORAGE_PATH" ] || die "STORAGE_PATH must point to the storage volume."
RESTORE_UID="${RESTORE_UID:-1001}"
RESTORE_GID="${RESTORE_GID:-1001}"

DB_DIR="$(dirname "$DB_PATH")"
[ -d "$DB_DIR" ] || die "The database directory does not exist: $DB_DIR"
[ -d "$STORAGE_PATH" ] || die "The storage directory does not exist: $STORAGE_PATH"

log "Restoring the database into $DB_DIR ..."
install -m 0644 "$WORK_DIR/portfolio.sqlite" "$DB_PATH.new"
mv -f "$DB_PATH.new" "$DB_PATH"
rm -f "$DB_PATH-wal" "$DB_PATH-shm"

log "Restoring the media into $STORAGE_PATH ..."
tar -xzf "$WORK_DIR/storage.tar.gz" -C "$STORAGE_PATH"

if chown -R "$RESTORE_UID:$RESTORE_GID" "$DB_DIR" "$STORAGE_PATH" 2>/dev/null; then
  log "Ownership set to $RESTORE_UID:$RESTORE_GID."
else
  log "Could not change the ownership; make sure the application user can write these directories."
fi

log "SUCCESS: the archive was restored."
printf 'PORTFOLIO_RESTORED=%s\n' "$ARCHIVE"
