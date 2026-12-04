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
    EXPECTED="$(awk '{print $1}' "${ARCHIVE_PATH}.sha256")"
    ACTUAL="$(sha256sum "$ARCHIVE_PATH" | awk '{print $1}')"
  else
    EXPECTED="$(awk '{print $1}' "${ARCHIVE_PATH}.sha256")"
    ACTUAL="$(shasum -a 256 "$ARCHIVE_PATH" | awk '{print $1}')"
  fi
  [ -n "$EXPECTED" ] && [ "$EXPECTED" = "$ACTUAL" ] || {
    echo "[restore-test] ERROR: SHA-256 checksum mismatch." >&2
    exit 1
  }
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
elif command -v node >/dev/null 2>&1 && [ -f "./node_modules/@prisma/client/index.js" ]; then
  echo "[restore-test] Running Prisma/SQLite integrity_check..."
  RESTORE_DB="${WORK_DIR}/portfolio.sqlite" node -e '
    import("./node_modules/@prisma/client/index.js").then(async ({ PrismaClient }) => {
      const client = new PrismaClient({ datasources: { db: { url: `file:${process.env.RESTORE_DB}` } } });
      try {
        const result = await client.$queryRawUnsafe("PRAGMA integrity_check;");
        if (!Array.isArray(result) || result[0]?.integrity_check !== "ok") {
          throw new Error("SQLite integrity_check failed: " + JSON.stringify(result));
        }
      } finally {
        await client.$disconnect();
      }
    }).catch((error) => { console.error(error); process.exit(1); });
  '
else
  echo "[restore-test] ERROR: sqlite3 or generated Prisma Client is required to verify the restored database." >&2
  exit 1
fi

mkdir -p "${WORK_DIR}/storage_restored"
tar -xzf "${WORK_DIR}/storage.tar.gz" -C "${WORK_DIR}/storage_restored"

echo "[restore-test] SUCCESS: Backup archive ${ARCHIVE_PATH} verified and restorable."
