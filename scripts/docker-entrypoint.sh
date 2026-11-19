#!/bin/sh
set -eu

# Ensure persistent SQLite and media storage directories exist
mkdir -p /data/database /data/storage/images /data/storage/videos /data/storage/documents /data/storage/thumbnails /data/storage/generated /data/storage/temp

# Apply pending Prisma SQLite migrations safely once on container startup
echo "[entrypoint] Applying Prisma SQLite migrations..."
npx prisma migrate deploy

echo "[entrypoint] Starting Next.js production server..."
exec "$@"
