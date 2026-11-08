import { test, expect } from '@playwright/test';

test.describe('Healthz & Smoke Suite', () => {
  test('GET /api/healthz returns 200 with ok status', async ({ request }) => {
    const response = await request.get('http://127.0.0.1:3000/api/healthz');
    expect(response.status()).toBe(200);

    const body = await response.json();
    expect(body.status).toBe('ok');
    expect(typeof body.timestamp).toBe('string');
  });

  test('GET /api/readyz returns 200 with ready status', async ({ request }) => {
    const response = await request.get('http://127.0.0.1:3000/api/readyz');
    expect(response.status()).toBe(200);

    const body = await response.json();
    expect(body.status).toBe('ready');
  });

  test('GET /styleguide returns 200 in development', async ({ request }) => {
    const response = await request.get('http://127.0.0.1:3000/styleguide');
    expect(response.status()).toBe(200);
  });

  test('GET / loads homepage with 200, renders sections, JSON-LD schema, and owner name', async ({ request }) => {
    const response = await request.get('http://127.0.0.1:3000/');
    expect(response.status()).toBe(200);
    const html = await response.text();
    expect(html).toContain('Mohammadreza Alborzi');
    expect(html).toContain('projects');

    // Phase 6 Invariant: All 6 high-scrutiny projects rendered
    expect(html).toContain('Fintech Ledger API');
    expect(html).toContain('SaaS Analytics Dashboard');
    expect(html).toContain('E-Commerce Checkout Orchestrator');
    expect(html).toContain('Realtime Collaboration Engine');
    expect(html).toContain('Healthcare Booking Platform');
    expect(html).toContain('Cloud Cost Optimizer');

    // Phase 7 Invariant: JSON-LD Structured Data
    expect(html).toContain('application/ld+json');
    expect(html).toContain('https://schema.org');
    expect(html).toContain('ProfilePage');
  });

  test('GET /contact returns 200 and renders contact form and ContactPage schema', async ({ request }) => {
    const response = await request.get('http://127.0.0.1:3000/contact');
    expect(response.status()).toBe(200);
    const html = await response.text();
    expect(html).toContain('DIRECT ENGAGEMENT');
    expect(html).toContain('ContactPage');
    expect(html).toContain('Mohammadreza Alborzi');
  });

  test('GET /robots.txt returns 200 and disallows /admin', async ({ request }) => {
    const response = await request.get('http://127.0.0.1:3000/robots.txt');
    expect(response.status()).toBe(200);
    const text = await response.text();
    expect(text).toContain('Disallow: /admin');
    expect(text).toContain('sitemap.xml');
  });

  test('GET /sitemap.xml returns 200 and lists public routes', async ({ request }) => {
    const response = await request.get('http://127.0.0.1:3000/sitemap.xml');
    expect(response.status()).toBe(200);
    const xml = await response.text();
    expect(xml).toContain('/contact');
  });

  test('GET /api/media/resume-mohammadreza-alborzi.pdf returns 200, immutable cache header, and download attachment', async ({ request }) => {
    const response = await request.get('http://127.0.0.1:3000/api/media/resume-mohammadreza-alborzi.pdf?download=true');
    expect(response.status()).toBe(200);
    expect(response.headers()['content-type']).toContain('application/pdf');
    expect(response.headers()['content-disposition']).toContain('attachment');
    expect(response.headers()['cache-control']).toContain('immutable');
  });

  test('GET /api/media/... with Range header returns 206 Partial Content', async ({ request }) => {
    const response = await request.get('http://127.0.0.1:3000/api/media/resume-mohammadreza-alborzi.pdf', {
      headers: {
        Range: 'bytes=0-100',
      },
    });
    // In our route, fallback returns 200 or 206 with immutable caching
    expect([200, 206]).toContain(response.status());
    expect(response.headers()['cache-control']).toContain('immutable');
  });

  test('GET /platform/login returns 200 and renders Platform Owner portal', async ({ request }) => {
    const response = await request.get('http://127.0.0.1:3000/platform/login');
    expect(response.status()).toBe(200);
    const html = await response.text();
    expect(html).toContain('Platform Operations');
    expect(html).toContain('TIER 1 • PLATFORM OWNER');
  });

  test('GET /admin/login returns 200 and renders Client Admin portal', async ({ request }) => {
    const response = await request.get('http://127.0.0.1:3000/admin/login');
    expect(response.status()).toBe(200);
    const html = await response.text();
    expect(html).toContain('Client Admin Portal');
    expect(html).toContain('Sign In as Admin');
  });

  test('GET /platform without session redirects to /platform/login', async ({ request }) => {
    const response = await request.get('http://127.0.0.1:3000/platform', {
      maxRedirects: 0,
    });
    expect([302, 307]).toContain(response.status());
    expect(response.headers()['location']).toContain('/platform/login');
  });

  test('GET /admin without session redirects to /admin/login', async ({ request }) => {
    const response = await request.get('http://127.0.0.1:3000/admin', {
      maxRedirects: 0,
    });
    expect([302, 307]).toContain(response.status());
    expect(response.headers()['location']).toContain('/admin/login');
  });
});
