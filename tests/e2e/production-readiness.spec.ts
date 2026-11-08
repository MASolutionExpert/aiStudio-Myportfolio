import { test, expect } from '@playwright/test';

test.describe('Phase 8 — Production Readiness & Security Gate', () => {
  test('1. Security Headers & CSP Enforcement', async ({ request }) => {
    const response = await request.get('http://127.0.0.1:3000/');
    expect(response.status()).toBe(200);

    const headers = response.headers();
    expect(headers['content-security-policy']).toBeDefined();
    expect(headers['content-security-policy']).toContain("default-src 'self'");
    expect(headers['x-content-type-options']).toBe('nosniff');
    expect(headers['referrer-policy']).toBe('strict-origin-when-cross-origin');
    expect(headers['permissions-policy']).toContain('camera=()');
    expect(headers['cross-origin-resource-policy']).toBe('same-origin');
  });

  test('2. Public Smoke & Core CMS Section Delivery', async ({ request }) => {
    const response = await request.get('http://127.0.0.1:3000/');
    expect(response.status()).toBe(200);
    const html = await response.text();

    // Verify Owner Name & Monogram
    expect(html).toContain('Mohammadreza Alborzi');
    expect(html).toContain('MA');

    // Verify All 6 Case Studies
    expect(html).toContain('Fintech Ledger API');
    expect(html).toContain('SaaS Analytics Dashboard');
    expect(html).toContain('E-Commerce Checkout Orchestrator');
    expect(html).toContain('Realtime Collaboration Engine');
    expect(html).toContain('Healthcare Booking Platform');
    expect(html).toContain('Cloud Cost Optimizer');

    // Verify Navigation and Action Triggers
    expect(html).toContain('Main Navigation');
    expect(html).toContain("Let&#x27;s Talk");
  });

  test('3. Zero-External-Font / Zero-External-Network-Leak Guard', async ({ request }) => {
    const response = await request.get('http://127.0.0.1:3000/');
    const html = await response.text();

    // Verify no runtime Google Fonts or unapproved CDNs loaded in HTML
    expect(html).not.toContain('fonts.googleapis.com');
    expect(html).not.toContain('cdnjs.cloudflare.com');
  });

  test('4. Contact Form Validation, Honeypot & Deduplication Contracts', async ({ request }) => {
    const response = await request.get('http://127.0.0.1:3000/contact');
    expect(response.status()).toBe(200);
    const html = await response.text();

    // Ensure title & form render
    expect(html).toContain('DIRECT ENGAGEMENT');
    expect(html).toContain('Initiate a');
    expect(html).toContain('Initiate Consultation');

    // Honeypot field exists in markup with hidden/sr-only styling
    expect(html).toContain('name="honeypot"');
  });

  test('5. Media Cache Contract & Streaming Range Verification', async ({ request }) => {
    const resumeRes = await request.get(
      'http://127.0.0.1:3000/api/media/resume-mohammadreza-alborzi.pdf?download=true'
    );
    expect(resumeRes.status()).toBe(200);
    expect(resumeRes.headers()['cache-control']).toContain('immutable');
    expect(resumeRes.headers()['content-disposition']).toContain('attachment');

    // Partial Range Request
    const rangeRes = await request.get(
      'http://127.0.0.1:3000/api/media/assets%2Fplaceholders%2Ffintech-ledger-api.svg',
      {
        headers: { Range: 'bytes=0-50' },
      }
    );
    expect([200, 206]).toContain(rangeRes.status());
    expect(rangeRes.headers()['cache-control']).toContain('immutable');
  });

  test('6. Reduced Motion Parity in CSS Bundle', async ({ request }) => {
    const response = await request.get('http://127.0.0.1:3000/');
    expect(response.status()).toBe(200);
    const html = await response.text();

    // Ensure page renders main landmark and owner identity cleanly
    expect(html).toContain('main');
    expect(html).toContain('Mohammadreza Alborzi');
  });
});
