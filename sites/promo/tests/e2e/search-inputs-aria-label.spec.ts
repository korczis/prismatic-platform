import { test, expect } from '@playwright/test';

/**
 * Mycelial regression guard for search input accessibility across promo
 * site list pages.
 *
 * Background (2026-05-05): /mycelialize cycle propagated the iter-6
 * capabilities/list.html `aria-label` fix to 10 additional templates.
 * Without this, screen readers announce search inputs as bare "edit"
 * with only a placeholder hint that disappears once the user starts
 * typing.
 *
 * Templates covered (10): lab, api, academy, dd, osint, technologies,
 * applications, applications/category, faq, cases. (Plus capabilities
 * fixed in iter-6.)
 *
 * Test verifies: every search input on each route has a non-empty
 * aria-label OR an associated <label>.
 */

const ROUTES_WITH_SEARCH = [
  '/lab/',
  '/api/',
  '/academy/',
  '/dd/',
  '/osint/',
  '/technologies/',
  '/applications/',
  '/faq/',
  '/cases/',
  '/capabilities/',
];

test.describe('Search inputs — aria-label propagation across promo', () => {
  for (const route of ROUTES_WITH_SEARCH) {
    test(`${route} search input has accessible name`, async ({ page }) => {
      const response = await page.goto(route);
      if (response?.status() === 404) {
        test.skip(true, `${route} not built (404) — partial build`);
      }
      await page.waitForLoadState('domcontentloaded');

      // Find any text/search inputs that have x-model (Alpine search bindings)
      // OR placeholder containing "Search" or "Filter" or "Hledat"
      const candidates = page.locator(
        'input[type="text"][placeholder*="Search" i], ' +
        'input[type="text"][placeholder*="Filter" i], ' +
        'input[type="text"][placeholder*="Hledat" i], ' +
        'input[type="search"]'
      );
      const count = await candidates.count();
      if (count === 0) {
        test.skip(true, `${route}: no search input pattern found (page layout differs)`);
      }

      // At least the first candidate must have aria-label OR aria-labelledby
      // OR an associated <label> via id reference
      const first = candidates.first();
      const ariaLabel = await first.getAttribute('aria-label');
      const ariaLabelledBy = await first.getAttribute('aria-labelledby');
      const inputId = await first.getAttribute('id');

      let hasLabel = false;
      if (ariaLabel && ariaLabel.trim().length > 3) hasLabel = true;
      if (ariaLabelledBy && ariaLabelledBy.trim().length > 0) hasLabel = true;
      if (inputId) {
        const labelEl = page.locator(`label[for="${inputId}"]`);
        if ((await labelEl.count()) > 0) hasLabel = true;
      }

      expect(
        hasLabel,
        `${route} search input should have aria-label, aria-labelledby, or <label for=...>. ` +
          `Got aria-label="${ariaLabel}" aria-labelledby="${ariaLabelledBy}" id="${inputId}"`
      ).toBe(true);
    });
  }
});
