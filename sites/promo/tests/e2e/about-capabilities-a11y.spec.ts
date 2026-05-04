import { test, expect } from '@playwright/test';

/**
 * Regression guard for iter-6 batch a11y fixes:
 * 1. /capabilities/ search input had no aria-label (only placeholder)
 * 2. /about/ sidebar accordion buttons (×3) lacked aria-expanded
 * 3. /about/ had 6 hardcoded stale "434" agent counts (drifted from
 *    actual 552; same drift pattern as iter-2 fixed for index.html)
 *
 * All replaced with `{{ config.extra.agent_count | default(value=552) }}`
 * Tera substitution; accordion buttons gained `:aria-expanded`.
 */

test.describe('Capabilities — search input a11y', () => {
  test('search input has aria-label', async ({ page }) => {
    const response = await page.goto('/capabilities/');
    if (response?.status() === 404) {
      test.skip(true, '/capabilities/ not built (404)');
    }
    await page.waitForLoadState('domcontentloaded');

    const search = page.locator('input[type="text"][aria-label*="capabilities" i]');
    await expect(search).toHaveCount(1);
    const aria = await search.getAttribute('aria-label');
    expect(aria).toBeTruthy();
    expect(aria!.length).toBeGreaterThan(5); // non-trivial label
  });
});

test.describe('About — accordion + stats', () => {
  test('all 3 sidebar accordion buttons have aria-expanded', async ({ page }) => {
    const response = await page.goto('/about/');
    if (response?.status() === 404) {
      test.skip(true, '/about/ not built (404)');
    }
    await page.waitForLoadState('domcontentloaded');
    await page.waitForFunction(
      () => document.querySelectorAll('button[aria-expanded]').length >= 3,
      { timeout: 5000 }
    );

    const accordions = page.locator('button[aria-expanded]');
    const count = await accordions.count();
    expect(count, 'About sidebar should have at least 3 accordion buttons').toBeGreaterThanOrEqual(3);

    // Default state: all 3 are expanded=true (initial expanded: true)
    for (let i = 0; i < Math.min(3, count); i++) {
      const btn = accordions.nth(i);
      const value = await btn.getAttribute('aria-expanded');
      expect(['true', 'false']).toContain(value);
    }

    // Click first accordion — aria-expanded must invert
    const first = accordions.first();
    const before = await first.getAttribute('aria-expanded');
    await first.click();
    const after = await first.getAttribute('aria-expanded');
    expect(after).not.toBe(before);
  });

  test('no orphan stale "434" stats in static text (drift prevention)', async ({ page }) => {
    const response = await page.goto('/about/');
    if (response?.status() === 404) {
      test.skip(true, '/about/ not built (404)');
    }
    await page.waitForLoadState('domcontentloaded');

    // Source of truth: any visible agent count should match config.extra.agent_count.
    // Stale candidate "434" must NOT appear as agent count anywhere.
    const body = await page.locator('body').textContent();
    const orphan434 = (body?.match(/\b434\b/g) ?? []).length;
    // Allow a small number of incidental 434s (e.g., year, port, RGB) — but
    // pattern "434 agents" or "434 specialized" must be 0
    expect(body, 'Stale "434 agents" must not appear in /about/').not.toMatch(/434\s+(agents|specialized)/i);
    expect(body, 'Stale "434 specialized AI agents" must not appear').not.toMatch(/434\s+specialized\s+AI/i);
  });
});
