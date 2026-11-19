# Deployment Guide (Coolify & Docker Compose)

## Prerequisites
- Coolify instance (or Docker Engine 24+ with Compose v2)
- Custom domain pointed to Coolify (TLS managed automatically by Coolify proxy)
- Optional CDN (Cloudflare, BunnyCDN, etc.) pointing to your origin for `/api/media/*` and `/assets/*`

## Environment Variables
Configure the following secrets in Coolify (see `.env.example`):

| Variable | Required | Notes |
| :--- | :--- | :--- |
| `APP_URL` | Yes | Public HTTPS origin (e.g. `https://alborzi.dev`) |
| `DATABASE_URL` | Yes | `file:/data/database/portfolio.sqlite` |
| `STORAGE_ROOT` | Yes | `/data/storage` |
| `REDIS_PASSWORD` | Yes | Strong random password shared by `app` and `redis` |
| `SESSION_SECRET` | Yes | Minimum 32-char random hex (`openssl rand -hex 32`) |
| `ADMIN_BOOTSTRAP_USERNAME` | First boot | Initial admin username (default `admin`) |
| `ADMIN_BOOTSTRAP_EMAIL` | First boot | Initial admin email |
| `ADMIN_BOOTSTRAP_PASSWORD` | First boot | Minimum 12-char strong password (never overwrites existing admin) |
| `MEDIA_PUBLIC_URL` | Optional | CDN origin (e.g. `https://cdn.alborzi.dev`) |
| `CACHE_TTL` | Optional | Default `300` seconds |
| `UPLOAD_MAX_SIZE` | Optional | Default `26214400` bytes (25MB) |

## Persistent Volumes
Ensure Coolify persists the two volumes defined in `docker-compose.yml`:
- `portfolio_database` → `/data/database`
- `portfolio_storage` → `/data/storage`

## Health Checks
- Liveness: `GET /api/healthz` → `200 OK`
- Readiness: `GET /api/readyz` → verifies SQLite WAL connectivity, storage write probe, and cache backend status.
