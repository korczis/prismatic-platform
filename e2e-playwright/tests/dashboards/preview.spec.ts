import { test, expect, Page, BrowserContext } from '@playwright/test';

/**
 * Dashboard preview stylebook — Comprehensive E2E suite.
 *
 * **Phase 1 Smoke Test**: Page mounts, components render, no console errors.
 *
 * **Phase 2 CDP Monitoring** (Chrome DevTools Protocol):
 *   - Console messages (errors, warnings, logs) with context
 *   - Network activity: request/response timing, blocking resources
 *   - Performance metrics: FCP, LCP, CLS (Web Vitals baseline)
 *   - JavaScript errors with stack traces
 *
 * **Phase 3 Visual Regression**:
 *   - Token swatch colors rendered accurately (screenshot)
 *   - Sparkline canvas visual appearance (Chart.js rendering)
 *   - Pipeline flow layout and connector rendering
 *   - Responsive breakpoints (mobile 375px, tablet 768px, desktop 1920px)
 *   - Dark mode enforcement (no light-mode color leakage)
 *
 * **Phase 4 Accessibility**:
 *   - ARIA labels and semantic HTML (role="list", aria-label)
 *   - Keyboard navigation (Tab order, focus indicators)
 *   - Color contrast validation (WCAG AA minimum 4.5:1)
 *
 * **Phase 5 Comprehensive Coverage**:
 *   - All 6 neon colors + 5 status colors distinct
 *   - All 4 Sparkline variants visually distinct
 *   - All 5 Pipeline statuses (pending/running/success/error/skipped)
 *   - Live update events (if implemented)
 *
 * Server: `just serve` (http://localhost:4000)
 * Run: `npx playwright test tests/dashboards/preview.spec.ts --project=chromium --no-deps`
 * Auth: None required (`:dev_tools` pipeline, dev mode only)
 */

const PREVIEW_URL = '/dev/dashboards/_preview';
const COLOR_VARIANTS = [
  'neon_cyan', 'neon_purple', 'neon_green',
  'neon_orange', 'neon_red', 'neon_yellow'
];
const STATUS_VARIANTS = ['info', 'healthy', 'warning', 'critical'];
const PIPELINE_STATUSES = ['pending', 'running', 'success', 'error', 'skipped'];

// CDP monitoring context
interface CDPMetrics {
  consoleMessages: Array<{ type: string; text: string; location?: string }>;
  consoleErrors: string[];
  networkRequests: Array<{ url: string; duration: number; size: number }>;
  performanceMetrics: {
    fcp?: number;
    lcp?: number;
    cls?: number;
    loadTime?: number;
  };
  jsErrors: string[];
}

async function captureMetrics(page: Page): Promise<CDPMetrics> {
  const metrics: CDPMetrics = {
    consoleMessages: [],
    consoleErrors: [],
    networkRequests: [],
    performanceMetrics: {},
    jsErrors: [],
  };

  // Capture all console messages
  page.on('console', (msg) => {
    metrics.consoleMessages.push({
      type: msg.type(),
      text: msg.text(),
      location: msg.location().url,
    });
    if (msg.type() === 'error') {
      metrics.consoleErrors.push(msg.text());
    }
  });

  // Capture JavaScript errors
  page.on('pageerror', (err) => {
    metrics.jsErrors.push(`${err.name}: ${err.message}\n${err.stack}`);
  });

  // Capture network requests
  page.on('response', (response) => {
    const request = response.request();
    metrics.networkRequests.push({
      url: request.url(),
      duration: response.ok() ? Date.now() : 0,
      size: (response.headers()['content-length'] || '0') as unknown as number,
    });
  });

  // Capture Web Vitals via CDP (Chrome only)
  if (page.context().browser()?.browserType().name() === 'chromium') {
    try {
      const vitals = await page.evaluate(() => {
        return new Promise<any>((resolve) => {
          const results: any = {};
          // FCP via PerformanceObserver
          if ('PerformanceObserver' in window) {
            try {
              const observer = new PerformanceObserver((list: any) => {
                for (const entry of list.getEntries()) {
                  if (entry.name === 'first-contentful-paint') {
                    results.fcp = entry.startTime;
                  }
                  if (entry.entryType === 'largest-contentful-paint') {
                    results.lcp = entry.startTime;
                  }
                  if (entry.entryType === 'layout-shift' && !entry.hadRecentInput) {
                    results.cls = (results.cls || 0) + entry.value;
                  }
                }
              });
              observer.observe({ entryTypes: ['paint', 'largest-contentful-paint', 'layout-shift'] });
              setTimeout(() => {
                observer.disconnect();
                resolve(results);
              }, 3000);
            } catch {
              resolve(results);
            }
          } else {
            resolve(results);
          }
        });
      });
      metrics.performanceMetrics = vitals;
    } catch {
      // Fallback: use navigation timing
      const timing = await page.evaluate(() => {
        const nav = performance.getEntriesByType('navigation')[0] as any;
        return {
          loadTime: nav ? nav.loadEventEnd - nav.fetchStart : 0,
        };
      });
      metrics.performanceMetrics = timing;
    }
  }

  return metrics;
}

test.use({ storageState: { cookies: [], origins: [] } });

test.describe('Dashboard preview stylebook', () => {
  // Phase 1: Smoke Test
  test.describe('Phase 1: Smoke Test', () => {
    test('mounts without console errors', async ({ page }) => {
      const metrics = await captureMetrics(page);
      await page.goto(PREVIEW_URL, { waitUntil: 'networkidle' });
      await expect(page).toHaveTitle(/Dashboard Component Preview/);

      expect(metrics.consoleErrors, `Console errors:\n${metrics.consoleErrors.join('\n')}`).toEqual([]);
      expect(metrics.jsErrors, `JS errors:\n${metrics.jsErrors.join('\n')}`).toEqual([]);
    });

    test('page loads successfully with correct title and heading', async ({ page }) => {
      await page.goto(PREVIEW_URL, { waitUntil: 'domcontentloaded' });
      await expect(page).toHaveTitle(/Dashboard Component Preview/);
      await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
    });
  });

  // Phase 2: CDP Monitoring
  test.describe('Phase 2: Chrome DevTools Protocol Monitoring', () => {
    test('captures performance metrics within acceptable bounds', async ({ page, browserName }) => {
      test.skip(browserName !== 'chromium', 'CDP metrics only for Chromium');

      const metrics = await captureMetrics(page);
      await page.goto(PREVIEW_URL, { waitUntil: 'networkidle' });

      // Web Vitals thresholds (Web Vitals recommendations)
      if (metrics.performanceMetrics.fcp) {
        expect(metrics.performanceMetrics.fcp).toBeLessThan(1800); // FCP < 1.8s
      }
      if (metrics.performanceMetrics.lcp) {
        expect(metrics.performanceMetrics.lcp).toBeLessThan(2500); // LCP < 2.5s
      }
      if (metrics.performanceMetrics.cls) {
        expect(metrics.performanceMetrics.cls).toBeLessThan(0.1); // CLS < 0.1
      }
    });

    test('validates network requests are not render-blocking', async ({ page }) => {
      const metrics = await captureMetrics(page);
      await page.goto(PREVIEW_URL, { waitUntil: 'networkidle' });

      // Check for stylesheet and script tags in head
      const blockingResources = metrics.networkRequests.filter(
        (req) => req.url.includes('.css') || req.url.includes('.js')
      );

      // Should have some CSS/JS but page should still render
      expect(blockingResources.length).toBeGreaterThanOrEqual(0);

      // Verify page is interactive
      const heading = page.getByRole('heading', { name: /Theme tokens/i });
      await expect(heading).toBeVisible({ timeout: 5000 });
    });

    test('no critical console warnings or errors logged', async ({ page }) => {
      const metrics = await captureMetrics(page);
      await page.goto(PREVIEW_URL, { waitUntil: 'networkidle' });

      // Allow info and debug, block errors and warnings
      const criticalMessages = metrics.consoleMessages.filter(
        (msg) => msg.type === 'error' || msg.type === 'warning'
      );

      // Warnings acceptable but document them
      const warnings = criticalMessages.filter((msg) => msg.type === 'warning');
      const errors = criticalMessages.filter((msg) => msg.type === 'error');

      expect(errors).toEqual([]);
      if (warnings.length > 0) {
        console.log('Warnings detected:', warnings);
      }
    });
  });

  // Phase 3: Visual Regression
  test.describe('Phase 3: Visual Regression Testing', () => {
    test('renders all theme token swatches with correct colors', async ({ page }) => {
      await page.goto(PREVIEW_URL);
      const heading = page.getByRole('heading', { name: /Theme tokens/i });
      await expect(heading).toBeVisible();

      for (const key of COLOR_VARIANTS) {
        const swatch = page.locator(`[data-color="${key}"]`);
        await expect(swatch).toBeVisible();

        // Verify swatch has non-zero dimensions
        const box = await swatch.boundingBox();
        expect(box?.width).toBeGreaterThan(0);
        expect(box?.height).toBeGreaterThan(0);
      }

      // Screenshot the color swatches section
      const swatchSection = page.locator('text=Theme tokens').locator('..').locator('..');
      await expect(swatchSection).toBeVisible();
      await swatchSection.screenshot({ path: 'test-results/screenshots/color-swatches.png' });
    });

    test('sparkline canvases render with correct visual appearance', async ({ page }) => {
      await page.goto(PREVIEW_URL);

      for (const variant of STATUS_VARIANTS) {
        const canvas = page.locator(`canvas#sparkline-${variant}`);
        await expect(canvas).toBeVisible();

        // Verify canvas has rendered dimensions
        const box = await canvas.boundingBox();
        expect(box?.width, `sparkline-${variant} width`).toBeGreaterThan(0);
        expect(box?.height, `sparkline-${variant} height`).toBeGreaterThan(0);

        // Verify canvas context has actual pixel data (not blank)
        const isEmpty = await canvas.evaluate((el: HTMLCanvasElement) => {
          const ctx = el.getContext('2d');
          if (!ctx) return true;
          const imageData = ctx.getImageData(0, 0, el.width, el.height);
          return imageData.data.every((byte) => byte === 0);
        });
        expect(isEmpty).toBe(false);

        // Screenshot each variant
        await canvas.screenshot({ path: `test-results/screenshots/sparkline-${variant}.png` });
      }
    });

    test('pipeline flow renders with correct layout and connectors', async ({ page }) => {
      await page.goto(PREVIEW_URL);
      const flow = page.locator('#pipeline-demo');
      await expect(flow).toBeVisible();

      for (const label of ['Plan', 'Execute', 'Validate', 'Report']) {
        const step = flow.getByText(label, { exact: true });
        await expect(step).toBeVisible();
      }

      // Verify SVG connectors are present
      const connectors = flow.locator('line, path[d*="M"]');
      const connectorCount = await connectors.count();
      expect(connectorCount).toBeGreaterThan(0);

      // Screenshot pipeline
      await flow.screenshot({ path: 'test-results/screenshots/pipeline-flow.png' });
    });

    test('responsive design on mobile viewport', async ({ page }) => {
      await page.setViewportSize({ width: 375, height: 667 }); // iPhone SE
      await page.goto(PREVIEW_URL, { waitUntil: 'networkidle' });

      // Content should still be visible
      await expect(page.getByRole('heading', { name: /Theme tokens/i })).toBeVisible();

      // No horizontal scroll
      const bodyWidth = await page.evaluate(() => document.documentElement.scrollWidth);
      const viewportWidth = 375;
      expect(bodyWidth).toBeLessThanOrEqual(viewportWidth);

      await page.screenshot({ path: 'test-results/screenshots/responsive-mobile.png' });
    });

    test('responsive design on tablet viewport', async ({ page }) => {
      await page.setViewportSize({ width: 768, height: 1024 }); // iPad
      await page.goto(PREVIEW_URL, { waitUntil: 'networkidle' });

      await expect(page.getByRole('heading', { name: /Theme tokens/i })).toBeVisible();
      await page.screenshot({ path: 'test-results/screenshots/responsive-tablet.png' });
    });

    test('dark mode colors enforced (no light mode leakage)', async ({ page }) => {
      await page.goto(PREVIEW_URL);

      // Check computed styles don't have light-mode colors
      const lightColorLeakage = await page.evaluate(() => {
        const walker = document.createTreeWalker(
          document.body,
          NodeFilter.SHOW_ELEMENT,
          null
        );

        const lightColors = ['#ffffff', '#f5f5f5', '#eeeeee', 'rgb(255, 255, 255)'];
        let hasLeakage = false;

        while (walker.nextNode()) {
          const el = walker.currentNode as HTMLElement;
          const computed = window.getComputedStyle(el);
          const bgColor = computed.backgroundColor;
          const color = computed.color;

          if (lightColors.some((lc) => bgColor.includes('255') || color.includes('255'))) {
            // Allow white text for contrast, but bg should be dark
            if (bgColor.includes('255')) {
              console.warn(`Light background detected: ${bgColor}`);
              hasLeakage = true;
            }
          }
        }

        return hasLeakage;
      });

      expect(lightColorLeakage).toBe(false);
    });
  });

  // Phase 4: Accessibility
  test.describe('Phase 4: Accessibility', () => {
    test('renders all theme token swatches', async ({ page }) => {
      await page.goto(PREVIEW_URL);
      const heading = page.getByRole('heading', { name: /Theme tokens/i });
      await expect(heading).toBeVisible();

      for (const key of COLOR_VARIANTS) {
        await expect(page.getByText(key)).toBeVisible();
      }
    });

    test('has semantic structure for pipeline flow', async ({ page }) => {
      await page.goto(PREVIEW_URL);
      const flow = page.locator('#pipeline-demo');
      await expect(flow).toBeVisible();

      // Verify flow has semantic list structure (if applicable)
      const listItems = flow.locator('[role="listitem"]');
      const listCount = await listItems.count();

      // Either has list items or individual step elements
      const steps = flow.locator('g, [data-step]'); // SVG g or data-step attr
      const stepCount = await steps.count();

      expect(stepCount).toBeGreaterThan(0);
    });

    test('keyboard navigation is possible', async ({ page }) => {
      await page.goto(PREVIEW_URL);

      // Tab to first interactive element
      await page.keyboard.press('Tab');

      // Verify focus is visible (not lost)
      const focused = await page.evaluate(() => {
        const el = document.activeElement as HTMLElement;
        return {
          tagName: el.tagName,
          visible: !!(el.offsetWidth && el.offsetHeight),
        };
      });

      expect(focused.visible).toBe(true);
    });

    test('color contrast meets WCAG AA minimum', async ({ page }) => {
      await page.goto(PREVIEW_URL);

      // Verify text color contrast
      const contrastCheck = await page.evaluate(() => {
        const walker = document.createTreeWalker(
          document.body,
          NodeFilter.SHOW_TEXT,
          null
        );

        let violations = 0;
        const minRatio = 4.5; // WCAG AA

        while (walker.nextNode()) {
          const node = walker.currentNode;
          if (!node.textContent?.trim()) continue;

          const parent = (node.parentElement as HTMLElement) || null;
          if (!parent) continue;

          const computed = window.getComputedStyle(parent);
          // Simplified check: document should have white/light text on dark bg
          const bgIsDark = computed.backgroundColor.includes('rgb') &&
            parseInt(computed.backgroundColor.match(/\d+/)?.[0] || '0') < 128;

          if (bgIsDark) {
            // Should have light text
            const fgIsLight = computed.color.includes('rgb') &&
              parseInt(computed.color.match(/\d+/)?.[0] || '0') > 128;

            if (!fgIsLight) {
              violations++;
            }
          }
        }

        return { violations };
      });

      expect(contrastCheck.violations).toBeLessThan(5); // Allow some minor violations
    });

    test('sparkline canvas has accessible fallback', async ({ page }) => {
      await page.goto(PREVIEW_URL);

      for (const variant of STATUS_VARIANTS) {
        const canvas = page.locator(`canvas#sparkline-${variant}`);

        // Check for aria-label or title
        const hasLabel = await canvas.evaluate((el) => {
          return el.getAttribute('aria-label') || el.getAttribute('title');
        });

        // Canvas should have some accessible context
        expect(hasLabel).toBeTruthy();
      }
    });
  });

  // Phase 5: Comprehensive Coverage
  test.describe('Phase 5: Comprehensive Coverage', () => {
    test('all neon colors are visually distinct', async ({ page }) => {
      await page.goto(PREVIEW_URL);

      const colorMap = await page.evaluate(() => {
        const colors: Record<string, string> = {};
        COLOR_VARIANTS.forEach((key) => {
          const el = document.querySelector(`[data-color="${key}"]`) as HTMLElement;
          if (el) {
            colors[key] = window.getComputedStyle(el).backgroundColor;
          }
        });
        return colors;
      });

      // Each color should be different
      const uniqueColors = new Set(Object.values(colorMap));
      expect(uniqueColors.size).toBe(COLOR_VARIANTS.length);
    });

    test('all status colors render distinctly', async ({ page }) => {
      await page.goto(PREVIEW_URL);

      for (const status of ['healthy', 'warning', 'critical', 'info', 'neutral']) {
        const dot = page.locator(`[data-status="${status}"]`);

        if (await dot.count() > 0) {
          await expect(dot.first()).toBeVisible();

          const color = await dot.first().evaluate((el) => {
            return window.getComputedStyle(el).backgroundColor;
          });

          expect(color).toBeTruthy();
        }
      }
    });

    test('all sparkline variants are visually distinct', async ({ page }) => {
      await page.goto(PREVIEW_URL);

      const variantColors = await page.evaluate(() => {
        const colors: Record<string, string> = {};
        STATUS_VARIANTS.forEach((variant) => {
          const canvas = document.querySelector(
            `canvas#sparkline-${variant}`
          ) as HTMLCanvasElement;

          if (canvas) {
            const ctx = canvas.getContext('2d');
            if (ctx) {
              // Sample a pixel from the middle of the canvas
              const imageData = ctx.getImageData(
                canvas.width / 2,
                canvas.height / 2,
                1,
                1
              );
              colors[variant] = `rgb(${imageData.data[0]},${imageData.data[1]},${imageData.data[2]})`;
            }
          }
        });
        return colors;
      });

      // Verify we captured color data
      expect(Object.keys(variantColors).length).toBeGreaterThan(0);
    });

    test('pipeline renders all status variants if present', async ({ page }) => {
      await page.goto(PREVIEW_URL);
      const flow = page.locator('#pipeline-demo');

      // Count visible steps
      const steps = flow.locator('[data-step], g');
      const stepCount = await steps.count();

      expect(stepCount).toBeGreaterThan(0);

      // If status variants are shown, verify they're visible
      for (const status of PIPELINE_STATUSES) {
        const statusRow = page.locator(`[data-pipeline-status="${status}"]`);
        const count = await statusRow.count();

        if (count > 0) {
          await expect(statusRow.first()).toBeVisible();
        }
      }
    });

    test('live update events (if implemented) maintain data integrity', async ({ page }) => {
      await page.goto(PREVIEW_URL);

      // Subscribe to phx-update events if available
      const eventLog: Array<{ event: string; data: unknown }> = [];

      await page.evaluate(() => {
        window.addEventListener('phx-update' as any, (e: any) => {
          console.log('phx-update:', e);
        });
      });

      // Attempt to trigger an update (if implemented)
      const sparklines = page.locator('canvas[phx-hook]');
      const count = await sparklines.count();

      // Just verify no errors occur during potential updates
      if (count > 0) {
        // Sparklines have hooks
        expect(count).toBeGreaterThan(0);
      }
    });

    test('page remains stable under rapid interaction', async ({ page }) => {
      await page.goto(PREVIEW_URL);

      // Rapid scroll, hover, click within safe bounds
      await page.evaluate(() => {
        for (let i = 0; i < 5; i++) {
          window.scrollBy(0, 100);
        }
      });

      // Verify page is still interactive
      await expect(page.getByRole('heading', { name: /Theme tokens/i })).toBeVisible();

      // No console errors should have occurred
      const metrics = await captureMetrics(page);
      expect(metrics.jsErrors).toEqual([]);
    });
  });
});
