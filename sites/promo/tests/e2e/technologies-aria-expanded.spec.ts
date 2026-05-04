import { test, expect } from '@playwright/test';

/**
 * Regression guard for /technologies/ sidebar accordion buttons missing
 * aria-expanded.
 *
 * Background (2026-05-05): The right-sidebar of /technologies/ has 3
 * collapsible cards (Section Topics, plus 2 more) using
 * `@click="expanded = !expanded"` with no aria-expanded. AT users couldn't
 * perceive open/close state.
 *
 * Fix: added `:aria-expanded="expanded.toString()"` to all 3 buttons
 * (lines 387, 416, 453 in templates/technologies/list.html).
 */

const ROUTE = '/technologies/';

test.describe('Technologies — sidebar accordion accessibility', () => {
  test('all 3 sidebar accordion buttons have aria-expanded', async ({ page }) => {
    const response = await page.goto(ROUTE);
    if (response?.status() === 404) {
      test.skip(true, `${ROUTE} not built (404)`);
    }
    await page.waitForLoadState('domcontentloaded');
    await page.waitForFunction(
      () => document.querySelectorAll('aside button[aria-expanded], .lg\\:block button[aria-expanded]').length >= 3,
      { timeout: 5000 }
    ).catch(() => {});

    const accordions = page.locator('button[aria-expanded]');
    const count = await accordions.count();
    expect(count, 'Technologies sidebar should have at least 3 accordion buttons').toBeGreaterThanOrEqual(3);

    // Each is a valid boolean string
    for (let i = 0; i < Math.min(3, count); i++) {
      const value = await accordions.nth(i).getAttribute('aria-expanded');
      expect(['true', 'false'], `accordion ${i} aria-expanded must be true or false, got: ${value}`).toContain(value);
    }
  });

  test('clicking accordion toggles aria-expanded', async ({ page }) => {
    const response = await page.goto(ROUTE);
    if (response?.status() === 404) {
      test.skip(true, `${ROUTE} not built (404)`);
    }
    await page.waitForLoadState('domcontentloaded');
    await page.waitForTimeout(500); // Alpine hydration

    const first = page.locator('button[aria-expanded]').first();
    if ((await first.count()) === 0) {
      test.skip(true, 'No accordion button rendered');
    }

    const before = await first.getAttribute('aria-expanded');
    await first.click();
    const after = await first.getAttribute('aria-expanded');
    expect(after, 'aria-expanded should invert on click').not.toBe(before);
  });
});
