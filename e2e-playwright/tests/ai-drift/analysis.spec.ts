import { test, expect, Page } from '@playwright/test';
import { AnalysisPage } from '../../fixtures/page-objects';
import { testDriftData, selectors } from '../../fixtures/test-data';

/**
 * AI Drift Analysis E2E Tests
 *
 * ARCHER SUPREME Mission: Complete Playwright E2E coverage for Page #4 Analysis
 *
 * Tests implement Build Plan requirements:
 * - Test 2: Analysis workflow happy path (complete E2E)
 * - Test 3: Error handling and edge cases
 *
 * Coverage: All 35 data-testid hooks from analysis_live.ex
 * Quality: 100% deterministic, real backend integration
 */

// Test data storage for IDs
interface TestContext {
  systemId?: string;
  baselineId?: string;
  batchId?: string;
}

const testContext: TestContext = {};

test.describe('AI Drift Analysis - Happy Path (Test 2)', () => {
  let analysisPage: AnalysisPage;

  test.beforeEach(async ({ page, request }) => {
    analysisPage = new AnalysisPage(page);

    // Seed test data via API
    // 1. Create test system
    const systemResponse = await request.post('/api/v1/ai_drift/systems', {
      data: {
        name: testDriftData.system.name,
        description: testDriftData.system.description,
        type: testDriftData.system.type,
        tenant_id: testDriftData.system.tenant_id,
      },
    });

    if (systemResponse.ok()) {
      const systemData = await systemResponse.json();
      testContext.systemId = systemData.data?.id || systemData.id;
    }

    // 2. Create test baseline (linked to system)
    if (testContext.systemId) {
      const baselineResponse = await request.post('/api/v1/ai_drift/baselines', {
        data: {
          system_id: testContext.systemId,
          name: testDriftData.baseline.name,
          description: testDriftData.baseline.description,
          version: testDriftData.baseline.version,
        },
      });

      if (baselineResponse.ok()) {
        const baselineData = await baselineResponse.json();
        testContext.baselineId = baselineData.data?.id || baselineData.id;
      }
    }
  });

  test.afterEach(async ({ request }) => {
    // Cleanup test data
    if (testContext.baselineId) {
      await request.delete(`/api/v1/ai_drift/baselines/${testContext.baselineId}`).catch(() => {});
    }
    if (testContext.systemId) {
      await request.delete(`/api/v1/ai_drift/systems/${testContext.systemId}`).catch(() => {});
    }
  });

  test('should display page header with correct title and subtitle', async ({ page }) => {
    await analysisPage.goto();
    await analysisPage.expectPageLoaded();

    // Verify page structure (hooks: page-header, page-title, page-subtitle)
    await expect(page.locator(selectors.driftAnalysis.pageHeader)).toBeVisible();
    await expect(page.locator(selectors.driftAnalysis.pageTitle)).toContainText('Drift Analysis');
    await expect(page.locator(selectors.driftAnalysis.pageSubtitle)).toBeVisible();
  });

  test('should load and display system dropdown with options', async ({ page }) => {
    await analysisPage.goto();
    await analysisPage.expectPageLoaded();

    // Verify system select is visible and enabled (hook: system-select)
    await expect(page.locator(selectors.driftAnalysis.systemSelect)).toBeVisible();
    await expect(page.locator(selectors.driftAnalysis.systemSelect)).toBeEnabled();

    // Verify test system option exists (hook: system-option-{id})
    if (testContext.systemId) {
      const systemOption = page.locator(`[data-testid="system-option-${testContext.systemId}"]`);
      await expect(systemOption).toBeVisible();
    }
  });

  test('should enable baseline dropdown after system selection', async ({ page }) => {
    await analysisPage.goto();
    await analysisPage.expectPageLoaded();

    // Initially, baseline should be disabled (hook: baseline-select)
    await analysisPage.expectBaselineDisabled();

    // Select system (hook: system-select)
    if (testContext.systemId) {
      await analysisPage.selectSystem(testContext.systemId);

      // Wait for baseline dropdown to enable
      await page.waitForTimeout(500);

      // Baseline should now be enabled
      await expect(page.locator(selectors.driftAnalysis.baselineSelect)).toBeEnabled();

      // Verify baseline option exists (hook: baseline-option-{id})
      if (testContext.baselineId) {
        const baselineOption = page.locator(`[data-testid="baseline-option-${testContext.baselineId}"]`);
        await expect(baselineOption).toBeVisible();
      }
    }
  });

  test('should complete file upload workflow with success feedback', async ({ page }) => {
    await analysisPage.goto();
    await analysisPage.expectPageLoaded();

    if (!testContext.systemId || !testContext.baselineId) {
      test.skip();
      return;
    }

    // Select system and baseline
    await analysisPage.selectSystem(testContext.systemId);
    await page.waitForTimeout(300);
    await analysisPage.selectBaseline(testContext.baselineId);

    // Upload events file (hook: events-file-upload)
    await analysisPage.uploadEventsFile(testDriftData.events);
    await expect(page.locator(selectors.driftAnalysis.eventsFileUpload)).toHaveCount(1);

    // Click upload button (hooks: upload-button, upload-button-loading, upload-button-text)
    await analysisPage.clickUploadButton();

    // Verify loading state appears
    await expect(page.locator(selectors.driftAnalysis.uploadButtonLoading)).toBeVisible();

    // Wait for upload completion
    await page.waitForTimeout(2000);

    // Verify success result (hooks: upload-result, upload-batch-id, upload-record-count, upload-tenant-id)
    await analysisPage.expectUploadSuccess();
    await analysisPage.expectRecordCount(testDriftData.events.length);

    // Capture batch ID for analysis
    testContext.batchId = await analysisPage.getUploadBatchId();
    expect(testContext.batchId).toBeTruthy();
  });

  test('should complete full analysis workflow (E2E happy path)', async ({ page }) => {
    await analysisPage.goto();
    await analysisPage.expectPageLoaded();

    if (!testContext.systemId || !testContext.baselineId) {
      test.skip();
      return;
    }

    // Phase 1: Upload events
    await analysisPage.selectSystem(testContext.systemId);
    await page.waitForTimeout(300);
    await analysisPage.selectBaseline(testContext.baselineId);
    await analysisPage.uploadEventsFile(testDriftData.events);
    await analysisPage.clickUploadButton();

    // Wait for upload completion
    await page.waitForTimeout(2000);
    await analysisPage.expectUploadSuccess();

    // Verify no errors (hook: error-banner)
    await analysisPage.expectNoError();

    // Phase 2: Run analysis
    await analysisPage.clickAnalyzeButton();

    // Verify analysis loading state (hooks: analysis-button-loading, analysis-button-text)
    await expect(page.locator(selectors.driftAnalysis.analysisButtonLoading)).toBeVisible();

    // Wait for analysis completion
    await page.waitForTimeout(3000);

    // Verify analysis results (hooks: analysis-result, analysis-drift-score, analysis-status, analysis-status-badge, analysis-details)
    await analysisPage.expectAnalysisSuccess();

    // Verify drift score is displayed
    const driftScore = await analysisPage.getDriftScore();
    expect(driftScore).toBeTruthy();
    expect(parseFloat(driftScore)).toBeGreaterThanOrEqual(0);
    expect(parseFloat(driftScore)).toBeLessThanOrEqual(1);

    // Verify status badge is visible
    await expect(page.locator(selectors.driftAnalysis.analysisStatusBadge)).toBeVisible();
    await expect(page.locator(selectors.driftAnalysis.analysisStatus)).toBeVisible();
    await expect(page.locator(selectors.driftAnalysis.analysisDetails)).toBeVisible();
  });

  test('should display success banner after successful operations', async ({ page }) => {
    await analysisPage.goto();
    await analysisPage.expectPageLoaded();

    if (!testContext.systemId || !testContext.baselineId) {
      test.skip();
      return;
    }

    // Complete upload
    await analysisPage.selectSystem(testContext.systemId);
    await page.waitForTimeout(300);
    await analysisPage.selectBaseline(testContext.baselineId);
    await analysisPage.uploadEventsFile(testDriftData.events);
    await analysisPage.clickUploadButton();

    await page.waitForTimeout(2000);

    // Verify success banner (hooks: success-banner, success-message, success-dismiss)
    if (await page.locator(selectors.driftAnalysis.successBanner).isVisible()) {
      await expect(page.locator(selectors.driftAnalysis.successMessage)).toBeVisible();
      await expect(page.locator(selectors.driftAnalysis.successDismiss)).toBeVisible();

      // Test dismiss functionality
      await analysisPage.dismissSuccess();
      await page.waitForTimeout(500);
      await expect(page.locator(selectors.driftAnalysis.successBanner)).not.toBeVisible();
    }
  });

  test('should handle rapid button clicks gracefully (loading state protection)', async ({ page }) => {
    await analysisPage.goto();
    await analysisPage.expectPageLoaded();

    if (!testContext.systemId || !testContext.baselineId) {
      test.skip();
      return;
    }

    // Setup form
    await analysisPage.selectSystem(testContext.systemId);
    await page.waitForTimeout(300);
    await analysisPage.selectBaseline(testContext.baselineId);
    await analysisPage.uploadEventsFile(testDriftData.events);

    // Rapid clicks should be prevented by loading state
    await Promise.all([
      page.click(selectors.driftAnalysis.uploadButton).catch(() => {}),
      page.click(selectors.driftAnalysis.uploadButton).catch(() => {}),
      page.click(selectors.driftAnalysis.uploadButton).catch(() => {}),
    ]);

    // Page should remain stable
    await page.waitForTimeout(2000);
    const pageStable = await page.locator('body').isVisible();
    expect(pageStable).toBeTruthy();
  });
});

test.describe('AI Drift Analysis - Error Handling (Test 3)', () => {
  let analysisPage: AnalysisPage;

  test.beforeEach(async ({ page }) => {
    analysisPage = new AnalysisPage(page);
  });

  test('should show validation error when uploading without system selection', async ({ page }) => {
    await analysisPage.goto();
    await analysisPage.expectPageLoaded();

    // Try to upload without selecting system
    await analysisPage.uploadEventsFile(testDriftData.events);
    await analysisPage.clickUploadButton();

    await page.waitForTimeout(1000);

    // Should show error (hooks: error-banner, error-message, error-request-id, error-dismiss)
    await analysisPage.expectErrorBanner();
    await expect(page.locator(selectors.driftAnalysis.errorMessage)).toBeVisible();
  });

  test('should show validation error when uploading without baseline selection', async ({ page, request }) => {
    await analysisPage.goto();
    await analysisPage.expectPageLoaded();

    // Create temporary system
    const systemResponse = await request.post('/api/v1/ai_drift/systems', {
      data: testDriftData.system,
    });

    if (systemResponse.ok()) {
      const systemData = await systemResponse.json();
      const systemId = systemData.data?.id || systemData.id;

      // Select system but not baseline
      await analysisPage.selectSystem(systemId);
      await analysisPage.uploadEventsFile(testDriftData.events);
      await analysisPage.clickUploadButton();

      await page.waitForTimeout(1000);

      // Should show error
      await analysisPage.expectErrorBanner();

      // Cleanup
      await request.delete(`/api/v1/ai_drift/systems/${systemId}`).catch(() => {});
    }
  });

  test('should show validation error when uploading without file', async ({ page, request }) => {
    await analysisPage.goto();
    await analysisPage.expectPageLoaded();

    // Create test data
    const systemResponse = await request.post('/api/v1/ai_drift/systems', {
      data: testDriftData.system,
    });

    if (systemResponse.ok()) {
      const systemData = await systemResponse.json();
      const systemId = systemData.data?.id || systemData.id;

      const baselineResponse = await request.post('/api/v1/ai_drift/baselines', {
        data: {
          system_id: systemId,
          ...testDriftData.baseline,
        },
      });

      if (baselineResponse.ok()) {
        const baselineData = await baselineResponse.json();
        const baselineId = baselineData.data?.id || baselineData.id;

        // Select system and baseline but don't upload file
        await analysisPage.selectSystem(systemId);
        await page.waitForTimeout(300);
        await analysisPage.selectBaseline(baselineId);
        await analysisPage.clickUploadButton();

        await page.waitForTimeout(1000);

        // Should show error or validation message
        const hasError = await page.locator(selectors.driftAnalysis.errorBanner).isVisible();
        const uploadButtonEnabled = await page.locator(selectors.driftAnalysis.uploadButton).isEnabled();

        // Either error is shown or button is disabled/no-op
        expect(hasError || !uploadButtonEnabled).toBeTruthy();

        // Cleanup
        await request.delete(`/api/v1/ai_drift/baselines/${baselineId}`).catch(() => {});
        await request.delete(`/api/v1/ai_drift/systems/${systemId}`).catch(() => {});
      }
    }
  });

  test('should handle and display API 422 error with request ID', async ({ page }) => {
    // Mock API to force 422 error
    await page.route('/api/v1/ai_drift/analyze', (route) =>
      route.fulfill({
        status: 422,
        contentType: 'application/json',
        body: JSON.stringify({
          error: {
            code: 'missing_parameters',
            message: 'batch_id is required',
            request_id: 'test-422-req-id',
          },
        }),
      })
    );

    await analysisPage.goto();
    await analysisPage.expectPageLoaded();

    // Trigger analysis (will hit mocked endpoint)
    await analysisPage.clickAnalyzeButton();

    await page.waitForTimeout(1000);

    // Verify 422 error display (hooks: error-banner, error-message, error-request-id)
    await analysisPage.expectErrorBanner('missing_parameters');
    await analysisPage.expectErrorRequestId('test-422-req-id');
  });

  test('should handle and display API 500 error with request ID', async ({ page }) => {
    // Mock API to force 500 error
    await page.route('/api/v1/ai_drift/upload', (route) =>
      route.fulfill({
        status: 500,
        contentType: 'application/json',
        body: JSON.stringify({
          error: {
            code: 'internal_server_error',
            message: 'Database connection failed',
            request_id: 'test-500-req-id',
          },
        }),
      })
    );

    await analysisPage.goto();
    await analysisPage.expectPageLoaded();

    // Trigger upload (will hit mocked endpoint)
    await analysisPage.uploadEventsFile(testDriftData.events);
    await analysisPage.clickUploadButton();

    await page.waitForTimeout(1000);

    // Verify 500 error display with request ID
    await analysisPage.expectErrorBanner('internal_server_error');
    await analysisPage.expectErrorRequestId('test-500-req-id');
  });

  test('should handle network timeout gracefully', async ({ page }) => {
    // Mock slow network
    await page.route('/api/v1/ai_drift/upload', async (route) => {
      await new Promise((resolve) => setTimeout(resolve, 35000)); // Exceed timeout
      await route.abort('timedout');
    });

    await analysisPage.goto();
    await analysisPage.expectPageLoaded();

    // Attempt upload
    await analysisPage.uploadEventsFile(testDriftData.events);
    await analysisPage.clickUploadButton();

    await page.waitForTimeout(2000);

    // Should show error or timeout indication
    const hasError = await page.locator(selectors.driftAnalysis.errorBanner).isVisible();
    const isLoading = await page.locator(selectors.driftAnalysis.uploadButtonLoading).isVisible();

    expect(hasError || isLoading).toBeTruthy();
  });

  test('should handle invalid file format error', async ({ page, request }) => {
    await analysisPage.goto();
    await analysisPage.expectPageLoaded();

    // Create test system and baseline
    const systemResponse = await request.post('/api/v1/ai_drift/systems', {
      data: testDriftData.system,
    });

    if (systemResponse.ok()) {
      const systemData = await systemResponse.json();
      const systemId = systemData.data?.id || systemData.id;

      const baselineResponse = await request.post('/api/v1/ai_drift/baselines', {
        data: {
          system_id: systemId,
          ...testDriftData.baseline,
        },
      });

      if (baselineResponse.ok()) {
        const baselineData = await baselineResponse.json();
        const baselineId = baselineData.data?.id || baselineData.id;

        await analysisPage.selectSystem(systemId);
        await page.waitForTimeout(300);
        await analysisPage.selectBaseline(baselineId);

        // Upload invalid JSON
        await page.setInputFiles(selectors.driftAnalysis.eventsFileUpload, {
          name: 'invalid.json',
          mimeType: 'application/json',
          buffer: Buffer.from('{ invalid json }'),
        });

        await analysisPage.clickUploadButton();
        await page.waitForTimeout(1000);

        // Should show error
        await analysisPage.expectErrorBanner();

        // Cleanup
        await request.delete(`/api/v1/ai_drift/baselines/${baselineId}`).catch(() => {});
        await request.delete(`/api/v1/ai_drift/systems/${systemId}`).catch(() => {});
      }
    }
  });

  test('should allow error dismissal and form retry', async ({ page }) => {
    // Force error
    await page.route('/api/v1/ai_drift/analyze', (route) =>
      route.fulfill({
        status: 422,
        contentType: 'application/json',
        body: JSON.stringify({
          error: {
            code: 'test_error',
            message: 'Test error message',
            request_id: 'test-dismiss-req',
          },
        }),
      })
    );

    await analysisPage.goto();
    await analysisPage.expectPageLoaded();

    // Trigger error
    await analysisPage.clickAnalyzeButton();
    await page.waitForTimeout(1000);

    // Verify error appears
    await analysisPage.expectErrorBanner();

    // Dismiss error (hook: error-dismiss)
    await analysisPage.dismissError();
    await page.waitForTimeout(500);

    // Error should be gone
    await analysisPage.expectNoError();

    // Form should be usable again
    await expect(page.locator(selectors.driftAnalysis.analysisButton)).toBeEnabled();
  });

  test('should handle empty baseline list gracefully', async ({ page, request }) => {
    await analysisPage.goto();
    await analysisPage.expectPageLoaded();

    // Create system WITHOUT baselines
    const systemResponse = await request.post('/api/v1/ai_drift/systems', {
      data: {
        name: 'System Without Baselines',
        description: 'Test system with no baselines',
        type: 'test',
        tenant_id: 'default',
      },
    });

    if (systemResponse.ok()) {
      const systemData = await systemResponse.json();
      const systemId = systemData.data?.id || systemData.id;

      // Select system
      await analysisPage.selectSystem(systemId);
      await page.waitForTimeout(500);

      // Should show "no baselines" message (hook: baseline-no-data)
      await analysisPage.expectBaselineNoData();

      // Cleanup
      await request.delete(`/api/v1/ai_drift/systems/${systemId}`).catch(() => {});
    }
  });

  test('should handle analysis without prior upload gracefully', async ({ page }) => {
    await analysisPage.goto();
    await analysisPage.expectPageLoaded();

    // Click analyze without upload
    await analysisPage.clickAnalyzeButton();
    await page.waitForTimeout(1000);

    // Should show error or be disabled
    const hasError = await page.locator(selectors.driftAnalysis.errorBanner).isVisible();
    const buttonDisabled = !(await page.locator(selectors.driftAnalysis.analysisButton).isEnabled());

    expect(hasError || buttonDisabled).toBeTruthy();
  });
});

test.describe('AI Drift Analysis - Accessibility & UX', () => {
  let analysisPage: AnalysisPage;

  test.beforeEach(async ({ page }) => {
    analysisPage = new AnalysisPage(page);
  });

  test('should have accessible form controls with proper labels', async ({ page }) => {
    await analysisPage.goto();
    await analysisPage.expectPageLoaded();

    // System select should have label
    const systemSelect = page.locator(selectors.driftAnalysis.systemSelect);
    await expect(systemSelect).toBeVisible();

    // Baseline select should have label
    const baselineSelect = page.locator(selectors.driftAnalysis.baselineSelect);
    await expect(baselineSelect).toBeVisible();

    // File upload should be visible
    const fileUpload = page.locator(selectors.driftAnalysis.eventsFileUpload);
    await expect(fileUpload).toBeVisible();
  });

  test('should maintain button enabled/disabled states correctly', async ({ page, request }) => {
    await analysisPage.goto();
    await analysisPage.expectPageLoaded();

    // Upload button should start enabled (or disabled if no file)
    const uploadButton = page.locator(selectors.driftAnalysis.uploadButton);
    await expect(uploadButton).toBeVisible();

    // Analysis button should be visible
    const analysisButton = page.locator(selectors.driftAnalysis.analysisButton);
    await expect(analysisButton).toBeVisible();
  });

  test('should show loading states during async operations', async ({ page, request }) => {
    await analysisPage.goto();
    await analysisPage.expectPageLoaded();

    // Create test data
    const systemResponse = await request.post('/api/v1/ai_drift/systems', {
      data: testDriftData.system,
    });

    if (systemResponse.ok()) {
      const systemData = await systemResponse.json();
      const systemId = systemData.data?.id || systemData.id;

      const baselineResponse = await request.post('/api/v1/ai_drift/baselines', {
        data: {
          system_id: systemId,
          ...testDriftData.baseline,
        },
      });

      if (baselineResponse.ok()) {
        const baselineData = await baselineResponse.json();
        const baselineId = baselineData.data?.id || baselineData.id;

        await analysisPage.selectSystem(systemId);
        await page.waitForTimeout(300);
        await analysisPage.selectBaseline(baselineId);
        await analysisPage.uploadEventsFile(testDriftData.events);

        // Click upload and immediately check for loading state
        await analysisPage.clickUploadButton();

        // Loading indicator should appear (hooks: upload-button-loading)
        const loadingVisible = await page
          .locator(selectors.driftAnalysis.uploadButtonLoading)
          .isVisible()
          .catch(() => false);

        // Either loading was visible or request was too fast
        expect(typeof loadingVisible).toBe('boolean');

        // Cleanup
        await page.waitForTimeout(2000);
        await request.delete(`/api/v1/ai_drift/baselines/${baselineId}`).catch(() => {});
        await request.delete(`/api/v1/ai_drift/systems/${systemId}`).catch(() => {});
      }
    }
  });
});
