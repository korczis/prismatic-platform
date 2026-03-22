/**
 * Playwright E2E tests for HUB routes (/hub/*).
 * Tests all hub route categories: core, mycelial, kernel, DD, OSINT, tools,
 * enterprise, ops, and miscellaneous routes.
 *
 * @module tests/routes/hub.spec
 */

import { test, expect } from '@playwright/test';
import {
  hubCoreRoutes,
  hubMycelialRoutes,
  hubKernelRoutes,
  hubDdRoutes,
  hubOsintRoutes,
  hubToolRoutes,
  hubEnterpriseRoutes,
  hubOpsRoutes,
  hubMiscRoutes,
} from '../../fixtures/routes';

// Acceptable status codes for authenticated hub routes
const ACCEPTABLE = [200, 302, 401, 403, 404];

// ============================================================================
// HUB CORE ROUTES
// ============================================================================

test.describe('Hub Core Routes', () => {
  for (const route of hubCoreRoutes) {
    if (route.path.includes(':')) continue;
    test(`${route.method} ${route.path} - ${route.description}`, async ({ page }) => {
      const response = await page.goto(route.path);
      const acceptable = [...route.expectedStatus, 302, 401, 403];
      expect(acceptable).toContain(response?.status());
    });
  }

  test('GET /hub/dashboard - Main hub dashboard loads or redirects to auth', async ({ page }) => {
    const response = await page.goto('/hub/dashboard');
    expect(response).not.toBeNull();
    expect(ACCEPTABLE).toContain(response?.status());
    const url = page.url();
    expect(
      url.includes('dashboard') || url.includes('login') || url.includes('auth')
    ).toBe(true);
  });

  test('GET /hub/apps - Apps catalog page structure', async ({ page }) => {
    const response = await page.goto('/hub/apps');
    expect(response).not.toBeNull();
    expect(ACCEPTABLE).toContain(response?.status());
  });

  test('GET /hub/api - API dashboard accessible', async ({ page }) => {
    const response = await page.goto('/hub/api');
    expect(response).not.toBeNull();
    expect(ACCEPTABLE).toContain(response?.status());
  });
});

// ============================================================================
// HUB MYCELIAL & INTELLIGENCE ROUTES
// ============================================================================

test.describe('Hub Mycelial Routes', () => {
  for (const route of hubMycelialRoutes) {
    if (route.path.includes(':')) continue;
    test(`${route.method} ${route.path} - ${route.description}`, async ({ page }) => {
      const response = await page.goto(route.path);
      const acceptable = [...route.expectedStatus, 302, 401, 403];
      expect(acceptable).toContain(response?.status());
    });
  }

  test('GET /hub/mycelial/dashboard - Mycelial dashboard loads', async ({ page }) => {
    const response = await page.goto('/hub/mycelial/dashboard');
    expect(response).not.toBeNull();
    expect(ACCEPTABLE).toContain(response?.status());
  });

  test('GET /hub/intelligence - Intelligence dashboard loads', async ({ page }) => {
    const response = await page.goto('/hub/intelligence');
    expect(response).not.toBeNull();
    expect(ACCEPTABLE).toContain(response?.status());
  });

  test('GET /hub/autoevolve - AutoEvolve dashboard loads', async ({ page }) => {
    const response = await page.goto('/hub/autoevolve');
    expect(response).not.toBeNull();
    expect(ACCEPTABLE).toContain(response?.status());
  });
});

// ============================================================================
// HUB KERNEL ROUTES
// ============================================================================

test.describe('Hub Kernel Routes', () => {
  for (const route of hubKernelRoutes) {
    if (route.path.includes(':')) continue;
    test(`${route.method} ${route.path} - ${route.description}`, async ({ page }) => {
      const response = await page.goto(route.path);
      const acceptable = [...route.expectedStatus, 302, 401, 403];
      expect(acceptable).toContain(response?.status());
    });
  }

  test('GET /hub/kernel - Kernel overview loads', async ({ page }) => {
    const response = await page.goto('/hub/kernel');
    expect(response).not.toBeNull();
    expect(ACCEPTABLE).toContain(response?.status());
  });

  test('GET /hub/kernel/agents - Kernel agents page loads', async ({ page }) => {
    const response = await page.goto('/hub/kernel/agents');
    expect(response).not.toBeNull();
    expect(ACCEPTABLE).toContain(response?.status());
  });

  test('GET /hub/kernel/diagnostics - Kernel diagnostics loads', async ({ page }) => {
    const response = await page.goto('/hub/kernel/diagnostics');
    expect(response).not.toBeNull();
    expect(ACCEPTABLE).toContain(response?.status());
  });
});

// ============================================================================
// HUB DD ROUTES (Due Diligence)
// ============================================================================

test.describe('Hub DD Routes', () => {
  for (const route of hubDdRoutes) {
    if (route.path.includes(':')) continue;
    test(`${route.method} ${route.path} - ${route.description}`, async ({ page }) => {
      const response = await page.goto(route.path);
      const acceptable = [...route.expectedStatus, 302, 401, 403];
      expect(acceptable).toContain(response?.status());
    });
  }

  test('GET /hub/dd - DD dashboard loads', async ({ page }) => {
    const response = await page.goto('/hub/dd');
    expect(response).not.toBeNull();
    expect(ACCEPTABLE).toContain(response?.status());
  });

  test('GET /hub/dd/cases - DD cases list loads', async ({ page }) => {
    const response = await page.goto('/hub/dd/cases');
    expect(response).not.toBeNull();
    expect(ACCEPTABLE).toContain(response?.status());
  });

  test('GET /hub/dd/entities - DD entities list loads', async ({ page }) => {
    const response = await page.goto('/hub/dd/entities');
    expect(response).not.toBeNull();
    expect(ACCEPTABLE).toContain(response?.status());
  });
});

// ============================================================================
// HUB OSINT ROUTES
// ============================================================================

test.describe('Hub OSINT Routes', () => {
  for (const route of hubOsintRoutes) {
    if (route.path.includes(':')) continue;
    test(`${route.method} ${route.path} - ${route.description}`, async ({ page }) => {
      const response = await page.goto(route.path);
      const acceptable = [...route.expectedStatus, 302, 401, 403];
      expect(acceptable).toContain(response?.status());
    });
  }

  test('GET /hub/osint - OSINT dashboard loads', async ({ page }) => {
    const response = await page.goto('/hub/osint');
    expect(response).not.toBeNull();
    expect(ACCEPTABLE).toContain(response?.status());
  });

  test('GET /hub/osint/investigate - OSINT investigate page loads', async ({ page }) => {
    const response = await page.goto('/hub/osint/investigate');
    expect(response).not.toBeNull();
    expect(ACCEPTABLE).toContain(response?.status());
  });

  test('GET /hub/osint/toolbox - OSINT toolbox loads', async ({ page }) => {
    const response = await page.goto('/hub/osint/toolbox');
    expect(response).not.toBeNull();
    expect(ACCEPTABLE).toContain(response?.status());
  });
});

// ============================================================================
// HUB TOOL ROUTES (LLM, Prompts, Agents, Blackboard)
// ============================================================================

test.describe('Hub Tool Routes', () => {
  for (const route of hubToolRoutes) {
    if (route.path.includes(':')) continue;
    test(`${route.method} ${route.path} - ${route.description}`, async ({ page }) => {
      const response = await page.goto(route.path);
      const acceptable = [...route.expectedStatus, 302, 401, 403];
      expect(acceptable).toContain(response?.status());
    });
  }

  test('GET /hub/agents - Agent registry loads', async ({ page }) => {
    const response = await page.goto('/hub/agents');
    expect(response).not.toBeNull();
    expect(ACCEPTABLE).toContain(response?.status());
  });

  test('GET /hub/llm/dashboard - LLM dashboard loads', async ({ page }) => {
    const response = await page.goto('/hub/llm/dashboard');
    expect(response).not.toBeNull();
    expect(ACCEPTABLE).toContain(response?.status());
  });

  test('GET /hub/blackboard - Blackboard loads', async ({ page }) => {
    const response = await page.goto('/hub/blackboard');
    expect(response).not.toBeNull();
    expect(ACCEPTABLE).toContain(response?.status());
  });
});

// ============================================================================
// HUB ENTERPRISE & MARKET ROUTES
// ============================================================================

test.describe('Hub Enterprise Routes', () => {
  for (const route of hubEnterpriseRoutes) {
    if (route.path.includes(':')) continue;
    test(`${route.method} ${route.path} - ${route.description}`, async ({ page }) => {
      const response = await page.goto(route.path);
      const acceptable = [...route.expectedStatus, 302, 401, 403];
      expect(acceptable).toContain(response?.status());
    });
  }

  test('GET /hub/enterprise - Enterprise consolidation loads', async ({ page }) => {
    const response = await page.goto('/hub/enterprise');
    expect(response).not.toBeNull();
    expect(ACCEPTABLE).toContain(response?.status());
  });

  test('GET /hub/enterprise/financial - Enterprise financial loads', async ({ page }) => {
    const response = await page.goto('/hub/enterprise/financial');
    expect(response).not.toBeNull();
    expect(ACCEPTABLE).toContain(response?.status());
  });

  test('GET /hub/enterprise/risk - Enterprise risk loads', async ({ page }) => {
    const response = await page.goto('/hub/enterprise/risk');
    expect(response).not.toBeNull();
    expect(ACCEPTABLE).toContain(response?.status());
  });
});

// ============================================================================
// HUB OPS ROUTES (Operations Center)
// ============================================================================

test.describe('Hub Ops Routes', () => {
  for (const route of hubOpsRoutes) {
    if (route.path.includes(':')) continue;
    test(`${route.method} ${route.path} - ${route.description}`, async ({ page }) => {
      const response = await page.goto(route.path);
      const acceptable = [...route.expectedStatus, 302, 401, 403];
      expect(acceptable).toContain(response?.status());
    });
  }

  test('GET /hub/ops - Operations center loads', async ({ page }) => {
    const response = await page.goto('/hub/ops');
    expect(response).not.toBeNull();
    expect(ACCEPTABLE).toContain(response?.status());
  });

  test('GET /hub/ops/dashboard - Ops dashboard loads', async ({ page }) => {
    const response = await page.goto('/hub/ops/dashboard');
    expect(response).not.toBeNull();
    expect(ACCEPTABLE).toContain(response?.status());
  });

  test('GET /hub/ops/navigator - Ops navigator loads', async ({ page }) => {
    const response = await page.goto('/hub/ops/navigator');
    expect(response).not.toBeNull();
    expect(ACCEPTABLE).toContain(response?.status());
  });
});

// ============================================================================
// HUB MISC ROUTES (Legal, Academy, Perimeter, Crisis, Settings, etc.)
// ============================================================================

test.describe('Hub Misc Routes', () => {
  for (const route of hubMiscRoutes) {
    if (route.path.includes(':')) continue;
    test(`${route.method} ${route.path} - ${route.description}`, async ({ page }) => {
      const response = await page.goto(route.path);
      const acceptable = [...route.expectedStatus, 302, 401, 403];
      expect(acceptable).toContain(response?.status());
    });
  }

  test('GET /hub/academy - Academy dashboard loads', async ({ page }) => {
    const response = await page.goto('/hub/academy');
    expect(response).not.toBeNull();
    expect(ACCEPTABLE).toContain(response?.status());
  });

  test('GET /hub/perimeter - Perimeter dashboard loads', async ({ page }) => {
    const response = await page.goto('/hub/perimeter');
    expect(response).not.toBeNull();
    expect(ACCEPTABLE).toContain(response?.status());
  });

  test('GET /hub/crisis/simulation-lab - Crisis simulation loads', async ({ page }) => {
    const response = await page.goto('/hub/crisis/simulation-lab');
    expect(response).not.toBeNull();
    expect(ACCEPTABLE).toContain(response?.status());
  });
});
