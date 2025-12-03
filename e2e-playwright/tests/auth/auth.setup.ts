import { test as setup, expect } from '@playwright/test';
import { testUsers, routes, selectors } from '../../fixtures/test-data';

const authFile = 'playwright/.auth/user.json';

/**
 * Authentication setup - creates authenticated state for other tests
 *
 * This runs before all tests to establish a logged-in session
 */
setup('authenticate', async ({ page }) => {
  // Navigate to login page
  await page.goto(routes.login);

  // Check if login form exists
  const loginFormExists = await page.locator(selectors.auth.emailInput).isVisible().catch(() => false);

  if (loginFormExists) {
    // Fill in credentials
    await page.fill(selectors.auth.emailInput, testUsers.existingUser.email);
    await page.fill(selectors.auth.passwordInput, testUsers.existingUser.password);

    // Submit login form
    await page.click(selectors.auth.submitButton);

    // Wait for navigation to dashboard
    await page.waitForURL(/(dashboard|\/)/);

    // Verify we're logged in
    await expect(page).not.toHaveURL(/login/);
  } else {
    // If no login form, the app might use a different auth flow
    // Navigate directly to dashboard to check auth state
    await page.goto(routes.dashboard);
  }

  // Save storage state
  await page.context().storageState({ path: authFile });
});

/**
 * Create auth directory if it doesn't exist
 */
setup.beforeAll(async () => {
  const fs = await import('fs').then(m => m.promises);
  const path = await import('path');

  const authDir = path.dirname(authFile);
  await fs.mkdir(authDir, { recursive: true }).catch(() => {});
});
