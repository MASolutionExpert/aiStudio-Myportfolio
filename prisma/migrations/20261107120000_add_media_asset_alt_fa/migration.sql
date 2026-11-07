-- Phase 5 (append-only): bilingual alt text for the Media Library admin manager.
-- AlterTable: adds a single nullable column; no data rewrite, fully reversible via DROP COLUMN.
ALTER TABLE "media_assets" ADD COLUMN IF NOT EXISTS "altFa" TEXT;
