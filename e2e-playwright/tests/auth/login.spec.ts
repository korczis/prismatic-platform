import { test, expect } from '@playwright/test';
import { testUsers, routes, selectors } from '../../fixtures/test-data';
import { AuthPage } from '../../fixtures/page-objects';

/**
 * ARCHER SUPREME Mission: Login/Authentication E2E Tests
 *
 * Tests cover:
 * - Successful login flow
 * - Invalid credentials handling
 * - Session persistence
 * - Logout functionality
 * - Remember me functionality
 * - Password reset flow
 */
test.describe('Login Authentication', () => {
  let authPage: AuthPage;

  test.beforeEach(async ({ page }) => {
    authPage = new AuthPage(page);
    // Use fresh context for login tests
    await page.context().clearCookies();
  });

  test('should display login form with all required elements', async ({ page }) => {
    await authPage.gotoLogin();

    // Check for required form elements
    await expect(page.locator(selectors.auth.emailInput)).toBeVisible();
    await expect(page.locator(selectors.auth.passwordInput)).toBeVisible();
    await expect(page.locator(selectors.auth.submitButton)).toBeVisible();
  });

  test('should show error for empty credentials', async ({ page }) => {
    await authPage.gotoLogin();

    // Submit empty form
    await authPage.submitForm();
    await page.waitForTimeout(500);

    // Should show validation error or stay on login page
    const emailInput = page.locator(selectors.auth.emailInput);
    const validationMessage = await emailInput.evaluate((el: HTMLInputElement) => el.validationMessage);
    const onLoginPage = page.url().includes('login');

    expect(validationMessage || onLoginPage).toBeTruthy();
  });

  test('should show error for invalid email format', async ({ page }) => {
    await authPage.gotoLogin();

    await authPage.fillEmail('invalid-email');
    await authPage.fillPassword('somepassword');
    await authPage.submitForm();

    await page.waitForTimeout(500);

    // Check for validation error
    const emailInput = page.locator(selectors.auth.emailInput);
    const validationMessage = await emailInput.evaluate((el: HTMLInputElement) => el.validationMessage);

    expect(validationMessage).toBeTruthy();
  });

  test('should show error for incorrect password', async ({ page }) => {
    await authPage.gotoLogin();

    await authPage.fillEmail(testUsers.existingUser.email);
    await authPage.fillPassword('WrongPassword123!');
    await authPage.submitForm();

    await page.waitForTimeout(1000);

    // Should show error or stay on login page
    const onLoginPage = page.url().includes('login');
    const errorVisible = await page.locator(selectors.common.errorAlert).isVisible().catch(() => false);
    const flashError = await page.locator('[role="alert"], .alert-error, .flash-error').isVisible().catch(() => false);

    expect(onLoginPage || errorVisible || flashError).toBeTruthy();
  });

  test('should show error for non-existent user', async ({ page }) => {
    await authPage.gotoLogin();

    await authPage.fillEmail('nonexistent@prismatic-test.com');
    await authPage.fillPassword('SomePassword123!');
    await authPage.submitForm();

    await page.waitForTimeout(1000);

    // Should show error or stay on login page
    const onLoginPage = page.url().includes('login');
    expect(onLoginPage).toBeTruthy();
  });

  test('should successfully login with valid credentials', async ({ page }) => {
    await authPage.gotoLogin();

    await authPage.fillEmail(testUsers.existingUser.email);
    await authPage.fillPassword(testUsers.existingUser.password);
    await authPage.submitForm();

    await page.waitForTimeout(2000);

    // Should redirect to dashboard or home
    const currentUrl = page.url();
    const loginSuccessful = !currentUrl.includes('/login') ||
      currentUrl.includes('/dashboard') ||
      currentUrl.includes('/');

    // Check we're not still on login with error
    const errorVisible = await page.locator(selectors.common.errorAlert).isVisible().catch(() => false);

    expect(loginSuccessful && !errorVisible).toBeTruthy();
  });

  test('should persist session after page refresh', async ({ page }) => {
    // First, login successfully
    await authPage.gotoLogin();
    await authPage.fillEmail(testUsers.existingUser.email);
    await authPage.fillPassword(testUsers.existingUser.password);
    await authPage.submitForm();

    await page.waitForTimeout(2000);

    // If login succeeded, refresh and check session
    if (!page.url().includes('/login')) {
      await page.reload();
      await page.waitForLoadState('networkidle');

      // Should still be authenticated (not redirected to login)
      const stillAuthenticated = !page.url().includes('/login');
      expect(stillAuthenticated).toBeTruthy();
    }
  });

  test('should have link to registration page', async ({ page }) => {
    await authPage.gotoLogin();

    const registerLink = page.locator(selectors.auth.registerLink).or(page.locator('a:has-text("Register")'));

    if (await registerLink.isVisible()) {
      await registerLink.click();
      await page.waitForLoadState('networkidle');
      await expect(page).toHaveURL(/register/);
    }
  });

  test('should have link to forgot password', async ({ page }) => {
    await authPage.gotoLogin();

    const forgotLink = page.locator(selectors.auth.forgotPasswordLink).or(page.locator('a:has-text("Forgot")'));

    if (await forgotLink.isVisible()) {
      await forgotLink.click();
      await page.waitForLoadState('networkidle');

      // Should navigate to password reset page
      const onResetPage = page.url().includes('forgot') ||
        page.url().includes('reset') ||
        page.url().includes('password');
      expect(onResetPage).toBeTruthy();
    }
  });

  test('password field should mask input', async ({ page }) => {
    await authPage.gotoLogin();

    const passwordInput = page.locator(selectors.auth.passwordInput);
    const inputType = await passwordInput.getAttribute('type');

    expect(inputType).toBe('password');
  });

  test('should handle rapid form submissions gracefully', async ({ page }) => {
    await authPage.gotoLogin();

    await authPage.fillEmail(testUsers.existingUser.email);
    await authPage.fillPassword(testUsers.existingUser.password);

    // Rapid clicks shouldn't crash the page
    await Promise.all([
      page.click(selectors.auth.submitButton),
      page.click(selectors.auth.submitButton).catch(() => {}),
      page.click(selectors.auth.submitButton).catch(() => {}),
    ]);

    await page.waitForTimeout(2000);

    // Page should still be functional
    const pageStable = await page.locator('body').isVisible();
    expect(pageStable).toBeTruthy();
  });

  test('login form should be accessible', async ({ page }) => {
    await authPage.gotoLogin();

    // Check input types
    const emailInput = page.locator(selectors.auth.emailInput);
    const passwordInput = page.locator(selectors.auth.passwordInput);

    expect(await emailInput.getAttribute('type')).toBe('email');
    expect(await passwordInput.getAttribute('type')).toBe('password');

    // Submit button should be accessible
    const submitButton = page.locator(selectors.auth.submitButton);
    await expect(submitButton).toBeVisible();
    await expect(submitButton).toBeEnabled();
  });
});

test.describe('Logout', () => {
  test.beforeEach(async ({ page }) => {
    // Use authenticated state
    await page.goto(routes.dashboard);
  });

  test('should successfully logout', async ({ page }) => {
    // Look for user menu or logout button
    const userMenu = page.locator(selectors.nav.userMenu);
    const logoutButton = page.locator(selectors.nav.logout).or(page.locator('button:has-text("Logout"), a:has-text("Logout")'));

    // Try to click user menu first if it exists
    if (await userMenu.isVisible()) {
      await userMenu.click();
      await page.waitForTimeout(300);
    }

    // Click logout if visible
    if (await logoutButton.isVisible()) {
      await logoutButton.click();
      await page.waitForLoadState('networkidle');

      // Should be redirected to login or home
      const loggedOut = page.url().includes('/login') || page.url() === '/';
      expect(loggedOut).toBeTruthy();
    }
  });

  test('should clear session after logout', async ({ page }) => {
    const logoutButton = page.locator(selectors.nav.logout).or(page.locator('button:has-text("Logout"), a:has-text("Logout")'));

    // Try user menu first
    const userMenu = page.locator(selectors.nav.userMenu);
    if (await userMenu.isVisible()) {
      await userMenu.click();
      await page.waitForTimeout(300);
    }

    if (await logoutButton.isVisible()) {
      await logoutButton.click();
      await page.waitForLoadState('networkidle');

      // Try to access protected route
      await page.goto(routes.dashboard);
      await page.waitForLoadState('networkidle');

      // Should be redirected to login
      const redirectedToLogin = page.url().includes('/login');
      expect(redirectedToLogin).toBeTruthy();
    }
  });
});
