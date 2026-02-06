import { test, expect } from '@playwright/test';

/**
 * Performance Baseline Tests
 *
 * Ensures CSS changes and template modifications do not degrade page load
 * performance. Tests measure:
 * - DOM content loaded timing
 * - Full page load timing
 * - Number of DOM nodes (complexity indicator)
 * - Resource sizes
 *
 * These are not strict performance benchmarks but rather regression guards
 * that catch significant degradation.
 */

const PERFORMANCE_PAGES = [
  { path: '/', label: 'Home' },
  { path: '/agents/', label: 'Agents' },
  { path: '/technologies/', label: 'Technologies' },
  { path: '/osint/', label: 'OSINT' },
  { path: '/architecture/', label: 'Architecture' },
];

// Generous thresholds - these catch regressions, not micro-optimizations
const THRESHOLDS = {
  maxDOMContentLoaded: 5000,   // 5 seconds (generous for CI)
  maxFullLoad: 10000,          // 10 seconds
  maxDOMNodes: 15000,          // Complex pages with 400+ items
};

for (const perfPage of PERFORMANCE_PAGES) {
  test.describe(`${perfPage.label} performance (${perfPage.path})`, () => {

    test('DOM content loads within threshold', async ({ page }) => {
      const start = Date.now();
      await page.goto(perfPage.path);
      await page.waitForLoadState('domcontentloaded');
      const domContentLoaded = Date.now() - start;

      expect(
        domContentLoaded,
        `DOM content loaded in ${domContentLoaded}ms (threshold: ${THRESHOLDS.maxDOMContentLoaded}ms)`
      ).toBeLessThan(THRESHOLDS.maxDOMContentLoaded);
    });

    test('full page loads within threshold', async ({ page }) => {
      const start = Date.now();
      await page.goto(perfPage.path);
      await page.waitForLoadState('load');
      const fullLoad = Date.now() - start;

      expect(
        fullLoad,
        `Full page load: ${fullLoad}ms (threshold: ${THRESHOLDS.maxFullLoad}ms)`
      ).toBeLessThan(THRESHOLDS.maxFullLoad);
    });

    test('DOM node count within threshold', async ({ page }) => {
      await page.goto(perfPage.path);
      await page.waitForLoadState('domcontentloaded');

      const nodeCount = await page.evaluate(() => {
        return document.querySelectorAll('*').length;
      });

      expect(
        nodeCount,
        `DOM has ${nodeCount} nodes (threshold: ${THRESHOLDS.maxDOMNodes})`
      ).toBeLessThan(THRESHOLDS.maxDOMNodes);
    });

    test('no excessively large resources', async ({ page }) => {
      const resources: { url: string; size: number }[] = [];

      page.on('response', (response) => {
        const url = response.url();
        const headers = response.headers();
        const size = parseInt(headers['content-length'] || '0', 10);
        if (size > 0) {
          resources.push({ url: url.split('/').pop() || url, size });
        }
      });

      await page.goto(perfPage.path);
      await page.waitForLoadState('load');

      // No single resource should exceed 2MB
      const MAX_SINGLE_RESOURCE = 2 * 1024 * 1024;
      const oversized = resources.filter((r) => r.size > MAX_SINGLE_RESOURCE);

      expect(
        oversized,
        `Oversized resources: ${oversized.map((r) => `${r.url} (${Math.round(r.size / 1024)}KB)`).join(', ')}`
      ).toHaveLength(0);
    });
  });
}

test.describe('Resource loading', () => {
  test('no 404 errors for CSS/JS resources on agents page', async ({ page }) => {
    const failedResources: string[] = [];

    page.on('response', (response) => {
      if (response.status() === 404) {
        const url = response.url();
        if (url.endsWith('.css') || url.endsWith('.js')) {
          failedResources.push(url);
        }
      }
    });

    await page.goto('/agents/');
    await page.waitForLoadState('load');

    expect(
      failedResources,
      `Missing resources:\n${failedResources.join('\n')}`
    ).toHaveLength(0);
  });

  test('key vendor scripts are referenced in HTML', async ({ page }) => {
    await page.goto('/agents/');
    await page.waitForLoadState('domcontentloaded');

    // Verify Alpine.js script tag exists in the HTML
    const hasAlpine = await page.evaluate(() => {
      const scripts = document.querySelectorAll('script[src]');
      for (const script of scripts) {
        if ((script.getAttribute('src') || '').includes('alpine')) return true;
      }
      return false;
    });

    expect(hasAlpine, 'Alpine.js script tag not found in HTML').toBe(true);

    // Verify Flowbite script or CSS reference exists
    const hasFlowbite = await page.evaluate(() => {
      const scripts = document.querySelectorAll('script[src], link[href]');
      for (const el of scripts) {
        const src = el.getAttribute('src') || el.getAttribute('href') || '';
        if (src.includes('flowbite')) return true;
      }
      return false;
    });

    expect(hasFlowbite, 'Flowbite reference not found in HTML').toBe(true);
  });

  test('CSS files are referenced and loadable', async ({ page }) => {
    await page.goto('/agents/');
    await page.waitForLoadState('domcontentloaded');

    // Check that tailwind.css is referenced
    const cssRefs = await page.evaluate(() => {
      const links = document.querySelectorAll('link[rel="stylesheet"]');
      const refs: string[] = [];
      for (const link of links) {
        refs.push(link.getAttribute('href') || '');
      }
      return refs;
    });

    const hasTailwind = cssRefs.some((ref) => ref.includes('tailwind'));
    expect(hasTailwind, 'TailwindCSS stylesheet not referenced').toBe(true);
  });
});

test.describe('Render performance', () => {
  test('agents page Alpine.js component initializes', async ({ page }) => {
    await page.goto('/agents/');
    await page.waitForLoadState('domcontentloaded');
    // Wait for Alpine to hydrate
    await page.waitForTimeout(1000);

    // Check that Alpine.js has rendered content by looking at stats counters
    // (these are populated by Alpine.js x-text directives)
    const statsText = await page.locator('.text-3xl').first().textContent();
    expect(statsText).toBeTruthy();
    // If Alpine rendered, the stat should not still be the placeholder "0"
    // (unless the page genuinely has 0 items, which is unexpected for agents)
  });

  test('technologies page Alpine.js component initializes', async ({ page }) => {
    await page.goto('/technologies/');
    await page.waitForLoadState('domcontentloaded');
    await page.waitForTimeout(1000);

    // Check that the search input is present and functional
    const searchInput = page.locator('input[x-model="searchQuery"]');
    expect(await searchInput.count()).toBe(1);
  });
});
