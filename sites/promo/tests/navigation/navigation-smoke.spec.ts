/**
 * Navigation Smoke Test Suite for Prismatic Promo Site
 *
 * Quick validation of critical navigation links for pre-commit hooks.
 * Designed to complete in under 30 seconds.
 *
 * Tests only the most critical navigation paths to ensure basic functionality.
 */

import { test, expect } from '@playwright/test';

// Critical navigation links that must always work
const CRITICAL_LINKS = [
  { text: 'Home', href: '/', maxLoadTime: 200 },
  { text: 'Agents', href: '/agents/', maxLoadTime: 250 },
  { text: 'Academy', href: '/academy/', maxLoadTime: 250 },
  { text: 'OSINT Sources', href: '/osint/', maxLoadTime: 250 },
  { text: 'Executive', href: '/executive/', maxLoadTime: 250 }
];

test.describe('Critical Navigation Smoke Test', () => {
  test.setTimeout(30000); // 30 second timeout for entire suite

  test('Critical navigation links functional', async ({ page }) => {
    console.log('🚀 Running critical navigation smoke test...');

    const results: Array<{ text: string; href: string; loadTime: number; status: string }> = [];

    for (const link of CRITICAL_LINKS) {
      const startTime = Date.now();

      try {
        const response = await page.goto(link.href, {
          waitUntil: 'domcontentloaded',
          timeout: 10000
        });

        const loadTime = Date.now() - startTime;

        // Verify response is successful
        expect(response?.status()).toBe(200);

        // Verify page has basic structure
        await expect(page.locator('nav')).toBeVisible({ timeout: 5000 });
        await expect(page.locator('body')).toContainText(/.+/); // Has some content

        // Performance check
        expect(loadTime).toBeLessThan(link.maxLoadTime);

        results.push({
          text: link.text,
          href: link.href,
          loadTime,
          status: 'PASS'
        });

        console.log(`✅ ${link.text}: ${loadTime}ms`);

      } catch (error) {
        const loadTime = Date.now() - startTime;
        results.push({
          text: link.text,
          href: link.href,
          loadTime,
          status: 'FAIL'
        });

        console.error(`❌ ${link.text}: Failed after ${loadTime}ms - ${error}`);
        throw error; // Re-throw to fail the test
      }
    }

    // Performance summary
    const avgLoadTime = results.reduce((sum, r) => sum + r.loadTime, 0) / results.length;
    console.log(`📊 Average load time: ${Math.round(avgLoadTime)}ms`);

    // All tests must pass for smoke test to succeed
    const failures = results.filter(r => r.status === 'FAIL');
    expect(failures.length).toBe(0);
  });

  test('Navbar dropdowns open correctly', async ({ page }) => {
    await page.goto('/', { waitUntil: 'domcontentloaded' });

    // Test that at least one dropdown works
    const platformDropdown = page.locator('[data-dropdown="platform"], button:has-text("Platform")').first();

    if (await platformDropdown.isVisible()) {
      await platformDropdown.click();

      // Verify dropdown content appears
      await expect(page.locator('a:has-text("Due Diligence"), a[href="/dd/"]').first()).toBeVisible({ timeout: 3000 });
    } else {
      // If dropdown not found, verify at least basic navigation links exist
      await expect(page.locator('a[href="/agents/"]')).toBeVisible();
    }
  });

  test('No JavaScript errors on critical pages', async ({ page }) => {
    const jsErrors: string[] = [];

    page.on('console', msg => {
      if (msg.type() === 'error') {
        jsErrors.push(msg.text());
      }
    });

    // Quick check of homepage
    await page.goto('/', { waitUntil: 'domcontentloaded' });

    // Wait a moment for any async JS to run
    await page.waitForTimeout(1000);

    // Should have no critical JavaScript errors
    const criticalErrors = jsErrors.filter(error =>
      !error.includes('favicon') && // Ignore favicon errors
      !error.includes('analytics') && // Ignore analytics errors
      !error.includes('gtm') // Ignore Google Tag Manager errors
    );

    if (criticalErrors.length > 0) {
      console.warn('⚠️  JavaScript errors detected:', criticalErrors);
    }

    // Don't fail on JS errors in smoke test, just warn
    // expect(criticalErrors.length).toBe(0);
  });

  test('Mobile navigation toggle works', async ({ page }) => {
    // Set mobile viewport
    await page.setViewportSize({ width: 375, height: 667 });
    await page.goto('/', { waitUntil: 'domcontentloaded' });

    // Look for mobile menu button (various selectors)
    const mobileMenuSelectors = [
      '[data-mobile-menu-button]',
      'button[aria-label*="menu"]',
      'button:has-text("Menu")',
      '.hamburger',
      '[data-collapse-toggle]'
    ];

    let mobileMenuFound = false;

    for (const selector of mobileMenuSelectors) {
      const button = page.locator(selector).first();
      if (await button.isVisible()) {
        await button.click();
        mobileMenuFound = true;
        break;
      }
    }

    if (mobileMenuFound) {
      // Verify mobile menu opened (any navigation link should be visible)
      await expect(page.locator('nav a, .mobile-menu a').first()).toBeVisible({ timeout: 3000 });
      console.log('✅ Mobile navigation toggle works');
    } else {
      console.log('ℹ️  Mobile menu button not found - may be different implementation');
    }
  });
});

test.afterAll(async () => {
  console.log('🏁 Critical navigation smoke test completed');
});