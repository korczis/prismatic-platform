/**
 * Playwright E2E tests for Swagger UI and OpenAPI spec endpoints.
 * Tests both the UI rendering and the API spec availability.
 *
 * @module tests/routes/swagger.spec
 */

import { test, expect } from '@playwright/test';

test.describe('Swagger UI - /swaggerui', () => {
  test('renders Swagger UI page', async ({ page }) => {
    await page.goto('/swaggerui');
    // Should render the custom Prismatic Swagger UI page
    await expect(page).toHaveTitle(/API Documentation/);
    // Should contain the swagger-ui container
    const swaggerContainer = page.locator('#swagger-ui');
    await expect(swaggerContainer).toBeVisible();
  });

  test('displays Prismatic branding', async ({ page }) => {
    await page.goto('/swaggerui');
    // Check for Prismatic header
    await expect(page.locator('text=Prismatic')).toBeVisible();
    await expect(page.locator('text=API Documentation')).toBeVisible();
  });

  test('loads API spec successfully (no error banner)', async ({ page }) => {
    await page.goto('/swaggerui');
    // Wait for Swagger UI to initialize and load the spec
    // The spec should load without the "Failed to load API definition" error
    await page.waitForTimeout(3000); // Allow time for spec fetch

    // Check that the error container is NOT visible
    const errorContainer = page.locator('.errors-wrapper');
    const hasError = await errorContainer.isVisible().catch(() => false);

    if (hasError) {
      const errorText = await errorContainer.textContent();
      expect(errorText).not.toContain('Failed to load API definition');
      expect(errorText).not.toContain('404');
    }
  });

  test('shows API info section after spec loads', async ({ page }) => {
    await page.goto('/swaggerui');
    // Wait for the info section to appear (indicates spec loaded successfully)
    const infoSection = page.locator('.swagger-ui .info');
    await expect(infoSection).toBeVisible({ timeout: 10000 });
  });

  test('shows quick links section', async ({ page }) => {
    await page.goto('/swaggerui');
    // Check for the quick link cards
    await expect(page.locator('text=MCP Integration')).toBeVisible();
    await expect(page.locator('text=OSINT Operations')).toBeVisible();
    await expect(page.locator('text=Agent Coordination')).toBeVisible();
  });
});

test.describe('OpenAPI Spec - /api/openapi', () => {
  test('returns valid JSON with 200 status', async ({ request }) => {
    const response = await request.get('/api/openapi', {
      headers: { Accept: 'application/json' },
    });
    expect(response.status()).toBe(200);

    const contentType = response.headers()['content-type'];
    expect(contentType).toContain('application/json');
  });

  test('contains required OpenAPI fields', async ({ request }) => {
    const response = await request.get('/api/openapi', {
      headers: { Accept: 'application/json' },
    });
    expect(response.status()).toBe(200);

    const spec = await response.json();
    expect(spec).toHaveProperty('openapi');
    expect(spec).toHaveProperty('info');
    expect(spec).toHaveProperty('paths');
    expect(spec.info.title).toBe('Prismatic Platform API');
  });

  test('contains API tags', async ({ request }) => {
    const response = await request.get('/api/openapi', {
      headers: { Accept: 'application/json' },
    });
    const spec = await response.json();

    const tagNames = (spec.tags || []).map((t: { name: string }) => t.name);
    expect(tagNames).toContain('MCP');
    expect(tagNames).toContain('OSINT');
    expect(tagNames).toContain('System');
  });

  test('contains server definitions', async ({ request }) => {
    const response = await request.get('/api/openapi', {
      headers: { Accept: 'application/json' },
    });
    const spec = await response.json();

    expect(Array.isArray(spec.servers)).toBe(true);
    expect(spec.servers.length).toBeGreaterThan(0);
  });

  test('contains security scheme definitions', async ({ request }) => {
    const response = await request.get('/api/openapi', {
      headers: { Accept: 'application/json' },
    });
    const spec = await response.json();

    expect(spec.components?.securitySchemes).toBeDefined();
    expect(spec.components.securitySchemes).toHaveProperty('ApiToken');
  });

  test('is accessible without authentication (public endpoint)', async ({ request }) => {
    // No auth headers - spec must be publicly accessible
    const response = await request.get('/api/openapi', {
      headers: { Accept: 'application/json' },
    });
    // Should return 200, not 401/403/404
    expect(response.status()).toBe(200);
  });
});
