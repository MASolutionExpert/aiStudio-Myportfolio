# =============================================================================
# Production Multi-Stage Dockerfile (Coolify-Ready, SQLite + Prisma + Redis)
# =============================================================================

FROM node:22-bookworm-slim AS base
WORKDIR /app
ENV NEXT_TELEMETRY_DISABLED=1

# Stage 1: Install dependencies
FROM base AS deps
RUN apt-get update && apt-get install -y --no-install-recommends openssl ca-certificates && rm -rf /var/lib/apt/lists/*
COPY package.json package-lock.json* bun.lock* ./
COPY prisma ./prisma
RUN npm ci || npm install --no-audit --no-fund

# Stage 2: Build application & Prisma Client
FROM base AS builder
RUN apt-get update && apt-get install -y --no-install-recommends openssl ca-certificates && rm -rf /var/lib/apt/lists/*
COPY --from=deps /app/node_modules ./node_modules
COPY . .
ENV DATABASE_URL="file:/tmp/build-placeholder.sqlite"
RUN npx prisma generate
RUN npm run build

# Stage 3: Minimal non-root runtime
FROM base AS runner
RUN apt-get update && apt-get install -y --no-install-recommends openssl ca-certificates sqlite3 curl && rm -rf /var/lib/apt/lists/*

ENV NODE_ENV=production
ENV PORT=3000
ENV HOSTNAME=0.0.0.0
ENV DATABASE_URL="file:/data/database/portfolio.sqlite"
ENV STORAGE_ROOT="/data/storage"

RUN groupadd --system --gid 1001 nodejs \
  && useradd --system --uid 1001 --gid nodejs nextjs

COPY --from=builder /app/package.json ./package.json
COPY --from=builder /app/next.config.ts ./next.config.ts
COPY --from=builder /app/public ./public
COPY --from=builder /app/prisma ./prisma
COPY --from=builder /app/node_modules ./node_modules
COPY --from=builder /app/.next ./.next
COPY --from=builder /app/scripts/docker-entrypoint.sh ./scripts/docker-entrypoint.sh

RUN chmod +x ./scripts/docker-entrypoint.sh \
  && mkdir -p /data/database /data/storage/images /data/storage/videos /data/storage/documents /data/storage/thumbnails /data/storage/generated /data/storage/temp \
  && chown -R nextjs:nodejs /app /data

USER nextjs

EXPOSE 3000

HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
  CMD curl -fsS http://127.0.0.1:3000/api/healthz || exit 1

ENTRYPOINT ["./scripts/docker-entrypoint.sh"]
CMD ["npm", "run", "start"]
