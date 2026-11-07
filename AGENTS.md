# AGENTS.md — Developer & AI Engineering Instructions

Welcome to the **Alex Mercer Senior Full-Stack Portfolio & Headless CMS** codebase.

## 1. Core Principles
- **Read Canonical Documents:** Review `docs/AI_PROJECT_CHARTER.md`, `docs/architecture.md`, and `docs/decisions.md` before making architectural modifications.
- **Respect Boundaries:**
  - Public pages: exactly two — `/` (long-scroll) and `/contact`.
  - Admin CMS: `/admin/**` (strictly protected by server-side `requireAdmin()`).
  - Case-study details: full-screen overlay dialogs on `/` (no separate routes).
  - Server Components by default; `'use client'` only on interactive leaf nodes.
- **Zero Fallback & Zero AI Slop:** No in-memory arrays or JSON file fallbacks for database records. No fake success responses. Real PostgreSQL with Prisma ORM.
- **Design System Fidelity:**
  - Ink scale `#0A0A0A` / `#050505` with SVG film grain overlay.
  - Crimson accents (`#E2372B` to `#2A0B09`) with 72px red wireframe grid backdrop.
  - 1px hairline cards (`rgba(255,255,255,.08)`) with inner glow.
  - Inter Tight display with mixed weights; JetBrains Mono uppercase tracking-wide micro labels.
  - Custom cursor (dot + ring, mix-blend difference, data-cursor driven).

## 2. Standard Commands
- `pnpm dev`: Start Next.js development server
- `pnpm build`: Production Next.js build
- `pnpm typecheck`: TypeScript strict check (`tsc --noEmit`)
- `pnpm lint`: Run ESLint checks
- `pnpm test`: Execute Vitest unit test suite
- `pnpm test:e2e`: Execute Playwright smoke tests
- `pnpm db:up`: Launch PostgreSQL 16 container via Docker Compose
- `pnpm db:migrate`: Apply Prisma migrations cleanly

## 3. Reporting Rule
Per Charter §26: report actual executed commands with literal outputs. Do not claim tests or builds passed without running them.
