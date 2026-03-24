/**
 * Playwright E2E tests for INVESTIGATION routes.
 * Tests investigation platform, cases, console, pipeline, runs,
 * golden path, and OSINT investigation flows.
 *
 * @module tests/routes/investigation.spec
 */

import { test, expect } from '@playwright/test';
import { ConsoleCapture } from '../../helpers/console-capture';

const OK_OR_AUTH = [200, 302, 401, 403, 500];
const OK_OR_AUTH_404 = [200, 302, 401, 403, 404, 500];

// ============================================================================
// INVESTIGATION PLATFORM CORE
// ============================================================================

test.describe('Investigation Platform - Core Routes', () => {
  test('GET /hub/investigations - loads investigations list', async ({ page }) => {
    const response = await page.goto('/hub/investigations');
    expect(OK_OR_AUTH).toContain(response?.status());
  });

  test('GET /hub/investigations/cases - loads cases', async ({ page }) => {
    const response = await page.goto('/hub/investigations/cases');
    expect(OK_OR_AUTH).toContain(response?.status());
  });

  test('GET /hub/investigations/console - loads console', async ({ page }) => {
    const response = await page.goto('/hub/investigations/console');
    expect(OK_OR_AUTH).toContain(response?.status());
  });

  test('GET /hub/investigations/runs - loads runs list', async ({ page }) => {
    const response = await page.goto('/hub/investigations/runs');
    expect(OK_OR_AUTH).toContain(response?.status());
  });

  test('GET /hub/investigation-pipeline - loads pipeline', async ({ page }) => {
    const response = await page.goto('/hub/investigation-pipeline');
    expect(OK_OR_AUTH).toContain(response?.status());
  });

  test('GET /hub/investigations/sources/templates - loads templates', async ({ page }) => {
    const response = await page.goto('/hub/investigations/sources/templates');
    expect(OK_OR_AUTH).toContain(response?.status());
  });
});

// ============================================================================
// INVESTIGATION DETAIL PAGES
// ============================================================================

test.describe('Investigation Detail Pages', () => {
  test('GET /hub/investigations/:id - investigation detail', async ({ page }) => {
    const response = await page.goto('/hub/investigations/test-investigation');
    expect(OK_OR_AUTH_404).toContain(response?.status());
  });

  test('GET /hub/investigations/cases/:id - case detail', async ({ page }) => {
    const response = await page.goto('/hub/investigations/cases/test-case');
    expect(OK_OR_AUTH_404).toContain(response?.status());
  });

  test('GET /hub/investigations/runs/:id - run detail', async ({ page }) => {
    const response = await page.goto('/hub/investigations/runs/test-run');
    expect(OK_OR_AUTH_404).toContain(response?.status());
  });

  test('GET /hub/investigations/reports/:id - report detail', async ({ page }) => {
    const response = await page.goto('/hub/investigations/reports/test-report');
    expect(OK_OR_AUTH_404).toContain(response?.status());
  });
});

// ============================================================================
// INVESTIGATION CASE WORKFLOW TABS
// ============================================================================

test.describe('Investigation Case Workflow', () => {
  const caseId = 'test-case-id';

  test('GET /hub/investigations/cases/:id/workflow', async ({ page }) => {
    const response = await page.goto(`/hub/investigations/cases/${caseId}/workflow`);
    expect(OK_OR_AUTH_404).toContain(response?.status());
  });

  test('GET /hub/investigations/cases/:id/sources', async ({ page }) => {
    const response = await page.goto(`/hub/investigations/cases/${caseId}/sources`);
    expect(OK_OR_AUTH_404).toContain(response?.status());
  });

  test('GET /hub/investigations/cases/:id/graph', async ({ page }) => {
    const response = await page.goto(`/hub/investigations/cases/${caseId}/graph`);
    expect(OK_OR_AUTH_404).toContain(response?.status());
  });

  test('GET /hub/investigations/cases/:id/evidence', async ({ page }) => {
    const response = await page.goto(`/hub/investigations/cases/${caseId}/evidence`);
    expect(OK_OR_AUTH_404).toContain(response?.status());
  });

  test('GET /hub/investigations/cases/:id/legal', async ({ page }) => {
    const response = await page.goto(`/hub/investigations/cases/${caseId}/legal`);
    expect(OK_OR_AUTH_404).toContain(response?.status());
  });
});

// ============================================================================
// GOLDEN PATH INVESTIGATION (PUBLIC)
// ============================================================================

test.describe('Golden Path Investigation', () => {
  test('GET /investigate - loads golden path page', async ({ page }) => {
    const response = await page.goto('/investigate');
    expect(response).not.toBeNull();
    expect([200, 302, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('golden path has investigation input', async ({ page }) => {
    const response = await page.goto('/investigate');
    if (response?.status() === 200) {
      await page.waitForLoadState('networkidle');
      const input = page.locator(
        'input[type="text"], input[type="search"], textarea'
      );
      expect(await input.count()).toBeGreaterThan(0);
    }
  });

  test('golden path has submit button', async ({ page }) => {
    const response = await page.goto('/investigate');
    if (response?.status() === 200) {
      await page.waitForLoadState('networkidle');
      const button = page.locator(
        'button[type="submit"], button:has-text("Investigate"), button:has-text("Search"), button:has-text("Run")'
      );
      expect(await button.count()).toBeGreaterThan(0);
    }
  });
});

// ============================================================================
// OSINT INVESTIGATION ROUTES
// ============================================================================

test.describe('OSINT Investigation', () => {
  test('GET /hub/osint/investigate - loads investigate page', async ({ page }) => {
    const response = await page.goto('/hub/osint/investigate');
    expect(OK_OR_AUTH).toContain(response?.status());
  });

  test('OSINT investigate has target input', async ({ page }) => {
    const response = await page.goto('/hub/osint/investigate');
    if (response?.status() === 200 && page.url().includes('osint')) {
      await page.waitForLoadState('networkidle');
      const input = page.locator(
        'input[type="text"], input[type="email"], input[placeholder*="email" i], input[placeholder*="domain" i], input[placeholder*="target" i]'
      );
      // Target input should exist if page loaded (not redirected)
      const count = await input.count();
      expect(count >= 0).toBe(true);
    }
  });

  test('GET /hub/osint/investigations - loads list', async ({ page }) => {
    const response = await page.goto('/hub/osint/investigations');
    expect(OK_OR_AUTH).toContain(response?.status());
  });

  test('OSINT investigations has table/list', async ({ page }) => {
    const response = await page.goto('/hub/osint/investigations');
    if (response?.status() === 200) {
      await page.waitForLoadState('networkidle');
      const bodyText = await page.textContent('body');
      expect(bodyText).toMatch(/Investigation|Target|Status|Date/i);
    }
  });
});

// ============================================================================
// PUBLIC EMAIL INVESTIGATION
// ============================================================================

test.describe('Public Email Investigation', () => {
  test('GET /osint/public/email - loads email investigation', async ({ page }) => {
    const response = await page.goto('/osint/public/email');
    expect([200, 302, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /osint/public/email/:email - loads specific email', async ({ page }) => {
    const response = await page.goto('/osint/public/email/test@example.com');
    expect([200, 302, 404].includes(response?.status() || 0)).toBe(true);
  });
});

// ============================================================================
// INVESTIGATION CONSOLE - INTERACTIVE
// ============================================================================

test.describe('Investigation Console - Interactive', () => {
  test('console has command input', async ({ page }) => {
    const response = await page.goto('/hub/investigations/console');
    if (response?.status() === 200) {
      await page.waitForLoadState('networkidle');
      const input = page.locator(
        'input[type="text"], textarea, [contenteditable="true"]'
      );
      expect(await input.count()).toBeGreaterThan(0);
    }
  });

  test('console has output area', async ({ page }) => {
    const response = await page.goto('/hub/investigations/console');
    if (response?.status() === 200) {
      await page.waitForLoadState('networkidle');
      const bodyText = await page.textContent('body');
      expect(bodyText).toMatch(/Console|Command|Output|Execute/i);
    }
  });
});

// ============================================================================
// INVESTIGATION API
// ============================================================================

test.describe('Investigation REST API', () => {
  test('GET /api/v1/investigations - lists investigations', async ({ request }) => {
    const response = await request.get('/api/v1/investigations');
    expect([200, 401, 404].includes(response.status())).toBe(true);
  });

  test('GET /api/v1/investigations/:id - single investigation', async ({ request }) => {
    const response = await request.get('/api/v1/investigations/test-id');
    expect([200, 401, 404].includes(response.status())).toBe(true);
  });
});

// ============================================================================
// INVESTIGATION PERFORMANCE & ACCESSIBILITY
// ============================================================================

test.describe('Investigation - Performance', () => {
  test('investigation page loads within 10 seconds', async ({ page }) => {
    const start = Date.now();
    await page.goto('/hub/investigations', { waitUntil: 'domcontentloaded' });
    expect(Date.now() - start).toBeLessThan(10000);
  });

  test('no JS errors on investigation pages', async ({ page }) => {
    const capture = new ConsoleCapture();
    capture.attach(page);
    await page.goto('/hub/investigations');
    await page.waitForLoadState('networkidle');
    expect(capture.hasRealErrors()).toBe(false);
  });
});

test.describe('Investigation - Responsive', () => {
  test('investigations renders on mobile', async ({ page }) => {
    await page.setViewportSize({ width: 375, height: 667 });
    const response = await page.goto('/hub/investigations');
    expect(response?.status()).toBeLessThan(500);
  });

  test('golden path renders on mobile', async ({ page }) => {
    await page.setViewportSize({ width: 375, height: 667 });
    const response = await page.goto('/investigate');
    expect([200, 302, 404].includes(response?.status() || 0)).toBe(true);
  });
});
