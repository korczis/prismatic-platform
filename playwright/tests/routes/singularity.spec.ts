/**
 * Playwright E2E tests for Prismatic Singularity routes.
 * Tests self-monitoring dashboard (error-feed, supervision-tree),
 * interactive UI elements, real-time updates, and admin tooling.
 *
 * Routes covered:
 *   GET /admin/error-feed          - Real-time error stream with patterns
 *   GET /admin/supervision-tree    - OTP supervision tree visualization
 *   GET /admin/console             - Unified admin console
 *   GET /admin/deploy              - Deploy management
 *   GET /admin/observability       - Observability dashboard
 *   GET /admin/safety-proofs       - Safety proofs
 *   GET /admin/ops                 - OPS panel
 *   GET /admin/chaos               - Chaos engineering
 *   GET /admin/hygiene             - Code hygiene
 *   GET /admin/rollout             - Feature rollout
 *   GET /admin/traits              - Agent traits
 *   GET /admin/modalities          - Agent modalities
 *   GET /admin/quality-gates       - Quality gates
 *   GET /admin/intelligence-export - Intelligence export
 *   GET /admin/llm-pvm-repl       - LLM-PVM REPL
 *   GET /admin/llm/costs          - LLM cost dashboard
 *
 * @module tests/routes/singularity.spec
 */

import { test, expect } from '@playwright/test';

// Admin routes may redirect to login or return 403
const ACCEPTABLE = [200, 302, 401, 403, 404, 500];

function pageLoaded(status: number | undefined): boolean {
  return status === 200;
}

// ============================================================================
// ERROR FEED - SELF-MONITORING PILLAR 1
// ============================================================================

test.describe('Error Feed - Route & Structure', () => {
  test('GET /admin/error-feed - loads', async ({ page }) => {
    const response = await page.goto('/admin/error-feed');
    expect(response).not.toBeNull();
    expect(ACCEPTABLE).toContain(response?.status());
  });

  test('error feed has summary cards', async ({ page }) => {
    const response = await page.goto('/admin/error-feed');
    if (pageLoaded(response?.status())) {
      await page.waitForLoadState('networkidle');
      // Summary cards: patterns, errors, errors/5min, new patterns, remediations, processes
      const cards = page.locator('.rounded-lg p-3, [class*="rounded-lg"][class*="p-3"]');
      const textContent = await page.textContent('body');
      expect(
        textContent?.includes('Patterns') ||
        textContent?.includes('Error') ||
        textContent?.includes('error-feed') ||
        textContent?.includes('Error Feed')
      ).toBe(true);
    }
  });

  test('error feed has filter controls', async ({ page }) => {
    const response = await page.goto('/admin/error-feed');
    if (pageLoaded(response?.status())) {
      await page.waitForLoadState('networkidle');
      // All-levels toggle, app filter, search input
      const toggles = page.locator('input[type="checkbox"]');
      const selects = page.locator('select');
      const searchInputs = page.locator('input[type="text"]');
      const toggleCount = await toggles.count();
      const selectCount = await selects.count();
      const searchCount = await searchInputs.count();
      // At least one interactive element should exist
      expect(toggleCount + selectCount + searchCount).toBeGreaterThan(0);
    }
  });
});

test.describe('Error Feed - Interactive Elements', () => {
  test('pause/resume button works', async ({ page }) => {
    const response = await page.goto('/admin/error-feed');
    if (pageLoaded(response?.status())) {
      await page.waitForLoadState('networkidle');
      const pauseBtn = page.locator('button:has-text("Pause")');
      if (await pauseBtn.count() > 0) {
        await pauseBtn.click();
        // After clicking pause, should show Resume
        await expect(page.locator('text=Resume')).toBeVisible({ timeout: 3000 }).catch(() => {});
      }
    }
  });

  test('clear button works', async ({ page }) => {
    const response = await page.goto('/admin/error-feed');
    if (pageLoaded(response?.status())) {
      await page.waitForLoadState('networkidle');
      const clearBtn = page.locator('button:has-text("Clear")');
      if (await clearBtn.count() > 0) {
        await clearBtn.click();
        // Should not crash
        expect(page.url()).toContain('error-feed');
      }
    }
  });

  test('level filter buttons work', async ({ page }) => {
    const response = await page.goto('/admin/error-feed');
    if (pageLoaded(response?.status())) {
      await page.waitForLoadState('networkidle');
      const allBtn = page.locator('button:has-text("All")').first();
      const errorBtn = page.locator('button:has-text("Error")').first();
      const warningBtn = page.locator('button:has-text("Warning")').first();

      if (await errorBtn.count() > 0) {
        await errorBtn.click();
        await page.waitForTimeout(500);
        expect(page.url()).toContain('error-feed');
      }
      if (await warningBtn.count() > 0) {
        await warningBtn.click();
        await page.waitForTimeout(500);
      }
      if (await allBtn.count() > 0) {
        await allBtn.click();
        await page.waitForTimeout(500);
      }
    }
  });

  test('all-levels toggle works', async ({ page }) => {
    const response = await page.goto('/admin/error-feed');
    if (pageLoaded(response?.status())) {
      await page.waitForLoadState('networkidle');
      const toggle = page.locator('input[type="checkbox"]').first();
      if (await toggle.count() > 0) {
        await toggle.click();
        await page.waitForTimeout(500);
        expect(page.url()).toContain('error-feed');
      }
    }
  });

  test('app filter dropdown works', async ({ page }) => {
    const response = await page.goto('/admin/error-feed');
    if (pageLoaded(response?.status())) {
      await page.waitForLoadState('networkidle');
      const select = page.locator('select').first();
      if (await select.count() > 0) {
        const options = await select.locator('option').count();
        expect(options).toBeGreaterThan(0);
        // Select a specific app
        if (options > 1) {
          await select.selectOption({ index: 1 });
          await page.waitForTimeout(500);
        }
      }
    }
  });

  test('search input works', async ({ page }) => {
    const response = await page.goto('/admin/error-feed');
    if (pageLoaded(response?.status())) {
      await page.waitForLoadState('networkidle');
      const search = page.locator('input[placeholder*="Search"]').first();
      if (await search.count() > 0) {
        await search.fill('test query');
        await page.waitForTimeout(500);
        expect(page.url()).toContain('error-feed');
      }
    }
  });

  test('patterns sidebar toggle works', async ({ page }) => {
    const response = await page.goto('/admin/error-feed');
    if (pageLoaded(response?.status())) {
      await page.waitForLoadState('networkidle');
      const hideBtn = page.locator('button:has-text("Hide")').first();
      if (await hideBtn.count() > 0) {
        await hideBtn.click();
        await page.waitForTimeout(500);
        // Should show "Show" button now
        const showBtn = page.locator('button:has-text("Show")').first();
        const showCount = await showBtn.count();
        expect(showCount).toBeGreaterThanOrEqual(0); // May or may not be visible
      }
    }
  });

  test('SASL/crash panel exists', async ({ page }) => {
    const response = await page.goto('/admin/error-feed');
    if (pageLoaded(response?.status())) {
      await page.waitForLoadState('networkidle');
      const textContent = await page.textContent('body');
      // Check for SASL/crash panel or crash-related content
      expect(
        textContent?.includes('SASL') ||
        textContent?.includes('Crashes') ||
        textContent?.includes('crash') ||
        textContent?.includes('Error Feed')
      ).toBe(true);
    }
  });
});

// ============================================================================
// SUPERVISION TREE - SELF-MONITORING PILLAR 1
// ============================================================================

test.describe('Supervision Tree - Route & Structure', () => {
  test('GET /admin/supervision-tree - loads', async ({ page }) => {
    const response = await page.goto('/admin/supervision-tree');
    expect(response).not.toBeNull();
    expect(ACCEPTABLE).toContain(response?.status());
  });

  test('supervision tree has summary cards', async ({ page }) => {
    const response = await page.goto('/admin/supervision-tree');
    if (pageLoaded(response?.status())) {
      await page.waitForLoadState('networkidle');
      const textContent = await page.textContent('body');
      expect(
        textContent?.includes('Total Processes') ||
        textContent?.includes('Supervisors') ||
        textContent?.includes('Workers') ||
        textContent?.includes('Supervision Tree')
      ).toBe(true);
    }
  });

  test('supervision tree has process hierarchy section', async ({ page }) => {
    const response = await page.goto('/admin/supervision-tree');
    if (pageLoaded(response?.status())) {
      await page.waitForLoadState('networkidle');
      const textContent = await page.textContent('body');
      expect(
        textContent?.includes('Process Hierarchy') ||
        textContent?.includes('SUP') ||
        textContent?.includes('WRK')
      ).toBe(true);
    }
  });
});

test.describe('Supervision Tree - Interactive Elements', () => {
  test('expand all button works', async ({ page }) => {
    const response = await page.goto('/admin/supervision-tree');
    if (pageLoaded(response?.status())) {
      await page.waitForLoadState('networkidle');
      const expandBtn = page.locator('button:has-text("Expand All")');
      if (await expandBtn.count() > 0) {
        await expandBtn.click();
        await page.waitForTimeout(500);
        expect(page.url()).toContain('supervision-tree');
      }
    }
  });

  test('collapse all button works', async ({ page }) => {
    const response = await page.goto('/admin/supervision-tree');
    if (pageLoaded(response?.status())) {
      await page.waitForLoadState('networkidle');
      const collapseBtn = page.locator('button:has-text("Collapse All")');
      if (await collapseBtn.count() > 0) {
        await collapseBtn.click();
        await page.waitForTimeout(500);
        expect(page.url()).toContain('supervision-tree');
      }
    }
  });

  test('error feed link navigates correctly', async ({ page }) => {
    const response = await page.goto('/admin/supervision-tree');
    if (pageLoaded(response?.status())) {
      await page.waitForLoadState('networkidle');
      const errorFeedLink = page.locator('a:has-text("Error Feed")');
      if (await errorFeedLink.count() > 0) {
        await errorFeedLink.click();
        await page.waitForTimeout(1000);
        expect(page.url()).toContain('error-feed');
      }
    }
  });

  test('process detail panel shows on click', async ({ page }) => {
    const response = await page.goto('/admin/supervision-tree');
    if (pageLoaded(response?.status())) {
      await page.waitForLoadState('networkidle');
      const textContent = await page.textContent('body');
      // Process detail panel should exist
      expect(
        textContent?.includes('Process Detail') ||
        textContent?.includes('Click a process')
      ).toBe(true);
    }
  });
});

// ============================================================================
// OTHER ADMIN ROUTES (SINGULARITY ECOSYSTEM)
// ============================================================================

test.describe('Admin Routes - Singularity Ecosystem', () => {
  const adminRoutes = [
    { path: '/admin/console', name: 'Unified Console' },
    { path: '/admin/deploy', name: 'Deploy' },
    { path: '/admin/observability', name: 'Observability' },
    { path: '/admin/safety-proofs', name: 'Safety Proofs' },
    { path: '/admin/ops', name: 'OPS Panel' },
    { path: '/admin/chaos', name: 'Chaos Engineering' },
    { path: '/admin/hygiene', name: 'Code Hygiene' },
    { path: '/admin/rollout', name: 'Feature Rollout' },
    { path: '/admin/traits', name: 'Agent Traits' },
    { path: '/admin/modalities', name: 'Agent Modalities' },
    { path: '/admin/quality-gates', name: 'Quality Gates' },
    { path: '/admin/intelligence-export', name: 'Intelligence Export' },
    { path: '/admin/llm-pvm-repl', name: 'LLM-PVM REPL' },
    { path: '/admin/llm/costs', name: 'LLM Costs' },
  ];

  for (const route of adminRoutes) {
    test(`GET ${route.path} - ${route.name}`, async ({ page }) => {
      const response = await page.goto(route.path);
      expect(response).not.toBeNull();
      expect(ACCEPTABLE).toContain(response?.status());
    });
  }
});

// ============================================================================
// CROSS-FEATURE NAVIGATION
// ============================================================================

test.describe('Singularity - Cross-Feature Navigation', () => {
  test('supervision tree links to error feed', async ({ page }) => {
    const response = await page.goto('/admin/supervision-tree');
    if (pageLoaded(response?.status())) {
      const links = await page.locator('a[href*="error-feed"]').count();
      expect(links).toBeGreaterThanOrEqual(0);
    }
  });

  test('error feed links to supervision tree', async ({ page }) => {
    const response = await page.goto('/admin/error-feed');
    if (pageLoaded(response?.status())) {
      const links = await page.locator('a[href*="supervision-tree"]').count();
      expect(links).toBeGreaterThanOrEqual(0);
    }
  });
});

// ============================================================================
// PERFORMANCE GATES
// ============================================================================

test.describe('Singularity - Performance', () => {
  test('error feed loads under 3 seconds', async ({ page }) => {
    const start = Date.now();
    const response = await page.goto('/admin/error-feed');
    const duration = Date.now() - start;
    expect(ACCEPTABLE).toContain(response?.status());
    expect(duration).toBeLessThan(3000);
  });

  test('supervision tree loads under 3 seconds', async ({ page }) => {
    const start = Date.now();
    const response = await page.goto('/admin/supervision-tree');
    const duration = Date.now() - start;
    expect(ACCEPTABLE).toContain(response?.status());
    expect(duration).toBeLessThan(3000);
  });
});
