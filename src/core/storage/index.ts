import fs from 'node:fs/promises';
import path from 'node:path';
import { env } from '../config';

export interface StorageDriver {
  put(key: string, data: Buffer, mimeType: string): Promise<string>;
  get(key: string): Promise<Buffer>;
  delete(key: string): Promise<void>;
  exists(key: string): Promise<boolean>;
  probeWrite(): Promise<boolean>;
  resolveLocalPath(key: string): string;
}

export class LocalStorageDriver implements StorageDriver {
  private baseDir: string;

  constructor(baseDir: string = env.STORAGE_ROOT) {
    this.baseDir = path.resolve(baseDir);
  }

  resolveLocalPath(key: string): string {
    const safeKey = path.normalize(key).replace(/^(\.\.(\/|\\|$))+/, '');
    return path.join(this.baseDir, safeKey);
  }

  async put(key: string, data: Buffer): Promise<string> {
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
