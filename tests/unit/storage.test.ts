import { describe, it, expect } from 'vitest';
import {
  verifyMagicBytes,
  validateUploadFile,
  LocalStorageDriver,
  StorageValidationError,
} from '@/src/core/storage';
import { getPublicMediaUrl } from '@/src/core/storage/media-url';

describe('Storage Security, Magic Bytes & Media URL Resolution', () => {
  it('validates authentic PDF, PNG, JPEG, WebP, MP4, WebM, and clean SVG payloads', () => {
    expect(verifyMagicBytes(Buffer.from('%PDF-1.7\nbody'), 'application/pdf')).toBe(true);
    expect(
      verifyMagicBytes(Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]), 'image/png')
    ).toBe(true);
    expect(
      verifyMagicBytes(Buffer.from([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x10]), 'image/jpeg')
    ).toBe(true);
    expect(
      verifyMagicBytes(Buffer.from('RIFF1234WEBP....'), 'image/webp')
    ).toBe(true);
    expect(
      verifyMagicBytes(Buffer.from([0x00, 0x00, 0x00, 0x18, 0x66, 0x74, 0x79, 0x70, 0x6d, 0x70, 0x34, 0x32]), 'video/mp4')
    ).toBe(true);
    expect(
      verifyMagicBytes(Buffer.from([0x1a, 0x45, 0xdf, 0xa3, 0x01, 0x00]), 'video/webm')
    ).toBe(true);
    expect(
      verifyMagicBytes(
        Buffer.from('<svg xmlns="http://www.w3.org/2000/svg"><circle cx="10" cy="10" r="5" /></svg>'),
        'image/svg+xml'
      )
    ).toBe(true);
  });

  it('rejects spoofed payloads, XSS SVG vectors, and disallowed executable MIME types', () => {
    expect(verifyMagicBytes(Buffer.from('NOT_A_PDF'), 'application/pdf')).toBe(false);
    expect(verifyMagicBytes(Buffer.from([0x00, 0x00, 0x00, 0x00]), 'image/png')).toBe(false);
    expect(
      verifyMagicBytes(
        Buffer.from('<svg><script>alert(1)</script></svg>'),
        'image/svg+xml'
      )
    ).toBe(false);
    expect(
      verifyMagicBytes(
        Buffer.from('<svg onload="fetch(\'https://evil.example\')"></svg>'),
        'image/svg+xml'
      )
    ).toBe(false);
    expect(verifyMagicBytes(Buffer.from('<html>evil</html>'), 'text/html')).toBe(false);
  });

  it('enforces upload extension, MIME, and max-size validation', () => {
    const validPng = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
    const spec = validateUploadFile({
      originalName: 'diagram.png',
      mimeType: 'image/png',
      data: validPng,
    });
    expect(spec.category).toBe('IMAGE');
    expect(spec.subdir).toBe('images');

    expect(() =>
      validateUploadFile({
        originalName: 'payload.exe',
        mimeType: 'application/x-msdownload',
        data: Buffer.from('MZ...'),
      })
    ).toThrow(StorageValidationError);

    expect(() =>
      validateUploadFile({
        originalName: 'huge.png',
        mimeType: 'image/png',
        data: validPng,
        maxBytes: 4,
      })
    ).toThrow(StorageValidationError);
  });

  it('blocks path traversal attempts inside LocalStorageDriver', async () => {
    const driver = new LocalStorageDriver('./data/storage');
    expect(() => driver.resolveLocalPath('../../etc/passwd')).toThrow(StorageValidationError);
    expect(() => driver.resolveLocalPath('images/\0bad.png')).toThrow(StorageValidationError);
    await expect(
      driver.put('documents/bad.pdf', Buffer.from('NOT_PDF'), 'application/pdf')
    ).rejects.toThrow(StorageValidationError);
  });

  it('resolves public media URLs cleanly via MediaUrlService', () => {
    expect(getPublicMediaUrl('images/abc.webp')).toBe('/api/media/images/abc.webp');
    expect(getPublicMediaUrl('/assets/placeholders/fintech-ledger-api.svg')).toBe(
      '/assets/placeholders/fintech-ledger-api.svg'
    );
    expect(getPublicMediaUrl('https://cdn.example.com/hero.jpg')).toBe(
      'https://cdn.example.com/hero.jpg'
    );
  });
});
