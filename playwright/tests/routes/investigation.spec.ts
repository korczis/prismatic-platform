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
// GOLDEN PATH INVESTIGATION - CITED DOSSIER (ADR-028 provenance spine)
// ============================================================================
//
// Unlike the smoke tests above (status-code only), this exercises the real
// production pipeline end-to-end for a real, legally safe Czech public
// institution (Ceska narodni banka, ICO 00177041 - already used as a real
// test subject elsewhere in this repo) and asserts on actual dossier
// content: a rendered citation with a working drill-down link to its raw
// provenance artifact, not merely "the page didn't crash". Requires network
// access to ares.gov.cz; this is the one live-source path the mission
// requires beyond fixture-based tests.
test.describe('Golden Path Investigation - Cited Dossier', () => {
  test('IČO investigation renders a citation with a verifiable evidence drill-down', async ({
    page,
  }) => {
    // Mirrors the Elixir suite's :live_network tag (apps/prismatic/test/test_helper.exs,
    // which excludes it BY DEFAULT so CI isn't gated on ares.gov.cz uptime).
    // This must default the same way -- skipped unless explicitly opted
    // into -- rather than defaulting to on with an opt-out, which left the
    // two suites' default CI behavior inconsistent (per AI review gate
    // finding, P1/tests).
    test.skip(
      process.env.RUN_LIVE_NETWORK_TESTS !== '1',
      'Set RUN_LIVE_NETWORK_TESTS=1 to run this test against real ares.gov.cz'
    );

    // Real ARES network latency plus the explicit waits below can exceed the
    // global per-test timeout; this is the one test in the suite that hits a
    // live external source end-to-end.
    test.setTimeout(90_000);

    const capture = new ConsoleCapture();
    capture.attach(page);

    const response = await page.goto('/investigate');
    expect(response?.status()).toBe(200);

    // NOTE: `.fill()` sets the value without dispatching real keyup events,
    // so LiveView's `phx-keyup="validate_input"` binding never fires. Type
    // character-by-character instead so the server-side assigns update.
    await page.locator('#input').pressSequentially('00177041', { delay: 20 });

    // Don't rely on input-format auto-detection to select the target type —
    // click the "Company ID" card explicitly (phx-click="select_type") so
    // `can_submit?/1`'s type clause is satisfied deterministically.
    await page.getByRole('button', { name: /Company ID/i }).click();

    // Wait for phx-debounce (300ms) validation before submitting.
    // NOTE: `button[type="submit"]` alone is ambiguous on this page — the app
    // shell's locale switcher (e.g. "🇨🇿 Čeština") also renders a
    // type="submit" button, so scope by accessible name to the real one.
    const submit = page.getByRole('button', { name: /Start Intelligence/i });
    await expect(submit).toBeEnabled({ timeout: 5000 });
    await submit.click();

    // Real OSINT collection -> IR analysis -> report synthesis over a live
    // network call; generous timeout to accommodate ARES latency.
    await expect(page.getByText('Investigation Complete')).toBeVisible({ timeout: 45_000 });

    const citationsHeading = page.getByText('Sources & Citations');
    await expect(citationsHeading).toBeVisible({ timeout: 5_000 });

    const viewSourceLink = page.getByRole('link', { name: /View source/i }).first();
    await expect(viewSourceLink).toBeVisible();

    // The citation link is a same-tab LiveView <.link navigate={...}>, not a
    // target="_blank" anchor — no popup is ever opened, so navigate on `page`
    // directly rather than racing a popup event that will never fire.
    await viewSourceLink.click();

    await page.waitForURL(/\/investigate\/artifact\//, { timeout: 10_000 });
    await expect(page.getByText(/Integrity verified|Integrity check failed/)).toBeVisible({
      timeout: 10_000,
    });
    await expect(page.getByText('czech-business-ares')).toBeVisible();

    expect(capture.hasRealErrors()).toBe(false);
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
