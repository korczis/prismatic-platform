import { test, expect } from '@playwright/test';
import { ControlTowerPage } from '../../fixtures/page-objects';
import { AI_DRIFT_BASE_URL } from '../../fixtures/test-data';

/**
 * AI Drift Runs List Workflow Test
 *
 * Tests the complete runs workflow with strict terminal state validation:
 * 1. Load dashboard
 * 2. Navigate to runs list via "View all runs" link
 * 3. Wait for a real terminal state (NOT loading)
 * 4. Validate populated, empty, or error states explicitly
 * 5. Click into run detail when data exists
 * 6. Verify tenant context is preserved throughout
 *
 * CRITICAL: This test FAILS if runs page is stuck in loading state
 */

test.describe('AI Drift Runs List Workflow', () => {
  const TENANT_ID = 'default';
  let dashboardPage: ControlTowerPage;

  test.beforeEach(async ({ page }) => {
    dashboardPage = new ControlTowerPage(page);
  });

  /**
   * Helper function to detect the actual terminal state of the runs page
   * Polls for a bounded time to distinguish between loading/empty/populated/error states
   */
  async function detectRunsPageTerminalState(page: any, timeoutMs = 15000) {
    const startTime = Date.now();
    const pollInterval = 500; // Check every 500ms

    while (Date.now() - startTime < timeoutMs) {
      // Check for terminal states (non-loading)
      const [emptyVisible, populatedVisible, errorVisible, loadingVisible] = await Promise.all([
        page.locator('[data-testid="runs-empty-state"]').isVisible(),
        page.locator('[data-testid="runs-table-container"]').isVisible(),
        page.locator('[data-testid="runs-error-state"]').isVisible(),
        page.locator('[data-testid="runs-loading-state"]').isVisible()
      ]);

      // Return the first terminal state found
      if (emptyVisible) return 'empty';
      if (populatedVisible) return 'populated';
      if (errorVisible) return 'error';
      if (!loadingVisible) {
        // Not loading but no terminal state visible - might be transition
        await page.waitForTimeout(pollInterval);
        continue;
      }

      // Still loading - wait and poll again
      await page.waitForTimeout(pollInterval);
    }

    // Timeout reached - check final state
    const [emptyVisible, populatedVisible, errorVisible, loadingVisible] = await Promise.all([
      page.locator('[data-testid="runs-empty-state"]').isVisible(),
      page.locator('[data-testid="runs-table-container"]').isVisible(),
      page.locator('[data-testid="runs-error-state"]').isVisible(),
      page.locator('[data-testid="runs-loading-state"]').isVisible()
    ]);

    if (emptyVisible) return 'empty';
    if (populatedVisible) return 'populated';
    if (errorVisible) return 'error';
    if (loadingVisible) return 'loading';

    return 'unknown';
  }

  test('complete runs workflow - dashboard to runs to terminal state', async ({ page }) => {
    // Step 1: Navigate to dashboard
    await dashboardPage.goto(TENANT_ID);
    await dashboardPage.expectPageLoaded();
    await dashboardPage.expectNoError();

    // Step 2: Click "View all runs" link from dashboard
    await expect(page.locator('[data-testid="view-all-runs-link"]')).toBeVisible();
    await page.click('[data-testid="view-all-runs-link"]');

    // Step 3: Verify navigation to runs list page
    await expect(page).toHaveURL(new RegExp(`/runs\\?tenant_id=${TENANT_ID}`));
    await page.waitForLoadState('domcontentloaded');

    // Step 4: Wait for runs page root to be present
    await expect(page.locator('[data-testid="runs-page-root"]')).toBeVisible();

    // Step 5: Wait for terminal state - MUST reach one of these, NOT loading
    // Use our robust detector that polls for actual state
    const terminalState = await detectRunsPageTerminalState(page);

    // Fail explicitly if stuck in loading or unknown state
    if (terminalState === 'loading') {
      throw new Error('Runs page stuck in loading state - never reached terminal state');
    }
    if (terminalState === 'unknown') {
      throw new Error('Runs page in unknown state - no recognizable UI state found');
    }

    // Step 6: Branch on actual terminal state
    if (terminalState === 'empty') {
      // Empty state validation
      await expect(page.locator('[data-testid="runs-empty-state"]')).toBeVisible();
      await expect(page.locator('[data-testid="runs-empty-cta"]')).toBeVisible();

      // Verify CTA link preserves tenant context
      const ctaLink = page.locator('[data-testid="runs-empty-cta"]');
      const href = await ctaLink.getAttribute('href');
      expect(href).toMatch(new RegExp(`/modules\\?tenant_id=${TENANT_ID}`));

    } else if (terminalState === 'populated') {
      // Populated state validation
      await expect(page.locator('[data-testid="runs-table-container"]')).toBeVisible();

      // Assert at least one run exists
      const runRows = page.locator('[data-testid="runs-table-row"]');
      await expect(runRows.first()).toBeVisible();

      // Assert at least one view link exists
      const viewLinks = page.locator('[data-testid="runs-view-link"]');
      await expect(viewLinks.first()).toBeVisible();

      // Verify tenant context in first run link
      const firstViewLink = viewLinks.first();
      const href = await firstViewLink.getAttribute('href');
      expect(href).toMatch(new RegExp(`tenant_id=${TENANT_ID}`));

      // Click through to Run Detail
      await firstViewLink.click();

      // Verify Run Detail loads
      await expect(page).toHaveURL(new RegExp('/runs/.+'));
      await expect(page).toHaveURL(new RegExp(`tenant_id=${TENANT_ID}`));
      await page.waitForLoadState('networkidle');

      // Basic run detail validation
      await page.waitForSelector('text=Run ID', { timeout: 10000 });

    } else if (terminalState === 'error') {
      // TERMINAL STATE: Error (validated error UI)
      // This validates that error handling works correctly when runs cannot be loaded
      await expect(page.locator('[data-testid="runs-error-state"]')).toBeVisible();
      await expect(page.locator('[data-testid="runs-error-message"]')).toBeVisible();

      // Validate error UI displays meaningful error message
      const errorMessage = await page.locator('[data-testid="runs-error-message"]').textContent();
      expect(errorMessage).toBeTruthy();
      console.log('[TERMINAL STATE] Runs page reached error state (error UI validated)');
    }

    // Final verification: ensure we're still in correct tenant context
    await expect(page).toHaveURL(new RegExp(`tenant_id=${TENANT_ID}`));
  });

  test('runs list direct navigation must reach terminal state', async ({ page }) => {
    // Test direct navigation - also requires terminal state
    await page.goto(`${AI_DRIFT_BASE_URL}/runs?tenant_id=${TENANT_ID}`);
    await page.waitForLoadState('domcontentloaded');

    // Verify URL
    await expect(page).toHaveURL(new RegExp(`/runs\\?tenant_id=${TENANT_ID}`));

    // Wait for page root
    await expect(page.locator('[data-testid="runs-page-root"]')).toBeVisible();

    // MUST reach terminal state - will fail if stuck loading
    const terminalState = await detectRunsPageTerminalState(page);

    // Fail explicitly if stuck in loading or unknown state
    if (terminalState === 'loading') {
      throw new Error('Runs page stuck in loading state - never reached terminal state');
    }
    if (terminalState === 'unknown') {
      throw new Error('Runs page in unknown state - no recognizable UI state found');
    }

    // Verify we reached a valid terminal state
    expect(['empty', 'populated', 'error']).toContain(terminalState);
  });
});