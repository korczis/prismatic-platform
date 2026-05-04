import { test, expect } from '@playwright/test';

/**
 * Regression guard for sidebar macro a11y improvements.
 *
 * Background (2026-05-05): templates/macros/sidebar.html is imported by
 * 48 pages (capabilities, agents, glossary, commands, kompendium, etc.)
 * and rendered the sidebar on each. Two a11y gaps:
 *
 * 1. Decorative `<img>` icons (non-SVG variant) had only `alt=""`.
 *    Empty alt is technically WCAG-compliant for decorative images, but
 *    adding `aria-hidden="true"` makes the decorative intent explicit
 *    and helps screen-reader implementations that don't fully respect
 *    empty alt (older NVDA, JAWS bugs).
 * 2. The collapsible_card macro's toggle button used
 *    `@click="expanded = !expanded"` without aria-expanded.
 *
 * Fix:
 *  - aria-hidden="true" on both decorative img variants (lines 10, 54)
 *  - :aria-expanded="expanded.toString()" on toggle buttons (lines 50, 111)
 *
 * Affects: any page importing the macro. Test asserts on a representative
 * page that uses the sidebar; if the page is built and contains the
 * macro output, the attributes must be present.
 */

const ROUTES_USING_SIDEBAR = ['/agents/', '/capabilities/', '/commands/'];

test.describe('Sidebar macro — a11y attributes propagate to pages', () => {
  for (const route of ROUTES_USING_SIDEBAR) {
    test(`${route} — sidebar collapsible buttons have aria-expanded`, async ({ page }) => {
      const response = await page.goto(route);
      if (response?.status() === 404) {
        test.skip(true, `${route} not built (404)`);
      }
      await page.waitForLoadState('domcontentloaded');

      // Wait for Alpine x-cloak unblock
      await page.waitForFunction(
        () => document.querySelectorAll('button[aria-expanded]').length > 0,
        { timeout: 5000 }
      ).catch(() => {});

      const accordionBtns = page.locator('button[aria-expanded]');
      const count = await accordionBtns.count();
      expect(count, `${route} should have at least 1 button with aria-expanded`).toBeGreaterThan(0);
    });
  }

  test('sidebar decorative img icons (when present) have aria-hidden', async ({ page }) => {
    // Use a page known to render non-SVG sidebar icons
    const response = await page.goto('/agents/');
    if (response?.status() === 404) {
      test.skip(true, '/agents/ not built (404)');
    }
    await page.waitForLoadState('domcontentloaded');

    const allSidebarImgs = page.locator('aside img, .lg\\:block img');
    const imgCount = await allSidebarImgs.count();
    if (imgCount === 0) {
      test.skip(true, 'No sidebar imgs rendered (all icons may be SVG variant)');
    }

    // Any img with empty alt MUST have aria-hidden="true"
    for (let i = 0; i < imgCount; i++) {
      const img = allSidebarImgs.nth(i);
      const alt = await img.getAttribute('alt');
      const ariaHidden = await img.getAttribute('aria-hidden');
      if (alt === '') {
        expect(
          ariaHidden,
          `Sidebar img ${i} has empty alt — must have aria-hidden="true" for decorative intent`
        ).toBe('true');
      }
    }
  });
});
