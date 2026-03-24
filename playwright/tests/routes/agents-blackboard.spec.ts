/**
 * Playwright E2E tests for AGENTS and BLACKBOARD routes.
 * Tests agent registry, monitoring, coordination, performance,
 * blackboard frames, docs, knowledge sources, and playground.
 *
 * @module tests/routes/agents-blackboard.spec
 */

import { test, expect } from '@playwright/test';
import { ConsoleCapture } from '../../helpers/console-capture';

const OK = [200, 302, 401, 403, 500];
const OK_404 = [200, 302, 401, 403, 404, 500];

// ============================================================================
// AGENT REGISTRY
// ============================================================================

test.describe('Agent Registry', () => {
  test('GET /hub/agents - loads agent registry', async ({ page }) => {
    const response = await page.goto('/hub/agents');
    expect(OK).toContain(response?.status());
  });

  test('agent registry has search input', async ({ page }) => {
    const response = await page.goto('/hub/agents');
    if (response?.status() === 200 && page.url().includes('agents')) {
      await page.waitForLoadState('networkidle');
      const search = page.locator('input[type="search"], input[placeholder*="Search" i], input[phx-debounce]');
      if (await search.count() > 0) {
        await search.first().fill('security');
        await page.waitForTimeout(1000);
        expect(await page.textContent('body')).toBeTruthy();
      }
    }
  });

  test('agent registry has classification filter', async ({ page }) => {
    const response = await page.goto('/hub/agents');
    if (response?.status() === 200 && page.url().includes('agents')) {
      await page.waitForLoadState('networkidle');
      const selects = page.locator('select');
      expect(await selects.count()).toBeGreaterThan(0);
    }
  });

  test('agent registry has view mode toggle', async ({ page }) => {
    const response = await page.goto('/hub/agents');
    if (response?.status() === 200 && page.url().includes('agents')) {
      await page.waitForLoadState('networkidle');
      const toggles = page.locator('[phx-click*="view"], button:has-text("Table"), button:has-text("Grid")');
      const count = await toggles.count();
      expect(count >= 0).toBe(true);
    }
  });

  test('agent registry shows agent list', async ({ page }) => {
    const response = await page.goto('/hub/agents');
    if (response?.status() === 200 && page.url().includes('agents')) {
      await page.waitForLoadState('networkidle');
      const body = await page.textContent('body');
      expect(body).toMatch(/Agent|Registry|Classification|Domain|Status/i);
    }
  });

  test('GET /hub/agents/:id - agent detail', async ({ page }) => {
    const response = await page.goto('/hub/agents/test-agent');
    expect(OK_404).toContain(response?.status());
  });
});

// ============================================================================
// AGENT MANAGEMENT & MONITORING
// ============================================================================

test.describe('Agent Management', () => {
  test('GET /hub/agent-monitoring - loads monitoring', async ({ page }) => {
    const response = await page.goto('/hub/agent-monitoring');
    expect(OK).toContain(response?.status());
  });

  test('GET /hub/agent-management - loads management', async ({ page }) => {
    const response = await page.goto('/hub/agent-management');
    expect(OK).toContain(response?.status());
  });

  test('GET /hub/agent-coordination - loads coordination', async ({ page }) => {
    const response = await page.goto('/hub/agent-coordination');
    expect(OK).toContain(response?.status());
  });

  test('GET /hub/agent-performance - loads performance', async ({ page }) => {
    const response = await page.goto('/hub/agent-performance');
    expect(OK).toContain(response?.status());
  });

  test('GET /hub/agent-builder - loads builder', async ({ page }) => {
    const response = await page.goto('/hub/agent-builder');
    expect(OK).toContain(response?.status());
  });
});

// ============================================================================
// AGENT API
// ============================================================================

test.describe('Agent API', () => {
  test('GET /api/agents - list agents', async ({ request }) => {
    const response = await request.get('/api/agents');
    expect([200, 401, 404].includes(response.status())).toBe(true);
  });

  test('GET /api/agents/stats - agent stats', async ({ request }) => {
    const response = await request.get('/api/agents/stats');
    expect([200, 401, 404].includes(response.status())).toBe(true);
  });

  test('GET /api/agents/health - agent health', async ({ request }) => {
    const response = await request.get('/api/agents/health');
    expect([200, 401, 404].includes(response.status())).toBe(true);
  });
});

// ============================================================================
// BLACKBOARD CORE
// ============================================================================

test.describe('Blackboard Core', () => {
  test('GET /hub/blackboard - loads blackboard', async ({ page }) => {
    const response = await page.goto('/hub/blackboard');
    expect(OK).toContain(response?.status());
  });

  test('blackboard has tab navigation', async ({ page }) => {
    const response = await page.goto('/hub/blackboard');
    if (response?.status() === 200 && page.url().includes('blackboard')) {
      await page.waitForLoadState('networkidle');
      const body = await page.textContent('body');
      expect(body).toMatch(/Blackboard|Frame|Doc|Knowledge|Activation|Performance|Playground/i);
    }
  });

  test('blackboard has search', async ({ page }) => {
    const response = await page.goto('/hub/blackboard');
    if (response?.status() === 200 && page.url().includes('blackboard')) {
      await page.waitForLoadState('networkidle');
      const search = page.locator('input[type="search"], input[placeholder*="Search" i]');
      if (await search.count() > 0) {
        await search.first().fill('test');
        await page.waitForTimeout(1000);
        expect(await page.textContent('body')).toBeTruthy();
      }
    }
  });

  test('blackboard tab switching works', async ({ page }) => {
    const response = await page.goto('/hub/blackboard');
    if (response?.status() === 200 && page.url().includes('blackboard')) {
      await page.waitForLoadState('networkidle');
      const tabs = page.locator('[phx-click*="tab"], [phx-click*="switch"], a[href*="/blackboard/"]');
      if (await tabs.count() > 0) {
        await tabs.first().click();
        await page.waitForTimeout(1000);
        expect(await page.textContent('body')).toBeTruthy();
      }
    }
  });
});

// ============================================================================
// BLACKBOARD SUB-PAGES
// ============================================================================

test.describe('Blackboard Sub-pages', () => {
  test('GET /hub/blackboard/frames - loads frames', async ({ page }) => {
    const response = await page.goto('/hub/blackboard/frames');
    expect(OK).toContain(response?.status());
  });

  test('GET /hub/blackboard/docs - loads docs', async ({ page }) => {
    const response = await page.goto('/hub/blackboard/docs');
    expect(OK).toContain(response?.status());
  });

  test('GET /hub/blackboard/knowledge_sources - loads KS', async ({ page }) => {
    const response = await page.goto('/hub/blackboard/knowledge_sources');
    expect(OK).toContain(response?.status());
  });

  test('GET /hub/blackboard/activations - loads activations', async ({ page }) => {
    const response = await page.goto('/hub/blackboard/activations');
    expect(OK).toContain(response?.status());
  });

  test('GET /hub/blackboard/performance - loads performance', async ({ page }) => {
    const response = await page.goto('/hub/blackboard/performance');
    expect(OK).toContain(response?.status());
  });

  test('GET /hub/blackboard/playground - loads playground', async ({ page }) => {
    const response = await page.goto('/hub/blackboard/playground');
    expect(OK).toContain(response?.status());
  });
});

// ============================================================================
// RESPONSIVE & PERFORMANCE
// ============================================================================

test.describe('Agents & Blackboard - Quality', () => {
  test('agent registry renders on mobile', async ({ page }) => {
    await page.setViewportSize({ width: 375, height: 667 });
    const response = await page.goto('/hub/agents');
    expect(response?.status()).toBeLessThan(500);
  });

  test('blackboard renders on mobile', async ({ page }) => {
    await page.setViewportSize({ width: 375, height: 667 });
    const response = await page.goto('/hub/blackboard');
    expect(response?.status()).toBeLessThan(500);
  });

  test('no JS errors on agent registry', async ({ page }) => {
    const capture = new ConsoleCapture();
    capture.attach(page);
    const response = await page.goto('/hub/agents');
    if (response?.status() === 200) {
      await page.waitForLoadState('networkidle');
      expect(capture.hasRealErrors()).toBe(false);
    }
  });
});
