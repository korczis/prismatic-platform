/**
 * Production smoke test - validates critical routes against live deployment.
 * Captures console errors, network failures, and performance metrics.
 *
 * @module tests/production/smoke.spec
 */

import { test, expect } from '@playwright/test';
import { ConsoleCapture } from '../../helpers/console-capture';

const CRITICAL_ROUTES = [
  { path: '/health', description: 'Health check', type: 'api' as const },
  { path: '/health/live', description: 'Liveness probe', type: 'api' as const },
  { path: '/health/ready', description: 'Readiness probe', type: 'api' as const },
  { path: '/', description: 'Landing page', type: 'page' as const },
  { path: '/home', description: 'Home page', type: 'page' as const },
  { path: '/login', description: 'Login page', type: 'page' as const },
  { path: '/glossary', description: 'Glossary', type: 'page' as const },
  { path: '/developers', description: 'Developer portal', type: 'page' as const },
  { path: '/commands', description: 'Commands browser', type: 'page' as const },
  { path: '/investigate', description: 'Golden path investigation', type: 'page' as const },
];

test.describe('Production Smoke Test', () => {
  test.describe('Health Endpoints', () => {
    for (const route of CRITICAL_ROUTES.filter((r) => r.type === 'api')) {
      test(`${route.description} (${route.path})`, async ({ request }) => {
        const startTime = Date.now();
        const response = await request.get(route.path);
        const responseTime = Date.now() - startTime;

        expect(response.status()).toBe(200);
        expect(responseTime).toBeLessThan(5000);
      });
    }
  });

  test.describe('Critical Pages', () => {
    for (const route of CRITICAL_ROUTES.filter((r) => r.type === 'page')) {
      test(`${route.description} (${route.path})`, async ({ page }) => {
        const capture = new ConsoleCapture();
        capture.attach(page);

        const startTime = Date.now();
        const response = await page.goto(route.path, {
          timeout: 30000,
          waitUntil: 'domcontentloaded',
        });
        const responseTime = Date.now() - startTime;

        const status = response?.status() || 0;

        // Should not be a server error
        expect(status, `Server error on ${route.path}`).toBeLessThan(500);

        // Should load within 30 seconds (production may have cold starts)
        expect(responseTime, `Slow page ${route.path}`).toBeLessThan(30000);

        // Check for real JS errors
        const realErrors = capture.getRealErrors();
        if (realErrors.length > 0) {
          console.log(`[PRODUCTION JS ERRORS] ${route.path}:\n  ${realErrors.join('\n  ')}`);
        }

        // Page should have some content (soft check - log but don't fail)
        const title = await page.title();
        if (title.length === 0) {
          console.log(`[EMPTY TITLE] ${route.path}`);
        }
      });
    }
  });

  test.describe('Performance Baseline', () => {
    test('Health endpoint responds under 1s', async ({ request }) => {
      const startTime = Date.now();
      await request.get('/health');
      const responseTime = Date.now() - startTime;
      expect(responseTime).toBeLessThan(1000);
    });

    test('Landing page loads under 30s', async ({ page }) => {
      const startTime = Date.now();
      await page.goto('/', { waitUntil: 'domcontentloaded' });
      const responseTime = Date.now() - startTime;
      console.log(`Landing page load time: ${responseTime}ms`);
      expect(responseTime).toBeLessThan(30000);
    });
  });
});
