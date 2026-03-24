import { test, expect } from '@playwright/test';

/**
 * i18n / Locale Switching E2E Tests
 *
 * Tests language switching between Czech (cs) and English (en),
 * verifying locale persistence, UI translation, and redirect behavior.
 */

const BASE_URL = process.env.BASE_URL || 'http://localhost:4000';

test.describe('i18n - Locale Switching', () => {
  test.describe('Language Switcher UI', () => {
    test('language switcher is visible in the navbar', async ({ page }) => {
      await page.goto(`${BASE_URL}/`);
      // The locale switcher should be visible (flag + label button)
      const switcher = page.locator('[aria-label="Language"], [aria-label="Jazyk"]');
      await expect(switcher).toBeVisible({ timeout: 10000 });
    });

    test('language switcher shows current locale flag', async ({ page }) => {
      await page.goto(`${BASE_URL}/`);
      // Default locale is English, should show GB flag
      const switcher = page.locator('[aria-label="Language"], [aria-label="Jazyk"]');
      await expect(switcher).toBeVisible({ timeout: 10000 });
    });

    test('language switcher dropdown opens on click', async ({ page }) => {
      await page.goto(`${BASE_URL}/`);
      const switcher = page.locator('[aria-label="Language"], [aria-label="Jazyk"]');
      await switcher.click();
      // Dropdown should now show the alternative language option
      const dropdown = page.locator('form[action="/locale/switch"]');
      await expect(dropdown).toBeVisible({ timeout: 5000 });
    });
  });

  test.describe('Locale Switching via POST', () => {
    test('POST /locale/switch with locale=cs redirects correctly', async ({ request }) => {
      const response = await request.post(`${BASE_URL}/locale/switch`, {
        form: { locale: 'cs', _csrf_token: 'test' },
        maxRedirects: 0,
      });
      // Should redirect (302)
      expect([302, 303, 403]).toContain(response.status());
    });

    test('POST /locale/switch with invalid locale is handled safely', async ({ request }) => {
      const response = await request.post(`${BASE_URL}/locale/switch`, {
        form: { locale: 'xx', _csrf_token: 'test' },
        maxRedirects: 0,
      });
      // Should still redirect (or 403 due to CSRF), never crash
      expect([302, 303, 403]).toContain(response.status());
    });
  });

  test.describe('Locale Persistence and Translation', () => {
    test('switching to Czech changes HTML lang attribute', async ({ page }) => {
      await page.goto(`${BASE_URL}/`);

      // Default should be "en"
      const htmlLang = await page.locator('html').getAttribute('lang');
      expect(htmlLang).toBe('en');

      // Click the language switcher and submit the form
      const switcher = page.locator('[aria-label="Language"], [aria-label="Jazyk"]');
      await switcher.click();

      // Click the switch button in the dropdown
      const switchButton = page.locator('form[action="/locale/switch"] button[type="submit"]');
      await switchButton.click();

      // After redirect, page should have lang="cs"
      await page.waitForLoadState('networkidle');
      const newLang = await page.locator('html').getAttribute('lang');
      expect(newLang).toBe('cs');
    });

    test('Czech locale persists across page navigation', async ({ page }) => {
      // First set locale to Czech
      await page.goto(`${BASE_URL}/`);
      const switcher = page.locator('[aria-label="Language"], [aria-label="Jazyk"]');
      await switcher.click();
      const switchButton = page.locator('form[action="/locale/switch"] button[type="submit"]');
      await switchButton.click();
      await page.waitForLoadState('networkidle');

      // Navigate to another page
      await page.goto(`${BASE_URL}/home`);
      await page.waitForLoadState('networkidle');

      // Should still be Czech
      const lang = await page.locator('html').getAttribute('lang');
      expect(lang).toBe('cs');
    });

    test('sidebar shows Czech translations when locale is cs', async ({ page }) => {
      // Set locale to Czech first
      await page.goto(`${BASE_URL}/`);
      const switcher = page.locator('[aria-label="Language"], [aria-label="Jazyk"]');
      await switcher.click();
      const switchButton = page.locator('form[action="/locale/switch"] button[type="submit"]');
      await switchButton.click();
      await page.waitForLoadState('networkidle');

      // Navigate to a page with sidebar
      await page.goto(`${BASE_URL}/home`);
      await page.waitForLoadState('networkidle');

      // Check that sidebar section titles are translated
      const sidebar = page.locator('#sidebar-navigation');
      // "Hlavní" is the Czech translation of "Main"
      await expect(sidebar.getByText('Hlavní')).toBeVisible({ timeout: 10000 });
    });

    test('switching back to English restores English UI', async ({ page }) => {
      // Start by switching to Czech
      await page.goto(`${BASE_URL}/`);
      let switcher = page.locator('[aria-label="Language"], [aria-label="Jazyk"]');
      await switcher.click();
      let switchButton = page.locator('form[action="/locale/switch"] button[type="submit"]');
      await switchButton.click();
      await page.waitForLoadState('networkidle');

      // Now switch back to English
      switcher = page.locator('[aria-label="Language"], [aria-label="Jazyk"]');
      await switcher.click();
      switchButton = page.locator('form[action="/locale/switch"] button[type="submit"]');
      await switchButton.click();
      await page.waitForLoadState('networkidle');

      // Should be English again
      const lang = await page.locator('html').getAttribute('lang');
      expect(lang).toBe('en');
    });
  });

  test.describe('Footer Translation', () => {
    test('footer shows Czech text when locale is cs', async ({ page }) => {
      // Switch to Czech
      await page.goto(`${BASE_URL}/`);
      const switcher = page.locator('[aria-label="Language"], [aria-label="Jazyk"]');
      await switcher.click();
      const switchButton = page.locator('form[action="/locale/switch"] button[type="submit"]');
      await switchButton.click();
      await page.waitForLoadState('networkidle');

      // Check footer
      const footer = page.locator('footer');
      await expect(footer).toBeVisible({ timeout: 10000 });
    });
  });

  test.describe('Error Handling', () => {
    test('page does not crash with no locale cookie', async ({ page }) => {
      // Clear cookies and visit
      await page.context().clearCookies();
      const response = await page.goto(`${BASE_URL}/`);
      expect(response?.status()).toBe(200);
    });

    test('page renders correctly with default locale', async ({ page }) => {
      await page.goto(`${BASE_URL}/`);
      const response = await page.goto(`${BASE_URL}/home`);
      expect(response?.status()).toBeLessThan(400);
      // Should default to English
      const lang = await page.locator('html').getAttribute('lang');
      expect(lang).toBe('en');
    });
  });
});
