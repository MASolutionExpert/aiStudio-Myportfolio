#!/bin/sh
set -eu

STORAGE_DIR="${STORAGE_ROOT:-/data/storage}"
BACKUP_DIR="${BACKUP_DIR:-/data/backups}"
DB_DIR="/data/database"

# Derive database directory from DATABASE_URL when it points to a custom SQLite path
case "${DATABASE_URL:-file:/data/database/portfolio.sqlite}" in
  file:*)
    DB_PATH_RAW="${DATABASE_URL#file:}"
    DB_PATH_CLEAN="${DB_PATH_RAW%%\?*}"
    if [ -n "$DB_PATH_CLEAN" ] && [ "$DB_PATH_CLEAN" != ":memory:" ]; then
      DB_DIR="$(dirname "$DB_PATH_CLEAN")"
    fi
    ;;
esac

# Step 1: When started as root (Docker fresh mounted volumes are root-owned),
# prepare persistent directories, fix ownership, and drop privileges to `nextjs` (1001:1001).
if [ "$(id -u)" = "0" ]; then
  mkdir -p \
    "$DB_DIR" \
    "$STORAGE_DIR/images" \
    "$STORAGE_DIR/videos" \
    "$STORAGE_DIR/documents" \
    "$STORAGE_DIR/thumbnails" \
    "$STORAGE_DIR/generated" \
    "$STORAGE_DIR/temp" \
    "$BACKUP_DIR"

  chown -R nextjs:nodejs "$DB_DIR" "$STORAGE_DIR" "$BACKUP_DIR" 2>/dev/null || true

  export HOME=/home/nextjs
  export USER=nextjs

  if command -v setpriv >/dev/null 2>&1; then
    exec setpriv --reuid=1001 --regid=1001 --clear-groups "$0" "$@"
  elif command -v gosu >/dev/null 2>&1; then
    exec gosu nextjs "$0" "$@"
  fi
fi

# Step 2: Running as non-root `nextjs` — ensure subdirectories exist
mkdir -p \
  "$DB_DIR" \
  "$STORAGE_DIR/images" \
  "$STORAGE_DIR/videos" \
  "$STORAGE_DIR/documents" \
  "$STORAGE_DIR/thumbnails" \
  "$STORAGE_DIR/generated" \
  "$STORAGE_DIR/temp" \
  "$BACKUP_DIR"

# Step 3: Apply pending Prisma SQLite migrations safely
echo "[entrypoint] Applying Prisma SQLite migrations..."
./node_modules/.bin/prisma migrate deploy

# Step 4: Idempotent first-boot seed & optional admin bootstrap (never overwrites existing data)
if [ "${AUTO_SEED:-true}" = "true" ] && [ -f "./scripts/seed.ts" ]; then
  echo "[entrypoint] Running idempotent seed & admin bootstrap check..."
  ./node_modules/.bin/tsx scripts/seed.ts
fi

# Step 5: Launch Next.js production server
echo "[entrypoint] Starting Next.js production server on port ${PORT:-3000}..."
exec "$@"
