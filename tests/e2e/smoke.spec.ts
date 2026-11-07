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

  test('GET / loads homepage with 200 and renders sections and owner name', async ({ request }) => {
    const response = await request.get('http://127.0.0.1:3000/');
    expect(response.status()).toBe(200);
    const html = await response.text();
    expect(html).toContain('Mohammadreza Alborzi');
    expect(html).toContain('projects');
  });

  test('GET /api/media/resume-mohammadreza-alborzi.pdf?download=true returns 200 and attachment header', async ({ request }) => {
    const response = await request.get('http://127.0.0.1:3000/api/media/resume-mohammadreza-alborzi.pdf?download=true');
    expect(response.status()).toBe(200);
    expect(response.headers()['content-type']).toContain('application/pdf');
    expect(response.headers()['content-disposition']).toContain('attachment');
  });
});

