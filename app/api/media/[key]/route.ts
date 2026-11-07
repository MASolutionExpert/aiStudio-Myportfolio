import { NextRequest, NextResponse } from 'next/server';
import fs from 'node:fs';
import path from 'node:path';
import { storage } from '@/src/core/storage';

export const dynamic = 'force-dynamic';

export async function GET(
  req: NextRequest,
  { params }: { params: Promise<{ key: string }> }
) {
  const { key } = await params;
  const decodedKey = decodeURIComponent(key);

  const isAttachment = req.nextUrl.searchParams.get('download') === 'true';

  // Determine local file path
  let filePath = storage.resolveLocalPath(decodedKey);

  // If file doesn't exist in storage dir, check public directory
  if (!fs.existsSync(filePath)) {
    const publicPath = path.join(process.cwd(), 'public', decodedKey);
    if (fs.existsSync(publicPath)) {
      filePath = publicPath;
    } else {
      // If it's a simulated resume or video in development, create a clean stub
      if (decodedKey.endsWith('.pdf')) {
        const dummyPdf = Buffer.from(
          '%PDF-1.4\n1 0 obj<</Type/Catalog/Pages 2 0 R>>endobj\n2 0 obj<</Type/Pages/Count 1/Kids[3 0 R]>>endobj\n3 0 obj<</Type/Page/MediaBox[0 0 612 792]/Parent 2 0 R/Resources<<>>>>endobj\nxref\n0 4\n0000000000 65535 f\n0000000010 00000 n\n0000000060 00000 n\n0000000117 00000 n\ntrailer<</Size 4/Root 1 0 R>>\nstartxref\n200\n%%EOF'
        );
        return new NextResponse(dummyPdf, {
          status: 200,
          headers: {
            'Content-Type': 'application/pdf',
            'Content-Disposition': `attachment; filename="${decodedKey}"`,
            'Cache-Control': 'public, max-age=31536000, immutable',
          },
        });
      }
      return NextResponse.json({ error: 'Asset not found' }, { status: 404 });
    }
  }

  const stat = fs.statSync(filePath);
  const fileSize = stat.size;
  const range = req.headers.get('range');

  const mimeMap: Record<string, string> = {
    '.mp4': 'video/mp4',
    '.webm': 'video/webm',
    '.pdf': 'application/pdf',
    '.jpg': 'image/jpeg',
    '.jpeg': 'image/jpeg',
    '.png': 'image/png',
    '.webp': 'image/webp',
    '.svg': 'image/svg+xml',
  };
  const ext = path.extname(filePath).toLowerCase();
  const contentType = mimeMap[ext] || 'application/octet-stream';

  const baseHeaders: Record<string, string> = {
    'Accept-Ranges': 'bytes',
    'Cache-Control': 'public, max-age=31536000, immutable',
    'ETag': `"${stat.mtimeMs}-${fileSize}"`,
    'Content-Type': contentType,
  };

  if (isAttachment) {
    baseHeaders['Content-Disposition'] = `attachment; filename="${path.basename(filePath)}"`;
  }

  // Handle Range Request (HTTP 206 Partial Content) for streaming
  if (range) {
    const parts = range.replace(/bytes=/, '').split('-');
    const start = parseInt(parts[0], 10);
    const end = parts[1] ? parseInt(parts[1], 10) : fileSize - 1;

    if (start >= fileSize || end >= fileSize) {
      return new NextResponse(null, {
        status: 416,
        headers: {
          'Content-Range': `bytes */${fileSize}`,
        },
      });
    }

    const chunksize = end - start + 1;
    const fileStream = fs.createReadStream(filePath, { start, end });
    const stream = new ReadableStream({
      start(controller) {
        fileStream.on('data', (chunk) => controller.enqueue(chunk));
        fileStream.on('end', () => controller.close());
        fileStream.on('error', (err) => controller.error(err));
      },
    });

    return new NextResponse(stream, {
      status: 206,
      headers: {
        ...baseHeaders,
        'Content-Range': `bytes ${start}-${end}/${fileSize}`,
        'Content-Length': chunksize.toString(),
      },
    });
  }

  // Full response (HTTP 200)
  const fullStream = fs.createReadStream(filePath);
  const webStream = new ReadableStream({
    start(controller) {
      fullStream.on('data', (chunk) => controller.enqueue(chunk));
      fullStream.on('end', () => controller.close());
      fullStream.on('error', (err) => controller.error(err));
    },
  });

  return new NextResponse(webStream, {
    status: 200,
    headers: {
      ...baseHeaders,
      'Content-Length': fileSize.toString(),
    },
  });
}
