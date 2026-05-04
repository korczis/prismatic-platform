import { test, expect } from '@playwright/test';

/**
 * Regression guard for /agents/ button accessibility — applies the same
 * patterns as commands (iter-1) and FAQ (iter-4) to /agents/ list page.
 *
 * Background (2026-05-05): /agents/ has:
 *  - View-toggle (cards/table) with icon-only buttons missing aria-label
 *  - 3 sidebar accordion buttons (Domain Categories, Agent Statistics,
 *    Quick Navigation) using `@click="expanded = !expanded"` without
 *    aria-expanded
 *
 * Fix:
 *  - aria-label="Card view" / "Table view" + :aria-pressed on toggles
 *  - role="group" + aria-label on toggle wrapper
 *  - :aria-expanded on all 3 sidebar accordion buttons
 */

const ROUTE = '/agents/';

test.describe('Agents — view-toggle + accordion accessibility', () => {
  test('view-toggle group with role + aria-label', async ({ page }) => {
    const response = await page.goto(ROUTE);
    if (response?.status() === 404) {
      test.skip(true, `${ROUTE} not built (404)`);
    }
    await page.waitForLoadState('domcontentloaded');

    const group = page.locator('[role="group"][aria-label="View mode"]');
    await expect(group).toBeVisible();

    const cardBtn = group.locator('button[aria-label="Card view"]');
    const tableBtn = group.locator('button[aria-label="Table view"]');
    await expect(cardBtn).toBeVisible();
    await expect(tableBtn).toBeVisible();
  });

  test('view-toggle aria-pressed inverts on click', async ({ page }) => {
    const response = await page.goto(ROUTE);
    if (response?.status() === 404) {
      test.skip(true, `${ROUTE} not built (404)`);
    }
    await page.waitForLoadState('domcontentloaded');
    await page.waitForFunction(
      () => {
        const btn = document.querySelector(
          '[role="group"][aria-label="View mode"] button[aria-label="Card view"]'
        ) as HTMLButtonElement | null;
        return btn?.getAttribute('aria-pressed') !== null;
      },
      { timeout: 5000 }
    );

    const cardBtn = page.locator('[role="group"][aria-label="View mode"] button[aria-label="Card view"]');
    const tableBtn = page.locator('[role="group"][aria-label="View mode"] button[aria-label="Table view"]');

    const cardBefore = await cardBtn.getAttribute('aria-pressed');
    await tableBtn.click();
    const cardAfter = await cardBtn.getAttribute('aria-pressed');
    const tableAfter = await tableBtn.getAttribute('aria-pressed');
    expect(cardAfter).not.toBe(cardBefore);
    expect(tableAfter).toBe('true');
  });

  test('all 3 sidebar accordion buttons have aria-expanded', async ({ page }) => {
    const response = await page.goto(ROUTE);
    if (response?.status() === 404) {
      test.skip(true, `${ROUTE} not built (404)`);
    }
    await page.waitForLoadState('domcontentloaded');
    await page.waitForFunction(
      () => document.querySelectorAll('button[aria-expanded]').length >= 3,
      { timeout: 5000 }
    ).catch(() => {});

    // Note: view-toggle buttons use aria-pressed, NOT aria-expanded —
    // accordion buttons specifically use aria-expanded.
    const accordions = page.locator('button[aria-expanded]');
    const count = await accordions.count();
    expect(count, 'Agents sidebar should have at least 3 accordion buttons').toBeGreaterThanOrEqual(3);

    for (let i = 0; i < Math.min(3, count); i++) {
      const value = await accordions.nth(i).getAttribute('aria-expanded');
      expect(['true', 'false']).toContain(value);
    }
  });
});
