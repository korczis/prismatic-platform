import { test, expect } from '@playwright/test';
import { AI_DRIFT_BASE_URL } from '../../fixtures/test-data';

/**
 * AI Drift Modules Registry Workflow E2E Test
 *
 * Tests the complete Modules → HR navigation workflow:
 * 1. Open /modules?tenant_id=default
 * 2. Verify modules registry page reaches real terminal UI state
 * 3. Verify HR is visible as an active module
 * 4. Verify planned/not-yet-active modules are labeled correctly if present
 * 5. Navigate from Modules registry into /modules/hr
 * 6. Verify HR page loads successfully
 * 7. Preserve tenant context throughout
 *
 * Requirements:
 * - No bypasses, placeholders, mocks, or weakened assertions
 * - Real user-facing verification only
 * - Reuse existing stable selectors when possible
 * - Must reach terminal page states, not pass on loading
 * - Cover module cards/list, HR discoverability, status labels, tenant-preserving links
 */

test.describe('AI Drift Modules Registry Workflow', () => {
  const TENANT_ID = 'default';

  test('complete modules registry → HR navigation workflow', async ({ page }) => {
    // Step 1: Navigate to Modules Registry
    await page.goto(`${AI_DRIFT_BASE_URL}/modules?tenant_id=${TENANT_ID}`);

    // Step 2: Wait for LiveView connection and modules registry to be fully loaded
    await page.waitForSelector('[data-phx-main]', { timeout: 10000 });
    await page.waitForSelector('[data-testid="modules-registry-main"]', { timeout: 10000 });

    // Wait for modules grid to be visible (terminal state, not loading)
    await page.waitForSelector('[data-testid="modules-grid"]', { timeout: 10000 });

    // Step 3: Verify tenant context is preserved in URL
    const registryUrl = page.url();
    expect(registryUrl).toContain(`tenant_id=${TENANT_ID}`);

    // Step 4: Verify HR module is visible and active
    const hrModuleCard = page.locator('[data-testid="module-card-hr"]');
    await expect(hrModuleCard).toBeVisible();

    // Verify HR module has "Active" status badge
    const hrActiveStatus = hrModuleCard.locator('text=/Active/i');
    await expect(hrActiveStatus).toBeVisible();

    // Verify HR module has "Open Module" link (not "Coming soon")
    const hrOpenLink = page.locator('[data-testid="module-open-link-hr"]');
    await expect(hrOpenLink).toBeVisible();

    // Step 5: Verify planned modules are labeled correctly (if present)
    // Medical and Fintech modules should have "Planned" status
    const medicalCard = page.locator('[data-testid="module-card-medical"]');
    const fintechCard = page.locator('[data-testid="module-card-fintech"]');

    // Check medical module if it exists
    if (await medicalCard.isVisible()) {
      const medicalPlannedStatus = medicalCard.locator('text=/Planned/i');
      await expect(medicalPlannedStatus).toBeVisible();

      const medicalComingSoon = page.locator('[data-testid="module-status-medical"]');
      await expect(medicalComingSoon).toBeVisible();
      await expect(medicalComingSoon).toHaveText('Coming soon');
    }

    // Check fintech module if it exists
    if (await fintechCard.isVisible()) {
      const fintechPlannedStatus = fintechCard.locator('text=/Planned/i');
      await expect(fintechPlannedStatus).toBeVisible();

      const fintechComingSoon = page.locator('[data-testid="module-status-fintech"]');
      await expect(fintechComingSoon).toBeVisible();
      await expect(fintechComingSoon).toHaveText('Coming soon');
    }

    // Step 6: Click "Open Module" link for HR module
    await hrOpenLink.click();

    // Step 7: Verify navigation to HR module page
    await page.waitForURL(`${AI_DRIFT_BASE_URL}/modules/hr**`, { timeout: 10000 });

    // Verify tenant context is preserved in HR page URL
    const hrUrl = page.url();
    expect(hrUrl).toContain(`tenant_id=${TENANT_ID}`);

    // Step 8: Verify HR page loads to terminal state (not loading state)
    // Wait for HR KPI grid to be fully loaded
    await page.waitForSelector('[data-testid="hr-kpi-grid"]', { timeout: 10000 });

    // Wait for LiveView to be fully connected and data to load
    // The HR page initially shows loading skeleton, then renders actual data
    await page.waitForFunction(() => {
      const kpiGrid = document.querySelector('[data-testid="hr-kpi-grid"]');
      if (!kpiGrid) return false;

      // Check if we have actual KPI values (not loading skeletons)
      const kpiValues = kpiGrid.querySelectorAll('.text-2xl');
      if (kpiValues.length === 0) return false;

      // Ensure at least one KPI has actual numeric content
      for (const kpi of kpiValues) {
        if (kpi.textContent && kpi.textContent.trim() !== '') {
          return true;
        }
      }
      return false;
    }, { timeout: 15000 });

    // Step 9: Verify HR page has expected content sections
    // KPI cards should be visible with actual data
    const totalRunsKpi = page.locator('text=/Total HR Runs/i').locator('..').locator('.text-2xl');
    await expect(totalRunsKpi).toBeVisible();
    const totalRunsValue = await totalRunsKpi.textContent();
    expect(totalRunsValue).toBeTruthy();
    expect(parseInt(totalRunsValue || '0')).toBeGreaterThanOrEqual(0);

    // Verify "Run Analysis" button is present (key HR module action)
    const runAnalysisButton = page.locator('[data-test-id="run-analysis-button"]');
    await expect(runAnalysisButton).toBeVisible();

    // Verify "Analysis Runs" section is present (recent runs table)
    const analysisRunsSection = page.locator('text=/Analysis Runs/i');
    await expect(analysisRunsSection).toBeVisible();

    // Step 10: Verify no error states are present
    const errorBanner = page.locator('text=/Error/i').locator('..').locator('.bg-red-50');
    await expect(errorBanner).not.toBeVisible();
  });

  test('modules registry displays all expected module cards', async ({ page }) => {
    // Navigate to Modules Registry
    await page.goto(`${AI_DRIFT_BASE_URL}/modules?tenant_id=${TENANT_ID}`);

    // Wait for terminal state
    await page.waitForSelector('[data-testid="modules-registry-main"]', { timeout: 10000 });
    await page.waitForSelector('[data-testid="modules-grid"]', { timeout: 10000 });

    // Verify at least HR module is present
    const moduleCards = page.locator('[data-testid^="module-card-"]');
    const cardCount = await moduleCards.count();
    expect(cardCount).toBeGreaterThanOrEqual(1);

    // Verify HR module card structure
    const hrCard = page.locator('[data-testid="module-card-hr"]');
    await expect(hrCard).toBeVisible();

    // Verify module name is present
    const hrModuleName = hrCard.locator('text=/HR Decision Monitoring/i');
    await expect(hrModuleName).toBeVisible();

    // Verify module description is present
    const hrDescription = hrCard.locator('text=/Monitor hiring, promotion/i');
    await expect(hrDescription).toBeVisible();
  });

  test('modules registry preserves tenant context in all links', async ({ page }) => {
    const customTenantId = 'test-tenant';

    // Navigate with custom tenant ID
    await page.goto(`${AI_DRIFT_BASE_URL}/modules?tenant_id=${customTenantId}`);

    // Wait for terminal state
    await page.waitForSelector('[data-testid="modules-registry-main"]', { timeout: 10000 });

    // Verify tenant context in URL
    const registryUrl = page.url();
    expect(registryUrl).toContain(`tenant_id=${customTenantId}`);

    // Verify HR module "Open Module" link preserves tenant context
    const hrOpenLink = page.locator('[data-testid="module-open-link-hr"]');
    await expect(hrOpenLink).toBeVisible();

    const hrLinkHref = await hrOpenLink.getAttribute('href');
    expect(hrLinkHref).toContain(`tenant_id=${customTenantId}`);
  });

  test('HR module page handles page reload without state loss', async ({ page }) => {
    // Navigate directly to HR module
    await page.goto(`${AI_DRIFT_BASE_URL}/modules/hr?tenant_id=${TENANT_ID}`);

    // Wait for initial load to terminal state
    await page.waitForSelector('[data-testid="hr-kpi-grid"]', { timeout: 10000 });
    await page.waitForFunction(() => {
      const kpiGrid = document.querySelector('[data-testid="hr-kpi-grid"]');
      if (!kpiGrid) return false;
      const kpiValues = kpiGrid.querySelectorAll('.text-2xl');
      if (kpiValues.length === 0) return false;
      for (const kpi of kpiValues) {
        if (kpi.textContent && kpi.textContent.trim() !== '') return true;
      }
      return false;
    }, { timeout: 15000 });

    // Get initial Total Runs KPI value
    const totalRunsKpi = page.locator('text=/Total HR Runs/i').locator('..').locator('.text-2xl');
    const initialTotalRuns = await totalRunsKpi.textContent();

    // Reload page
    await page.reload();

    // Wait for page to reload to terminal state
    await page.waitForSelector('[data-testid="hr-kpi-grid"]', { timeout: 10000 });
    await page.waitForFunction(() => {
      const kpiGrid = document.querySelector('[data-testid="hr-kpi-grid"]');
      if (!kpiGrid) return false;
      const kpiValues = kpiGrid.querySelectorAll('.text-2xl');
      if (kpiValues.length === 0) return false;
      for (const kpi of kpiValues) {
        if (kpi.textContent && kpi.textContent.trim() !== '') return true;
      }
      return false;
    }, { timeout: 15000 });

    // Verify state consistency after reload
    const reloadedTotalRuns = await totalRunsKpi.textContent();
    expect(reloadedTotalRuns).toBe(initialTotalRuns);

    // Verify tenant context preserved after reload
    const reloadedUrl = page.url();
    expect(reloadedUrl).toContain(`tenant_id=${TENANT_ID}`);
  });

  test('modules registry → HR → back navigation workflow', async ({ page }) => {
    // Step 1: Start at modules registry
    await page.goto(`${AI_DRIFT_BASE_URL}/modules?tenant_id=${TENANT_ID}`);
    await page.waitForSelector('[data-testid="modules-registry-main"]', { timeout: 10000 });

    // Step 2: Navigate to HR module
    const hrOpenLink = page.locator('[data-testid="module-open-link-hr"]');
    await hrOpenLink.click();
    await page.waitForURL(`${AI_DRIFT_BASE_URL}/modules/hr**`, { timeout: 10000 });
    await page.waitForSelector('[data-testid="hr-kpi-grid"]', { timeout: 10000 });

    // Step 3: Use browser back button to return to modules registry
    await page.goBack();
    await page.waitForURL(`${AI_DRIFT_BASE_URL}/modules**`, { timeout: 10000 });

    // Step 4: Verify modules registry is rendered again (terminal state)
    await page.waitForSelector('[data-testid="modules-registry-main"]', { timeout: 10000 });
    await page.waitForSelector('[data-testid="modules-grid"]', { timeout: 10000 });

    // Verify HR module card is still visible
    const hrCard = page.locator('[data-testid="module-card-hr"]');
    await expect(hrCard).toBeVisible();

    // Verify tenant context still preserved
    const backUrl = page.url();
    expect(backUrl).toContain(`tenant_id=${TENANT_ID}`);
  });
});
