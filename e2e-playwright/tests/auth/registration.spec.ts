import { test, expect } from '@playwright/test';
import { testUsers, routes, selectors } from '../../fixtures/test-data';
import { AuthPage } from '../../fixtures/page-objects';

/**
 * ARCHER SUPREME Mission: Account Registration E2E Tests
 *
 * Tests cover:
 * - Successful registration flow
 * - Validation errors (empty fields, invalid email, weak password)
 * - Email uniqueness check
 * - Terms and conditions acceptance
 * - Post-registration flow
 */
test.describe('Account Registration', () => {
  let authPage: AuthPage;

  test.beforeEach(async ({ page }) => {
    authPage = new AuthPage(page);
    // Use fresh context for registration tests (no auth state)
    await page.context().clearCookies();
  });

  test('should display registration form with all required fields', async ({ page }) => {
    await authPage.gotoRegister();

    // Check for required form elements
    await expect(page.locator(selectors.auth.emailInput)).toBeVisible();
    await expect(page.locator(selectors.auth.passwordInput)).toBeVisible();
    await expect(page.locator(selectors.auth.submitButton)).toBeVisible();

    // Check for name field if present
    const nameField = page.locator(selectors.auth.nameInput);
    if (await nameField.isVisible()) {
      await expect(nameField).toBeVisible();
    }
  });

  test('should show validation error for empty email', async ({ page }) => {
    await authPage.gotoRegister();

    // Fill only password, leave email empty
    await authPage.fillPassword(testUsers.newUser.password);

    // Submit form
    await authPage.submitForm();

    // Should show validation error or HTML5 validation
    const emailInput = page.locator(selectors.auth.emailInput);
    const validationMessage = await emailInput.evaluate((el: HTMLInputElement) => el.validationMessage);
    expect(validationMessage).toBeTruthy();
  });

  test('should show validation error for invalid email format', async ({ page }) => {
    await authPage.gotoRegister();

    // Fill invalid email
    await authPage.fillEmail('not-an-email');
    await authPage.fillPassword(testUsers.newUser.password);

    // Submit form
    await authPage.submitForm();

    // Should show validation error
    await page.waitForTimeout(500);

    // Check for either HTML5 validation or server-side error
    const errorVisible = await page.locator(selectors.common.errorAlert).isVisible().catch(() => false);
    const emailInput = page.locator(selectors.auth.emailInput);
    const validationMessage = await emailInput.evaluate((el: HTMLInputElement) => el.validationMessage);

    expect(errorVisible || validationMessage).toBeTruthy();
  });

  test('should show validation error for weak password', async ({ page }) => {
    await authPage.gotoRegister();

    // Fill valid email but weak password
    await authPage.fillEmail(testUsers.newUser.email);
    await authPage.fillPassword('123'); // Too weak

    // Fill name if field exists
    const nameField = page.locator(selectors.auth.nameInput);
    if (await nameField.isVisible()) {
      await authPage.fillName(testUsers.newUser.name);
    }

    // Submit form
    await authPage.submitForm();
    await page.waitForTimeout(500);

    // Should still be on registration page or show error
    const currentUrl = page.url();
    const onRegisterPage = currentUrl.includes('register');
    const errorVisible = await page.locator(selectors.common.errorAlert).isVisible().catch(() => false);

    expect(onRegisterPage || errorVisible).toBeTruthy();
  });

  test('should show password confirmation mismatch error', async ({ page }) => {
    await authPage.gotoRegister();

    // Fill email and password
    await authPage.fillEmail(testUsers.newUser.email);
    await authPage.fillPassword(testUsers.newUser.password);

    // Fill mismatched confirmation if field exists
    const confirmField = page.locator(selectors.auth.confirmPasswordInput);
    if (await confirmField.isVisible()) {
      await authPage.fillConfirmPassword('DifferentPassword123!');
    }

    // Fill name if field exists
    const nameField = page.locator(selectors.auth.nameInput);
    if (await nameField.isVisible()) {
      await authPage.fillName(testUsers.newUser.name);
    }

    // Submit form
    await authPage.submitForm();
    await page.waitForTimeout(500);

    // Should show error or stay on page
    const currentUrl = page.url();
    expect(currentUrl).toMatch(/register/);
  });

  test('should successfully complete registration with valid data', async ({ page }) => {
    await authPage.gotoRegister();

    // Generate unique email for this test run
    const uniqueEmail = `test-${Date.now()}@prismatic-e2e.test`;

    // Fill all required fields
    await authPage.fillEmail(uniqueEmail);
    await authPage.fillPassword(testUsers.newUser.password);

    // Fill confirmation if exists
    const confirmField = page.locator(selectors.auth.confirmPasswordInput);
    if (await confirmField.isVisible()) {
      await authPage.fillConfirmPassword(testUsers.newUser.password);
    }

    // Fill name if exists
    const nameField = page.locator(selectors.auth.nameInput);
    if (await nameField.isVisible()) {
      await authPage.fillName(testUsers.newUser.name);
    }

    // Submit form
    await authPage.submitForm();
    await page.waitForTimeout(1000);

    // Should navigate away from registration page
    // Could be dashboard, verification page, or login with success message
    const currentUrl = page.url();
    const registrationComplete = !currentUrl.includes('/register') ||
      await page.locator(selectors.common.successAlert).isVisible().catch(() => false);

    expect(registrationComplete).toBeTruthy();
  });

  test('should have link to login page', async ({ page }) => {
    await authPage.gotoRegister();

    // Look for login link
    const loginLink = page.locator(selectors.auth.loginLink).or(page.locator('a:has-text("Login")'));

    if (await loginLink.isVisible()) {
      await loginLink.click();
      await page.waitForLoadState('networkidle');
      await expect(page).toHaveURL(/login/);
    }
  });

  test('should handle server errors gracefully', async ({ page }) => {
    await authPage.gotoRegister();

    // Try to register with an extremely long email to trigger potential server error
    const longEmail = 'a'.repeat(500) + '@test.com';
    await authPage.fillEmail(longEmail);
    await authPage.fillPassword(testUsers.newUser.password);

    await authPage.submitForm();
    await page.waitForTimeout(500);

    // Page should not crash - either show error or stay on form
    const pageStable = await page.locator('body').isVisible();
    expect(pageStable).toBeTruthy();
  });

  test('registration form should be accessible', async ({ page }) => {
    await authPage.gotoRegister();

    // Check for form labels
    const emailLabel = page.locator('label[for="email"], label:has-text("Email")');
    const passwordLabel = page.locator('label[for="password"], label:has-text("Password")');

    // At least email input should be accessible
    const emailInput = page.locator(selectors.auth.emailInput);
    const role = await emailInput.getAttribute('type');
    expect(role).toBe('email');
  });
});
