/**
 * Playwright E2E tests for Academy case-specific links.
 * Dynamically discovers ALL case slugs from the cases listing page
 * and verifies each case detail page loads without 500 errors.
 *
 * Regression test for BadMapError in StructuredData.breadcrumbs/1
 * that caused all case detail pages to crash with 500.
 *
 * @module tests/routes/academy-case-links.spec
 */

import { test, expect } from '@playwright/test';

test.describe('Academy Case Detail Links - Dynamic Discovery', () => {
  let caseSlugs: string[] = [];

  test.beforeAll(async ({ browser }) => {
    const page = await browser.newPage();
    const response = await page.goto('/hub/academy/cases');

    if (response?.status() === 200) {
      // Discover all case links dynamically
      const links = await page.locator('a[href*="/hub/academy/cases/"]').all();
      for (const link of links) {
        const href = await link.getAttribute('href');
        if (href && href !== '/hub/academy/cases' && href !== '/hub/academy/cases/') {
          // Extract slug from /hub/academy/cases/:slug
          const slug = href.replace('/hub/academy/cases/', '').replace(/\/$/, '');
          if (slug && !slug.includes('/')) {
            caseSlugs.push(slug);
          }
        }
      }
      // Deduplicate
      caseSlugs = [...new Set(caseSlugs)];
      console.log(`Discovered ${caseSlugs.length} Academy case slugs`);
    }
    await page.close();
  });

  test('cases listing page loads with 200', async ({ page }) => {
    const response = await page.goto('/hub/academy/cases');
    expect(response?.status()).toBe(200);
  });

  test('discovers at least 5 case links', async () => {
    expect(caseSlugs.length).toBeGreaterThanOrEqual(5);
  });

  test('all discovered case detail pages return 200 (not 500)', async ({ page }) => {
    const failures: { slug: string; status: number }[] = [];

    for (const slug of caseSlugs) {
      const url = `/hub/academy/cases/${slug}`;
      const response = await page.goto(url, { waitUntil: 'domcontentloaded', timeout: 15000 });
      const status = response?.status() ?? 0;

      if (status !== 200) {
        failures.push({ slug, status });
      }
    }

    if (failures.length > 0) {
      const failureReport = failures
        .map(f => `  ${f.slug}: HTTP ${f.status}`)
        .join('\n');
      throw new Error(
        `${failures.length}/${caseSlugs.length} case pages failed:\n${failureReport}`
      );
    }
  });

  test('case detail pages contain case title', async ({ page }) => {
    // Test first 3 case detail pages for content
    const testSlugs = caseSlugs.slice(0, 3);

    for (const slug of testSlugs) {
      await page.goto(`/hub/academy/cases/${slug}`);
      // Should have a heading (h1 or h2) with text
      const heading = page.locator('h1, h2').first();
      await expect(heading).toBeVisible({ timeout: 5000 });
      const text = await heading.textContent();
      expect(text?.length).toBeGreaterThan(0);
    }
  });

  test('case detail pages have breadcrumb navigation', async ({ page }) => {
    if (caseSlugs.length === 0) return;

    await page.goto(`/hub/academy/cases/${caseSlugs[0]}`);
    // Breadcrumb should link back to Academy
    const academyLink = page.locator('a[href*="/hub/academy"]').first();
    await expect(academyLink).toBeVisible({ timeout: 5000 });
  });

  test('case detail pages do not show error banners', async ({ page }) => {
    const testSlugs = caseSlugs.slice(0, 3);

    for (const slug of testSlugs) {
      await page.goto(`/hub/academy/cases/${slug}`);
      const bodyText = await page.textContent('body');
      // Should not contain common error indicators
      expect(bodyText).not.toContain('Internal Server Error');
      expect(bodyText).not.toContain('BadMapError');
      expect(bodyText).not.toContain('FunctionClauseError');
    }
  });

  test('regression: breadcrumbs render without BadMapError', async ({ page }) => {
    // This is the specific regression test for the StructuredData.breadcrumbs/1 fix
    // The bug: breadcrumbs() received tuples {"Home","/"} but expected maps %{name:,url:}
    if (caseSlugs.length === 0) return;

    const slug = caseSlugs[0];
    const response = await page.goto(`/hub/academy/cases/${slug}`);
    expect(response?.status()).toBe(200);

    // Page should render successfully without crash
    const content = await page.textContent('body');
    expect(content?.length).toBeGreaterThan(100);
  });
});

test.describe('Academy Dashboard Case Links', () => {
  test('dashboard loads with 200', async ({ page }) => {
    const response = await page.goto('/hub/academy');
    expect(response?.status()).toBe(200);
  });

  test('dashboard contains case links', async ({ page }) => {
    await page.goto('/hub/academy');
    const caseLinks = page.locator('a[href*="/hub/academy/cases/"]');
    const count = await caseLinks.count();
    expect(count).toBeGreaterThan(0);
  });

  test('clicking first case link from dashboard navigates successfully', async ({ page }) => {
    await page.goto('/hub/academy');
    const firstCaseLink = page.locator('a[href*="/hub/academy/cases/"]').first();

    if (await firstCaseLink.isVisible()) {
      const href = await firstCaseLink.getAttribute('href');
      expect(href).toBeTruthy();

      await firstCaseLink.click();
      await page.waitForLoadState('domcontentloaded');

      // Should not be on an error page
      const status = page.url();
      expect(status).toContain('/hub/academy/cases/');
    }
  });
});
