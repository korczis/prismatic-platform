/**
 * Playwright E2E tests for PUBLIC LANDING routes.
 * Tests landing pages, developer portal, glossary, labs, SDK, and CER pages.
 *
 * @module tests/routes/landing.spec
 */

import { test, expect } from '@playwright/test';
import { publicLandingRoutes } from '../../fixtures/routes';

test.describe('Public Landing Routes - Dynamic', () => {
  for (const route of publicLandingRoutes) {
    if (route.path.includes(':')) continue;

    test(`${route.method} ${route.path} - ${route.description}`, async ({ page }) => {
      const response = await page.goto(route.path);
      const acceptable = [...route.expectedStatus, 302];
      expect(acceptable).toContain(response?.status());
    });
  }
});

test.describe('Public Landing Routes - Key Pages', () => {
  test('home page renders content', async ({ page }) => {
    const response = await page.goto('/home');
    expect([200, 302].includes(response?.status() || 0)).toBe(true);
    if (response?.status() === 200) {
      await expect(page.locator('body')).not.toBeEmpty();
    }
  });

  test('developers page is accessible', async ({ page }) => {
    const response = await page.goto('/developers');
    expect([200, 302].includes(response?.status() || 0)).toBe(true);
    if (response?.status() === 200) {
      await expect(page.locator('body')).not.toBeEmpty();
    }
  });

  test('glossary page loads terms', async ({ page }) => {
    const response = await page.goto('/glossary');
    expect([200, 302].includes(response?.status() || 0)).toBe(true);
    if (response?.status() === 200) {
      const content = await page.textContent('body');
      expect(content?.length).toBeGreaterThan(100);
    }
  });

  test('SDK page is accessible', async ({ page }) => {
    const response = await page.goto('/sdk');
    expect([200, 302].includes(response?.status() || 0)).toBe(true);
  });

  test('labs index page loads', async ({ page }) => {
    const response = await page.goto('/labs');
    expect([200, 302].includes(response?.status() || 0)).toBe(true);
    if (response?.status() === 200) {
      await expect(page.locator('body')).not.toBeEmpty();
    }
  });

  test('labs experiments catalog loads', async ({ page }) => {
    const response = await page.goto('/labs/experiments');
    expect([200, 302].includes(response?.status() || 0)).toBe(true);
  });

  test('CER dashboard is accessible', async ({ page }) => {
    const response = await page.goto('/cer');
    expect([200, 302].includes(response?.status() || 0)).toBe(true);
  });

  test('investigate golden path is accessible', async ({ page }) => {
    const response = await page.goto('/investigate');
    expect([200, 302].includes(response?.status() || 0)).toBe(true);
  });

  test('commands browser loads', async ({ page }) => {
    const response = await page.goto('/commands');
    expect([200, 302].includes(response?.status() || 0)).toBe(true);
  });

  test('UI components page is accessible', async ({ page }) => {
    const response = await page.goto('/ui-components');
    expect([200, 302].includes(response?.status() || 0)).toBe(true);
  });

  test('OSINT demo page is accessible', async ({ page }) => {
    const response = await page.goto('/osint/demo');
    expect([200, 302].includes(response?.status() || 0)).toBe(true);
  });

  test('OSINT public email page is accessible', async ({ page }) => {
    const response = await page.goto('/osint/public/email');
    expect([200, 302].includes(response?.status() || 0)).toBe(true);
  });
});
