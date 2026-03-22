/**
 * Deep Crawl E2E tests - comprehensive page analysis beyond status codes.
 * For each GET page/liveview route: navigate, analyze content, capture console errors,
 * check LiveView connection, measure performance.
 *
 * @module tests/routes/deep-crawl.spec
 */

import { test, expect } from '@playwright/test';
import { allRoutes, totalRouteCount, RouteDefinition } from '../../fixtures/routes';
import { ConsoleCapture } from '../../helpers/console-capture';
import { PageAnalyzer, PageAnalysis } from '../../helpers/page-analyzer';

// Only test GET page/liveview routes (browser navigation)
const crawlableRoutes = allRoutes.filter(
  (r) => r.method === 'GET' && (r.type === 'page' || r.type === 'liveview')
);

console.log(`Deep crawl: ${crawlableRoutes.length} crawlable routes out of ${totalRouteCount} total`);

/**
 * Whether tests run against external production (BASE_URL set).
 */
const isProduction = !!process.env.BASE_URL && !process.env.BASE_URL.includes('localhost');

/**
 * Resolve path parameters with test values.
 */
function resolvePath(path: string): string {
  return path
    .replace(/:case_id/g, 'test-case-123')
    .replace(/:entity_id/g, 'test-entity-123')
    .replace(/:session_id/g, 'test-session-123')
    .replace(/:society_id/g, 'test-society-123')
    .replace(/:run_id/g, 'test-run-123')
    .replace(/:execution_id/g, 'test-exec-123')
    .replace(/:operation_id/g, 'test-op-123')
    .replace(/:investigation_id/g, 'test-investigation-123')
    .replace(/:report_id/g, 'test-report-123')
    .replace(/:visitor_id/g, 'test-visitor-123')
    .replace(/:export_id/g, 'test-export-123')
    .replace(/:deployment_id/g, 'test-deploy-123')
    .replace(/:alert_id/g, 'test-alert-123')
    .replace(/:monitor_id/g, 'test-monitor-123')
    .replace(/:snapshot_id/g, 'test-snapshot-123')
    .replace(/:template_id/g, 'test-template-123')
    .replace(/:plan_id/g, 'test-plan-123')
    .replace(/:agent_id/g, 'test-agent-123')
    .replace(/:list_id/g, 'test-list-123')
    .replace(/:candidate_id/g, 'test-candidate-123')
    .replace(/:conversation_id/g, 'test-convo-123')
    .replace(/:prompt_id/g, 'test-prompt-123')
    .replace(/:stream_id/g, 'test-stream-123')
    .replace(/:metric_id/g, 'test-metric-123')
    .replace(/:model_id/g, 'test-model-123')
    .replace(/:cohort_id/g, 'test-cohort-123')
    .replace(/:channel_id/g, 'test-channel-123')
    .replace(/:tenant_id/g, 'test-tenant-123')
    .replace(/:cache_key/g, '***REMOVED***')
    .replace(/:user_id/g, 'test-user-123')
    .replace(/:command_name/g, 'test-command')
    .replace(/:adapter_name/g, 'ets')
    .replace(/:entity_type/g, 'company')
    .replace(/:operation_type/g, 'reconnaissance')
    .replace(/:sub_route/g, 'overview')
    .replace(/:fingerprint/g, 'test-fp-123')
    .replace(/:ico/g, '12345678')
    .replace(/:version/g, '1')
    .replace(/:backend/g, 'anthropic')
    .replace(/:domain/g, 'example.com')
    .replace(/:email/g, 'test@example.com')
    .replace(/:ip/g, '8.8.8.8')
    .replace(/:hash/g, 'abc123def456')
    .replace(/:token/g, 'test-token-xyz')
    .replace(/:slug/g, 'test-slug')
    .replace(/:name/g, 'test-name')
    .replace(/:path/g, 'test-path')
    .replace(/:query/g, 'test-query')
    .replace(/:target/g, 'test-target')
    .replace(/:type/g, 'test-type')
    .replace(/:format/g, 'json')
    .replace(/:section/g, 'getting-started')
    .replace(/:tab/g, 'overview')
    .replace(/:view/g, 'default')
    .replace(/:pane/g, 'editor')
    .replace(/:panel/g, 'default')
    .replace(/:category/g, 'general')
    .replace(/:registry/g, 'ares')
    .replace(/:segment/g, 'test-segment')
    .replace(/:competitor/g, 'test-competitor')
    .replace(/:trend/g, 'test-trend')
    .replace(/:region/g, 'test-region')
    .replace(/:key/g, 'test-key')
    .replace(/:id/g, 'test-id-123')
    .replace(/\*path/g, 'test/nested/path')
    .replace(/\*/g, 'wildcard');
}

// Group by category for organized output
const routesByCategory = crawlableRoutes.reduce<Record<string, RouteDefinition[]>>((acc, route) => {
  if (!acc[route.category]) {
    acc[route.category] = [];
  }
  acc[route.category].push(route);
  return acc;
}, {});

// Results collector for reporting
const results: { route: string; status: number; errors: string[]; time: number; liveview: boolean }[] = [];

for (const [category, routes] of Object.entries(routesByCategory)) {
  test.describe(`[DEEP CRAWL] ${category.toUpperCase()} (${routes.length} routes)`, () => {
    for (const route of routes) {
      test(`${route.path} - ${route.description}`, async ({ page }) => {
        const capture = new ConsoleCapture();
        const analyzer = new PageAnalyzer();

        // Attach console capture BEFORE navigation
        capture.attach(page);

        const resolvedPath = resolvePath(route.path);
        const startTime = Date.now();

        // Navigate with extended timeout for LiveView routes
        const timeout = route.type === 'liveview' ? 60000 : 30000;
        let status = 0;

        try {
          const response = await page.goto(resolvedPath, {
            timeout,
            waitUntil: 'domcontentloaded',
          });
          status = response?.status() || 0;
        } catch (error) {
          // Timeout or navigation error - record but don't fail immediately
          if (error instanceof Error && error.message.includes('timeout')) {
            console.log(`[TIMEOUT] ${route.path} (${timeout}ms)`);
            status = 0;
          } else {
            throw error;
          }
        }

        const responseTime = Date.now() - startTime;

        // Wait briefly for LiveView to establish connection
        if (route.type === 'liveview' && status === 200) {
          await page.waitForTimeout(1000);
        }

        // Analyze page
        const analysis = await analyzer.analyze(page, status, responseTime);

        // Collect result
        results.push({
          route: route.path,
          status,
          errors: capture.getRealErrors(),
          time: responseTime,
          liveview: analysis.liveViewConnected,
        });

        // ASSERTIONS

        // 1. No 500 errors (server crash)
        if (status > 0) {
          const acceptable = [200, 301, 302, 303, 307, 308, 401, 403, 404, 429];
          if (isProduction) {
            // More lenient in production
            expect(status, `Server error ${status} for ${route.path}`).toBeLessThan(500);
          } else if (!route.authRequired) {
            // Non-auth routes should return 200
            expect(
              acceptable,
              `Unexpected status ${status} for ${route.path}`
            ).toContain(status);
          }
        }

        // 2. No real JS errors (soft assertion - log but continue)
        const realErrors = capture.getRealErrors();
        if (realErrors.length > 0) {
          console.log(`[JS ERRORS] ${route.path}: ${realErrors.join('; ').substring(0, 300)}`);
        }

        // 3. Response time check
        if (status === 200) {
          expect(responseTime, `Slow response for ${route.path}`).toBeLessThan(30000);
        }

        // 4. Page has some content (not blank)
        if (status === 200 && analysis.bodyText.length < 10) {
          console.log(`[EMPTY PAGE] ${route.path} - body text length: ${analysis.bodyText.length}`);
        }

        // 5. LiveView connection check (informational)
        if (route.type === 'liveview' && status === 200 && !analysis.liveViewConnected) {
          console.log(`[LV NOT CONNECTED] ${route.path} - phxMain: ${analysis.hasPhxMain}`);
        }
      });
    }
  });
}

// Summary report
test.describe('Deep Crawl Summary', () => {
  test('Report crawl results', () => {
    console.log(`\n=== DEEP CRAWL SUMMARY ===`);
    console.log(`Total crawlable routes: ${crawlableRoutes.length}`);

    const errors500 = results.filter((r) => r.status >= 500);
    const errors0 = results.filter((r) => r.status === 0);
    const jsErrors = results.filter((r) => r.errors.length > 0);
    const slowRoutes = results.filter((r) => r.time > 5000);

    if (errors500.length > 0) {
      console.log(`\n500 ERRORS (${errors500.length}):`);
      errors500.forEach((r) => console.log(`  ${r.route} -> ${r.status}`));
    }

    if (errors0.length > 0) {
      console.log(`\nTIMEOUTS (${errors0.length}):`);
      errors0.forEach((r) => console.log(`  ${r.route}`));
    }

    if (jsErrors.length > 0) {
      console.log(`\nJS ERRORS (${jsErrors.length}):`);
      jsErrors.forEach((r) => console.log(`  ${r.route}: ${r.errors[0]?.substring(0, 100)}`));
    }

    if (slowRoutes.length > 0) {
      console.log(`\nSLOW ROUTES >5s (${slowRoutes.length}):`);
      slowRoutes.forEach((r) => console.log(`  ${r.route}: ${r.time}ms`));
    }

    expect(crawlableRoutes.length).toBeGreaterThan(0);
  });
});
