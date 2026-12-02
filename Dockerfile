# Portfolio — Multi-stage image with zero `apt-get` and zero hard docker.io dependency.
#
# `node:22-bookworm` already ships OpenSSL 3, CA certificates and `setpriv`, so the
# build NEVER hangs on blocked/throttled Debian mirrors during Ubuntu deployments.
#
# Base image source is a BUILD ARG because Docker Hub (registry-1.docker.io) returns
# `403 Forbidden` from many restricted networks / cloud regions. Options, in order of
# preference (all verified by `portfolio-deploy doctor`):
#
#   1) ghcr.io/<owner>/portfolio-base/node:22-bookworm  (mirrored by CI -> works everywhere GitHub works)
#   2) public.ecr.aws/docker/library/node:22-bookworm   (AWS ECR Public mirror of Docker Hub library)
#   3) node:22-bookworm                                 (plain Docker Hub)
#
# Normal deployments do not build on the server at all: CI publishes the finished app
# image to GHCR and the server only pulls it (see scripts/ubuntu.sh, MODE=registry).

ARG NODE_IMAGE=public.ecr.aws/docker/library/node:22-bookworm
FROM ${NODE_IMAGE} AS base
WORKDIR /app
ENV NEXT_TELEMETRY_DISABLED=1

# -----------------------------------------------------------------------------
# Stage 1: Install dependencies & generate Prisma Client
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
  && npx --no-install prisma generate \
  && rm -f /tmp/build-placeholder.sqlite*

# -----------------------------------------------------------------------------
# Stage 3: Hardened non-root runtime (zero apt-get network dependency)
# -----------------------------------------------------------------------------
FROM base AS runner

ENV NODE_ENV=production
ENV PORT=3000
ENV HOSTNAME=0.0.0.0
ENV DATABASE_URL="file:/data/database/portfolio.sqlite"
ENV STORAGE_ROOT="/data/storage"
ENV AUTO_SEED=true

RUN groupadd --system --gid 1001 nodejs \
  && useradd --system --uid 1001 --gid nodejs --home-dir /home/nextjs --create-home nextjs

COPY --from=builder /app/package.json ./package.json
COPY --from=builder /app/next.config.mjs ./next.config.mjs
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

# Entrypoint ensures mounted Docker/Ubuntu volumes are writable by `nextjs`,
# then drops privileges via built-in `setpriv` before running migrations, seed & Next.js.
ENTRYPOINT ["./scripts/docker-entrypoint.sh"]
CMD ["./node_modules/.bin/next", "start", "-p", "3000", "-H", "0.0.0.0"]
