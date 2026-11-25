# =============================================================================
# Production Multi-Stage Dockerfile
# Optimized for zero-touch GitHub deployment on Coolify, Dokploy, and Docker
# Stack: Next.js 15 App Router + Prisma ORM (SQLite WAL) + Redis (optional LRU fallback)
# =============================================================================

FROM node:22-bookworm-slim AS base
WORKDIR /app
ENV NEXT_TELEMETRY_DISABLED=1

# -----------------------------------------------------------------------------
# Stage 1: Install dependencies & generate Prisma Client
# -----------------------------------------------------------------------------
FROM base AS deps
RUN apt-get update \
  && apt-get install -y --no-install-recommends openssl ca-certificates \
  && rm -rf /var/lib/apt/lists/*

COPY package.json package-lock.json* ./
COPY prisma ./prisma

# Deterministic install: uses npm ci when package-lock.json is committed, falls back cleanly otherwise
RUN if [ -f package-lock.json ]; then \
      npm ci --no-audit --no-fund; \
    else \
      npm install --no-audit --no-fund; \
    fi

# -----------------------------------------------------------------------------
# Stage 2: Compile Next.js production bundle & prune dev/test tooling
# -----------------------------------------------------------------------------
FROM base AS builder
RUN apt-get update \
  && apt-get install -y --no-install-recommends openssl ca-certificates \
  && rm -rf /var/lib/apt/lists/*

COPY --from=deps /app/node_modules ./node_modules
COPY . .

# Build must NEVER require a live database or Redis server
ENV NODE_ENV=production
ENV DATABASE_URL="file:/tmp/build-placeholder.sqlite"

RUN npx prisma generate \
  && npm run build \
  && npm prune --omit=dev \
  && rm -f /tmp/build-placeholder.sqlite*

# -----------------------------------------------------------------------------
# Stage 3: Minimal hardened runtime (drops privileges to non-root `nextjs` via gosu)
# -----------------------------------------------------------------------------
FROM base AS runner
RUN apt-get update \
  && apt-get install -y --no-install-recommends openssl ca-certificates sqlite3 curl gosu \
  && rm -rf /var/lib/apt/lists/*

ENV NODE_ENV=production
ENV PORT=3000
ENV HOSTNAME=0.0.0.0
ENV DATABASE_URL="file:/data/database/portfolio.sqlite"
ENV STORAGE_ROOT="/data/storage"
ENV AUTO_SEED=true

RUN groupadd --system --gid 1001 nodejs \
  && useradd --system --uid 1001 --gid nodejs --home-dir /home/nextjs --create-home nextjs

COPY --from=builder /app/package.json ./package.json
COPY --from=builder /app/next.config.ts ./next.config.ts
COPY --from=builder /app/tsconfig.json ./tsconfig.json
COPY --from=builder /app/public ./public
COPY --from=builder /app/prisma ./prisma
COPY --from=builder /app/node_modules ./node_modules
COPY --from=builder /app/.next ./.next
COPY --from=builder /app/src ./src
COPY --from=builder /app/scripts ./scripts

RUN chmod +x ./scripts/docker-entrypoint.sh ./scripts/backup.sh ./scripts/restore-test.sh \
  && mkdir -p /data/database /data/storage/images /data/storage/videos /data/storage/documents /data/storage/thumbnails /data/storage/generated /data/storage/temp \
  && chown -R nextjs:nodejs /app /data

EXPOSE 3000

HEALTHCHECK --interval=30s --timeout=5s --start-period=25s --retries=3 \
  CMD curl -fsS http://127.0.0.1:3000/api/healthz || exit 1

# Entrypoint ensures mounted Coolify/Dokploy volumes are writable by `nextjs`,
# then drops privileges via `gosu nextjs` before running migrations, idempotent seed, and Next.js.
ENTRYPOINT ["./scripts/docker-entrypoint.sh"]
CMD ["npm", "run", "start"]
