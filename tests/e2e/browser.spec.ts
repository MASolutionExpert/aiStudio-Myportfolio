import { test, expect } from '@playwright/test';

test.describe('Browser rendering', () => {
  test.use({ viewport: { width: 390, height: 800 } });

  for (const path of ['/', '/contact', '/admin/login']) {
    test(`${path} hydrates without console or CSP errors`, async ({ page }) => {
      const errors: string[] = [];
      page.on('console', (m) => m.type() === 'error' && errors.push(m.text()));
      page.on('pageerror', (e) => errors.push(e.message));
      await page.goto(`http://127.0.0.1:3000${path}`, { waitUntil: 'networkidle' });
      await expect(page.locator('body')).toContainText(/\S/);
      expect(errors).toEqual([]);
    });
  }

  test('the mobile menu responds to a click', async ({ page }) => {
    await page.goto('http://127.0.0.1:3000/', { waitUntil: 'networkidle' });
    await page.getByRole('button', { name: 'Open menu' }).click();
    await expect(page.getByRole('button', { name: 'Close menu' })).toBeVisible();
  });
});
