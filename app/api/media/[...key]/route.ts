import { NextRequest, NextResponse } from 'next/server';
import fs from 'node:fs';
import path from 'node:path';
import { storage, StorageValidationError } from '@/src/core/storage';

export const dynamic = 'force-dynamic';

const MIME_BY_EXT: Record<string, string> = {
  '.mp4': 'video/mp4',
  '.webm': 'video/webm',
  '.mov': 'video/quicktime',
  '.pdf': 'application/pdf',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.png': 'image/png',
  '.webp': 'image/webp',
  '.avif': 'image/avif',
  '.gif': 'image/gif',
  '.svg': 'image/svg+xml',
};

function resolveMediaFilePath(segments: string[]): string | null {
  let joinedKey: string;
  try {
    joinedKey = segments.map((s) => decodeURIComponent(s)).join('/');
  } catch {
    return null;
  }
  if (!joinedKey || joinedKey.includes('..') || joinedKey.includes('\0')) {
    return null;
  }

  try {
    const storagePath = storage.resolveLocalPath(joinedKey);
    if (fs.existsSync(storagePath) && fs.statSync(storagePath).isFile()) {
      return storagePath;
    }
  } catch (err) {
    if (err instanceof StorageValidationError) {
      return null;
    }
  }

  // Fallback to public/assets/* for bundled visual assets only (never allow reading arbitrary repo files)
  const publicRoot = path.resolve(process.cwd(), 'public');
  const candidatePublic = path.resolve(publicRoot, joinedKey);
  if (
    candidatePublic.startsWith(`${publicRoot}${path.sep}`) &&
    fs.existsSync(candidatePublic) &&
    fs.statSync(candidatePublic).isFile()
  ) {
    return candidatePublic;
  }

  return null;
}

function nodeStreamToWeb(stream: fs.ReadStream): ReadableStream<Uint8Array> {
  let closed = false;
  return new ReadableStream<Uint8Array>({
    start(controller) {
      stream.on('data', (chunk) => {
        if (closed) return;
        const bytes = typeof chunk === 'string' ? Buffer.from(chunk) : chunk;
        try {
          controller.enqueue(new Uint8Array(bytes.buffer, bytes.byteOffset, bytes.byteLength));
        } catch {
          closed = true;
          stream.destroy();
        }
      });
      stream.on('end', () => {
        if (closed) return;
        closed = true;
        try {
          controller.close();
        } catch {
          // Ignore if already cancelled by client
        }
      });
      stream.on('error', (err) => {
        if (closed) return;
        closed = true;
        try {
          controller.error(err);
        } catch {
          // Ignore if already cancelled by client
        }
      });
    },
    cancel() {
      closed = true;
      stream.destroy();
    },
  });
}

function buildBaseHeaders(filePath: string, stat: fs.Stats, isAttachment: boolean): Record<string, string> {
  const ext = path.extname(filePath).toLowerCase();
  const contentType = MIME_BY_EXT[ext] || 'application/octet-stream';
  const etag = `W/"${Math.floor(stat.mtimeMs).toString(16)}-${stat.size.toString(16)}"`;

  const headers: Record<string, string> = {
    'Accept-Ranges': 'bytes',
    'Cache-Control': 'public, max-age=31536000, immutable',
    'ETag': etag,
    'Last-Modified': stat.mtime.toUTCString(),
    'Content-Type': contentType,
    'X-Content-Type-Options': 'nosniff',
    'Cross-Origin-Resource-Policy': 'cross-origin',
  };

  if (isAttachment || ext === '.svg') {
    const safeName = path.basename(filePath).replace(/[^a-zA-Z0-9._-]/g, '_');
    headers['Content-Disposition'] = isAttachment
      ? `attachment; filename="${safeName}"`
      : `inline; filename="${safeName}"`;
  }

  if (ext === '.svg' && !isAttachment) {
    // Served inline so <img> embedding works, but when navigated to directly the
    // document itself gets a locked-down CSP: no scripts, no remote fetches.
    headers['Content-Security-Policy'] =
      "default-src 'none'; style-src 'unsafe-inline'; img-src 'self' data:; font-src 'self' data:";
  }

  return headers;
}

export async function HEAD(
  req: NextRequest,
  { params }: { params: Promise<{ key: string[] }> }
) {
  const { key } = await params;
  const filePath = resolveMediaFilePath(key);
  if (!filePath) {
    return new NextResponse(null, { status: 404 });
  }

  const stat = fs.statSync(filePath);
  const isAttachment = req.nextUrl.searchParams.get('download') === 'true';
  const headers = buildBaseHeaders(filePath, stat, isAttachment);
  headers['Content-Length'] = stat.size.toString();

  return new NextResponse(null, { status: 200, headers });
}

export async function GET(
  req: NextRequest,
  { params }: { params: Promise<{ key: string[] }> }
) {
  const { key } = await params;
  const isAttachment = req.nextUrl.searchParams.get('download') === 'true';
  const filePath = resolveMediaFilePath(key);

  if (!filePath) {
    return NextResponse.json({ error: 'Asset not found' }, { status: 404 });
  }

  const stat = fs.statSync(filePath);
  const fileSize = stat.size;
  const baseHeaders = buildBaseHeaders(filePath, stat, isAttachment);

  // Conditional request support (304 Not Modified)
  const ifNoneMatch = req.headers.get('if-none-match');
  if (ifNoneMatch && ifNoneMatch === baseHeaders['ETag']) {
    return new NextResponse(null, {
      status: 304,
      headers: {
        ETag: baseHeaders['ETag'],
        'Cache-Control': baseHeaders['Cache-Control'],
        'Last-Modified': baseHeaders['Last-Modified'],
      },
    });
  }

  const rangeHeader = req.headers.get('range');
  if (rangeHeader) {
    const match = /^bytes=(\d*)-(\d*)$/.exec(rangeHeader.trim());
    if (!match) {
      return new NextResponse(null, {
        status: 416,
        headers: { 'Content-Range': `bytes */${fileSize}` },
      });
    }

    let start: number;
    let end: number;

    if (match[1] === '' && match[2] !== '') {
      // Suffix byte range: bytes=-500
      const suffixLength = Number.parseInt(match[2], 10);
      if (Number.isNaN(suffixLength) || suffixLength <= 0) {
        return new NextResponse(null, {
          status: 416,
          headers: { 'Content-Range': `bytes */${fileSize}` },
        });
      }
      start = Math.max(0, fileSize - suffixLength);
      end = fileSize - 1;
    } else {
      start = Number.parseInt(match[1], 10);
      end = match[2] ? Number.parseInt(match[2], 10) : fileSize - 1;
    }

    if (
      Number.isNaN(start) ||
      Number.isNaN(end) ||
      start < 0 ||
      end < start ||
      start >= fileSize
    ) {
      return new NextResponse(null, {
        status: 416,
        headers: { 'Content-Range': `bytes */${fileSize}` },
      });
    }

    end = Math.min(end, fileSize - 1);
    const chunkSize = end - start + 1;
    const readStream = fs.createReadStream(filePath, { start, end });

    return new NextResponse(nodeStreamToWeb(readStream), {
      status: 206,
      headers: {
        ...baseHeaders,
        'Content-Range': `bytes ${start}-${end}/${fileSize}`,
        'Content-Length': chunkSize.toString(),
      },
    });
  }

  // Stream full asset (never buffers entire file in memory)
  const fullStream = fs.createReadStream(filePath);
  return new NextResponse(nodeStreamToWeb(fullStream), {
    status: 200,
    headers: {
      ...baseHeaders,
      'Content-Length': fileSize.toString(),
    },
  });
}
