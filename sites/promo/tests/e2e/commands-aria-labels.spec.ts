import { test, expect } from '@playwright/test';

/**
 * Regression guard for /commands/ button accessibility.
 *
 * Background (2026-05-04): WCAG 2.1 SC 4.1.2 (Name, Role, Value) audit
 * found that the view-toggle buttons (cards/table view) on /commands/
 * had only SVG icons with `aria-hidden="true"` and no other accessible
 * name. Screen readers announced them as "button" with no context. This
 * is a P1 violation since the buttons are functional UI.
 *
 * Fix added:
 *  - `aria-label="Card view"` and `aria-label="Table view"` on the two
 *    icon-only toggle buttons inside `.flex[role="group"]`
 *  - `:aria-pressed` reflecting the active viewMode (toggle state)
 *  - `role="group"` + `aria-label="View mode"` on the container
 *  - `:aria-expanded` + `aria-controls` on the chart-panel collapsible
 *
 * These tests verify the accessible names exist and aria-pressed reflects
 * Alpine.js viewMode state correctly after click.
 */

const ROUTE = '/commands/';

test.describe('Commands list — button accessibility', () => {
  test('view-toggle buttons have accessible names + role=group', async ({ page }) => {
    const response = await page.goto(ROUTE);
    if (response?.status() === 404) {
      test.skip(true, `${ROUTE} not built (404) — partial build`);
    }
    await page.waitForLoadState('domcontentloaded');

    // The view-toggle group exists with proper role + label
    const group = page.locator('[role="group"][aria-label="View mode"]');
    await expect(group).toBeVisible();

    // Both buttons are reachable by accessible name
    const cardBtn = group.locator('button[aria-label="Card view"]');
    const tableBtn = group.locator('button[aria-label="Table view"]');
    await expect(cardBtn).toBeVisible();
    await expect(tableBtn).toBeVisible();
  });

  test('aria-pressed reflects viewMode state', async ({ page }) => {
    const response = await page.goto(ROUTE);
    if (response?.status() === 404) {
      test.skip(true, `${ROUTE} not built (404) — partial build`);
    }
    await page.waitForLoadState('domcontentloaded');
    // Wait for Alpine.js hydration (x-data evaluation)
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

    // Default state: cards is pressed (matches default viewMode)
    await expect(cardBtn).toHaveAttribute('aria-pressed', 'true');
    await expect(tableBtn).toHaveAttribute('aria-pressed', 'false');

    // Click table — pressed state inverts
    await tableBtn.click();
    await expect(tableBtn).toHaveAttribute('aria-pressed', 'true');
    await expect(cardBtn).toHaveAttribute('aria-pressed', 'false');
  });

  test('chart panel button has aria-expanded + aria-controls', async ({ page }) => {
    const response = await page.goto(ROUTE);
    if (response?.status() === 404) {
      test.skip(true, `${ROUTE} not built (404) — partial build`);
    }
    await page.waitForLoadState('domcontentloaded');
    await page.waitForFunction(
      () => {
        const btn = document.querySelector(
          'button[aria-controls="cmd-charts-panel"]'
        ) as HTMLButtonElement | null;
        return btn?.getAttribute('aria-expanded') !== null;
      },
      { timeout: 5000 }
    );

    const chartBtn = page.locator('button[aria-controls="cmd-charts-panel"]');
    await expect(chartBtn).toBeVisible();
    // Default: collapsed
    await expect(chartBtn).toHaveAttribute('aria-expanded', 'false');

    // Click — expanded state announces correctly
    await chartBtn.click();
    await expect(chartBtn).toHaveAttribute('aria-expanded', 'true');

    // The controlled panel exists with the matching id
    const panel = page.locator('#cmd-charts-panel');
    await expect(panel).toBeVisible();
  });
});
