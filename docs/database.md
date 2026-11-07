# Database Architecture & CMS Schema

## 1. Engine & Workflow
- **PostgreSQL 16**: Pinning `postgres:16-alpine` in Docker Compose with named volume `pgdata`.
- **Prisma ORM**: Standard migration workflow (`prisma migrate dev`). Never `db push` in production.
- **Constraints**: Explicit primary keys (UUID), foreign keys with cascade policies, check constraints, and composite indexes.
- **Timestamps**: All temporal values stored in `TIMESTAMPTZ` (UTC).

## 2. Model Inventory
1. **User / Session / Account / Verification**: Better Auth administrative authentication with single `ADMIN` role.
2. **SiteSettings**: Singleton (`id = "default"`), storing global owner profile, availability status, timezone, socials, and SEO metadata.
3. **Project**: Portfolios, case studies, roles, years, cover/gallery keys, metrics, tags, and publication status (`DRAFT`, `PUBLISHED`, `ARCHIVED`). Indexed on `(status, order)`.
4. **StackItem**: Categorized technical stack (`LANGUAGE`, `FRONTEND`, `BACKEND`, `DATA`, `CLOUD`, `DEVOPS`) with proficiency scores.
5. **Experience**: Career milestones, roles, companies, date ranges, and bullet achievements.
6. **Testimonial**: Executive endorsements, quotes, companies, avatars, and 1-5 ratings.
7. **Capability**: Core engineering competencies, descriptions, and visual keys.
8. **Faq**: Structured frequently asked technical & contractual questions.
9. **ConsultationRequest**: Inbound client inquiries with human-readable code (`CR-2026-XXXX`), honeypot spam protection, budget buckets, and request statuses.
10. **MediaAsset**: File upload metadata, storage keys, MIME types, and dimensions.
11. **RateLimitBucket**: IP-based rate limiting window counters.
12. **AuditEvent**: Immutable audit log of all administrative actions with actor labels, target entities, and delta diffs.
