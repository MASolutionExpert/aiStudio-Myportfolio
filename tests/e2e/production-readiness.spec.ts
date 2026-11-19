import { test, expect } from '@playwright/test';

test.describe('Master Directive V2 — Production Readiness & Security Gate', () => {
  test('1. Security Headers & CSP Enforcement', async ({ request }) => {
    const response = await request.get('http://127.0.0.1:3000/');
    expect(response.status()).toBe(200);

    const headers = response.headers();
    expect(headers['content-security-policy']).toBeDefined();
    expect(headers['content-security-policy']).toContain("default-src 'self'");
    expect(headers['x-content-type-options']).toBe('nosniff');
    expect(headers['referrer-policy']).toBe('strict-origin-when-cross-origin');
    expect(headers['permissions-policy']).toContain('camera=()');
  });

  test('2. Public Homepage & Preserved Case Studies Delivery', async ({ request }) => {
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
  });

  test('3. Health & Readiness Endpoints (SQLite WAL + Storage + Cache)', async ({ request }) => {
    const healthz = await request.get('http://127.0.0.1:3000/api/healthz');
    expect(healthz.status()).toBe(200);
    const hJson = await healthz.json();
    expect(hJson.status).toBe('ok');

    const readyz = await request.get('http://127.0.0.1:3000/api/readyz');
    expect(readyz.status()).toBe(200);
    const rJson = await readyz.json();
    expect(rJson.status).toBe('ready');
    expect(rJson.checks.database).toBe('ok');
    expect(rJson.checks.storage).toBe('ok');
  });

  test('4. Single-Tier Admin Protection, No-Store Headers & Zero /platform Exposure', async ({ request }) => {
    const adminRes = await request.get('http://127.0.0.1:3000/admin', { maxRedirects: 0 });
    expect([302, 307]).toContain(adminRes.status());
    expect(adminRes.headers()['location']).toContain('/admin/login');

    const loginRes = await request.get('http://127.0.0.1:3000/admin/login');
    expect(loginRes.status()).toBe(200);
    expect(loginRes.headers()['cache-control']).toContain('no-store');

    const unauthMediaApi = await request.get('http://127.0.0.1:3000/api/admin/media');
    expect(unauthMediaApi.status()).toBe(401);

    const removedPlatform = await request.get('http://127.0.0.1:3000/platform');
    expect(removedPlatform.status()).toBe(404);
  });

  test('5. Media Streaming HTTP Range (206 Partial Content & 416) + Immutable Cache', async ({ request }) => {
    const rangeRes = await request.get(
      'http://127.0.0.1:3000/api/media/assets/placeholders/fintech-ledger-api.svg',
      { headers: { Range: 'bytes=0-63' } }
    );
    expect(rangeRes.status()).toBe(206);
    expect(rangeRes.headers()['accept-ranges']).toBe('bytes');
    expect(rangeRes.headers()['content-range']).toMatch(/^bytes 0-63\/\d+$/);
    expect(rangeRes.headers()['cache-control']).toContain('immutable');
    expect(rangeRes.headers()['etag']).toBeDefined();

    const invalidRange = await request.get(
      'http://127.0.0.1:3000/api/media/assets/placeholders/fintech-ledger-api.svg',
      { headers: { Range: 'bytes=99999999-999999999' } }
    );
    expect(invalidRange.status()).toBe(416);
  });

  test('6. Dynamic CMS Page (/about) & Contact Route', async ({ request }) => {
    const aboutRes = await request.get('http://127.0.0.1:3000/about');
    expect(aboutRes.status()).toBe(200);
    const aboutHtml = await aboutRes.text();
    expect(aboutHtml).toContain('Engineering Philosophy');

    const contactRes = await request.get('http://127.0.0.1:3000/contact');
    expect(contactRes.status()).toBe(200);
    expect(await contactRes.text()).toContain('name="honeypot"');
  });
});
