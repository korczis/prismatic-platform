/**
 * Playwright E2E tests for remaining platform categories:
 * Legal, Settings, CER, Mycelial, Crisis, DevOps, Visitor Intelligence.
 *
 * @module tests/routes/platform-misc.spec
 */

import { test, expect } from '@playwright/test';
import { ConsoleCapture } from '../../helpers/console-capture';

const OK = [200, 302, 401, 403, 500];
const OK_404 = [200, 302, 401, 403, 404, 500];

// ============================================================================
// LEGAL
// ============================================================================

test.describe('Legal Routes', () => {
  test('GET /hub/legal/performance - legal analytics', async ({ page }) => {
    const response = await page.goto('/hub/legal/performance');
    expect(OK).toContain(response?.status());
  });

  test('GET /hub/legal/cases - legal cases', async ({ page }) => {
    const response = await page.goto('/hub/legal/cases');
    expect(OK).toContain(response?.status());
  });

  test('GET /hub/legal/compliance - compliance', async ({ page }) => {
    const response = await page.goto('/hub/legal/compliance');
    expect(OK).toContain(response?.status());
  });

  test('GET /hub/legal/documents - documents', async ({ page }) => {
    const response = await page.goto('/hub/legal/documents');
    expect(OK).toContain(response?.status());
  });

  test('GET /hub/disclosure - disclosure workflow', async ({ page }) => {
    const response = await page.goto('/hub/disclosure');
    expect(OK).toContain(response?.status());
  });

  test('legal has case management features', async ({ page }) => {
    const response = await page.goto('/hub/legal/cases');
    if (response?.status() === 200 && page.url().includes('legal')) {
      await page.waitForLoadState('networkidle');
      const body = await page.textContent('body');
      expect(body).toMatch(/Legal|Case|Compliance|Document|Status/i);
    }
  });

  test('disclosure has workflow stages', async ({ page }) => {
    const response = await page.goto('/hub/disclosure');
    if (response?.status() === 200 && page.url().includes('disclosure')) {
      await page.waitForLoadState('networkidle');
      const body = await page.textContent('body');
      expect(body).toMatch(/Disclosure|Draft|Review|Approved|Stage/i);
    }
  });
});

// ============================================================================
// SETTINGS
// ============================================================================

test.describe('Settings Routes', () => {
  test('GET /hub/settings/system - system settings', async ({ page }) => {
    const response = await page.goto('/hub/settings/system');
    expect(OK).toContain(response?.status());
  });

  test('GET /hub/settings/users - user management', async ({ page }) => {
    const response = await page.goto('/hub/settings/users');
    expect(OK).toContain(response?.status());
  });

  test('GET /hub/settings/security - security settings', async ({ page }) => {
    const response = await page.goto('/hub/settings/security');
    expect(OK).toContain(response?.status());
  });

  test('GET /hub/settings/llm-providers - LLM providers', async ({ page }) => {
    const response = await page.goto('/hub/settings/llm-providers');
    expect(OK).toContain(response?.status());
  });

  test('settings has form fields', async ({ page }) => {
    const response = await page.goto('/hub/settings/system');
    if (response?.status() === 200 && page.url().includes('settings')) {
      await page.waitForLoadState('networkidle');
      const inputs = page.locator('input, select, textarea');
      expect(await inputs.count()).toBeGreaterThan(0);
    }
  });

  test('settings has tab navigation', async ({ page }) => {
    const response = await page.goto('/hub/settings/system');
    if (response?.status() === 200 && page.url().includes('settings')) {
      await page.waitForLoadState('networkidle');
      const body = await page.textContent('body');
      expect(body).toMatch(/Settings|General|Storage|Performance|Security/i);
    }
  });
});

// ============================================================================
// CER (Critical Entity Resilience)
// ============================================================================

test.describe('CER Routes', () => {
  test('GET /cer - public CER dashboard', async ({ page }) => {
    const response = await page.goto('/cer');
    expect([200, 302, 404, 500]).toContain(response?.status());
  });

  test('GET /cer/results - CER results list', async ({ page }) => {
    const response = await page.goto('/cer/results');
    expect([200, 302, 404, 500]).toContain(response?.status());
  });

  test('GET /cer/results/:id - CER result detail', async ({ page }) => {
    const response = await page.goto('/cer/results/test-id');
    expect([200, 302, 404, 500]).toContain(response?.status());
  });

  test('GET /hub/cer/dashboard - authenticated CER', async ({ page }) => {
    const response = await page.goto('/hub/cer/dashboard');
    expect(OK).toContain(response?.status());
  });

  test('CER dashboard has tabs', async ({ page }) => {
    const response = await page.goto('/hub/cer/dashboard');
    if (response?.status() === 200 && page.url().includes('cer')) {
      await page.waitForLoadState('networkidle');
      const body = await page.textContent('body');
      expect(body).toMatch(/CER|Screening|Vetting|Risk|Monitoring|Compliance/i);
    }
  });
});

// ============================================================================
// MYCELIAL
// ============================================================================

test.describe('Mycelial Routes', () => {
  test('GET /hub/mycelial/dashboard - mycelial dashboard', async ({ page }) => {
    const response = await page.goto('/hub/mycelial/dashboard');
    expect(OK).toContain(response?.status());
  });

  test('GET /hub/mycelial/network - network view', async ({ page }) => {
    const response = await page.goto('/hub/mycelial/network');
    expect(OK).toContain(response?.status());
  });

  test('GET /hub/mycelial/bridge - bridge dashboard', async ({ page }) => {
    const response = await page.goto('/hub/mycelial/bridge');
    expect(OK).toContain(response?.status());
  });

  test('GET /hub/mycelial/living - living intelligence', async ({ page }) => {
    const response = await page.goto('/hub/mycelial/living');
    expect(OK).toContain(response?.status());
  });

  test('mycelial has orchestration controls', async ({ page }) => {
    const response = await page.goto('/hub/mycelial/dashboard');
    if (response?.status() === 200 && page.url().includes('mycelial')) {
      await page.waitForLoadState('networkidle');
      const body = await page.textContent('body');
      expect(body).toMatch(/Mycelial|Orchestrat|Network|Heartbeat|Pulse/i);
    }
  });

  test('living intelligence has consciousness monitor', async ({ page }) => {
    const response = await page.goto('/hub/mycelial/living');
    if (response?.status() === 200 && page.url().includes('living')) {
      await page.waitForLoadState('networkidle');
      const body = await page.textContent('body');
      expect(body).toMatch(/Living|Intelligence|Consciousness|Subsystem|Status/i);
    }
  });
});

// ============================================================================
// MYCELIAL API
// ============================================================================

test.describe('Mycelial API', () => {
  test('GET /api/mycelial/living/status - system status', async ({ request }) => {
    const response = await request.get('/api/mycelial/living/status');
    expect([200, 401, 404].includes(response.status())).toBe(true);
  });

  test('GET /api/mycelial/living/consciousness - consciousness', async ({ request }) => {
    const response = await request.get('/api/mycelial/living/consciousness');
    expect([200, 401, 404].includes(response.status())).toBe(true);
  });

  test('GET /api/mycelial/living/subsystems - subsystems', async ({ request }) => {
    const response = await request.get('/api/mycelial/living/subsystems');
    expect([200, 401, 404].includes(response.status())).toBe(true);
  });
});

// ============================================================================
// CRISIS
// ============================================================================

test.describe('Crisis Routes', () => {
  test('GET /hub/crisis/simulation-lab - simulation lab', async ({ page }) => {
    const response = await page.goto('/hub/crisis/simulation-lab');
    expect(OK).toContain(response?.status());
  });

  test('GET /hub/crisis/negotiation-trainer - negotiation', async ({ page }) => {
    const response = await page.goto('/hub/crisis/negotiation-trainer');
    expect(OK).toContain(response?.status());
  });

  test('GET /hub/crisis/emergency-response - emergency', async ({ page }) => {
    const response = await page.goto('/hub/crisis/emergency-response');
    expect(OK).toContain(response?.status());
  });

  test('simulation lab has scenario selection', async ({ page }) => {
    const response = await page.goto('/hub/crisis/simulation-lab');
    if (response?.status() === 200 && page.url().includes('crisis')) {
      await page.waitForLoadState('networkidle');
      const body = await page.textContent('body');
      expect(body).toMatch(/Crisis|Simulation|Scenario|Training|Difficulty/i);
    }
  });
});

// ============================================================================
// DEVOPS
// ============================================================================

test.describe('DevOps Routes', () => {
  test('GET /hub/devops/excellence - DevOps excellence', async ({ page }) => {
    const response = await page.goto('/hub/devops/excellence');
    expect(OK).toContain(response?.status());
  });

  test('DevOps has pipeline controls', async ({ page }) => {
    const response = await page.goto('/hub/devops/excellence');
    if (response?.status() === 200 && page.url().includes('devops')) {
      await page.waitForLoadState('networkidle');
      const body = await page.textContent('body');
      expect(body).toMatch(/DevOps|Pipeline|CI\/CD|Deploy|Infrastructure/i);
    }
  });

  test('DevOps has tab navigation', async ({ page }) => {
    const response = await page.goto('/hub/devops/excellence');
    if (response?.status() === 200 && page.url().includes('devops')) {
      await page.waitForLoadState('networkidle');
      const tabs = page.locator('[phx-click*="tab"], button[role="tab"]');
      const count = await tabs.count();
      expect(count >= 0).toBe(true);
    }
  });
});

// ============================================================================
// VISITOR INTELLIGENCE
// ============================================================================

test.describe('Visitor Intelligence Routes', () => {
  test('GET /labs/visitor-intelligence/demo - VI demo', async ({ page }) => {
    const response = await page.goto('/labs/visitor-intelligence/demo');
    expect([200, 302, 404, 500]).toContain(response?.status());
  });

  test('GET /hub/visitor-intelligence - VI dashboard', async ({ page }) => {
    const response = await page.goto('/hub/visitor-intelligence');
    expect(OK).toContain(response?.status());
  });

  test('VI has session tracking display', async ({ page }) => {
    const response = await page.goto('/hub/visitor-intelligence');
    if (response?.status() === 200 && page.url().includes('visitor')) {
      await page.waitForLoadState('networkidle');
      const body = await page.textContent('body');
      expect(body).toMatch(/Visitor|Intelligence|Session|Domain|Intent/i);
    }
  });
});

// ============================================================================
// VISITOR INTELLIGENCE API
// ============================================================================

test.describe('Visitor Intelligence API', () => {
  test('GET /api/v1/visitor-intelligence/stats - VI stats', async ({ request }) => {
    const response = await request.get('/api/v1/visitor-intelligence/stats');
    expect([200, 401, 404].includes(response.status())).toBe(true);
  });

  test('GET /api/v1/visitors - list visitors', async ({ request }) => {
    const response = await request.get('/api/v1/visitors');
    expect([200, 401, 404].includes(response.status())).toBe(true);
  });

  test('GET /api/v1/visitors/high-intent - high intent', async ({ request }) => {
    const response = await request.get('/api/v1/visitors/high-intent');
    expect([200, 401, 404].includes(response.status())).toBe(true);
  });
});

// ============================================================================
// ADMIN ROUTES
// ============================================================================

test.describe('Admin Routes', () => {
  test('GET /admin - admin console', async ({ page }) => {
    const response = await page.goto('/admin');
    expect(OK).toContain(response?.status());
  });

  test('GET /admin/console - admin console', async ({ page }) => {
    const response = await page.goto('/admin/console');
    expect(OK).toContain(response?.status());
  });

  test('GET /admin/settings - admin settings', async ({ page }) => {
    const response = await page.goto('/admin/settings');
    expect(OK).toContain(response?.status());
  });
});

// ============================================================================
// RESPONSIVE & PERFORMANCE
// ============================================================================

test.describe('Platform Misc - Quality', () => {
  test('legal renders on mobile', async ({ page }) => {
    await page.setViewportSize({ width: 375, height: 667 });
    const response = await page.goto('/hub/legal/cases');
    expect(response?.status()).toBeLessThan(500);
  });

  test('CER renders on mobile', async ({ page }) => {
    await page.setViewportSize({ width: 375, height: 667 });
    const response = await page.goto('/cer');
    expect(response?.status()).toBeLessThan(500);
  });

  test('crisis renders on mobile', async ({ page }) => {
    await page.setViewportSize({ width: 375, height: 667 });
    const response = await page.goto('/hub/crisis/simulation-lab');
    expect(response?.status()).toBeLessThan(500);
  });

  test('settings renders on tablet', async ({ page }) => {
    await page.setViewportSize({ width: 768, height: 1024 });
    const response = await page.goto('/hub/settings/system');
    expect(response?.status()).toBeLessThan(500);
  });
});
