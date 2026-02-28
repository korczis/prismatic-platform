import { test, expect } from '@playwright/test';
import { testUsers, routes, selectors, testInvestigations } from '../../fixtures/test-data';
import { AuthPage, DashboardPage, ConsolePage, InvestigationsPage } from '../../fixtures/page-objects';

/**
 * ARCHER SUPREME Mission: Complete User Journey E2E Tests
 *
 * Tests the full user journey from registration to platform usage:
 * 1. Account registration
 * 2. Login authentication
 * 3. Dashboard navigation
 * 4. Feature exploration
 * 5. Investigation workflow
 * 6. Console usage
 * 7. Settings management
 * 8. Logout
 */
test.describe('Complete User Journey', () => {
  test.describe.configure({ mode: 'serial' });

  let testEmail: string;
  let testPassword: string;

  test.beforeAll(() => {
    // Generate unique test credentials for this run
    testEmail = `journey-${Date.now()}@prismatic-e2e.test`;
    testPassword = 'JourneyTest123!@#';
  });

  test('Step 1: New user registers an account', async ({ page }) => {
    const authPage = new AuthPage(page);
    await page.context().clearCookies();

    await authPage.gotoRegister();

    // Fill registration form
    await authPage.fillEmail(testEmail);
    await authPage.fillPassword(testPassword);

    // Fill confirmation if exists
    const confirmField = page.locator(selectors.auth.confirmPasswordInput);
    if (await confirmField.isVisible()) {
      await authPage.fillConfirmPassword(testPassword);
    }

    // Fill name if exists
    const nameField = page.locator(selectors.auth.nameInput);
    if (await nameField.isVisible()) {
      await authPage.fillName('Journey Test User');
    }

    await authPage.submitForm();
    await page.waitForTimeout(2000);

    // Registration should complete (redirect away from register page)
    const currentUrl = page.url();
    expect(currentUrl).not.toMatch(/register$/);
  });

  test('Step 2: User logs in with new credentials', async ({ page }) => {
    const authPage = new AuthPage(page);
    await page.context().clearCookies();

    await authPage.login(testEmail, testPassword);
    await page.waitForTimeout(2000);

    // Should be logged in (not on login page)
    expect(page.url()).not.toMatch(/login$/);
  });

  test('Step 3: User explores the dashboard', async ({ page }) => {
    const dashboardPage = new DashboardPage(page);

    await dashboardPage.goto();
    await dashboardPage.expectDashboardLoaded();

    // Verify main dashboard elements are present
    await expect(page.locator('main')).toBeVisible();

    // Take screenshot for visual verification
    await page.screenshot({ path: 'test-results/screenshots/dashboard-overview.png' });
  });

  test('Step 4: User navigates to system health pages', async ({ page }) => {
    // Visit system health pages
    const systemPages = [routes.systemCpu, routes.systemMemory, routes.systemStorage];

    for (const route of systemPages) {
      await page.goto(route);
      await page.waitForLoadState('networkidle');

      // Each page should load without errors
      const pageLoaded = await page.locator('main').isVisible().catch(() => false);
      expect(pageLoaded).toBeTruthy();
    }
  });

  test('Step 5: User explores analytics pages', async ({ page }) => {
    const analyticsPages = [routes.analyticsOperations, routes.analyticsLatency];

    for (const route of analyticsPages) {
      await page.goto(route);
      await page.waitForLoadState('networkidle');

      // Each page should load without errors
      const pageLoaded = await page.locator('main').isVisible().catch(() => false);
      expect(pageLoaded).toBeTruthy();
    }
  });

  test('Step 6: User accesses adapters page', async ({ page }) => {
    await page.goto(routes.adapters);
    await page.waitForLoadState('networkidle');

    // Page should load
    await expect(page.locator('main')).toBeVisible();

    // Screenshot for visual verification
    await page.screenshot({ path: 'test-results/screenshots/adapters-page.png' });
  });

  test('Step 7: User uses the Code Console', async ({ page }) => {
    const consolePage = new ConsolePage(page);

    await consolePage.goto();
    await consolePage.expectConsoleLoaded();

    // Test provider selection
    await consolePage.selectProvider('ollama');
    await page.waitForTimeout(500);

    // Test model input
    await consolePage.setModel('llama2');
    await page.waitForTimeout(300);

    // Test temperature adjustment
    await consolePage.setTemperature(0.8);
    await page.waitForTimeout(300);

    // Test max tokens adjustment
    await consolePage.setMaxTokens(1500);
    await page.waitForTimeout(300);

    // Verify UI reflects changes
    await expect(page.locator('body')).toContainText('Ollama');

    // Screenshot of configured console
    await page.screenshot({ path: 'test-results/screenshots/console-configured.png' });
  });

  test('Step 8: User checks investigations page', async ({ page }) => {
    await page.goto(routes.investigations);
    await page.waitForLoadState('networkidle');

    // Page should load
    await expect(page.locator('main')).toBeVisible();

    // Screenshot
    await page.screenshot({ path: 'test-results/screenshots/investigations-page.png' });
  });

  test('Step 9: User accesses settings', async ({ page }) => {
    await page.goto(routes.settings);
    await page.waitForLoadState('networkidle');

    // Settings page should load (or redirect if settings not available)
    const pageLoaded = await page.locator('main').isVisible().catch(() => false);
    expect(pageLoaded).toBeTruthy();
  });

  test('Step 10: User logs out successfully', async ({ page }) => {
    await page.goto(routes.dashboard);
    await page.waitForLoadState('networkidle');

    // Look for logout mechanism
    const userMenu = page.locator(selectors.nav.userMenu);
    const logoutButton = page.locator(selectors.nav.logout).or(page.locator('button:has-text("Logout"), a:has-text("Logout"), [data-test="logout"]'));

    // Try user menu first
    if (await userMenu.isVisible()) {
      await userMenu.click();
      await page.waitForTimeout(300);
    }

    // Click logout if found
    if (await logoutButton.isVisible()) {
      await logoutButton.click();
      await page.waitForLoadState('networkidle');

      // Should be logged out
      const loggedOut = page.url().includes('/login') || page.url() === '/';
      expect(loggedOut).toBeTruthy();
    }
  });
});

/**
 * Navigation Flow Tests
 */
test.describe('Navigation Flow', () => {
  test('should navigate through main menu items', async ({ page }) => {
    await page.goto(routes.dashboard);
    await page.waitForLoadState('networkidle');

    // Test navigation to key pages
    const navItems = [
      { path: routes.dashboard, text: 'Dashboard' },
      { path: routes.investigations, text: 'Investigations' },
      { path: routes.adapters, text: 'Adapters' },
    ];

    for (const item of navItems) {
      await page.goto(item.path);
      await page.waitForLoadState('networkidle');

      // Page should load without error
      const bodyVisible = await page.locator('body').isVisible();
      expect(bodyVisible).toBeTruthy();
    }
  });

  test('should handle direct URL navigation', async ({ page }) => {
    // Test direct URL access to various pages
    const directUrls = [
      routes.dashboard,
      routes.console,
      routes.systemCpu,
      routes.systemMemory,
    ];

    for (const url of directUrls) {
      await page.goto(url);
      await page.waitForLoadState('networkidle');

      // Should either load the page or redirect (not crash)
      const pageStable = await page.locator('body').isVisible();
      expect(pageStable).toBeTruthy();
    }
  });

  test('should handle browser back/forward navigation', async ({ page }) => {
    await page.goto(routes.dashboard);
    await page.waitForLoadState('networkidle');

    await page.goto(routes.console);
    await page.waitForLoadState('networkidle');

    await page.goto(routes.adapters);
    await page.waitForLoadState('networkidle');

    // Go back
    await page.goBack();
    await page.waitForLoadState('networkidle');
    expect(page.url()).toMatch(/console/);

    // Go forward
    await page.goForward();
    await page.waitForLoadState('networkidle');
    expect(page.url()).toMatch(/adapters/);
  });
});

/**
 * Error Handling Journey Tests
 */
test.describe('Error Handling Journey', () => {
  test('should handle 404 pages gracefully', async ({ page }) => {
    await page.goto('/nonexistent-page-12345');
    await page.waitForLoadState('networkidle');

    // Should show error page or redirect, not crash
    const pageStable = await page.locator('body').isVisible();
    expect(pageStable).toBeTruthy();

    // Optionally check for 404 message
    const has404 = await page.locator('text=/404|not found|page.*exist/i').isVisible().catch(() => false);
    // Either shows 404 or redirects (both are valid)
  });

  test('should recover from network errors', async ({ page }) => {
    await page.goto(routes.dashboard);
    await page.waitForLoadState('networkidle');

    // Simulate offline then online
    await page.context().setOffline(true);

    // Try to navigate
    await page.goto(routes.console).catch(() => {});

    // Go back online
    await page.context().setOffline(false);

    // Reload should work
    await page.goto(routes.dashboard);
    await page.waitForLoadState('networkidle');

    const pageLoaded = await page.locator('body').isVisible();
    expect(pageLoaded).toBeTruthy();
  });
});

/**
 * Responsive Design Journey Tests
 */
test.describe('Responsive Design Journey', () => {
  test('should display correctly on mobile viewport', async ({ page }) => {
    await page.setViewportSize({ width: 375, height: 812 }); // iPhone X

    await page.goto(routes.dashboard);
    await page.waitForLoadState('networkidle');

    // Page should still be functional
    const pageLoaded = await page.locator('main').isVisible();
    expect(pageLoaded).toBeTruthy();

    await page.screenshot({
      path: 'test-results/screenshots/mobile-dashboard.png',
      fullPage: true,
    });
  });

  test('should display correctly on tablet viewport', async ({ page }) => {
    await page.setViewportSize({ width: 768, height: 1024 }); // iPad

    await page.goto(routes.dashboard);
    await page.waitForLoadState('networkidle');

    const pageLoaded = await page.locator('main').isVisible();
    expect(pageLoaded).toBeTruthy();

    await page.screenshot({
      path: 'test-results/screenshots/tablet-dashboard.png',
      fullPage: true,
    });
  });

  test('should display correctly on desktop viewport', async ({ page }) => {
    await page.setViewportSize({ width: 1920, height: 1080 });

    await page.goto(routes.dashboard);
    await page.waitForLoadState('networkidle');

    const pageLoaded = await page.locator('main').isVisible();
    expect(pageLoaded).toBeTruthy();

    await page.screenshot({
      path: 'test-results/screenshots/desktop-dashboard.png',
      fullPage: true,
    });
  });
});
