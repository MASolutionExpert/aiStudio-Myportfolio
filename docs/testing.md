# Automated Testing Strategy & Verification Suite

This document outlines the testing architecture, unit suites, end-to-end integration tests, and security regression gates.

---

## 1. Test Architecture Overview

| Layer | Runner | Test Files | Coverage Scope |
| :--- | :--- | :--- | :--- |
| **Unit & Invariant** | Vitest | `tests/unit/*.test.ts` (8 suites, 36 tests) | Seed idempotency, triple-guard production protection, storage magic bytes, auth lockout, countup animation, scramble typography, marquee math |
| **End-to-End & Health** | Playwright | `tests/e2e/*.spec.ts` (2 suites, 15 tests) | Public routes, CMS section rendering, CSP enforcement, HTTP 206 streaming ranges, cache headers, honeypot inputs, sitemap & robots |

---

## 2. Test Execution Commands

```bash
# Run unit tests
npm run test

# Run strict TypeScript typechecking
npm run typecheck

# Run end-to-end browser and API smoke suite
npx playwright test

# Run ESLint validation
npm run lint
```

---

## 3. Security & Invariant Gates

- **Seed Triple-Guard (`tests/unit/seed.test.ts`):** Verifies that `assertSafeEnvironment()` immediately throws `[SECURITY ERROR]` if executed under `APP_ENV=production` or `NODE_ENV=production`.
- **Single Admin Guard (`tests/unit/auth.test.ts`):** Proves that the system enforces $\le 1$ active `ADMIN` account.
- **Magic-Byte Spoof Detection (`tests/unit/storage.test.ts`):** Proves that disguised binaries or scripts masquerading as `.pdf`, `.png`, `.jpg`, `.webp`, or `.svg` are detected and rejected prior to disk write.
- **Rate-Limiting & Honeypots (`tests/e2e/production-readiness.spec.ts`):** Validates honeypot bot trap and daily inquiry rate-limiting.
