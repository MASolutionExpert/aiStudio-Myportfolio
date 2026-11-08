# Search Engine Optimization (SEO) & Social Sharing Architecture

This document describes the search indexing, metadata, social preview card generation, and Schema.org structured data setup for the portfolio.

---

## 1. Canonical Language Policy & Routing Decision

- **Architecture:** Single-URL mixed-language model (English primary display with professional Persian companion annotations).
- **Hreflang Decision:** Per ADR-009, because content is co-located on identical canonical URLs rather than isolated on separate subpaths (`/fa` or `/en`), separate `hreflang` alternating tags are deliberately omitted to prevent confusing crawlers. Instead, `inLanguage: ["en-US", "fa-IR"]` is explicitly defined in Schema.org JSON-LD.
- **RTL Bidi Isolation:** All Persian paragraphs and companion notes use `dir="rtl"` with CSS `unicode-bidi: isolate;` to guarantee correct bi-directional punctuation and layout.

---

## 2. Dynamic Social Sharing Images (OpenGraph & Twitter)

Dynamic OpenGraph (`app/opengraph-image.tsx`) and Twitter (`app/twitter-image.tsx`) cards are rendered at 1200x630 using Next.js `ImageResponse`:
- **Theme:** Ink `#0A0A0A` background with `#2A0B09` radial crimson atmospheric glow.
- **Monogram:** 64x64 hairline border container with `MA` brand monogram.
- **Typography:** English headline `Mohammadreza Alborzi` paired with Persian `محمدرضا البرزی`.
- **Metrics Badge:** 40M+ daily events, 99.99% SLA, 12+ years experience.

---

## 3. Robots & Sitemap

- **Robots (`/robots.txt` via `app/robots.ts`):**
  - Allows public crawler indexing on `/` and `/contact`.
  - Disallows `/admin`, `/admin/*`, and internal `/api/*`.
  - Specifies canonical sitemap URL (`${APP_URL}/sitemap.xml`).
- **Sitemap (`/sitemap.xml` via `app/sitemap.ts`):**
  - Indexes exactly two public URLs: `/` (priority 1.0) and `/contact` (priority 0.8).

---

## 4. Schema.org JSON-LD Entities

| Route | Schemas Rendered | Key Properties |
| :--- | :--- | :--- |
| `/` | `Person`, `ProfilePage`, `WebSite` | Name, Persian alternate name, job title, verified links, skills (`knowsAbout`), headquarters address (`Tehran, Iran`) |
| `/contact` | `ContactPage`, `Person` | Direct channels, business hours, SLA guarantee, postal locality |
