# Security Baseline (OWASP ASVS 5.0.0 Level 2-Aligned)

## Authentication & Session Security
- **Password Storage:** Argon2id via `@node-rs/argon2` (`memoryCost: 19456`, `timeCost: 2`, `parallelism: 1`).
- **Bootstrap Safety:** Initial admin account is created from `ADMIN_BOOTSTRAP_USERNAME`, `ADMIN_BOOTSTRAP_EMAIL`, and `ADMIN_BOOTSTRAP_PASSWORD` ONLY when zero `AdminUser` rows exist. Existing admin credentials are never overwritten.
- **Session Storage:** Raw 256-bit random session tokens are returned only in `HttpOnly`, `SameSite=Lax`, `Path=/`, `Secure` (in production) cookies (`portfolio_admin_session`). Only HMAC-SHA256 digests (`tokenHash`) are stored in SQLite.
- **Brute-Force Protection:** Dual Redis (`cacheService.incrementRateLimit`) + database (`failedLoginCount`, `lockedUntil`) 5-attempt / 15-minute lockout on `/admin/login`.
- **Credential Rotation:** Password changes require current password verification and immediately revoke all other active sessions.

## CSRF, Validation & Injection Defenses
- **Origin Verification:** All admin Server Actions and `/api/admin/*` endpoints verify `Origin` / `Referer` / `Sec-Fetch-Site` via `verifyRequestOrigin()`.
- **Schema Validation:** Every external input passes strict Zod 4 schemas; URL fields reject `javascript:` and `data:` protocols via `isSafeHref()`.
- **ORM Parameterization:** All queries execute through Prisma ORM with parameterized bindings.

## File Upload & Media Security
- **Validation Pipeline:** Enforces `UPLOAD_MAX_SIZE`, strict MIME + extension allowlist (images, MP4/WebM/MOV videos, PDF), binary magic-byte inspection, and SVG script/event-handler blocking (`<script>`, `on*=`, `<iframe>`, `<foreignObject>`, `javascript:`).
- **Path Traversal Guard:** `LocalStorageDriver.resolveLocalPath()` blocks `..`, null bytes, and any path resolving outside `STORAGE_ROOT`.
- **Opaque Filenames:** User filenames are never used directly as storage paths.

## Transport, Headers & Infrastructure
- Security headers in `next.config.ts`: `Content-Security-Policy`, `Strict-Transport-Security`, `X-Content-Type-Options: nosniff`, `Referrer-Policy`, `Permissions-Policy`, `Cross-Origin-Resource-Policy`.
- `/admin/*` and `/api/admin/*` enforce `Cache-Control: private, no-store, max-age=0, must-revalidate` and `X-Robots-Tag: noindex, nofollow`.
- Docker container runs as non-root user `nextjs:nodejs`; Redis is bound strictly to the private internal Docker network with password authentication.
