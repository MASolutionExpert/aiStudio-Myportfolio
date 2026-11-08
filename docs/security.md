# Security Architecture & Hardening Standard

This document details the security posture, Content Security Policy (CSP), authentication controls, input validation, and upload verification for the Mohammadreza Alborzi senior portfolio and headless CMS.

---

## 1. Content Security Policy (CSP) & Header Baseline

Enforced in `next.config.ts`:

```http
Content-Security-Policy: default-src 'self'; script-src 'self' 'unsafe-inline' 'unsafe-eval'; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob: https://picsum.photos; media-src 'self' blob:; font-src 'self' data:; connect-src 'self'; frame-ancestors 'self' https://*.google.com https://*.googleusercontent.com; base-uri 'self'; form-action 'self'
Strict-Transport-Security: max-age=63072000; includeSubDomains; preload
X-Content-Type-Options: nosniff
Referrer-Policy: strict-origin-when-cross-origin
Permissions-Policy: camera=(), microphone=(), geolocation=()
Cross-Origin-Resource-Policy: same-origin
```

### Documented CSP Directives & Exceptions
- `style-src 'unsafe-inline'`: Required for Tailwind CSS utility injection and runtime CSS variable transitions.
- `script-src 'unsafe-eval'`: Required by Next.js development HMR and motion animation solvers.
- `frame-ancestors 'self' https://*.google.com https://*.googleusercontent.com`: Configured to permit embedding in the verified Google AI Studio workspace preview while forbidding unauthorized third-party framing. In standalone production with Caddy, `X-Frame-Options: SAMEORIGIN` is enforced.

---

## 2. Authentication & Brute-Force Lockout

- **Framework:** Better Auth with PostgreSQL Prisma adapter.
- **Role Invariant:** Strictly single `ADMIN` account. Verified by `verifySingleAdminInvariant()` automated test.
- **Lockout Mechanism (`src/core/auth/index.ts`):** 5 consecutive failed login attempts trigger an immediate 15-minute IP/account lockout.
- **Global Session Invalidation:** `logoutEverywhere(userId)` invalidates all active session tokens across devices simultaneously upon credential update or administrative revocation.
- **Session Cookies:** `portfolio_admin_session` configured with `HttpOnly`, `SameSite=Lax`, and `Secure` (in production).

---

## 3. Upload Sanitization & Magic-Byte Verification

- **Storage Driver:** `LocalStorageDriver` (`src/core/storage/index.ts`).
- **Signature Inspection:** File extensions are never trusted. All incoming file streams are verified against their true binary headers:
  - **PDF:** `%PDF-` (`25 50 44 46 2D`)
  - **PNG:** `\x89PNG` (`89 50 4E 47`)
  - **JPEG:** `\xFF\xD8\xFF`
  - **WebP:** `RIFF....WEBP`
  - **SVG:** Validated for presence of `<svg` root tags without malicious `<script>` tags.
- **Violation Defense:** Any mismatch immediately rejects the upload with `StorageValidationError` without persisting bytes to disk.

---

## 4. Input Sanitization & Anti-Abuse (Contact Inquiries)

- **Zod Schema:** Every request payload is strictly validated server-side.
- **Honeypot Trap:** Hidden, visually suppressed input (`honeypot`) traps automated scrapers; submissions return synthetic success (`CR-2026-9999`) without storing records or sending mail.
- **Rate-Limiting:** 5 requests per hour per IP; 3 requests per day per email address.
- **Idempotency Deduplication:** 10-minute SHA256 payload deduplication prevents duplicate submissions from rapid multi-clicking.
