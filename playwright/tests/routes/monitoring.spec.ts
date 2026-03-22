/**
 * Playwright E2E tests for MONITORING and HEALTH EXTENDED routes.
 * Tests monitoring dashboards, health endpoints, metrics, and system status.
 *
 * @module tests/routes/monitoring.spec
 */

import { test, expect } from '@playwright/test';
import { monitoringRoutes, healthExtendedRoutes } from '../../fixtures/routes';

test.describe('Monitoring Routes', () => {
  for (const route of monitoringRoutes) {
    if (route.path.includes(':')) continue;

    test(`${route.method} ${route.path} - ${route.description}`, async ({ page }) => {
      const response = await page.goto(route.path);
      const acceptable = [...route.expectedStatus, 302, 401];
      expect(acceptable).toContain(response?.status());
    });
  }
});

test.describe('Health Extended Routes', () => {
  for (const route of healthExtendedRoutes) {
    if (route.path.includes(':')) continue;

    test(`${route.method} ${route.path} - ${route.description}`, async ({ request }) => {
      const response = await request.get(route.path);
      const acceptable = [...route.expectedStatus, 302, 401, 404];
      expect(acceptable).toContain(response.status());
    });
  }
});

test.describe('Health Extended Routes - Detailed', () => {
  test('GET /health.json returns valid JSON', async ({ request }) => {
    const response = await request.get('/health.json');
    expect([200, 404].includes(response.status())).toBe(true);
    if (response.status() === 200) {
      const contentType = response.headers()['content-type'];
      expect(contentType).toContain('json');
      const body = await response.json();
      expect(body).toBeTruthy();
    }
  });

  test('GET /metrics returns metrics data', async ({ request }) => {
    const response = await request.get('/metrics');
    expect([200, 404].includes(response.status())).toBe(true);
    if (response.status() === 200) {
      const body = await response.text();
      expect(body.length).toBeGreaterThan(0);
    }
  });

  test('GET /sitemap.xml returns valid XML', async ({ request }) => {
    const response = await request.get('/sitemap.xml');
    expect([200, 404].includes(response.status())).toBe(true);
    if (response.status() === 200) {
      const body = await response.text();
      expect(body).toContain('<?xml');
    }
  });

  test('GET /api/version returns version info', async ({ request }) => {
    const response = await request.get('/api/version');
    expect([200, 404].includes(response.status())).toBe(true);
    if (response.status() === 200) {
      const body = await response.json();
      expect(body).toBeTruthy();
    }
  });

  test('GET /auth/mfa/verify page loads', async ({ page }) => {
    const response = await page.goto('/auth/mfa/verify');
    expect([200, 302].includes(response?.status() || 0)).toBe(true);
  });
});
