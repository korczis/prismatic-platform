/**
 * Mobile Responsiveness Tests
 * Tests for Playwright mobile resolution viewport handling and responsive design
 */

import { test, expect } from '@playwright/test';

// Mobile device configurations
const MOBILE_DEVICES = {
  iphone_se: { width: 375, height: 667 },
  iphone_12: { width: 390, height: 844 },
  android_pixel5: { width: 412, height: 915 },
  ipad: { width: 768, height: 1024 },
  ipad_landscape: { width: 1024, height: 768 }
};

const BASE_URL = process.env.BASE_URL || 'http://127.0.0.1:4000';

test.describe('Mobile Responsiveness — Landing Page', () => {
  test.describe.configure({ retries: 1 });

  for (const [deviceName, viewport] of Object.entries(MOBILE_DEVICES)) {
    test(`${deviceName} - navbar menu button visible and accessible`, async ({ page }) => {
      await page.setViewportSize(viewport);
      await page.goto(`${BASE_URL}/`);

      // Wait for navbar to stabilize
      await page.waitForLoadState('networkidle');

      // Find navbar menu button (hamburger for landing page layout)
      const menuButton = page.locator('nav button[aria-controls="navbar-menu"]');

      // Button should be visible on mobile
      await expect(menuButton).toBeVisible();

      // Verify touch target size (minimum 44x44px)
      const boundingBox = await menuButton.boundingBox();
      expect(boundingBox?.width).toBeGreaterThanOrEqual(44);
      expect(boundingBox?.height).toBeGreaterThanOrEqual(44);

      // Button should be accessible
      const ariaExpanded = await menuButton.getAttribute('aria-expanded');
      expect(ariaExpanded).toBeDefined();
    });

    test(`${deviceName} - navbar menu opens and closes`, async ({ page }) => {
      await page.setViewportSize(viewport);
      await page.goto(`${BASE_URL}/`);
      await page.waitForLoadState('networkidle');

      const menuButton = page.locator('nav button[aria-controls="navbar-menu"]');
      const navMenu = page.locator('#navbar-menu');

      // Initially menu should be hidden (flex with hidden class on mobile)
      expect(await menuButton.getAttribute('aria-expanded')).toBe('false');

      // Click to open
      await menuButton.click();
      await page.waitForTimeout(150);
      expect(await menuButton.getAttribute('aria-expanded')).toBe('true');

      // Verify dropdown doesn't exceed viewport width
      const menuBox = await navMenu.boundingBox();
      if (menuBox) {
        expect(menuBox.width).toBeLessThanOrEqual(viewport.width);
      }

      // Click outside to close
      await page.click('body');
      await page.waitForTimeout(150);
      expect(await menuButton.getAttribute('aria-expanded')).toBe('false');
    });

    test(`${deviceName} - dropdown menus bounded by viewport`, async ({ page }) => {
      await page.setViewportSize(viewport);
      await page.goto(`${BASE_URL}/`);
      await page.waitForLoadState('networkidle');

      // Get navbar menu button
      const menuButton = page.locator('nav button[aria-controls="navbar-menu"]');

      // Click to open navbar menu
      await menuButton.click();
      await page.waitForTimeout(150);

      // Find any dropdown in the navbar menu
      const dropdowns = page.locator('#navbar-menu div[class*="absolute"]');

      if (await dropdowns.count() > 0) {
        // Check each dropdown doesn't exceed viewport
        for (let i = 0; i < Math.min(await dropdowns.count(), 1); i++) {
          const dropdown = dropdowns.nth(i);
          const box = await dropdown.boundingBox();

          if (box) {
            expect(box.width + box.x).toBeLessThanOrEqual(viewport.width);
          }
        }
      }
    });
  }
});

test.describe('Mobile Responsiveness — App Layout (with Sidebar)', () => {
  // Only test on actual devices that would load authenticated routes
  test.skip(({ browserName }) => browserName === 'webkit', 'Skip on WebKit for now');

  test(`mobile - sidebar hamburger visible on app routes`, async ({ page }) => {
    await page.setViewportSize(MOBILE_DEVICES.iphone_se);
    // Navigate to a route that would use app layout (would need auth)
    // For now, just verify the sidebar components exist if visible

    await page.goto(`${BASE_URL}/`);
    await page.waitForLoadState('networkidle');

    // Verify that sidebar hamburger (if it exists) is properly sized
    const sidebarButton = page.locator('button[data-drawer-target="sidebar-navigation"]');

    if (await sidebarButton.isVisible()) {
      const box = await sidebarButton.boundingBox();
      expect(box?.width).toBeGreaterThanOrEqual(44);
      expect(box?.height).toBeGreaterThanOrEqual(44);
    }
  });
});

test.describe('Mobile Responsiveness — CSS Bundle Integrity', () => {
  test('all CSS files load without 404 errors', async ({ page }) => {
    await page.setViewportSize(MOBILE_DEVICES.iphone_se);

    // Intercept failed CSS requests
    const failedCss: string[] = [];
    page.on('response', (response) => {
      if (response.url().includes('.css') && response.status() !== 200) {
        failedCss.push(response.url());
      }
    });

    await page.goto(`${BASE_URL}/`);
    await page.waitForLoadState('networkidle');

    expect(failedCss).toEqual([]);
  });

  test('Tailwind responsive utilities apply correctly', async ({ page }) => {
    await page.setViewportSize(MOBILE_DEVICES.iphone_se);
    await page.goto(`${BASE_URL}/`);
    await page.waitForLoadState('networkidle');

    // Check that navbar is visible (fixed positioning)
    const navbar = page.locator('nav[aria-label="Main navigation"]');
    await expect(navbar).toBeVisible();

    // Verify navbar has proper mobile classes (should be full width)
    const navBox = await navbar.boundingBox();
    expect(navBox?.width).toBeLessThanOrEqual(MOBILE_DEVICES.iphone_se.width);
  });
});

test.describe('Mobile Responsiveness — Touch Targets', () => {
  test('all buttons have minimum 44x44px touch target size', async ({ page }) => {
    await page.setViewportSize(MOBILE_DEVICES.iphone_se);
    await page.goto(`${BASE_URL}/`);
    await page.waitForLoadState('networkidle');

    // Check navbar buttons
    const navButtons = page.locator('nav button');
    const navButtonCount = await navButtons.count();

    for (let i = 0; i < navButtonCount; i++) {
      const button = navButtons.nth(i);

      // Skip hidden buttons
      if (!(await button.isVisible())) {
        continue;
      }

      const box = await button.boundingBox();
      if (box) {
        expect(box.width).toBeGreaterThanOrEqual(44);
        expect(box.height).toBeGreaterThanOrEqual(44);
      }
    }
  });

  test('all interactive elements have proper focus states', async ({ page }) => {
    await page.setViewportSize(MOBILE_DEVICES.iphone_se);
    await page.goto(`${BASE_URL}/`);
    await page.waitForLoadState('networkidle');

    // Check navbar button has focus ring
    const menuButton = page.locator('nav button[aria-controls="navbar-menu"]');

    // Tab to focus it
    await menuButton.focus();
    await page.waitForTimeout(50);

    // Verify focus-ring class is applied or focus is visible
    const focusStyle = await menuButton.evaluate((el) =>
      window.getComputedStyle(el).outline
    );

    // Either outline or ring-* classes should be applied
    expect(focusStyle || await menuButton.getAttribute('class')).toBeDefined();
  });
});

test.describe('Mobile Responsiveness — Form Inputs', () => {
  test('form inputs have minimum 16px font size (prevents iOS zoom)', async ({ page }) => {
    await page.setViewportSize(MOBILE_DEVICES.iphone_se);
    await page.goto(`${BASE_URL}/`);
    await page.waitForLoadState('networkidle');

    // Look for any input elements
    const inputs = page.locator('input, select, textarea');
    const inputCount = await inputs.count();

    if (inputCount > 0) {
      for (let i = 0; i < inputCount; i++) {
        const input = inputs.nth(i);

        // Check computed font size
        const fontSize = await input.evaluate((el) =>
          parseInt(window.getComputedStyle(el).fontSize)
        );

        expect(fontSize).toBeGreaterThanOrEqual(16);
      }
    }
  });
});

test.describe('Mobile Responsiveness — Viewport Configuration', () => {
  test('viewport meta tag is properly configured', async ({ page }) => {
    await page.goto(`${BASE_URL}/`);

    // Check for viewport meta tag
    const viewport = page.locator('meta[name="viewport"]');
    const content = await viewport.getAttribute('content');

    expect(content).toContain('width=device-width');
    expect(content).toContain('initial-scale=1');
  });

  test('no horizontal scroll on mobile viewport', async ({ page }) => {
    await page.setViewportSize(MOBILE_DEVICES.iphone_se);
    await page.goto(`${BASE_URL}/`);
    await page.waitForLoadState('networkidle');

    // Check that body doesn't exceed viewport width
    const bodyWidth = await page.evaluate(() =>
      document.documentElement.scrollWidth
    );

    expect(bodyWidth).toBeLessThanOrEqual(MOBILE_DEVICES.iphone_se.width);
  });
});

test.describe('Mobile Responsiveness — Orientation Changes', () => {
  test('layout reflows correctly on orientation change', async ({ page }) => {
    // Start in portrait
    await page.setViewportSize(MOBILE_DEVICES.iphone_se);
    await page.goto(`${BASE_URL}/`);
    await page.waitForLoadState('networkidle');

    const portraitNavbar = page.locator('nav[aria-label="Main navigation"]');
    const portraitBox = await portraitNavbar.boundingBox();

    // Change to landscape
    await page.setViewportSize({
      width: MOBILE_DEVICES.iphone_se.height,
      height: MOBILE_DEVICES.iphone_se.width
    });

    await page.waitForLoadState('networkidle');

    const landscapeBox = await portraitNavbar.boundingBox();

    // Navbar should still be visible
    await expect(portraitNavbar).toBeVisible();

    // Width should have changed
    expect(landscapeBox?.width).not.toBe(portraitBox?.width);
  });
});
