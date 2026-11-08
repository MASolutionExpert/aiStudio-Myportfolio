# Production Deployment & Containerization Guide

This document defines the containerized deploy contract, multi-stage Docker build, and Docker Compose orchestration for the portfolio and headless CMS.

---

## 1. Container Topology

The architecture consists of four orchestrated Docker containers:

```
[ Internet / HTTPS (443) ]
           │
           ▼
┌──────────────────────────────────────┐
│  caddy (TLS, HTTP/2, Zstd, Cache)   │
└──────────────────┬───────────────────┘
                   │ Reverse Proxy :3000
                   ▼
┌──────────────────────────────────────┐
│  app (Next.js 15, Node 22, Non-Root) │
└──────────────────┬───────────────────┘
                   │
    ┌──────────────┴──────────────┐
    ▼                             ▼
┌─────────────────────────┐  ┌─────────────────────────┐
│  migrate (One-Shot CLI) │  │  db (PostgreSQL 16)      │
│  prisma migrate deploy  │  │  Persistent Volume       │
└─────────────────────────┘  └─────────────────────────┘
```

---

## 2. Multi-Stage Dockerfile Highlights

- **Base Image:** Pinned `node:22-bookworm-slim`.
- **Security:** Non-root execution user `nextjs:nodejs` (UID/GID 1001).
- **Healthcheck:** Automated 30s interval querying `http://127.0.0.1:3000/api/healthz`.
- **Telemetry:** `NEXT_TELEMETRY_DISABLED=1` strictly enforced.

---

## 3. Production Deployment Step-by-Step

### 3.1 Server Preparation
```bash
# 1. Clone repository
git clone https://github.com/mohammadreza-alborzi/portfolio.git /opt/portfolio
cd /opt/portfolio

# 2. Configure production environment
cp .env.example .env.production
nano .env.production
# Ensure DOMAIN, POSTGRES_PASSWORD, and AUTH_SECRET are set securely.
```

### 3.2 Launch Stack
```bash
# Launch with Docker Compose
docker compose up -d --build

# Verify container health
docker compose ps
curl -I https://alborzi.dev/api/healthz
```

---

## 4. Coolify & Dokploy Self-Hosting

The project is natively compliant with modern PaaS orchestrators (Coolify, Dokploy, Portainer):
- **Build Pack:** Select **Docker Compose** or **Dockerfile**.
- **Port:** Expose `3000` (or `80/443` if utilizing the bundled Caddy container).
- **Volumes:** Mount persistent volumes for `/app/uploads` and `/app/backups`.
- **Healthcheck:** Set URL to `/api/healthz`.
