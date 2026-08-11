/**
 * Mobile Typography Emergency Fix - ARCHER SUPREME Mission
 * Tests for critical mobile typography fixes
 *
 * Validates:
 * - WCAG 2.1 AA compliance (min 14px fonts, 44px touch targets)
 * - Proper line heights on mobile
 * - Responsive font scaling
 * - Touch target accessibility
 */

import { test, expect } from '@playwright/test';

// Mobile device profiles for testing
const MOBILE_DEVICES = [
  { name: 'iPhone SE', width: 375, height: 667 },
  { name: 'iPhone 12', width: 390, height: 844 },
  { name: 'Pixel 5', width: 393, height: 851 },
  { name: 'iPad Mini', width: 768, height: 1024 },
] as const;

test.describe('Mobile Typography Emergency Fix - WCAG Compliance', () => {

  test.beforeEach(async ({ page }) => {
    // Navigate to key pages for testing
    await page.goto('/');
  });

  MOBILE_DEVICES.forEach(device => {
    test.describe(`${device.name} (${device.width}x${device.height})`, () => {

      test.beforeEach(async ({ page }) => {
        await page.setViewportSize({ width: device.width, height: device.height });
      });

      test('validates minimum font sizes (WCAG 2.1 AA)', async ({ page }) => {
        // Test landing page typography
        await page.goto('/');

        // Check body text is at least 14px (0.875rem)
        const bodyElements = await page.locator('p, span, div').all();

        for (const element of bodyElements.slice(0, 10)) { // Test first 10 elements
          const fontSize = await element.evaluate((el) => {
            const style = window.getComputedStyle(el);
            return parseFloat(style.fontSize);
          });

          // Minimum 14px for body text
          if (fontSize > 0) { // Skip hidden elements
            expect(fontSize).toBeGreaterThanOrEqual(14);
          }
        }
      });

      test('validates touch targets are at least 44px (WCAG 2.5.5)', async ({ page }) => {
        // Test navigation and interactive elements
        await page.goto('/');

        const buttons = await page.locator('button, a[role="button"], input[type="button"]').all();

        for (const button of buttons) {
          const isVisible = await button.isVisible();
          if (!isVisible) continue;

          const boundingBox = await button.boundingBox();
          if (boundingBox) {
            // WCAG 2.5.5 minimum touch target size
            expect(boundingBox.height).toBeGreaterThanOrEqual(44);
            expect(boundingBox.width).toBeGreaterThanOrEqual(44);
          }
        }
      });

      test('validates proper line heights on headings', async ({ page }) => {
        await page.goto('/');

        const headings = await page.locator('h1, h2, h3, h4, h5, h6').all();

        for (const heading of headings) {
          const isVisible = await heading.isVisible();
          if (!isVisible) continue;

          const styles = await heading.evaluate((el) => {
            const style = window.getComputedStyle(el);
            return {
              fontSize: parseFloat(style.fontSize),
              lineHeight: parseFloat(style.lineHeight),
              hasLeadingNone: style.lineHeight === '1'
            };
          });

          // No leading-none on headings (line-height should not be 1)
          expect(styles.hasLeadingNone).toBe(false);

          // Minimum line-height of 1.25 for headings
          const lineHeightRatio = styles.lineHeight / styles.fontSize;
          expect(lineHeightRatio).toBeGreaterThanOrEqual(1.25);
        }
      });

      test('validates login page typography fixes', async ({ page }) => {
        await page.goto('/users/log_in');

        // Check the main heading no longer uses leading-none
        const mainHeading = page.locator('h1');
        const headingStyles = await mainHeading.evaluate((el) => {
          const style = window.getComputedStyle(el);
          return {
            fontSize: parseFloat(style.fontSize),
            lineHeight: parseFloat(style.lineHeight),
            hasLeadingNone: style.lineHeight === '1'
          };
        });

        // Should not have leading-none anymore
        expect(headingStyles.hasLeadingNone).toBe(false);

        // Should have proper line-height for readability
        const lineHeightRatio = headingStyles.lineHeight / headingStyles.fontSize;
        expect(lineHeightRatio).toBeGreaterThanOrEqual(1.25);
      });

      test('validates register page typography fixes', async ({ page }) => {
        await page.goto('/users/register');

        // Check the main heading no longer uses leading-none
        const mainHeading = page.locator('h1');
        const headingStyles = await mainHeading.evaluate((el) => {
          const style = window.getComputedStyle(el);
          return {
            fontSize: parseFloat(style.fontSize),
            lineHeight: parseFloat(style.lineHeight),
            hasLeadingNone: style.lineHeight === '1'
          };
        });

        // Should not have leading-none anymore
        expect(headingStyles.hasLeadingNone).toBe(false);

        // Should have proper line-height for readability
        const lineHeightRatio = headingStyles.lineHeight / headingStyles.fontSize;
        expect(lineHeightRatio).toBeGreaterThanOrEqual(1.25);
      });

      test('validates code block typography (prose-markdown)', async ({ page }) => {
        // Navigate to a page that likely has code blocks
        await page.goto('/');

        const codeBlocks = await page.locator('pre, code').all();

        for (const codeBlock of codeBlocks) {
          const isVisible = await codeBlock.isVisible();
          if (!isVisible) continue;

          const fontSize = await codeBlock.evaluate((el) => {
            const style = window.getComputedStyle(el);
            return parseFloat(style.fontSize);
          });

          // Code blocks should be at least 14px (0.875rem)
          if (fontSize > 0) {
            expect(fontSize).toBeGreaterThanOrEqual(14);
          }
        }
      });

      test('validates copy button touch targets', async ({ page }) => {
        await page.goto('/');

        // Look for copy buttons (dd-copy-btn class)
        const copyButtons = await page.locator('.dd-copy-btn, [class*="copy"]').all();

        for (const button of copyButtons) {
          const isVisible = await button.isVisible();
          if (!isVisible) continue;

          const boundingBox = await button.boundingBox();
          if (boundingBox) {
            // Copy buttons should be at least 44x44px
            expect(boundingBox.height).toBeGreaterThanOrEqual(44);
            expect(boundingBox.width).toBeGreaterThanOrEqual(44);
          }
        }
      });

      test('validates form input accessibility', async ({ page }) => {
        await page.goto('/users/log_in');

        const inputs = await page.locator('input[type="email"], input[type="password"], input[type="text"]').all();

        for (const input of inputs) {
          const styles = await input.evaluate((el) => {
            const style = window.getComputedStyle(el);
            return {
              fontSize: parseFloat(style.fontSize),
              height: parseFloat(style.height) || el.offsetHeight
            };
          });

          // Form inputs should be 16px to prevent iOS zoom
          expect(styles.fontSize).toBeGreaterThanOrEqual(16);

          // Form inputs should be at least 44px tall
          expect(styles.height).toBeGreaterThanOrEqual(44);
        }
      });

      test('validates responsive font scaling', async ({ page }) => {
        await page.goto('/');

        // Check that large headings scale down appropriately on mobile
        const largeHeadings = await page.locator('.text-4xl, .text-5xl, .text-6xl').all();

        for (const heading of largeHeadings) {
          const isVisible = await heading.isVisible();
          if (!isVisible) continue;

          const fontSize = await heading.evaluate((el) => {
            return parseFloat(window.getComputedStyle(el).fontSize);
          });

          // On mobile, even "large" text should be reasonable
          // text-6xl should not exceed ~48px on mobile
          if (device.width <= 640) {
            expect(fontSize).toBeLessThanOrEqual(48);
          }
        }
      });

      test('validates no horizontal scroll on mobile', async ({ page }) => {
        await page.goto('/');

        // Check that content doesn't cause horizontal scroll
        const bodyScrollWidth = await page.evaluate(() => {
          return {
            scrollWidth: document.body.scrollWidth,
            clientWidth: document.body.clientWidth
          };
        });

        // Content should not exceed viewport width
        expect(bodyScrollWidth.scrollWidth).toBeLessThanOrEqual(bodyScrollWidth.clientWidth + 10); // 10px tolerance
      });
    });
  });
});

test.describe('Mobile Typography Visual Regression', () => {

  test('landing page mobile typography snapshot', async ({ page }) => {
    await page.setViewportSize({ width: 375, height: 667 }); // iPhone SE
    await page.goto('/');

    // Take screenshot for visual regression
    await expect(page).toHaveScreenshot('mobile-landing-typography.png');
  });

  test('login page mobile typography snapshot', async ({ page }) => {
    await page.setViewportSize({ width: 375, height: 667 }); // iPhone SE
    await page.goto('/users/log_in');

    // Take screenshot for visual regression
    await expect(page).toHaveScreenshot('mobile-login-typography.png');
  });

  test('register page mobile typography snapshot', async ({ page }) => {
    await page.setViewportSize({ width: 375, height: 667 }); // iPhone SE
    await page.goto('/users/register');

    // Take screenshot for visual regression
    await expect(page).toHaveScreenshot('mobile-register-typography.png');
  });
});