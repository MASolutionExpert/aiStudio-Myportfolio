import { describe, it, expect } from 'vitest';
import { verifyMagicBytes, LocalStorageDriver, StorageValidationError } from '@/src/core/storage';

describe('Storage Magic-Byte Verification', () => {
  it('validates authentic PDF buffer', () => {
    const validPdf = Buffer.from('%PDF-1.7\n%FakeBody');
    expect(verifyMagicBytes(validPdf, 'application/pdf')).toBe(true);
  });

  it('rejects spoofed PDF buffer', () => {
    const fakePdf = Buffer.from('NOT_A_REAL_PDF');
    expect(verifyMagicBytes(fakePdf, 'application/pdf')).toBe(false);
  });

  it('validates authentic PNG buffer', () => {
    const pngHeader = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
    expect(verifyMagicBytes(pngHeader, 'image/png')).toBe(true);
  });

  it('rejects spoofed PNG buffer', () => {
    const fakePng = Buffer.from([0x00, 0x00, 0x00, 0x00]);
    expect(verifyMagicBytes(fakePng, 'image/png')).toBe(false);
  });

  it('validates authentic JPEG buffer', () => {
    const jpegHeader = Buffer.from([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x10]);
    expect(verifyMagicBytes(jpegHeader, 'image/jpeg')).toBe(true);
  });

  it('validates authentic SVG buffer', () => {
    const svgContent = Buffer.from('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100"><circle /></svg>');
    expect(verifyMagicBytes(svgContent, 'image/svg+xml')).toBe(true);
  });

  it('rejects spoofed SVG buffer', () => {
    const fakeSvg = Buffer.from('<html><body>Not an svg</body></html>');
    expect(verifyMagicBytes(fakeSvg, 'image/svg+xml')).toBe(false);
  });

  it('LocalStorageDriver throws StorageValidationError on MIME mismatch', async () => {
    const driver = new LocalStorageDriver('./uploads');
    const fakePdf = Buffer.from('malicious_executable_renamed_to_pdf');
    await expect(driver.put('test.pdf', fakePdf, 'application/pdf')).rejects.toThrow(
      StorageValidationError
    );
  });
});
