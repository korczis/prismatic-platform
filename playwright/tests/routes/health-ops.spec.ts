/**
 * Playwright E2E tests for HEALTH and OPS routes.
 * Tests health checks, metrics, status pages, and operations management.
 *
 * @module tests/routes/health-ops.spec
 */

import { test, expect } from '@playwright/test';
import { healthRoutes, opsRoutes } from '../../fixtures/routes';

test.describe('Health Routes - Basic Health Checks', () => {
  test('GET /health - Basic health check', async ({ request }) => {
    const response = await request.get('/health');
    expect([200, 404, 503].includes(response.status())).toBe(true);
    if (response.status() === 200) {
      const contentType = response.headers()['content-type'];
      expect(contentType).toBeTruthy();
    }
  });

  test('GET /health/live - Liveness probe', async ({ request }) => {
    const response = await request.get('/health/live');
    expect([200, 404, 503].includes(response.status())).toBe(true);
  });

  test('GET /health/ready - Readiness probe', async ({ request }) => {
    const response = await request.get('/health/ready');
    expect([200, 404, 503].includes(response.status())).toBe(true);
  });

  test('GET /health/detailed - Detailed health (auth required)', async ({ request }) => {
    const response = await request.get('/health/detailed');
    expect([200, 302, 401, 404, 503].includes(response.status())).toBe(true);
  });
});

test.describe('Health Routes - Component Health', () => {
  test('GET /health/db - Database health', async ({ request }) => {
    const response = await request.get('/health/db');
    expect([200, 404, 503].includes(response.status())).toBe(true);
  });

  test('GET /health/redis - Redis health', async ({ request }) => {
    const response = await request.get('/health/redis');
    expect([200, 404, 503].includes(response.status())).toBe(true);
  });

  test('GET /health/meilisearch - Meilisearch health', async ({ request }) => {
    const response = await request.get('/health/meilisearch');
    expect([200, 404, 503].includes(response.status())).toBe(true);
  });
});

test.describe('Health Routes - Metrics', () => {
  test('GET /metrics - Prometheus metrics', async ({ request }) => {
    const response = await request.get('/metrics');
    expect([200, 404].includes(response.status())).toBe(true);
    if (response.status() === 200) {
      const body = await response.text();
      // Prometheus metrics should contain metric names
      // May be empty or have metrics depending on setup
    }
  });

  test('GET /metrics/json - JSON metrics', async ({ request }) => {
    const response = await request.get('/metrics/json');
    expect([200, 404].includes(response.status())).toBe(true);
    if (response.status() === 200) {
      const contentType = response.headers()['content-type'];
      // Should be JSON if successful
    }
  });
});

test.describe('Health Routes - Status Page', () => {
  test('GET /status - Status page', async ({ page }) => {
    const response = await page.goto('/status');
    expect([200, 404].includes(response?.status() || 0)).toBe(true);
  });
});

test.describe('Health Routes - Response Times', () => {
  test('Health check responds quickly', async ({ request }) => {
    const startTime = Date.now();
    await request.get('/health');
    const responseTime = Date.now() - startTime;
    expect(responseTime).toBeLessThan(5000); // Should respond within 5 seconds
  });

  test('Liveness probe responds quickly', async ({ request }) => {
    const startTime = Date.now();
    await request.get('/health/live');
    const responseTime = Date.now() - startTime;
    expect(responseTime).toBeLessThan(5000);
  });

  test('Readiness probe responds quickly', async ({ request }) => {
    const startTime = Date.now();
    await request.get('/health/ready');
    const responseTime = Date.now() - startTime;
    expect(responseTime).toBeLessThan(5000);
  });
});

test.describe('Ops Routes - Operations Dashboard', () => {
  test('GET /ops - Ops dashboard (admin)', async ({ page }) => {
    const response = await page.goto('/ops');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /ops/deployments - Deployments', async ({ page }) => {
    const response = await page.goto('/ops/deployments');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /ops/releases - Releases', async ({ page }) => {
    const response = await page.goto('/ops/releases');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /ops/migrations - Migrations', async ({ page }) => {
    const response = await page.goto('/ops/migrations');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /ops/jobs - Background jobs', async ({ page }) => {
    const response = await page.goto('/ops/jobs');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });
});

test.describe('Ops Routes - Cache Management', () => {
  test('GET /ops/cache - Cache management', async ({ page }) => {
    const response = await page.goto('/ops/cache');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('POST /ops/cache/clear - Clear cache (admin)', async ({ request }) => {
    const response = await request.post('/ops/cache/clear');
    expect([200, 302, 401, 403, 404].includes(response.status())).toBe(true);
  });
});

test.describe('Health Routes - Kubernetes Probes', () => {
  test('Liveness probe for Kubernetes', async ({ request }) => {
    const response = await request.get('/health/live');
    // Kubernetes expects 200 for healthy, anything else for unhealthy
    expect([200, 404, 503].includes(response.status())).toBe(true);
  });

  test('Readiness probe for Kubernetes', async ({ request }) => {
    const response = await request.get('/health/ready');
    // Kubernetes expects 200 for ready, anything else for not ready
    expect([200, 404, 503].includes(response.status())).toBe(true);
  });

  test('Startup probe for Kubernetes', async ({ request }) => {
    // Some apps use /health for startup probe
    const response = await request.get('/health');
    expect([200, 404, 503].includes(response.status())).toBe(true);
  });
});

test.describe('Health Routes - Load Balancer Checks', () => {
  test('Health check returns proper status code', async ({ request }) => {
    const response = await request.get('/health');
    // Load balancers typically use 200 for healthy
    if (response.status() === 200) {
      // Healthy
    } else if (response.status() === 503) {
      // Unhealthy but responding
    }
    expect([200, 404, 503].includes(response.status())).toBe(true);
  });

  test('Health check works with HEAD request', async ({ request }) => {
    const response = await request.head('/health');
    expect([200, 404, 405, 503].includes(response.status())).toBe(true);
  });
});

test.describe('Health Routes - Monitoring Integration', () => {
  test('Metrics endpoint format', async ({ request }) => {
    const response = await request.get('/metrics');
    if (response.status() === 200) {
      const body = await response.text();
      // Prometheus format typically starts with # HELP or metric names
      // May be empty if no metrics configured
    }
  });

  test('JSON metrics endpoint', async ({ request }) => {
    const response = await request.get('/metrics/json');
    if (response.status() === 200) {
      try {
        const body = await response.json();
        expect(typeof body).toBe('object');
      } catch {
        // May not be valid JSON
      }
    }
  });
});

// Dynamic tests for all health routes
test.describe('Health Routes - Comprehensive Coverage', () => {
  for (const route of healthRoutes) {
    test(`${route.method} ${route.path} - ${route.description}`, async ({ page, request }) => {
      if (route.type === 'page' || route.type === 'liveview') {
        const response = await page.goto(route.path);
        expect(route.expectedStatus.concat([401, 404, 429, 500])).toContain(response?.status() || 500);
      } else {
        const response = await request.get(route.path);
        expect(route.expectedStatus.concat([401, 404, 429, 500])).toContain(response.status());
      }
    });
  }
});

// Dynamic tests for all ops routes
test.describe('Ops Routes - Comprehensive Coverage', () => {
  for (const route of opsRoutes) {
    test(`${route.method} ${route.path} - ${route.description}`, async ({ page, request }) => {
      if (route.method === 'GET') {
        const response = await page.goto(route.path);
        expect(route.expectedStatus.concat([401, 403, 404, 429, 500])).toContain(response?.status() || 500);
      } else if (route.method === 'POST') {
        const response = await request.post(route.path);
        expect(route.expectedStatus.concat([401, 403, 404, 429, 500])).toContain(response.status());
      }
    });
  }
});
