# Media Storage, Streaming & CDN Guide

## Storage Layout (`STORAGE_ROOT`)
```
/data/storage/
├── images/      # Verified JPG, PNG, WebP, AVIF, GIF, sanitized SVG
├── videos/      # Verified MP4, WebM, MOV
├── documents/   # Verified PDF resumes & briefs
├── thumbnails/  # Poster/thumbnail assets
├── generated/   # Derived assets
└── temp/        # Ephemeral health probes & atomic upload staging
```

## Video Delivery & HTTP Range Streaming
`app/api/media/[...key]/route.ts` serves all media exclusively via `fs.createReadStream` (never buffering full files in RAM):
- Supports `GET` and `HEAD`
- Parses `Range: bytes=start-end` and suffix ranges (`bytes=-N`)
- Responds with `206 Partial Content`, `Content-Range`, `Content-Length`, `Accept-Ranges: bytes`
- Returns `416 Range Not Satisfiable` for out-of-bounds byte ranges
- Emits `ETag`, `Last-Modified`, conditional `304 Not Modified`, and `Cache-Control: public, max-age=31536000, immutable`

## CDN Integration
Set `MEDIA_PUBLIC_URL=https://cdn.yourdomain.com` to route all image, video, and document URLs through `src/core/storage/media-url.ts`. `next.config.ts` automatically adds `MEDIA_PUBLIC_URL` to `images.remotePatterns`, `img-src`, and `media-src`.
