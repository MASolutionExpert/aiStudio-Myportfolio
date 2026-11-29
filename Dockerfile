# =============================================================================
# Production Multi-Stage Dockerfile
# Optimized for zero-touch GitHub deployment on Ubuntu, Coolify, and CI/CD
# Stack: Next.js 15 App Router + Prisma ORM (SQLite WAL) + Redis (optional LRU fallback)
# =============================================================================

FROM node:22-bookworm-slim AS base
WORKDIR /app
ENV NEXT_TELEMETRY_DISABLED=1

# -----------------------------------------------------------------------------
# Stage 1: Install dependencies & generate Prisma Client
# (Zero apt-get calls here — prevents parallel Debian mirror hangs)
# -----------------------------------------------------------------------------
FROM base AS deps
COPY package.json package-lock.json* ./
COPY prisma ./prisma

RUN if [ -f package-lock.json ]; then \
      npm ci --no-audit --no-fund; \
    else \
      npm install --no-audit --no-fund; \
    fi

# -----------------------------------------------------------------------------
# Stage 2: Compile Next.js production bundle & prune dev/test tooling
# -----------------------------------------------------------------------------
FROM base AS builder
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
# Single IPv4-forced apt-get pass with short timeouts & optional APT_MIRROR support
# -----------------------------------------------------------------------------
FROM base AS runner
ARG APT_MIRROR=""

RUN set -eux; \
  if [ -n "$APT_MIRROR" ]; then \
    CLEAN_MIRROR="${APT_MIRROR%/}"; \
    if [ -f /etc/apt/sources.list.d/debian.sources ]; then \
      sed -i "s|http://deb.debian.org/debian-security|https://deb.debian.org/debian-security|g; s|http://deb.debian.org/debian|${CLEAN_MIRROR}|g" /etc/apt/sources.list.d/debian.sources; \
    fi; \
    if [ -f /etc/apt/sources.list ]; then \
      sed -i "s|http://deb.debian.org/debian-security|https://deb.debian.org/debian-security|g; s|http://deb.debian.org/debian|${CLEAN_MIRROR}|g" /etc/apt/sources.list; \
    fi; \
  fi; \
  printf 'Acquire::ForceIPv4 "true";\nAcquire::Retries "3";\nAcquire::http::Timeout "20";\nAcquire::https::Timeout "20";\n' > /etc/apt/apt.conf.d/99network; \
  apt-get update; \
  apt-get install -y --no-install-recommends openssl ca-certificates sqlite3 gosu; \
  rm -rf /var/lib/apt/lists/* /etc/apt/apt.conf.d/99network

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
  CMD ["node", "-e", "fetch('http://127.0.0.1:3000/api/healthz').then(r=>process.exit(r.ok?0:1)).catch(()=>process.exit(1))"]

# Entrypoint ensures mounted Coolify/Ubuntu volumes are writable by `nextjs`,
# then drops privileges via `gosu nextjs` before running migrations, idempotent seed, and Next.js.
ENTRYPOINT ["./scripts/docker-entrypoint.sh"]
CMD ["npm", "run", "start"]
