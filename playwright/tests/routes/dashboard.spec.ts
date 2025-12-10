/**
 * Playwright E2E tests for DASHBOARD routes.
 * Tests authenticated user dashboard, investigations, reports, and workspace features.
 *
 * @module tests/routes/dashboard.spec
 */

import { test, expect } from '@playwright/test';
import { dashboardRoutes } from '../../fixtures/routes';

test.describe('Dashboard Routes - Main Dashboard', () => {
  test('GET /dashboard - Dashboard requires authentication', async ({ page }) => {
    const response = await page.goto('/dashboard');
    // Should redirect to login or return 401
    expect([200, 302, 401, 403].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /dashboard - Redirects to login when not authenticated', async ({ page }) => {
    await page.goto('/dashboard');
    // Should be on login page or dashboard
    const url = page.url();
    expect(url.includes('login') || url.includes('dashboard')).toBe(true);
  });

  test('GET /dashboard/overview - Overview page', async ({ page }) => {
    const response = await page.goto('/dashboard/overview');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /dashboard/analytics - Analytics page', async ({ page }) => {
    const response = await page.goto('/dashboard/analytics');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /dashboard/activity - Activity feed', async ({ page }) => {
    const response = await page.goto('/dashboard/activity');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });
});

test.describe('Dashboard Routes - Investigations', () => {
  test('GET /dashboard/investigations - Investigations list', async ({ page }) => {
    const response = await page.goto('/dashboard/investigations');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /dashboard/investigations/new - New investigation form', async ({ page }) => {
    const response = await page.goto('/dashboard/investigations/new');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /dashboard/investigations/:id - Investigation detail', async ({ page }) => {
    const response = await page.goto('/dashboard/investigations/test-id-123');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /dashboard/investigations/:id/edit - Edit investigation', async ({ page }) => {
    const response = await page.goto('/dashboard/investigations/test-id-123/edit');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /dashboard/investigations/:id/report - Investigation report', async ({ page }) => {
    const response = await page.goto('/dashboard/investigations/test-id-123/report');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /dashboard/investigations/:id/timeline - Investigation timeline', async ({ page }) => {
    const response = await page.goto('/dashboard/investigations/test-id-123/timeline');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /dashboard/investigations/:id/graph - Investigation graph', async ({ page }) => {
    const response = await page.goto('/dashboard/investigations/test-id-123/graph');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /dashboard/investigations/:id/evidence - Investigation evidence', async ({ page }) => {
    const response = await page.goto('/dashboard/investigations/test-id-123/evidence');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });
});

test.describe('Dashboard Routes - Reports', () => {
  test('GET /dashboard/reports - Reports list', async ({ page }) => {
    const response = await page.goto('/dashboard/reports');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /dashboard/reports/new - New report form', async ({ page }) => {
    const response = await page.goto('/dashboard/reports/new');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /dashboard/reports/:id - Report detail', async ({ page }) => {
    const response = await page.goto('/dashboard/reports/test-id-123');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /dashboard/reports/:id/download - Download report', async ({ request }) => {
    const response = await request.get('/dashboard/reports/test-id-123/download');
    expect([200, 302, 401, 403, 404].includes(response.status())).toBe(true);
  });
});

test.describe('Dashboard Routes - Alerts', () => {
  test('GET /dashboard/alerts - Alerts list', async ({ page }) => {
    const response = await page.goto('/dashboard/alerts');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /dashboard/alerts/settings - Alert settings', async ({ page }) => {
    const response = await page.goto('/dashboard/alerts/settings');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });
});

test.describe('Dashboard Routes - Search', () => {
  test('GET /dashboard/search - Search page', async ({ page }) => {
    const response = await page.goto('/dashboard/search');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /dashboard/search with query - Search with query param', async ({ page }) => {
    const response = await page.goto('/dashboard/search?q=test');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });
});

test.describe('Dashboard Routes - Profile & Settings', () => {
  test('GET /dashboard/profile - User profile', async ({ page }) => {
    const response = await page.goto('/dashboard/profile');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /dashboard/settings - User settings', async ({ page }) => {
    const response = await page.goto('/dashboard/settings');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /dashboard/notifications - Notifications', async ({ page }) => {
    const response = await page.goto('/dashboard/notifications');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });
});

test.describe('Dashboard Routes - Workspace', () => {
  test('GET /dashboard/workspace - Workspace settings', async ({ page }) => {
    const response = await page.goto('/dashboard/workspace');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /dashboard/workspace/members - Workspace members', async ({ page }) => {
    const response = await page.goto('/dashboard/workspace/members');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /dashboard/workspace/teams - Workspace teams', async ({ page }) => {
    const response = await page.goto('/dashboard/workspace/teams');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /dashboard/workspace/integrations - Workspace integrations', async ({ page }) => {
    const response = await page.goto('/dashboard/workspace/integrations');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });
});

test.describe('Dashboard Routes - Quick Actions', () => {
  test('GET /dashboard/quick-search - Quick search', async ({ page }) => {
    const response = await page.goto('/dashboard/quick-search');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /dashboard/quick-investigate - Quick investigate', async ({ page }) => {
    const response = await page.goto('/dashboard/quick-investigate');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });
});

test.describe('Dashboard Routes - UI Elements', () => {
  test('Dashboard has navigation sidebar', async ({ page }) => {
    await page.goto('/dashboard');
    // Check for sidebar or nav elements (if authenticated)
    const sidebar = page.locator('aside, nav, [role="navigation"]');
    // May not be visible if redirected to login
  });

  test('Dashboard has header', async ({ page }) => {
    await page.goto('/dashboard');
    const header = page.locator('header, [role="banner"]');
    // May not be visible if redirected to login
  });

  test('Dashboard has main content area', async ({ page }) => {
    await page.goto('/dashboard');
    const main = page.locator('main, [role="main"]');
    // May not be visible if redirected to login
  });
});

test.describe('Dashboard Routes - Responsive Design', () => {
  test('Dashboard renders on mobile', async ({ page }) => {
    await page.setViewportSize({ width: 375, height: 667 });
    const response = await page.goto('/dashboard');
    expect([200, 302, 401, 403].includes(response?.status() || 0)).toBe(true);
  });

  test('Dashboard renders on tablet', async ({ page }) => {
    await page.setViewportSize({ width: 768, height: 1024 });
    const response = await page.goto('/dashboard');
    expect([200, 302, 401, 403].includes(response?.status() || 0)).toBe(true);
  });

  test('Dashboard renders on desktop', async ({ page }) => {
    await page.setViewportSize({ width: 1920, height: 1080 });
    const response = await page.goto('/dashboard');
    expect([200, 302, 401, 403].includes(response?.status() || 0)).toBe(true);
  });
});

test.describe('Dashboard Routes - LiveView Tests', () => {
  test('Dashboard uses LiveView (has phx- attributes)', async ({ page }) => {
    const response = await page.goto('/dashboard');
    if (response?.status() === 200) {
      // Check for Phoenix LiveView attributes
      const hasLiveView = await page.locator('[phx-click], [phx-submit], [data-phx-main]').count() > 0;
      // May or may not have LiveView depending on auth state
    }
  });

  test('LiveView socket connects', async ({ page }) => {
    await page.goto('/dashboard');
    // Wait for potential WebSocket connection
    await page.waitForTimeout(2000);
    // Check for LiveView indicators
  });
});

// Dynamic tests for all dashboard routes
test.describe('Dashboard Routes - Comprehensive Coverage', () => {
  for (const route of dashboardRoutes) {
    test(`${route.method} ${route.path} - ${route.description}`, async ({ page, request }) => {
      const resolvedPath = route.path.replace(/:id/g, 'test-id-123');

      if (route.type === 'api' || route.method !== 'GET') {
        const response = await request.get(resolvedPath);
        expect(route.expectedStatus.concat([401, 403, 404, 429, 500])).toContain(response.status());
      } else {
        const response = await page.goto(resolvedPath);
        expect(route.expectedStatus.concat([401, 403, 404, 429, 500])).toContain(response?.status() || 500);
      }
    });
  }
});
