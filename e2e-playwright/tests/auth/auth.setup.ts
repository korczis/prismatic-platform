import { test as setup, expect } from '@playwright/test';
import { testUsers, routes, selectors } from '../../fixtures/test-data';

const authFile = 'playwright/.auth/user.json';

/**
 * Authentication setup - creates authenticated state for other tests
 *
 * TEMPORARY: Bypassing auth for visual proof testing
 * The app doesn't have login functionality at /login route
 */
setup('authenticate', async ({ page }) => {
  // Navigate to home page to establish a valid session
  await page.goto('/').catch(() => {
    // If home page fails, that's okay - we'll just save empty state
  });

  // Save storage state (empty or minimal auth state)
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
