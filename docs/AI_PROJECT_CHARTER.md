# UNIVERSAL NEXT.JS PROJECT CHARTER
Version: 15.0
Status: Canonical Project Engineering Standard

## 1. Purpose and Authority
This document defines the mandatory engineering standards for designing, building, testing, deploying, and maintaining software projects using AI coding agents.

### Priority Order
1. Explicit requirements approved by the project owner.
2. This project charter.
3. Existing documented architectural decisions (`docs/decisions.md`).
4. Existing project architecture and implementation.
5. Framework and package documentation.
6. General engineering conventions.

## 2. Classification
Small project with CMS -> simple modular monolith. No microservices, no Redis, no event bus, no SQLite, no in-memory/JSON-file fallbacks, no mock success responses.

## 3. Technology Baseline
- **Application Framework:** Next.js App Router
- **Language:** TypeScript strict mode
- **Runtime:** Node.js
- **Database:** PostgreSQL 16 (Docker in dev, volume/managed in prod)
- **ORM:** Prisma ORM latest stable
- **Validation:** Zod
- **Authentication:** Better Auth (email + password, single ADMIN role)
- **UI & Motion:** Tailwind CSS, Motion (motion/react), Lenis smooth scroll
- **Forms:** React Hook Form + Zod
- **Storage:** Local-disk StorageDriver with metadata in Postgres
- **Testing:** Vitest + Playwright

## 4. Definition of Done (§32)
A feature is complete only when:
- Business requirements and edge cases are handled.
- Schema constraints and migrations are version-controlled.
- Server-side authorization and input validation are strictly enforced.
- TypeScript, lint, test, and build checks pass green.
- Honest reporting per §26.
