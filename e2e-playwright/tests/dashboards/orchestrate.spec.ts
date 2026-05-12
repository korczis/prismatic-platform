import { test, expect } from '@playwright/test';

/**
 * /dashboards/orchestrate — Phase 2 pilot E2E smoke.
 *
 * Verifies the full dashboard end-to-end:
 *   - LiveView mounts without console errors
 *   - 6 KPI cards render (Total / Success / Duration / Agents / Saved / Convergence)
 *   - 6 sparkline canvases (one per KPI)
 *   - 5-step execution DAG pipeline
 *   - 4 latency percentile boxes (P50/P95/P99/Max)
 *   - Audit trail section rendered (empty state ok)
 *   - Active missions section rendered (empty state ok)
 *
 * Server: must be running on http://localhost:4000
 *   $ just serve
 *
 * Run:
 *   $ cd e2e-playwright
 *   $ npx playwright test tests/dashboards/orchestrate.spec.ts \
 *       --project=chromium --no-deps
 *
 * Auth: route lives in :hub live_session (auth-gated). The test relies on
 * the default storage state established by e2e-playwright's auth fixture.
 * If running without auth, this test will redirect to /sign-in.
 */

const ROUTE = '/hub/dashboards/orchestrate';

test.describe('Orchestrate dashboard', () => {
  test('mounts without console errors', async ({ page }) => {
    const consoleErrors: string[] = [];
    page.on('console', (msg) => {
      if (msg.type() === 'error') consoleErrors.push(msg.text());
    });
    page.on('pageerror', (err) => consoleErrors.push(`pageerror: ${err.message}`));

    await page.goto(ROUTE, { waitUntil: 'networkidle' });

    // If we got redirected (e.g. to sign-in), don't fail hard — log
    // and let downstream tests skip via expect-soft assertions.
    if (!page.url().includes('/hub/dashboards/orchestrate')) {
      test.skip(true, `Redirected to ${page.url()} — auth fixture not active`);
    }

    await expect(page).toHaveTitle(/Orchestrate/);
    expect(consoleErrors, `Console errors:\n${consoleErrors.join('\n')}`).toEqual([]);
  });

  test('renders 6 KPI cards', async ({ page }) => {
    await page.goto(ROUTE);
    if (!page.url().includes('/hub/dashboards/orchestrate')) test.skip();

    for (const label of [
      'Total Today',
      'Success Rate',
      'Avg Duration',
      'Active Agents',
      'Time Saved',
      'Convergence',
    ]) {
      await expect(page.getByText(label).first()).toBeVisible();
    }
  });

  test('renders 6 sparkline canvases', async ({ page }) => {
    await page.goto(ROUTE);
    if (!page.url().includes('/hub/dashboards/orchestrate')) test.skip();

    for (const id of [
      'kpi-total',
      'kpi-success',
      'kpi-duration',
      'kpi-agents',
      'kpi-saved',
      'kpi-convergence',
    ]) {
      const canvas = page.locator(`canvas#${id}`);
      await expect(canvas).toBeVisible();
    }
  });

  test('renders 5-step execution DAG', async ({ page }) => {
    await page.goto(ROUTE);
    if (!page.url().includes('/hub/dashboards/orchestrate')) test.skip();

    const dag = page.locator('#orchestrate-dag');
    await expect(dag).toBeVisible();

    for (const label of ['Analyze', 'Plan', 'Execute', 'Validate', 'Deploy']) {
      await expect(dag.getByText(label)).toBeVisible();
    }
  });

  test('renders 4 latency percentile boxes', async ({ page }) => {
    await page.goto(ROUTE);
    if (!page.url().includes('/hub/dashboards/orchestrate')) test.skip();

    for (const label of ['P50', 'P95', 'P99', 'Max']) {
      await expect(page.getByText(label, { exact: true })).toBeVisible();
    }
  });

  test('renders audit trail and active missions sections', async ({ page }) => {
    await page.goto(ROUTE);
    if (!page.url().includes('/hub/dashboards/orchestrate')) test.skip();

    await expect(page.getByRole('heading', { name: 'Audit Trail' })).toBeVisible();
    await expect(page.getByRole('heading', { name: 'Active Missions' })).toBeVisible();
    await expect(page.locator('#audit-trail-list')).toBeAttached();
  });
});
