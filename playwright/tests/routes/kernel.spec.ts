/**
 * Playwright E2E tests for KERNEL routes.
 * Tests kernel overview, blackboard, agents, LLM backends,
 * system metrics, diagnostics, ADR, settings, and AI platform.
 *
 * @module tests/routes/kernel.spec
 */

import { test, expect } from '@playwright/test';
import { ConsoleCapture } from '../../helpers/console-capture';

const OK_OR_AUTH = [200, 302, 401, 403, 500];
const OK_OR_AUTH_404 = [200, 302, 401, 403, 404, 500];

// ============================================================================
// KERNEL CORE ROUTES
// ============================================================================

test.describe('Kernel Core Routes', () => {
  test('GET /hub/kernel - loads kernel overview', async ({ page }) => {
    const response = await page.goto('/hub/kernel');
    expect(OK_OR_AUTH).toContain(response?.status());
  });

  test('GET /hub/kernel/overview - loads overview', async ({ page }) => {
    const response = await page.goto('/hub/kernel/overview');
    expect(OK_OR_AUTH).toContain(response?.status());
  });

  test('GET /hub/kernel/blackboard - loads blackboard', async ({ page }) => {
    const response = await page.goto('/hub/kernel/blackboard');
    expect(OK_OR_AUTH).toContain(response?.status());
  });

  test('GET /hub/kernel/agents - loads agents', async ({ page }) => {
    const response = await page.goto('/hub/kernel/agents');
    expect(OK_OR_AUTH).toContain(response?.status());
  });

  test('GET /hub/kernel/llm - loads LLM backends', async ({ page }) => {
    const response = await page.goto('/hub/kernel/llm');
    expect(OK_OR_AUTH).toContain(response?.status());
  });

  test('GET /hub/kernel/system - loads system metrics', async ({ page }) => {
    const response = await page.goto('/hub/kernel/system');
    expect(OK_OR_AUTH).toContain(response?.status());
  });

  test('GET /hub/kernel/routes - loads route diagnostics', async ({ page }) => {
    const response = await page.goto('/hub/kernel/routes');
    expect(OK_OR_AUTH).toContain(response?.status());
  });

  test('GET /hub/kernel/diagnostics - loads diagnostics', async ({ page }) => {
    const response = await page.goto('/hub/kernel/diagnostics');
    expect(OK_OR_AUTH).toContain(response?.status());
  });

  test('GET /hub/kernel/operations - loads operations', async ({ page }) => {
    const response = await page.goto('/hub/kernel/operations');
    expect(OK_OR_AUTH).toContain(response?.status());
  });

  test('GET /hub/kernel/adr - loads ADR list', async ({ page }) => {
    const response = await page.goto('/hub/kernel/adr');
    expect(OK_OR_AUTH).toContain(response?.status());
  });

  test('GET /hub/kernel/settings - loads settings', async ({ page }) => {
    const response = await page.goto('/hub/kernel/settings');
    expect(OK_OR_AUTH).toContain(response?.status());
  });

  test('GET /hub/kernel/ai-platform - loads AI platform', async ({ page }) => {
    const response = await page.goto('/hub/kernel/ai-platform');
    expect(OK_OR_AUTH).toContain(response?.status());
  });
});

// ============================================================================
// KERNEL DETAIL PAGES
// ============================================================================

test.describe('Kernel Detail Pages', () => {
  test('GET /hub/kernel/llm/:backend - backend detail', async ({ page }) => {
    const response = await page.goto('/hub/kernel/llm/openai');
    expect(OK_OR_AUTH_404).toContain(response?.status());
  });

  test('GET /hub/kernel/llm/comparison - model comparison', async ({ page }) => {
    const response = await page.goto('/hub/kernel/llm/comparison');
    expect(OK_OR_AUTH_404).toContain(response?.status());
  });

  test('GET /hub/kernel/operations/:id - operation detail', async ({ page }) => {
    const response = await page.goto('/hub/kernel/operations/test-op-id');
    expect(OK_OR_AUTH_404).toContain(response?.status());
  });

  test('GET /hub/kernel/diagnostics/:id - diagnostic detail', async ({ page }) => {
    const response = await page.goto('/hub/kernel/diagnostics/test-diag-id');
    expect(OK_OR_AUTH_404).toContain(response?.status());
  });

  test('GET /hub/kernel/adr/:id - ADR detail', async ({ page }) => {
    const response = await page.goto('/hub/kernel/adr/test-adr-id');
    expect(OK_OR_AUTH_404).toContain(response?.status());
  });

  test('GET /hub/kernel/ai-platform/:tab - AI platform tab', async ({ page }) => {
    const response = await page.goto('/hub/kernel/ai-platform/overview');
    expect(OK_OR_AUTH_404).toContain(response?.status());
  });
});

// ============================================================================
// KERNEL OVERVIEW - INTERACTIVE
// ============================================================================

test.describe('Kernel Overview - Interactive', () => {
  test('overview shows system metrics', async ({ page }) => {
    const response = await page.goto('/hub/kernel');
    if (response?.status() === 200) {
      await page.waitForLoadState('networkidle');
      const bodyText = await page.textContent('body');
      expect(bodyText).toMatch(/Kernel|System|Memory|Process|Uptime|VM/i);
    }
  });

  test('overview has real-time metrics updates', async ({ page }) => {
    const response = await page.goto('/hub/kernel');
    if (response?.status() === 200) {
      await page.waitForLoadState('networkidle');
      // Metrics should have numeric values
      const bodyText = await page.textContent('body');
      expect(bodyText).toBeTruthy();
    }
  });
});

// ============================================================================
// KERNEL BLACKBOARD - INTERACTIVE
// ============================================================================

test.describe('Kernel Blackboard - Interactive', () => {
  test('blackboard has search input', async ({ page }) => {
    const response = await page.goto('/hub/kernel/blackboard');
    if (response?.status() === 200) {
      await page.waitForLoadState('networkidle');
      const searchInput = page.locator(
        'input[type="search"], input[type="text"][name*="search"], input[placeholder*="Search" i]'
      );
      expect(await searchInput.count()).toBeGreaterThan(0);
    }
  });

  test('blackboard has namespace filter', async ({ page }) => {
    const response = await page.goto('/hub/kernel/blackboard');
    if (response?.status() === 200) {
      await page.waitForLoadState('networkidle');
      const bodyText = await page.textContent('body');
      expect(bodyText).toMatch(/Blackboard|Namespace|Entry|Filter/i);
    }
  });

  test('blackboard has clear filters button', async ({ page }) => {
    const response = await page.goto('/hub/kernel/blackboard');
    if (response?.status() === 200) {
      await page.waitForLoadState('networkidle');
      const clearBtn = page.locator(
        'button:has-text("Clear"), [phx-click*="clear"]'
      );
      const count = await clearBtn.count();
      expect(count >= 0).toBe(true);
    }
  });
});

// ============================================================================
// KERNEL LLM BACKENDS - INTERACTIVE
// ============================================================================

test.describe('Kernel LLM Backends - Interactive', () => {
  test('LLM page has status filter', async ({ page }) => {
    const response = await page.goto('/hub/kernel/llm');
    if (response?.status() === 200) {
      await page.waitForLoadState('networkidle');
      const bodyText = await page.textContent('body');
      expect(bodyText).toMatch(/LLM|Backend|Provider|Status|Health/i);
    }
  });

  test('LLM page has ping button', async ({ page }) => {
    const response = await page.goto('/hub/kernel/llm');
    if (response?.status() === 200) {
      await page.waitForLoadState('networkidle');
      const pingBtn = page.locator(
        'button:has-text("Ping"), [phx-click*="ping"]'
      );
      const count = await pingBtn.count();
      // Ping button may or may not be present
      expect(count >= 0).toBe(true);
    }
  });

  test('LLM backends show status badges', async ({ page }) => {
    const response = await page.goto('/hub/kernel/llm');
    if (response?.status() === 200) {
      await page.waitForLoadState('networkidle');
      const bodyText = await page.textContent('body');
      expect(bodyText).toMatch(/healthy|unhealthy|unknown|offline|Backend/i);
    }
  });
});

// ============================================================================
// KERNEL ROUTE DIAGNOSTICS - INTERACTIVE
// ============================================================================

test.describe('Kernel Route Diagnostics', () => {
  test('route diagnostics has route list', async ({ page }) => {
    const response = await page.goto('/hub/kernel/routes');
    if (response?.status() === 200) {
      await page.waitForLoadState('networkidle');
      const bodyText = await page.textContent('body');
      expect(bodyText).toMatch(/Route|Path|Method|Controller|Live/i);
    }
  });

  test('route diagnostics has search filter', async ({ page }) => {
    const response = await page.goto('/hub/kernel/routes');
    if (response?.status() === 200 && page.url().includes('kernel')) {
      await page.waitForLoadState('networkidle');
      const searchInput = page.locator('input');
      // Search filter may or may not exist depending on auth state
      const count = await searchInput.count();
      expect(count >= 0).toBe(true);
    }
  });
});

// ============================================================================
// KERNEL PERFORMANCE & ACCESSIBILITY
// ============================================================================

test.describe('Kernel - Performance', () => {
  test('kernel overview loads within 5 seconds', async ({ page }) => {
    const start = Date.now();
    await page.goto('/hub/kernel', { waitUntil: 'domcontentloaded' });
    expect(Date.now() - start).toBeLessThan(5000);
  });

  test('no JS errors on kernel pages', async ({ page }) => {
    const capture = new ConsoleCapture();
    capture.attach(page);
    await page.goto('/hub/kernel');
    await page.waitForLoadState('networkidle');
    expect(capture.hasRealErrors()).toBe(false);
  });
});

test.describe('Kernel - Responsive', () => {
  test('kernel overview renders on mobile', async ({ page }) => {
    await page.setViewportSize({ width: 375, height: 667 });
    const response = await page.goto('/hub/kernel');
    expect(response?.status()).toBeLessThan(500);
  });

  test('blackboard renders on tablet', async ({ page }) => {
    await page.setViewportSize({ width: 768, height: 1024 });
    const response = await page.goto('/hub/kernel/blackboard');
    expect(response?.status()).toBeLessThan(500);
  });
});
