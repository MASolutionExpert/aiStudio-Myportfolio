import crypto from 'node:crypto';
import fs from 'node:fs';
import fsp from 'node:fs/promises';
import path from 'node:path';
import { env } from '../config';

export type MediaCategory = 'IMAGE' | 'VIDEO' | 'DOCUMENT' | 'OTHER';
export type StorageSubdir =
  | 'images'
  | 'videos'
  | 'documents'
  | 'thumbnails'
  | 'generated'
  | 'temp';

export const STORAGE_SUBDIRS: readonly StorageSubdir[] = [
  'images',
  'videos',
  'documents',
  'thumbnails',
  'generated',
  'temp',
] as const;

export class StorageValidationError extends Error {
  constructor(message: string) {
    super(message);
    this.name = 'StorageValidationError';
  }
}

export interface AllowedFileSpec {
  mime: string;
  extensions: readonly string[];
  category: MediaCategory;
  subdir: StorageSubdir;
}

export const ALLOWED_MEDIA_SPECS: readonly AllowedFileSpec[] = [
  { mime: 'image/jpeg', extensions: ['.jpg', '.jpeg'], category: 'IMAGE', subdir: 'images' },
  { mime: 'image/png', extensions: ['.png'], category: 'IMAGE', subdir: 'images' },
  { mime: 'image/webp', extensions: ['.webp'], category: 'IMAGE', subdir: 'images' },
  { mime: 'image/avif', extensions: ['.avif'], category: 'IMAGE', subdir: 'images' },
  { mime: 'image/gif', extensions: ['.gif'], category: 'IMAGE', subdir: 'images' },
  { mime: 'image/svg+xml', extensions: ['.svg'], category: 'IMAGE', subdir: 'images' },
  { mime: 'video/mp4', extensions: ['.mp4'], category: 'VIDEO', subdir: 'videos' },
  { mime: 'video/webm', extensions: ['.webm'], category: 'VIDEO', subdir: 'videos' },
  { mime: 'video/quicktime', extensions: ['.mov'], category: 'VIDEO', subdir: 'videos' },
  { mime: 'application/pdf', extensions: ['.pdf'], category: 'DOCUMENT', subdir: 'documents' },
] as const;

export function getAllowedSpecByMime(mime: string): AllowedFileSpec | undefined {
  const normalized = mime.toLowerCase().split(';')[0].trim();
  return ALLOWED_MEDIA_SPECS.find((s) => s.mime === normalized);
}

/**
 * Inspect binary magic bytes + SVG XSS sanitization to prevent spoofed uploads and script execution.
 */
export function verifyMagicBytes(data: Buffer, mimeType: string): boolean {
  if (!data || data.length < 4) return false;
  const mime = mimeType.toLowerCase().split(';')[0].trim();

  // JPEG: FF D8 FF
  if (mime === 'image/jpeg') {
    return data[0] === 0xff && data[1] === 0xd8 && data[2] === 0xff;
  }

  // PNG: 89 50 4E 47
  if (mime === 'image/png') {
    return (
      data[0] === 0x89 &&
      data[1] === 0x50 &&
      data[2] === 0x4e &&
      data[3] === 0x47
    );
  }

  // WebP: RIFF .... WEBP
  if (mime === 'image/webp') {
    if (data.length < 12) return false;
    return (
      data.toString('ascii', 0, 4) === 'RIFF' &&
      data.toString('ascii', 8, 12) === 'WEBP'
    );
  }

  // GIF: GIF87a or GIF89a
  if (mime === 'image/gif') {
    if (data.length < 6) return false;
    const sig = data.toString('ascii', 0, 6);
    return sig === 'GIF87a' || sig === 'GIF89a';
  }

  // AVIF / MP4 / MOV: ISO Base Media File Format ("ftyp" at offset 4)
  if (mime === 'image/avif' || mime === 'video/mp4' || mime === 'video/quicktime') {
    if (data.length < 12) return false;
    return data.toString('ascii', 4, 8) === 'ftyp';
  }

  // WebM: EBML header 1A 45 DF A3
  if (mime === 'video/webm') {
    return (
      data[0] === 0x1a &&
      data[1] === 0x45 &&
      data[2] === 0xdf &&
      data[3] === 0xa3
    );
  }

  // PDF: %PDF-
  if (mime === 'application/pdf') {
    return data.length >= 5 && data.toString('ascii', 0, 5) === '%PDF-';
  }

  // SVG: must contain <svg and MUST NOT contain active scripts or event handlers (XSS prevention)
  if (mime === 'image/svg+xml') {
    const content = data.toString('utf-8').toLowerCase();
    if (!content.includes('<svg')) return false;
    const dangerousPatterns = [
      /<script\b/,
      /javascript:/,
      /\bon[a-z]+\s*=/,
      /<iframe\b/,
      /<object\b/,
      /<embed\b/,
      /<foreignobject\b/,
      // SMIL animation vectors can set event-handler attributes without inline handlers
      /<set\b/,
      /<animate\b/,
      /<animatetransform\b/,
      /<animatemotion\b/,
      /attributename\s*=/i,
      // SVG 1.2 event elements
      /<handler\b/,
      /<listener\b/,
      // Dangerous data: URIs (HTML/SVG/script payloads); plain data:image/* stays allowed
      /data\s*:\s*(text\/html|image\/svg|application\/|text\/javascript)/i,
      /vbscript:/,
    ];
    return !dangerousPatterns.some((re) => re.test(content));
  }

  // Reject any unrecognized MIME type (fail closed!)
  return false;
}

/**
 * Validate uploaded filename extension, MIME type, size limit, and magic bytes.
 */
export function validateUploadFile(params: {
  originalName: string;
  mimeType: string;
  data: Buffer;
  maxBytes?: number;
}): AllowedFileSpec {
  const maxBytes = params.maxBytes ?? env.UPLOAD_MAX_SIZE;

  if (params.data.length === 0) {
    throw new StorageValidationError('Uploaded file is empty.');
  }

  if (params.data.length > maxBytes) {
    throw new StorageValidationError(
      `File exceeds maximum allowed size of ${Math.round(maxBytes / (1024 * 1024))}MB.`
    );
  }

  const spec = getAllowedSpecByMime(params.mimeType);
  if (!spec) {
    throw new StorageValidationError(
      `Unsupported MIME type: ${params.mimeType}. Allowed: images, MP4/WebM/MOV videos, and PDF documents.`
    );
  }

  const ext = path.extname(params.originalName).toLowerCase();
  if (!spec.extensions.includes(ext)) {
    throw new StorageValidationError(
      `File extension "${ext || '(none)'}" does not match declared MIME type "${spec.mime}".`
    );
  }

  if (!verifyMagicBytes(params.data, spec.mime)) {
    throw new StorageValidationError(
      `File binary signature failed security validation for ${spec.mime}.`
    );
  }

  return spec;
}

/**
 * Generate an opaque storage key scoped to the appropriate subdirectory.
 */
export function generateOpaqueMediaKey(subdir: StorageSubdir, extension: string): string {
  const cleanExt = extension.toLowerCase().replace(/[^a-z0-9.]/g, '');
  const stamp = new Date().toISOString().slice(0, 10).replace(/-/g, '');
  const id = crypto.randomBytes(12).toString('hex');
  return `${subdir}/${stamp}_${id}${cleanExt.startsWith('.') ? cleanExt : `.${cleanExt}`}`;
}

export interface StorageProvider {
  put(key: string, data: Buffer, mimeType?: string): Promise<string>;
  get(key: string): Promise<Buffer>;
  getReadStream(key: string, options?: { start?: number; end?: number }): fs.ReadStream;
  stat(key: string): Promise<{ size: number; mtimeMs: number; mtime: Date } | null>;
  delete(key: string): Promise<void>;
  exists(key: string): Promise<boolean>;
  probeWrite(): Promise<boolean>;
  ensureDirectories(): Promise<void>;
  resolveLocalPath(key: string): string;
  validateMagicBytes(data: Buffer, mimeType: string): boolean;
}

export class LocalStorageDriver implements StorageProvider {
  private readonly baseDir: string;

  constructor(baseDir: string = env.STORAGE_ROOT) {
    this.baseDir = path.resolve(baseDir);
  }

  validateMagicBytes(data: Buffer, mimeType: string): boolean {
    return verifyMagicBytes(data, mimeType);
  }

  /**
   * Strict path traversal guard: guarantees resolved path stays inside `baseDir`.
   */
  resolveLocalPath(key: string): string {
    const cleaned = key.replace(/\\/g, '/').replace(/^\/+/, '');
    if (!cleaned || cleaned.includes('\0')) {
      throw new StorageValidationError('Invalid storage key.');
    }
    const resolved = path.resolve(this.baseDir, cleaned);
    if (resolved !== this.baseDir && !resolved.startsWith(`${this.baseDir}${path.sep}`)) {
      throw new StorageValidationError('Path traversal attempt blocked.');
    }
    return resolved;
  }

  async ensureDirectories(): Promise<void> {
    await fsp.mkdir(this.baseDir, { recursive: true });
    await Promise.all(
      STORAGE_SUBDIRS.map((sub) => fsp.mkdir(path.join(this.baseDir, sub), { recursive: true }))
    );
  }

  async put(key: string, data: Buffer, mimeType?: string): Promise<string> {
    if (mimeType && !this.validateMagicBytes(data, mimeType)) {
      throw new StorageValidationError(
        `Uploaded payload magic bytes do not match declared MIME type: ${mimeType}`
      );
    }

    const target = this.resolveLocalPath(key);
    await fsp.mkdir(path.dirname(target), { recursive: true });
    // Atomic write via temp sibling rename
    const tmpTarget = `${target}.${crypto.randomBytes(6).toString('hex')}.tmp`;
    await fsp.writeFile(tmpTarget, data);
    await fsp.rename(tmpTarget, target);
    return key;
  }

  async get(key: string): Promise<Buffer> {
    const target = this.resolveLocalPath(key);
    return fsp.readFile(target);
  }

  getReadStream(key: string, options?: { start?: number; end?: number }): fs.ReadStream {
    const target = this.resolveLocalPath(key);
    return fs.createReadStream(target, options);
  }

  async stat(key: string): Promise<{ size: number; mtimeMs: number; mtime: Date } | null> {
    try {
      const target = this.resolveLocalPath(key);
      const st = await fsp.stat(target);
      if (!st.isFile()) return null;
      return { size: st.size, mtimeMs: st.mtimeMs, mtime: st.mtime };
    } catch {
      return null;
    }
  }

  async delete(key: string): Promise<void> {
    try {
      const target = this.resolveLocalPath(key);
      await fsp.unlink(target);
    } catch {
      // Idempotent delete
    }
  }

  async exists(key: string): Promise<boolean> {
    try {
      const target = this.resolveLocalPath(key);
      await fsp.access(target);
      return true;
    } catch {
      return false;
    }
  }

  async probeWrite(): Promise<boolean> {
    try {
      await this.ensureDirectories();
      const probeKey = `temp/.probe-${Date.now()}-${crypto.randomBytes(4).toString('hex')}.tmp`;
      const target = this.resolveLocalPath(probeKey);
      await fsp.writeFile(target, 'probe');
      await fsp.unlink(target);
      return true;
    } catch {
      return false;
    }
  }
}

export const storage: StorageProvider = new LocalStorageDriver();
export type StorageDriver = StorageProvider;
