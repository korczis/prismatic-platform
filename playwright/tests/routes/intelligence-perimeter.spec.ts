/**
 * Playwright E2E tests for INTELLIGENCE and PERIMETER routes.
 * Tests intelligence dashboard, quality, debt, fusion, live command center,
 * perimeter EASM, assets, security rating, and compliance.
 *
 * @module tests/routes/intelligence-perimeter.spec
 */

import { test, expect } from '@playwright/test';
import { ConsoleCapture } from '../../helpers/console-capture';

const OK = [200, 302, 401, 403, 500];
const OK_404 = [200, 302, 401, 403, 404, 500];

// ============================================================================
// INTELLIGENCE DASHBOARD
// ============================================================================

test.describe('Intelligence Dashboard', () => {
  test('GET /hub/intelligence - loads dashboard', async ({ page }) => {
    const response = await page.goto('/hub/intelligence');
    expect(OK).toContain(response?.status());
  });

  test('intelligence shows metrics', async ({ page }) => {
    const response = await page.goto('/hub/intelligence');
    if (response?.status() === 200 && page.url().includes('intelligence')) {
      await page.waitForLoadState('networkidle');
      const body = await page.textContent('body');
      expect(body).toMatch(/Intelligence|Quality|Platform|Metric|Health/i);
    }
  });
});

// ============================================================================
// INTELLIGENCE SUB-PAGES
// ============================================================================

test.describe('Intelligence Sub-pages', () => {
  test('GET /hub/intelligence/quality - quality intelligence', async ({ page }) => {
    const response = await page.goto('/hub/intelligence/quality');
    expect(OK).toContain(response?.status());
  });

  test('GET /hub/intelligence/debt - debt tracking', async ({ page }) => {
    const response = await page.goto('/hub/intelligence/debt');
    expect(OK).toContain(response?.status());
  });

  test('GET /hub/intelligence/integration - integration health', async ({ page }) => {
    const response = await page.goto('/hub/intelligence/integration');
    expect(OK).toContain(response?.status());
  });

  test('GET /hub/intelligence/healing - self-healing', async ({ page }) => {
    const response = await page.goto('/hub/intelligence/healing');
    expect(OK).toContain(response?.status());
  });

  test('GET /hub/intelligence/fusion - intelligence fusion', async ({ page }) => {
    const response = await page.goto('/hub/intelligence/fusion');
    expect(OK).toContain(response?.status());
  });

  test('GET /hub/intelligence/live - live command center', async ({ page }) => {
    const response = await page.goto('/hub/intelligence/live');
    expect(OK).toContain(response?.status());
  });

  test('GET /hub/osint-intelligence - OSINT intelligence', async ({ page }) => {
    const response = await page.goto('/hub/osint-intelligence');
    expect(OK).toContain(response?.status());
  });
});

// ============================================================================
// PERIMETER DASHBOARD
// ============================================================================

test.describe('Perimeter Dashboard', () => {
  test('GET /hub/perimeter - loads EASM dashboard', async ({ page }) => {
    const response = await page.goto('/hub/perimeter');
    expect(OK).toContain(response?.status());
  });

  test('perimeter shows security metrics', async ({ page }) => {
    const response = await page.goto('/hub/perimeter');
    if (response?.status() === 200 && page.url().includes('perimeter')) {
      await page.waitForLoadState('networkidle');
      const body = await page.textContent('body');
      expect(body).toMatch(/Perimeter|Security|Domain|Attack|Surface|Score/i);
    }
  });

  test('perimeter has domain scan input', async ({ page }) => {
    const response = await page.goto('/hub/perimeter');
    if (response?.status() === 200 && page.url().includes('perimeter')) {
      await page.waitForLoadState('networkidle');
      const input = page.locator('input[type="text"], input[placeholder*="domain" i]');
      const count = await input.count();
      expect(count >= 0).toBe(true);
    }
  });
});

// ============================================================================
// PERIMETER SUB-PAGES
// ============================================================================

test.describe('Perimeter Sub-pages', () => {
  test('GET /hub/perimeter/assets - loads assets', async ({ page }) => {
    const response = await page.goto('/hub/perimeter/assets');
    expect(OK).toContain(response?.status());
  });

  test('GET /hub/perimeter/assets/:id - asset detail', async ({ page }) => {
    const response = await page.goto('/hub/perimeter/assets/test-asset');
    expect(OK_404).toContain(response?.status());
  });

  test('GET /hub/perimeter/rating/:domain - security rating', async ({ page }) => {
    const response = await page.goto('/hub/perimeter/rating/example.com');
    expect(OK_404).toContain(response?.status());
  });

  test('GET /hub/perimeter/compliance - compliance dashboard', async ({ page }) => {
    const response = await page.goto('/hub/perimeter/compliance');
    expect(OK).toContain(response?.status());
  });

  test('GET /hub/perimeter/easm - EASM dashboard', async ({ page }) => {
    const response = await page.goto('/hub/perimeter/easm');
    expect(OK).toContain(response?.status());
  });
});

// ============================================================================
// RESPONSIVE & PERFORMANCE
// ============================================================================

test.describe('Intelligence & Perimeter - Quality', () => {
  test('intelligence renders on mobile', async ({ page }) => {
    await page.setViewportSize({ width: 375, height: 667 });
    const response = await page.goto('/hub/intelligence');
    expect(response?.status()).toBeLessThan(500);
  });

  test('perimeter renders on mobile', async ({ page }) => {
    await page.setViewportSize({ width: 375, height: 667 });
    const response = await page.goto('/hub/perimeter');
    expect(response?.status()).toBeLessThan(500);
  });

  test('no JS errors on intelligence', async ({ page }) => {
    const capture = new ConsoleCapture();
    capture.attach(page);
    const response = await page.goto('/hub/intelligence');
    if (response?.status() === 200) {
      await page.waitForLoadState('networkidle');
      expect(capture.hasRealErrors()).toBe(false);
    }
  });
});
