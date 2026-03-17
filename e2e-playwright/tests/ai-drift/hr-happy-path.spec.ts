import { test, expect, type Page } from '@playwright/test';
import { AI_DRIFT_BASE_URL } from '../../fixtures/test-data';

/**
 * HR Happy Path E2E Test
 *
 * Tests the complete HR workflow:
 * 1. Load HR page
 * 2. Trigger Run Analysis
 * 3. Submit form for synthetic HR dataset
 * 4. Navigate to Run Detail
 * 5. Verify run information and artifacts
 * 6. Click artifact link and verify Artifact Detail page
 * 7. Navigate to dashboard and verify data
 */

test.describe('AI Drift HR Happy Path', () => {
  const TENANT_ID = 'default';

  test('complete HR workflow - synthetic dataset analysis', async ({ page }) => {
    // Step 1: Navigate to HR page
    await page.goto(`${AI_DRIFT_BASE_URL}/modules/hr?tenant_id=${TENANT_ID}`);

    // Wait for page to be fully loaded and connected
    await page.waitForSelector('[data-test-id="run-analysis-button"]', { timeout: 10000 });

    // Wait for LiveView to be fully connected and data to load
    await page.waitForFunction(() => {
      const button = document.querySelector('[data-test-id="run-analysis-button"]');
      // Wait for KPI data to be loaded (not just the button to be present)
      const totalRuns = document.querySelector('.text-2xl');
      return button && !button.disabled && totalRuns && totalRuns.textContent && totalRuns.textContent !== '';
    }, { timeout: 10000 });

    // Step 2: Click Run Analysis button to open modal
    await page.click('[data-test-id="run-analysis-button"]');

    // Wait for modal to appear
    await page.waitForSelector('[data-test-id="run-analysis-modal"]', { timeout: 5000 });

    // Step 3: Fill out the form with standard form interactions
    await page.fill('[data-test-id="dataset-name-input"]', 'E2E_Test_Dataset');
    await page.fill('[data-test-id="description-input"]', 'Playwright E2E test run');

    // Step 4: Submit the analysis
    await page.click('[data-test-id="start-analysis-button"]');

    // Step 5: Wait for navigation to run detail page (skip transient running state)
    // The app quickly navigates from form submission to the run detail page
    await page.waitForURL(`${AI_DRIFT_BASE_URL}/runs/**`, { timeout: 30000 });

    // Step 6: Verify Run Detail page content
    await page.waitForSelector('[data-test-id="run-id"]', { timeout: 10000 });

    // Verify run information
    const runId = await page.textContent('[data-test-id="run-id"]');
    expect(runId).toBeTruthy();
    expect(runId).toMatch(/^genericadapter_run_/);

    const moduleType = await page.textContent('[data-test-id="module-type"]');
    expect(moduleType).toBe('hr');

    // Wait for run to complete (status should be "completed")
    await page.waitForFunction(() => {
      const statusElement = document.querySelector('[data-test-id="run-status"]');
      return statusElement && statusElement.textContent?.includes('completed');
    }, { timeout: 45000 });

    const status = await page.textContent('[data-test-id="run-status"]');
    expect(status).toContain('completed');

    // Step 7: Verify artifacts section exists and has data
    await page.waitForSelector('[data-test-id="artifacts-list"]', { timeout: 10000 });

    // Validate that the run produced at least one artifact
    const artifactItems = await page.locator('[data-test-id="artifact-item"]').count();
    expect(artifactItems).toBeGreaterThan(0);

    // Step 8: Navigate to first artifact detail page
    await page.waitForSelector('[data-test-id="view-artifact-link"]', { timeout: 10000 });
    const firstArtifactLink = page.locator('[data-test-id="view-artifact-link"]').first();
    await firstArtifactLink.click();

    // Step 9: Verify Artifact Detail page
    await page.waitForURL(`${AI_DRIFT_BASE_URL}/artifacts/**`, { timeout: 10000 });
    await page.waitForSelector('[data-test-id="artifact-content"]', { timeout: 10000 });

    // Verify artifact content is displayed
    const artifactContent = await page.textContent('[data-test-id="artifact-content"]');
    expect(artifactContent).toBeTruthy();

    // Step 10: Navigate to dashboard and verify data
    await page.goto(`${AI_DRIFT_BASE_URL}/dashboard?tenant_id=${TENANT_ID}`);

    // Wait for KPI row to load with stable test selectors
    await page.waitForSelector('[data-testid="kpi-row"]', { timeout: 10000 });

    // Wait for data to load (not just the loading state)
    await page.waitForFunction(() => {
      const totalRunsElement = document.querySelector('[data-testid="kpi-total-runs-value"]');
      return totalRunsElement && totalRunsElement.textContent && totalRunsElement.textContent !== '0';
    }, { timeout: 15000 });

    // Verify KPI values reflect our new run
    const totalRunsValue = await page.textContent('[data-testid="kpi-total-runs-value"]');
    expect(parseInt(totalRunsValue || '0')).toBeGreaterThan(0);

    const moduleTypesValue = await page.textContent('[data-testid="kpi-module-types-value"]');
    expect(parseInt(moduleTypesValue || '0')).toBeGreaterThan(0);

    // Verify recent runs table is present and has content
    await page.waitForSelector('[data-testid="recent-runs-table"]', { timeout: 10000 });
  });
});