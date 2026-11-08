# AGENTS.md — Universal Engineering Constitution & Project Blueprint (v19.1)

Welcome to the **Mohammadreza Alborzi Senior Full-Stack Portfolio & Headless CMS** codebase.
This project adheres strictly to the **Universal Next.js Starter, Platform-Owner & AI Governance Blueprint (Version 19.1)**.

---

## 1. Project Identity (§5.1)
- **Project Purpose:** Senior Full-Stack Software Engineer Portfolio & Headless Content Management System.
- **Selected Project Mode:** **Mode 1 — Lightweight (Portfolio & CMS)** with local persistent file storage, minimal Platform Owner functionality, and Client Admin CMS.
- **Core Technology Stack:**
  - **Framework:** Next.js 15+ App Router
  - **Language:** TypeScript (strict mode, zero unexplained casts)
  - **ORM & Migrations:** Prisma ORM & Prisma Migrate (PostgreSQL 16)
  - **Styling & Design System:** Tailwind CSS, Lucide React icons, Motion animations, Ink scale `#0A0A0A` / `#050505` with crimson accents (`#E2372B`), 1px hairline cards, custom cursor.
  - **Validation:** Zod 4 for runtime schema enforcement at all API and Server Action boundaries.
  - **Password Hashing:** Argon2id via `@node-rs/argon2`.
  - **Containerization:** Multi-stage Docker pinned to `node:22-bookworm-slim`, Caddy reverse proxy with automated TLS.

---

## 2. Architecture & Data Access Rules (§5.2)
- **Three Logical Application Areas:**
  1. **Public Portal:** Exactly two public routes: `/` (long-scroll showcase) and `/contact` (rate-limited consultation pipeline). Case-study details render as full-screen modal overlays on `/` (no separate routes).
  2. **Client Business Administration (`/admin`):** Client business operations, project management, and consultation requests inbox.
  3. **Software Owner Operations (`/platform`):** Software owner operations, infrastructure diagnostics, client admin account provisioning, and security audit log review.
- **Server Components by Default:** Leaf nodes with user interactivity or browser hooks must explicitly declare `'use client'`.
- **Data Access Layer (DAL):**
  - Database access is centralized through `src/lib/db.ts` (exporting singleton `db`, `withTransaction`, and `DbTx` type).
  - Transaction orchestration: Services manage transactions via `withTransaction(async (tx) => { ... })`. Query functions accept `tx?: DbTx` to participate in existing transactions without creating unnecessary nested transactions.
  - Zero mock fallbacks: No in-memory arrays or JSON files as database substitutes in production.

---

## 3. Mandatory Two-Tier Administration & Security Rules (§5.3)
- **Strict Domain Isolation:**
  - `/platform/**` accepts **ONLY** `platform_session`.
  - `/admin/**` accepts **ONLY** `app_session`.
  - An Admin session must **NEVER** be interpreted as a Platform Owner session, and vice-versa.
  - Server-side guards: `requirePlatformOwner()` and `requireClientAdmin()` enforce authorization server-side near data access.
- **Platform Owner Credentials (ENV-Controlled):**
  - Controlled through deployment secrets: `PLATFORM_OWNER_USERNAME` and `PLATFORM_OWNER_PASSWORD`.
  - Passwords hashed using **Argon2id**. Raw passwords never stored or logged.
  - Synchronization command: `npm run platform:sync`. Must be idempotent. In production, missing credentials cause failure.
  - No Platform Owner creation through ordinary application UI or client role management.
- **Brute-Force & Rate Limiting:**
  - Login endpoints enforce 5-attempt lockout within a 15-minute window.
  - Single `ADMIN` invariant verified to prevent unauthorized role escalation.
- **Media Upload Security:**
  - Uploaded files must pass binary magic-byte inspection (PDF, PNG, JPEG, WebP, SVG) via `verifyMagicBytes()` in `src/core/storage/index.ts`.
- **Audit Logging:**
  - All security events (credential sync, admin provisioning, status mutations) are transactionally written to `AuditEvent`.

---

## 4. Database Rules (§5.4)
- **Schema Single Source of Truth:** `prisma/schema.prisma`.
- **Migration Discipline:** Production changes must use `prisma migrate deploy`. `prisma db push` is prohibited in production.
- **Destructive Database Resets:** Prohibited in production. Historical migrations must never be rewritten.
- **Bootstrap vs Seed Separation:**
  - `npm run platform:sync`: Controlled idempotent deployment bootstrap for Platform Owner.
  - `npm run seed`: Manual development/staging seed pack with realistic bilingual copy (runs only when `APP_ENV` is `development` or `staging`).

---

## 5. Code Quality & Standards (§5.5)
- **TypeScript Strict:** No `any`, no unexplained type assertions. BigInt and date values serialized safely.
- **No Console Debugging in Production:** Application code uses structured JSON logging via `src/core/logging/index.ts`. CLI scripts may use deliberate console output.
- **Zero AI Slop:** No fake success messages, placeholder responses, or unvalidated forms.
- **Mechanical Quality Checks:**
  - `npm run check`: Executes TypeScript strict check, ESLint, and unit test suites.
  - `npm run platform:sync`: Synchronizes Platform Owner account.
  - `npm run test`: Vitest unit tests.
  - `npm run test:e2e`: Playwright end-to-end suite.

---

## 6. AI Agent Task Protocol (§5.6)
Every AI agent working on this codebase MUST follow the 7-step execution protocol:
1. **Inspect:** Read relevant source files, dependencies, schema, and current state.
2. **Understand:** Identify actual requirements and existing behavior.
3. **Plan:** Formulate a minimal, right-sized plan before making modifications.
4. **Implement:** Write surgical, pristine code without breaking existing working features.
5. **Test:** Execute relevant test suites (`npm run check`, `npm run test:e2e`).
6. **Review Diff:** Check for unintended changes, regressions, or stray files.
7. **Report:** Report actual executed commands and literal outputs (Charter §26). Never claim tests passed without running them.
