# Mohammadreza Alborzi — Senior Full-Stack Portfolio & Headless CMS

> **Universal Next.js Starter, Platform-Owner & AI Governance Blueprint (v19.1)**  
> Production-grade, high-throughput portfolio and CMS architected with strict Two-Tier administration, zero-trust security isolation, and Awwwards-tier visual craft.

---

## 1. System Architecture & Project Mode

This project is configured as **Mode 1 — Lightweight (Portfolio & Content Management System)** according to Master Engineering Specification v19.1:

```text
                               +------------------------------------+
                               |     Caddy Reverse Proxy (TLS)      |
                               +-----------------+------------------+
                                                 |
                       +-------------------------+-------------------------+
                       |                                                   |
             Public / User Portal                                  Two-Tier Administration
         +-------------+-------------+                     +---------------+---------------+
         |                           |                     |                               |
    GET / (Long Scroll)      GET /contact (Pipeline)  TIER 1: /platform               TIER 2: /admin
    - Hero & Scramble        - Rate-limited (5/hr)    - Software Owner Ops            - Client Admin Portal
    - Case Study Overlays    - Deduplication hash     - Argon2id Master Auth          - CMS Projects & Content
    - Bilingual Specs        - Honeypot Shield        - Diagnostic Telemetry          - Consultation Inbox
    - AVIF/WebP Media        - JSON-LD Structured     - Session: platform_session     - Session: app_session
```

### Core Technology Stack
- **Framework:** Next.js 15+ App Router
- **Language:** TypeScript 5 (Strict Mode)
- **Database & ORM:** PostgreSQL 16 & Prisma ORM 6
- **Transaction DAL:** Atomic transactions via `src/lib/db.ts` (`withTransaction` and `DbTx`)
- **Password Hashing:** Argon2id via `@node-rs/argon2`
- **Design System:** Tailwind CSS, Motion, Lucide React icons, Inter Tight + JetBrains Mono typography, 1px hairline cards, custom cursor
- **Security:** Content Security Policy (CSP), Strict-Transport-Security (HSTS), Magic-byte media inspection, Brute-force lockout
- **Validation:** Zod 4 runtime schemas at all API and Server Action boundaries

---

## 2. Mandatory Two-Tier Administration (§2.1 - §2.6)

The application enforces strict operational and security boundaries between the software owner and client administrators:

| Feature / Boundary | Software Owner Domain (`/platform`) | Client Admin Domain (`/admin`) |
| :--- | :--- | :--- |
| **Target User** | Platform Operator / Software Owner | Business Owner / Client Staff |
| **Credential Source** | Environment secrets (`PLATFORM_OWNER_*`) | Database records (`User` & `Account`) |
| **Password Algorithm**| Argon2id (`@node-rs/argon2`) | Argon2id (`@node-rs/argon2`) |
| **Session Cookie** | `platform_session` (HttpOnly, Secure) | `app_session` (HttpOnly, Secure) |
| **Session Isolation** | **Rejects** `app_session` tokens | **Rejects** `platform_session` tokens |
| **Key Capabilities** | Client Admin management, platform diagnostics, audit viewer, system health | CMS content updates, project status toggles, consultation inbox |
| **Bootstrap Tool** | `npm run platform:sync` (idempotent) | Provisioned via `/platform` or database |

---

## 3. Getting Started & Local Development

### Prerequisites
- Node.js 20+ or 22 LTS
- Docker & Docker Compose (for PostgreSQL)
- npm 10+

### Step 1: Clone & Install Dependencies
```bash
git clone <repository_url>
cd applet
npm install
```

### Step 2: Configure Environment
Copy the `.env.example` file to `.env`:
```bash
cp .env.example .env
```

Key environment variables:
```env
# Application
NODE_ENV="development"
APP_ENV="development"
APP_URL="http://localhost:3000"

# Database
DATABASE_URL="postgresql://postgres:postgres@localhost:5432/portfolio?schema=public"

# Auth Secret & Platform Owner Credentials
AUTH_SECRET="your_minimum_32_character_random_auth_secret_key"
PLATFORM_OWNER_USERNAME="platform_owner"
PLATFORM_OWNER_PASSWORD="YourStrongPlatformOwnerPassword_2026!"

# Local Storage
STORAGE_ROOT="./uploads"
```

### Step 3: Launch PostgreSQL & Generate Prisma Client
```bash
npm run db:up
npx prisma generate
```

### Step 4: Synchronize Platform Owner
Bootstrap the Platform Owner credentials into the database:
```bash
npm run platform:sync
```

### Step 5: Start Development Server
```bash
npm run dev
```
The site will be accessible at `http://localhost:3000`:
- Public Portfolio: `http://localhost:3000/`
- Consultation Pipeline: `http://localhost:3000/contact`
- Platform Owner Portal: `http://localhost:3000/platform`
- Client Admin Portal: `http://localhost:3000/admin`

---

## 4. Mechanical Quality Checks & Testing

In accordance with Blueprint §3.9 and §4.8, the project provides deterministic check commands:

```bash
# Run comprehensive mechanical check (TypeScript + ESLint + Unit tests)
npm run check

# Run Vitest unit tests (39 tests)
npm run test

# Run Playwright end-to-end suite (15 tests)
npm run test:e2e

# Run TypeScript strict typecheck
npm run typecheck

# Run ESLint validation
npm run lint
```

---

## 5. Security & Disaster Recovery

- **Content Security Policy (CSP):** Strict CSP enforced in `next.config.ts` blocking external scripts and tracking pixels.
- **Upload Magic-Byte Sniffing:** All media uploaded through `/api/media` or CMS undergoes binary header inspection (`%PDF-`, `\x89PNG`, `\xFF\xD8\xFF`, `RIFF....WEBP`, `<svg`).
- **Audit Logging:** Security events (credential sync, administrative mutations, login attempts) are transactionally written to the `AuditEvent` table.
- **Automated Backup & Restore:**
  - `bash scripts/backup.sh`: Captures PostgreSQL snapshot (`pg_dump -Fc`) and storage root tarball, computes SHA256 checksums, and prunes archives older than 14 days.
  - `bash scripts/restore-test.sh`: Verifies archive integrity and executes sandbox restore drill.
- **Health Probes:**
  - `GET /api/healthz` — Service liveness probe.
  - `GET /api/readyz` — Service readiness probe checking database connection and storage write permissions.

---

## 6. License & Ownership
Copyright © 2026 Mohammadreza Alborzi. Built according to the **Universal Next.js Starter, Platform-Owner & AI Governance Blueprint (v19.1)**.
