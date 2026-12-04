#!/usr/bin/env bash
set -Eeuo pipefail

log(){ printf '[portfolio restore-test] %s\n' "$*"; }
die(){ printf '[portfolio restore-test] ERROR: %s\n' "$*" >&2; exit 1; }

if [ "${1:-}" = "--selftest" ]; then
  bash -n "$0"
  command -v sqlite3 >/dev/null 2>&1 || die "sqlite3 is required."
  log "Restore-test selftest: passed"
  exit 0
fi

ARCHIVE="${1:-}"
[ -n "$ARCHIVE" ] && [ -f "$ARCHIVE" ] || die "Usage: restore-test.sh /path/to/portfolio-backup.tar.gz"
[ -f "$ARCHIVE.sha256" ] || die "Checksum file is missing: $ARCHIVE.sha256"
command -v sha256sum >/dev/null 2>&1 || die "sha256sum is required."
command -v sqlite3 >/dev/null 2>&1 || die "sqlite3 is required."

log "Verifying archive SHA-256..."
(
  cd "$(dirname "$ARCHIVE")"
  sha256sum -c "$(basename "$ARCHIVE").sha256"
)

WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT
tar -tzf "$ARCHIVE" > "$WORK_DIR/archive-list.txt"
grep -qx 'portfolio.sqlite' "$WORK_DIR/archive-list.txt" || die "SQLite database is missing from the archive."
grep -qx 'storage.tar.gz' "$WORK_DIR/archive-list.txt" || die "Media archive is missing from the backup."
tar -xzf "$ARCHIVE" -C "$WORK_DIR"
[ -s "$WORK_DIR/portfolio.sqlite" ] || die "Restored database file is empty."
CHECK="$(sqlite3 "$WORK_DIR/portfolio.sqlite" "PRAGMA integrity_check;")"
[ "$CHECK" = "ok" ] || die "Restored SQLite integrity_check failed: $CHECK"
tar -tzf "$WORK_DIR/storage.tar.gz" > "$WORK_DIR/storage-list.txt"
log "SUCCESS: archive checksum, SQLite integrity and media archive are valid."
