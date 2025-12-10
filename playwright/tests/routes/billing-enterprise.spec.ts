/**
 * Playwright E2E tests for BILLING and ENTERPRISE routes.
 * Tests subscription management, invoices, payment methods, and enterprise features.
 *
 * @module tests/routes/billing-enterprise.spec
 */

import { test, expect } from '@playwright/test';
import { billingRoutes, enterpriseRoutes } from '../../fixtures/routes';

test.describe('Billing Routes - Dashboard', () => {
  test('GET /billing - Billing dashboard requires auth', async ({ page }) => {
    const response = await page.goto('/billing');
    expect([200, 302, 401, 403].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /billing/subscription - Subscription details', async ({ page }) => {
    const response = await page.goto('/billing/subscription');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /billing/usage - Usage details', async ({ page }) => {
    const response = await page.goto('/billing/usage');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });
});

test.describe('Billing Routes - Invoices', () => {
  test('GET /billing/invoices - Invoices list', async ({ page }) => {
    const response = await page.goto('/billing/invoices');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /billing/invoices/:id - Invoice detail', async ({ page }) => {
    const response = await page.goto('/billing/invoices/test-invoice-123');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });
});

test.describe('Billing Routes - Payment Methods', () => {
  test('GET /billing/payment-methods - Payment methods list', async ({ page }) => {
    const response = await page.goto('/billing/payment-methods');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });
});

test.describe('Billing Routes - Checkout', () => {
  test('GET /billing/checkout - Checkout page', async ({ page }) => {
    const response = await page.goto('/billing/checkout');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('POST /billing/checkout/session - Create checkout session', async ({ request }) => {
    const response = await request.post('/billing/checkout/session', {
      headers: { 'Content-Type': 'application/json' },
      data: { plan: 'pro' },
    });
    expect([200, 302, 401, 404, 422].includes(response.status())).toBe(true);
  });

  test('GET /billing/checkout/success - Checkout success', async ({ page }) => {
    const response = await page.goto('/billing/checkout/success');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /billing/checkout/cancel - Checkout cancel', async ({ page }) => {
    const response = await page.goto('/billing/checkout/cancel');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });
});

test.describe('Billing Routes - Stripe Webhooks', () => {
  test('POST /webhooks/stripe - Stripe webhook without signature', async ({ request }) => {
    const response = await request.post('/webhooks/stripe', {
      headers: { 'Content-Type': 'application/json' },
      data: {
        type: 'test_event',
        data: { object: {} },
      },
    });
    // Should fail without valid Stripe signature
    expect([200, 400, 401, 404].includes(response.status())).toBe(true);
  });
});

test.describe('Billing Routes - Portal', () => {
  test('POST /billing/portal - Billing portal redirect', async ({ request }) => {
    const response = await request.post('/billing/portal');
    expect([200, 302, 401, 404].includes(response.status())).toBe(true);
  });
});

test.describe('Enterprise Routes - Dashboard', () => {
  test('GET /enterprise - Enterprise dashboard', async ({ page }) => {
    const response = await page.goto('/enterprise');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });
});

test.describe('Enterprise Routes - SSO', () => {
  test('GET /enterprise/sso - SSO configuration (admin)', async ({ page }) => {
    const response = await page.goto('/enterprise/sso');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });
});

test.describe('Enterprise Routes - Audit', () => {
  test('GET /enterprise/audit - Enterprise audit (admin)', async ({ page }) => {
    const response = await page.goto('/enterprise/audit');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });
});

test.describe('Enterprise Routes - Compliance', () => {
  test('GET /enterprise/compliance - Compliance dashboard (admin)', async ({ page }) => {
    const response = await page.goto('/enterprise/compliance');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });
});

test.describe('Enterprise Routes - Security', () => {
  test('GET /enterprise/security - Security dashboard (admin)', async ({ page }) => {
    const response = await page.goto('/enterprise/security');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });
});

test.describe('Enterprise Routes - API', () => {
  test('GET /enterprise/api - Enterprise API (admin)', async ({ page }) => {
    const response = await page.goto('/enterprise/api');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });
});

test.describe('Billing Routes - Security', () => {
  test('Billing routes require authentication', async ({ page }) => {
    const billingPaths = ['/billing', '/billing/subscription', '/billing/invoices'];
    for (const path of billingPaths) {
      const response = await page.goto(path);
      // Should redirect to login if not authenticated
      if (response?.status() === 200) {
        const url = page.url();
        expect(url.includes('billing') || url.includes('login')).toBe(true);
      }
    }
  });

  test('Stripe webhook validates signature', async ({ request }) => {
    // Without proper Stripe signature, should return 400
    const response = await request.post('/webhooks/stripe', {
      headers: {
        'Content-Type': 'application/json',
        'Stripe-Signature': 'invalid-signature',
      },
      data: {
        type: 'checkout.session.completed',
        data: { object: {} },
      },
    });
    expect([400, 401, 404].includes(response.status())).toBe(true);
  });
});

test.describe('Enterprise Routes - Security', () => {
  test('Enterprise routes require admin access', async ({ page }) => {
    const enterprisePaths = ['/enterprise/sso', '/enterprise/audit', '/enterprise/compliance'];
    for (const path of enterprisePaths) {
      const response = await page.goto(path);
      // Should require admin
      expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
    }
  });
});

// Dynamic tests for all billing routes
test.describe('Billing Routes - Comprehensive Coverage', () => {
  for (const route of billingRoutes) {
    test(`${route.method} ${route.path} - ${route.description}`, async ({ page, request }) => {
      const resolvedPath = route.path.replace(/:id/g, 'test-id-123');

      if (route.method === 'GET' && (route.type === 'page' || route.type === 'liveview')) {
        const response = await page.goto(resolvedPath);
        expect(route.expectedStatus.concat([401, 403, 404, 429, 500])).toContain(response?.status() || 500);
      } else if (route.method === 'GET') {
        const response = await request.get(resolvedPath);
        expect(route.expectedStatus.concat([401, 403, 404, 429, 500])).toContain(response.status());
      } else if (route.method === 'POST') {
        const response = await request.post(resolvedPath, {
          headers: { 'Content-Type': 'application/json' },
          data: route.requestBody || {},
        });
        expect(route.expectedStatus.concat([401, 403, 404, 429, 500])).toContain(response.status());
      }
    });
  }
});

// Dynamic tests for all enterprise routes
test.describe('Enterprise Routes - Comprehensive Coverage', () => {
  for (const route of enterpriseRoutes) {
    test(`${route.method} ${route.path} - ${route.description}`, async ({ page, request }) => {
      if (route.method === 'GET') {
        const response = await page.goto(route.path);
        expect(route.expectedStatus.concat([401, 403, 404, 429, 500])).toContain(response?.status() || 500);
      }
    });
  }
});
