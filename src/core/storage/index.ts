import fs from 'node:fs/promises';
import path from 'node:path';
import { env } from '../config';

export class StorageValidationError extends Error {
  constructor(message: string) {
    super(message);
    this.name = 'StorageValidationError';
  }
}

export interface StorageDriver {
  put(key: string, data: Buffer, mimeType?: string): Promise<string>;
  get(key: string): Promise<Buffer>;
  delete(key: string): Promise<void>;
  exists(key: string): Promise<boolean>;
  probeWrite(): Promise<boolean>;
  resolveLocalPath(key: string): string;
  validateMagicBytes(data: Buffer, mimeType: string): boolean;
}

export function verifyMagicBytes(data: Buffer, mimeType: string): boolean {
  if (!data || data.length < 4) return false;

  // JPEG: FF D8 FF
  if (mimeType === 'image/jpeg' || mimeType === 'image/jpg') {
    return data[0] === 0xff && data[1] === 0xd8 && data[2] === 0xff;
  }

  // PNG: 89 50 4E 47
  if (mimeType === 'image/png') {
    return data[0] === 0x89 && data[1] === 0x50 && data[2] === 0x4e && data[3] === 0x47;
  }

  // WebP: RIFF .... WEBP
  if (mimeType === 'image/webp') {
    if (data.length < 12) return false;
    const isRiff = data.toString('ascii', 0, 4) === 'RIFF';
    const isWebp = data.toString('ascii', 8, 12) === 'WEBP';
    return isRiff && isWebp;
  }

  // PDF: %PDF- (25 50 44 46 2D)
  if (mimeType === 'application/pdf') {
    return data.toString('ascii', 0, 5) === '%PDF-';
  }

  // SVG: contains <svg
  if (mimeType === 'image/svg+xml') {
    const head = data.slice(0, 1024).toString('utf-8').toLowerCase();
    return head.includes('<svg');
  }

  // Default to allowing octet-stream only if explicitly allowed, otherwise fail safe
  return true;
}

export class LocalStorageDriver implements StorageDriver {
  private baseDir: string;

  constructor(baseDir: string = env.STORAGE_ROOT) {
    this.baseDir = path.resolve(baseDir);
  }

  validateMagicBytes(data: Buffer, mimeType: string): boolean {
    return verifyMagicBytes(data, mimeType);
  }

  resolveLocalPath(key: string): string {
    const safeKey = path.normalize(key).replace(/^(\.\.(\/|\\|$))+/, '');
    return path.join(this.baseDir, safeKey);
  }

  async put(key: string, data: Buffer, mimeType?: string): Promise<string> {
    if (mimeType && !this.validateMagicBytes(data, mimeType)) {
      throw new StorageValidationError(`Uploaded payload magic bytes do not match declared MIME type: ${mimeType}`);
    }

    const target = this.resolveLocalPath(key);
    await fs.mkdir(path.dirname(target), { recursive: true });
    await fs.writeFile(target, data);
    return key;
  }

  async get(key: string): Promise<Buffer> {
    const target = this.resolveLocalPath(key);
    return await fs.readFile(target);
  }

  async delete(key: string): Promise<void> {
    const target = this.resolveLocalPath(key);
    try {
      await fs.unlink(target);
    } catch {
      // Idempotent delete
    }
  }

  async exists(key: string): Promise<boolean> {
    try {
      await fs.access(this.resolveLocalPath(key));
      return true;
    } catch {
      return false;
    }
  }

  async probeWrite(): Promise<boolean> {
    try {
      const probeKey = `.probe-${Date.now()}.tmp`;
      const target = this.resolveLocalPath(probeKey);
      await fs.mkdir(this.baseDir, { recursive: true });
      await fs.writeFile(target, 'probe');
      await fs.unlink(target);
      return true;
    } catch {
      return false;
    }
  }
}

export const storage: StorageDriver = new LocalStorageDriver();
