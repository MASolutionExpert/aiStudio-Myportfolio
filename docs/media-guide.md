# Media Asset Guide & Replacement Manual
**Owner:** Mohammadreza Alborzi (محمدرضا البرزی)  
**Governing Standard:** AI_PROJECT_CHARTER.md §19 & Phase 6

---

## 1. Overview
The seed pack provisions deterministic SVG placeholders featuring the 72px red wireframe grid backdrop, monogram (`MA`), and architectural telemetry. This manual describes how the Owner replaces placeholders with production-grade assets via the Admin CMS (`/admin/media` and `/admin/settings`).

---

## 2. Asset Specifications & Formats

| Asset Type | Recommended Dimensions | Max File Size | Supported Formats | Location in CMS |
| :--- | :--- | :--- | :--- | :--- |
| **Owner Hero Portrait** | 1920 × 1080 (16:9 landscape) | 8 MB | WebP, JPEG, AVIF | `/admin/settings` (videoPosterKey) |
| **Project Covers (×6)** | 1280 × 720 (16:9) | 5 MB | WebP, SVG, JPEG | `/admin/projects` → Edit Project |
| **Project Gallery Items** | 1920 × 1080 or 1440 × 900 | 5 MB | WebP, JPEG, PNG | `/admin/projects` → Gallery multi-picker |
| **Client Testimonial Avatars** | 400 × 400 (1:1 square) | 1 MB | WebP, JPEG, PNG | `/admin/testimonials` |
| **Owner Video Reel** | 1080p / 60fps MP4 | 200 MB | MP4 (H.264/AAC) | `/admin/settings` (videoUrl) |
| **Resume Curriculum Vitae** | Vector PDF | 10 MB | PDF | `/admin/settings` (resumeFileKey) |

---

## 3. Real Portrait Provisioning
The high-resolution approved photograph of Mohammadreza Alborzi is pre-staged in the project:
- **Pre-staged Path:** `/assets/aistudio/660481239_1793976995439673_6b3644f6.jpg`
- **Visual Context:** Mohammadreza at workstation with multi-monitor architecture consoles, natural ambient lighting, deep crimson/ink backdrop.
- **Alt Text (EN):** `Mohammadreza Alborzi senior full-stack architect analyzing distributed system metrics`
- **Alt Text (FA):** `محمدرضا البرزی مهندس ارشد نرم‌افزار در حال بررسی مانیتورینگ سامانه‌های توزیع‌شده`

---

## 4. How to Upload & Replace Assets via Admin CMS

1. **Authenticate as Admin:**
   - Navigate to `/admin/login`.
   - Enter credentials (default dev: `admin@alborzi.dev` / `AdminPass2026!`).

2. **Upload to Media Library:**
   - Go to `/admin/media`.
   - Drag & drop or select your asset file.
   - Enter bilingual alt-text (e.g., `Fintech Ledger architecture diagram`).
   - Click **Upload Asset**. The file is stored in `./uploads` with SHA-256 metadata registered in PostgreSQL.

3. **Link Asset to Project:**
   - Go to `/admin/projects`.
   - Click **Edit** on the target project (e.g., `Fintech Ledger API`).
   - Paste or select the uploaded media key into **Cover Asset URL/Key**.
   - Save project. Cache revalidation occurs immediately via `revalidateTag('content')`.

4. **Update Resume PDF:**
   - Upload the updated vector PDF to `/admin/media`.
   - Go to `/admin/settings`.
   - Update **Resume File Key** to the new filename.
   - The public `/api/media/resume-mohammadreza-alborzi.pdf?download=true` endpoint will automatically serve the updated file with `Content-Disposition: attachment`.

---

## 5. Bilingual Alt-Text Conventions
All media assets must include descriptive alt text avoiding machine-translation artifacts:
- **EN Formula:** `[Project/Subject Name] — [Architecture View/Context] ([Tech Highlights])`
- **FA Formula:** `[عنوان پروژه / شخص] — [دیدگاه معماری / زمینه] ([فناوری‌های کلیدی])`
- **Zero AI Slop Rule:** Never use generic labels like `Image 1`, `Screenshot`, or `Untitled`.
