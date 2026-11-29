#!/usr/bin/env bash
set -euo pipefail

# =============================================================================
# SQLite + Storage Backup Integrity & Restore Verification Script
# Verifies SHA-256 digest, unpacks archive into an isolated temp directory,
# and executes SQLite PRAGMA integrity_check on the restored database copy.
# =============================================================================

ARCHIVE_PATH="${1:-}"
if [ -z "$ARCHIVE_PATH" ]; then
  ARCHIVE_PATH="$(ls -t ./backups/portfolio-backup-*.tar.gz 2>/dev/null | head -n 1 || true)"
fi

if [ -z "$ARCHIVE_PATH" ] || [ ! -f "$ARCHIVE_PATH" ]; then
  echo "[restore-test] ERROR: No backup archive found. Pass path as first argument." >&2
  exit 1
fi

if [ -f "${ARCHIVE_PATH}.sha256" ]; then
  echo "[restore-test] Verifying SHA-256 checksum..."
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum -c "${ARCHIVE_PATH}.sha256"
  else
    shasum -a 256 -c "${ARCHIVE_PATH}.sha256"
  fi
fi

WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT

echo "[restore-test] Extracting archive to temporary sandbox..."
tar -xzf "$ARCHIVE_PATH" -C "$WORK_DIR"

if [ ! -f "${WORK_DIR}/portfolio.sqlite" ]; then
  echo "[restore-test] ERROR: portfolio.sqlite missing from archive" >&2
  exit 1
fi

if command -v sqlite3 >/dev/null 2>&1; then
  echo "[restore-test] Running SQLite PRAGMA integrity_check..."
  CHECK_RESULT="$(sqlite3 "${WORK_DIR}/portfolio.sqlite" "PRAGMA integrity_check;")"
  if [ "$CHECK_RESULT" != "ok" ]; then
    echo "[restore-test] ERROR: Integrity check failed: $CHECK_RESULT" >&2
    exit 1
  fi
fi

mkdir -p "${WORK_DIR}/storage_restored"
tar -xzf "${WORK_DIR}/storage.tar.gz" -C "${WORK_DIR}/storage_restored"

echo "[restore-test] SUCCESS: Backup archive ${ARCHIVE_PATH} verified and restorable."
