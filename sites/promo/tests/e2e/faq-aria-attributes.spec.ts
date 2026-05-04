import { test, expect } from '@playwright/test';

/**
 * Regression guard for /faq/ button accessibility.
 *
 * Background (2026-05-05): WCAG audit of FAQ list page found:
 * 1. Search clear button (X icon) had only SVG inside, no aria-label —
 *    icon-only button announced as bare "button" by screen readers.
 * 2. FAQ accordion question buttons lacked aria-expanded and aria-controls,
 *    so AT users couldn't perceive open/close state nor discover which
 *    panel each button controls.
 *
 * Fix added:
 * - aria-label="Clear search" on the X icon button (lines ~62-70)
 * - :aria-expanded reflecting Alpine openItem state on each accordion
 *   button + :aria-controls referencing matching answer div id
 * - Matching :id on the answer div: 'q-' + item.id + '-answer'
 *
 * Test verifies attributes exist with correct values and toggle on click.
 */

const ROUTE = '/faq/';

test.describe('FAQ — search + accordion accessibility', () => {
  test('search clear button has aria-label="Clear search"', async ({ page }) => {
    const response = await page.goto(ROUTE);
    if (response?.status() === 404) {
      test.skip(true, `${ROUTE} not built (404) — partial build`);
    }
    await page.waitForLoadState('domcontentloaded');

    const searchInput = page.locator('input[type="text"], input[type="search"]').first();
    await searchInput.fill('test query');

    const clearBtn = page.locator('button[aria-label="Clear search"]');
    await expect(clearBtn).toBeVisible();
  });

  test('accordion question buttons have aria-expanded + aria-controls', async ({ page }) => {
    const response = await page.goto(ROUTE);
    if (response?.status() === 404) {
      test.skip(true, `${ROUTE} not built (404) — partial build`);
    }
    await page.waitForLoadState('domcontentloaded');

    // Wait for Alpine to populate question list (filteredItems > 0)
    await page.waitForFunction(
      () => {
        const buttons = document.querySelectorAll('button[aria-expanded]');
        return buttons.length > 0;
      },
      { timeout: 5000 }
    );

    const accordionBtns = page.locator('button[aria-expanded][aria-controls]');
    const count = await accordionBtns.count();
    expect(count, 'At least one accordion button should have aria-expanded').toBeGreaterThan(0);

    // First accordion is collapsed by default
    const first = accordionBtns.first();
    await expect(first).toHaveAttribute('aria-expanded', 'false');

    // aria-controls references an existing element id
    const controlsId = await first.getAttribute('aria-controls');
    expect(controlsId).toBeTruthy();
    const controlled = page.locator(`#${controlsId}`);
    expect(await controlled.count(), `aria-controls="${controlsId}" should reference a real element`).toBe(1);

    // Click — aria-expanded toggles to true
    await first.click();
    await expect(first).toHaveAttribute('aria-expanded', 'true');
  });
});
