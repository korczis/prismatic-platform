import { test, expect } from '@playwright/test';

/**
 * Regression guard for /cases/ copyLink() runtime TypeError.
 *
 * Background (2026-05-05): Alpine.js method `copyLink(c)` in cases/list.html
 * (line 653) called `absCaseUrl(c)` without the required `this.` prefix.
 * Inside an Alpine method body, methods on the same x-data object must be
 * accessed via `this.`. Without it, JavaScript looks up `absCaseUrl` in the
 * global scope, doesn't find it, throws ReferenceError, and the clipboard
 * write never happens.
 *
 * User impact: clicking the "Copy link" button on any DD case card silently
 * failed — no clipboard write, no error toast, no copied confirmation badge.
 *
 * Fix: changed `absCaseUrl(c)` → `this.absCaseUrl(c)`.
 *
 * Test verifies: clicking the copy button on a case card does NOT log a
 * ReferenceError to console.
 */

const ROUTE = '/cases/';

test.describe('Cases — copyLink runtime correctness', () => {
  test('clicking case card copy button does not throw ReferenceError', async ({ page, context }) => {
    // Grant clipboard permissions so writeText doesn't fail
    await context.grantPermissions(['clipboard-write', 'clipboard-read']);

    const consoleErrors: string[] = [];
    page.on('console', (msg) => {
      if (msg.type() === 'error') consoleErrors.push(msg.text());
    });
    page.on('pageerror', (err) => consoleErrors.push(`pageerror: ${err.message}`));

    const response = await page.goto(ROUTE);
    if (response?.status() === 404) {
      test.skip(true, `${ROUTE} not built (404) — partial build`);
    }
    await page.waitForLoadState('domcontentloaded');

    // Wait for Alpine to hydrate and case cards to render
    await page.waitForFunction(
      () => document.querySelectorAll('[data-case-slug], [x-data] button:has-text("Copy")').length > 0,
      { timeout: 5000 }
    );

    const copyBtn = page.locator('button:has-text("Copy")').first();
    const count = await copyBtn.count();
    if (count === 0) {
      test.skip(true, 'No "Copy" button found on cases page — perhaps no cases yet');
    }

    // Click — must NOT throw
    await copyBtn.click();
    await page.waitForTimeout(500);

    const referenceErrors = consoleErrors.filter(
      (e) => e.includes('absCaseUrl is not defined') || e.includes('ReferenceError')
    );
    expect(
      referenceErrors,
      `copyLink should not throw ReferenceError. Got: ${referenceErrors.join('; ')}`
    ).toEqual([]);
  });
});
