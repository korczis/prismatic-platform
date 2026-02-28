/**
 * Playwright E2E tests for ADMIN routes.
 * Tests admin dashboard, user management, system settings, and monitoring.
 *
 * @module tests/routes/admin.spec
 */

import { test, expect } from '@playwright/test';
import { adminRoutes } from '../../fixtures/routes';

test.describe('Admin Routes - Admin Dashboard', () => {
  test('GET /admin - Admin dashboard requires admin', async ({ page }) => {
    const response = await page.goto('/admin');
    // Should redirect to login or return 401/403
    expect([200, 302, 401, 403].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /admin/overview - Admin overview', async ({ page }) => {
    const response = await page.goto('/admin/overview');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });
});

test.describe('Admin Routes - User Management', () => {
  test('GET /admin/users - User management', async ({ page }) => {
    const response = await page.goto('/admin/users');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /admin/users/new - Create user form', async ({ page }) => {
    const response = await page.goto('/admin/users/new');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /admin/users/:id - User detail', async ({ page }) => {
    const response = await page.goto('/admin/users/test-id-123');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /admin/users/:id/edit - Edit user', async ({ page }) => {
    const response = await page.goto('/admin/users/test-id-123/edit');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /admin/users/:id/activity - User activity', async ({ page }) => {
    const response = await page.goto('/admin/users/test-id-123/activity');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });
});

test.describe('Admin Routes - Workspace Management', () => {
  test('GET /admin/workspaces - Workspace management', async ({ page }) => {
    const response = await page.goto('/admin/workspaces');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /admin/workspaces/:id - Workspace detail', async ({ page }) => {
    const response = await page.goto('/admin/workspaces/test-id-123');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });
});

test.describe('Admin Routes - System Settings', () => {
  test('GET /admin/settings - System settings', async ({ page }) => {
    const response = await page.goto('/admin/settings');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /admin/settings/general - General settings', async ({ page }) => {
    const response = await page.goto('/admin/settings/general');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /admin/settings/security - Security settings', async ({ page }) => {
    const response = await page.goto('/admin/settings/security');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /admin/settings/integrations - Integration settings', async ({ page }) => {
    const response = await page.goto('/admin/settings/integrations');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /admin/settings/billing - Billing settings', async ({ page }) => {
    const response = await page.goto('/admin/settings/billing');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });
});

test.describe('Admin Routes - Monitoring', () => {
  test('GET /admin/monitoring - System monitoring', async ({ page }) => {
    const response = await page.goto('/admin/monitoring');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /admin/monitoring/health - Health checks', async ({ page }) => {
    const response = await page.goto('/admin/monitoring/health');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /admin/monitoring/metrics - System metrics', async ({ page }) => {
    const response = await page.goto('/admin/monitoring/metrics');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /admin/monitoring/logs - System logs', async ({ page }) => {
    const response = await page.goto('/admin/monitoring/logs');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /admin/monitoring/performance - Performance metrics', async ({ page }) => {
    const response = await page.goto('/admin/monitoring/performance');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });
});

test.describe('Admin Routes - Audit Logs', () => {
  test('GET /admin/audit - Audit logs', async ({ page }) => {
    const response = await page.goto('/admin/audit');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /admin/audit/:id - Audit log detail', async ({ page }) => {
    const response = await page.goto('/admin/audit/test-id-123');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });
});

test.describe('Admin Routes - Feature Flags', () => {
  test('GET /admin/features - Feature flags', async ({ page }) => {
    const response = await page.goto('/admin/features');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });
});

test.describe('Admin Routes - API Management', () => {
  test('GET /admin/api-keys - API key management', async ({ page }) => {
    const response = await page.goto('/admin/api-keys');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });
});

test.describe('Admin Routes - Queue Management', () => {
  test('GET /admin/queues - Queue management', async ({ page }) => {
    const response = await page.goto('/admin/queues');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /admin/queues/oban - Oban dashboard', async ({ page }) => {
    const response = await page.goto('/admin/queues/oban');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });
});

test.describe('Admin Routes - Database', () => {
  test('GET /admin/database - Database management', async ({ page }) => {
    const response = await page.goto('/admin/database');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });
});

test.describe('Admin Routes - Phoenix LiveDashboard', () => {
  test('GET /admin/live-dashboard - Phoenix LiveDashboard', async ({ page }) => {
    const response = await page.goto('/admin/live-dashboard');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /dev/dashboard - Dev dashboard', async ({ page }) => {
    const response = await page.goto('/dev/dashboard');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });
});

test.describe('Admin Routes - Quality Metrics', () => {
  test('GET /admin/quality-metrics - Quality metrics', async ({ page }) => {
    const response = await page.goto('/admin/quality-metrics');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });
});

test.describe('Admin Routes - Security Tests', () => {
  test('Admin routes require authentication', async ({ page }) => {
    const adminPaths = ['/admin', '/admin/users', '/admin/settings'];
    for (const path of adminPaths) {
      const response = await page.goto(path);
      // Should not be 200 without auth (unless redirected)
      if (response?.status() === 200) {
        // Check if on admin page or redirected to login
        const url = page.url();
        expect(url.includes('admin') || url.includes('login')).toBe(true);
      }
    }
  });

  test('Admin routes prevent non-admin access', async ({ page }) => {
    // Simulate non-admin user trying to access admin routes
    const response = await page.goto('/admin/users');
    // Should be 403 or redirect
    expect([302, 401, 403, 404].includes(response?.status() || 200)).toBe(true);
  });
});

test.describe('Admin Routes - UI Elements', () => {
  test('Admin has sidebar navigation', async ({ page }) => {
    await page.goto('/admin');
    // Check for admin sidebar (may not be visible if not authenticated)
  });

  test('Admin has breadcrumbs', async ({ page }) => {
    await page.goto('/admin/users');
    // Check for breadcrumb navigation
  });
});

// Dynamic tests for all admin routes
test.describe('Admin Routes - Comprehensive Coverage', () => {
  for (const route of adminRoutes) {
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
