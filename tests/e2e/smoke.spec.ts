import { test, expect } from '@playwright/test';

test.describe('Healthz & Smoke Suite (V2)', () => {
  test('GET /api/healthz returns 200 with ok status', async ({ request }) => {
    const response = await request.get('http://127.0.0.1:3000/api/healthz');
    expect(response.status()).toBe(200);

    const body = await response.json();
    expect(body.status).toBe('ok');
    expect(typeof body.timestamp).toBe('string');
  });

  test('GET /api/readyz returns 200 with ready status and SQLite/storage checks', async ({ request }) => {
    const response = await request.get('http://127.0.0.1:3000/api/readyz');
    expect(response.status()).toBe(200);

    const body = await response.json();
    expect(body.status).toBe('ready');
    expect(body.checks.database).toBe('ok');
    expect(body.checks.storage).toBe('ok');
  });

  test('GET /styleguide is not exposed in production (404)', async ({ request }) => {
    // app/styleguide/page.tsx calls notFound() when NODE_ENV=production and
    // APP_ENV!=development. The suite runs against the production build, so the
    // previous assertion (200) could never pass — this pins the intended contract.
    const response = await request.get('http://127.0.0.1:3000/styleguide');
    expect(response.status()).toBe(404);
  });

  test('GET / loads homepage with 200, renders sections, JSON-LD schema, and owner name', async ({ request }) => {
    const response = await request.get('http://127.0.0.1:3000/');
    expect(response.status()).toBe(200);
    const html = await response.text();
    expect(html).toContain('Mohammadreza Alborzi');
    expect(html).toContain('Fintech Ledger API');
    expect(html).toContain('SaaS Analytics Dashboard');
    expect(html).toContain('E-Commerce Checkout Orchestrator');
    expect(html).toContain('Realtime Collaboration Engine');
    expect(html).toContain('Healthcare Booking Platform');
    expect(html).toContain('Cloud Cost Optimizer');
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

  test('GET /sitemap.xml returns 200 and lists public routes including CMS pages', async ({ request }) => {
    const response = await request.get('http://127.0.0.1:3000/sitemap.xml');
    expect(response.status()).toBe(200);
    const xml = await response.text();
    expect(xml).toContain('/contact');
    expect(xml).toContain('/about');
  });

  test('GET /api/media/documents/resume-mohammadreza-alborzi.pdf streams PDF with immutable cache and attachment header', async ({ request }) => {
    const response = await request.get(
      'http://127.0.0.1:3000/api/media/documents/resume-mohammadreza-alborzi.pdf?download=true'
    );
    expect(response.status()).toBe(200);
    expect(response.headers()['content-type']).toContain('application/pdf');
    expect(response.headers()['content-disposition']).toContain('attachment');
    expect(response.headers()['cache-control']).toContain('immutable');
  });

  test('GET /api/media/... with Range header returns 206 Partial Content', async ({ request }) => {
    const response = await request.get(
      'http://127.0.0.1:3000/api/media/documents/resume-mohammadreza-alborzi.pdf',
      { headers: { Range: 'bytes=0-100' } }
    );
    expect(response.status()).toBe(206);
    expect(response.headers()['content-range']).toMatch(/^bytes 0-100\/\d+$/);
    expect(response.headers()['cache-control']).toContain('immutable');
  });

  test('GET /admin/login returns 200 and renders Portfolio Admin CMS login or first-run setup', async ({ request }) => {
    const response = await request.get('http://127.0.0.1:3000/admin/login');
    expect(response.status()).toBe(200);
    const html = await response.text();
    expect(html).toContain('Portfolio Admin CMS');
    expect(
      html.includes('Sign In to CMS') || html.includes('Create Admin')
    ).toBe(true);
  });

  test('GET /admin without session redirects to /admin/login', async ({ request }) => {
    const response = await request.get('http://127.0.0.1:3000/admin', {
      maxRedirects: 0,
    });
    expect([302, 307]).toContain(response.status());
    expect(response.headers()['location']).toContain('/admin/login');
  });
});
