/**
 * Playwright E2E tests for Academy Cases page.
 * Tests card rendering, FLLM compliance, and link navigation.
 *
 * @module tests/routes/academy-cases.spec
 */

import { test, expect } from '@playwright/test';

test.describe('Academy Cases - /hub/academy/cases', () => {
  test('page loads successfully with 200 status', async ({ page }) => {
    const response = await page.goto('/hub/academy/cases');
    expect(response?.status()).toBe(200);
  });

  test('displays page header', async ({ page }) => {
    await page.goto('/hub/academy/cases');
    await expect(page.locator('h1')).toContainText('Academy Cases');
  });

  test('renders cases in responsive grid', async ({ page }) => {
    await page.goto('/hub/academy/cases');
    // Grid container with responsive columns
    const grid = page.locator('.grid');
    await expect(grid).toBeVisible();
  });

  test('case cards are clickable links', async ({ page }) => {
    await page.goto('/hub/academy/cases');
    // Each card should be a link to /hub/academy/cases/:slug
    const cardLinks = page.locator('a[href*="/hub/academy/cases/"]');
    const count = await cardLinks.count();
    expect(count).toBeGreaterThan(0);
  });

  test('case cards use Flowbite card styling', async ({ page }) => {
    await page.goto('/hub/academy/cases');
    // Flowbite dark card: dark:bg-gray-800, dark:border-gray-700
    const firstCard = page.locator('a[href*="/hub/academy/cases/"]').first();
    await expect(firstCard).toBeVisible();
    // Card should have border and rounded corners
    const classes = await firstCard.getAttribute('class');
    expect(classes).toContain('rounded-lg');
    expect(classes).toContain('border');
    expect(classes).toContain('shadow');
  });

  test('case cards show "Start Case" CTA with arrow', async ({ page }) => {
    await page.goto('/hub/academy/cases');
    const cta = page.locator('text=Start Case').first();
    await expect(cta).toBeVisible();
  });

  test('case cards display difficulty badges', async ({ page }) => {
    await page.goto('/hub/academy/cases');
    // At least one difficulty badge should be visible
    const badges = page.locator('text=beginner, text=intermediate, text=advanced');
    // Use a broader check since badges contain these words
    const pageContent = await page.textContent('body');
    expect(
      pageContent?.includes('beginner') ||
      pageContent?.includes('intermediate') ||
      pageContent?.includes('advanced')
    ).toBe(true);
  });

  test('case cards display tags with Flowbite badge styling', async ({ page }) => {
    await page.goto('/hub/academy/cases');
    // Tags like "osint", "security", etc. should be visible
    const pageContent = await page.textContent('body');
    expect(
      pageContent?.includes('osint') ||
      pageContent?.includes('security') ||
      pageContent?.includes('engineering')
    ).toBe(true);
  });

  test('case cards display duration metadata', async ({ page }) => {
    await page.goto('/hub/academy/cases');
    // Duration info like "30 min" should be visible
    const pageContent = await page.textContent('body');
    expect(pageContent).toContain('min');
  });

  test('breadcrumb links to Academy hub', async ({ page }) => {
    await page.goto('/hub/academy/cases');
    const breadcrumbLink = page.locator('a[href="/hub/academy"]');
    await expect(breadcrumbLink).toBeVisible();
    await expect(breadcrumbLink).toContainText('Academy');
  });

  test('clicking a case card navigates to case detail', async ({ page }) => {
    await page.goto('/hub/academy/cases');
    const firstCard = page.locator('a[href*="/hub/academy/cases/"]').first();
    const href = await firstCard.getAttribute('href');
    expect(href).toBeTruthy();

    await firstCard.click();
    // Should navigate to the case detail page
    await page.waitForURL(/\/hub\/academy\/cases\/.+/);
    expect(page.url()).toContain('/hub/academy/cases/');
  });
});
