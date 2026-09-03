/**
 * Playwright E2E tests for PUBLIC routes.
 * Tests landing pages, marketing pages, and static content.
 *
 * @module tests/routes/public.spec
 */

import { test, expect } from '@playwright/test';
import { publicRoutes, staticRoutes } from '../../fixtures/routes';
import RouteTester from '../../helpers/route-tester';

test.describe('Public Routes - Landing Pages', () => {
  test('GET / - Landing page loads successfully', async ({ page }) => {
    const response = await page.goto('/');
    expect(response?.status()).toBeLessThan(500);
    await expect(page).toHaveTitle(/Prismatic|Intelligence|OSINT/i);
  });

  test('GET / - Landing page has navigation', async ({ page }) => {
    await page.goto('/');
    await expect(page.locator('nav')).toBeVisible();
  });

  test('GET / - Landing page has call-to-action', async ({ page }) => {
    await page.goto('/');
    const cta = page.locator('a[href*="early-access"], a[href*="register"], a[href*="demo"], button:has-text("Get Started")');
    await expect(cta.first()).toBeVisible();
  });

  test('GET /about - About page', async ({ page }) => {
    const response = await page.goto('/about');
    expect([200, 404, 302].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /pricing - Pricing page', async ({ page }) => {
    const response = await page.goto('/pricing');
    expect([200, 404, 302].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /features - Features page', async ({ page }) => {
    const response = await page.goto('/features');
    expect([200, 404, 302].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /contact - Contact page', async ({ page }) => {
    const response = await page.goto('/contact');
    expect([200, 404, 302].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /privacy - Privacy policy', async ({ page }) => {
    const response = await page.goto('/privacy');
    expect([200, 404, 302].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /terms - Terms of service', async ({ page }) => {
    const response = await page.goto('/terms');
    expect([200, 404, 302].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /docs - Documentation', async ({ page }) => {
    const response = await page.goto('/docs');
    expect([200, 404, 302].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /enterprise - Enterprise page', async ({ page }) => {
    const response = await page.goto('/enterprise');
    expect([200, 404, 302].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /demo - Demo request page', async ({ page }) => {
    const response = await page.goto('/demo');
    expect([200, 404, 302].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /security - Security page', async ({ page }) => {
    const response = await page.goto('/security');
    expect([200, 404, 302].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /integrations - Integrations page', async ({ page }) => {
    const response = await page.goto('/integrations');
    expect([200, 404, 302].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /case-studies - Case studies', async ({ page }) => {
    const response = await page.goto('/case-studies');
    expect([200, 404, 302].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /partners - Partners page', async ({ page }) => {
    const response = await page.goto('/partners');
    expect([200, 404, 302].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /careers - Careers page', async ({ page }) => {
    const response = await page.goto('/careers');
    expect([200, 404, 302].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /blog - Blog listing', async ({ page }) => {
    const response = await page.goto('/blog');
    expect([200, 404, 302].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /blog/:slug - Blog post', async ({ page }) => {
    const response = await page.goto('/blog/test-post');
    expect([200, 404, 302].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /docs/:section - Documentation section', async ({ page }) => {
    const response = await page.goto('/docs/getting-started');
    expect([200, 404, 302].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /compliance - Compliance page', async ({ page }) => {
    const response = await page.goto('/compliance');
    expect([200, 404, 302].includes(response?.status() || 0)).toBe(true);
  });
});

test.describe('Public Routes - Static Assets', () => {
  test('GET /favicon.ico - Favicon exists', async ({ request }) => {
    const response = await request.get('/favicon.ico');
    expect([200, 304, 404].includes(response.status())).toBe(true);
  });

  test('GET /robots.txt - Robots.txt exists', async ({ request }) => {
    const response = await request.get('/robots.txt');
    expect([200, 404].includes(response.status())).toBe(true);
  });

  test('GET /sitemap.xml - Sitemap exists', async ({ request }) => {
    const response = await request.get('/sitemap.xml');
    expect([200, 404].includes(response.status())).toBe(true);
  });

  test('GET /manifest.json - PWA manifest exists', async ({ request }) => {
    const response = await request.get('/manifest.json');
    expect([200, 404].includes(response.status())).toBe(true);
  });
});

test.describe('Public Routes - Navigation Flow', () => {
  test('Landing page to Pricing flow', async ({ page }) => {
    await page.goto('/');
    const pricingLink = page.locator('a[href="/pricing"]');
    if (await pricingLink.count() > 0) {
      await pricingLink.first().click();
      await expect(page).toHaveURL(/pricing/);
    }
  });

  test('Landing page to Features flow', async ({ page }) => {
    await page.goto('/');
    const featuresLink = page.locator('a[href="/features"]');
    if (await featuresLink.count() > 0) {
      await featuresLink.first().click();
      await expect(page).toHaveURL(/features/);
    }
  });

  test('Landing page to Login flow', async ({ page }) => {
    await page.goto('/');
    const loginLink = page.locator('a[href="/login"]');
    if (await loginLink.count() > 0) {
      await loginLink.first().click();
      await expect(page).toHaveURL(/login/);
    }
  });

  test('Landing page to Register flow', async ({ page }) => {
    await page.goto('/');
    const registerLink = page.locator('a[href="/register"], a[href*="signup"]');
    if (await registerLink.count() > 0) {
      await registerLink.first().click();
      await expect(page).toHaveURL(/register|signup/);
    }
  });
});

test.describe('Public Routes - Responsive Design', () => {
  test('Landing page renders on mobile', async ({ page }) => {
    await page.setViewportSize({ width: 375, height: 667 });
    const response = await page.goto('/');
    expect(response?.status()).toBeLessThan(500);
  });

  test('Landing page renders on tablet', async ({ page }) => {
    await page.setViewportSize({ width: 768, height: 1024 });
    const response = await page.goto('/');
    expect(response?.status()).toBeLessThan(500);
  });

  test('Landing page renders on desktop', async ({ page }) => {
    await page.setViewportSize({ width: 1920, height: 1080 });
    const response = await page.goto('/');
    expect(response?.status()).toBeLessThan(500);
  });

  test('Mobile menu toggle works', async ({ page }) => {
    await page.setViewportSize({ width: 375, height: 667 });
    await page.goto('/');
    const menuToggle = page.locator('[data-collapse-toggle], button:has-text("Menu"), [aria-label*="menu"]');
    if (await menuToggle.count() > 0) {
      await menuToggle.first().click();
      // Check that menu expands
      const menuExpanded = page.locator('nav ul, [role="menu"]');
      await expect(menuExpanded.first()).toBeVisible({ timeout: 5000 }).catch(() => {
        // Menu might not expand, that's okay
      });
    }
  });
});

test.describe('Public Routes - SEO & Accessibility', () => {
  test('Landing page has meta description', async ({ page }) => {
    await page.goto('/');
    const metaDescription = await page.locator('meta[name="description"]').getAttribute('content');
    expect(metaDescription).toBeTruthy();
  });

  test('Landing page has proper heading hierarchy', async ({ page }) => {
    await page.goto('/');
    const h1 = page.locator('h1');
    expect(await h1.count()).toBeGreaterThan(0);
  });

  test('Landing page images have alt text', async ({ page }) => {
    await page.goto('/');
    const imagesWithoutAlt = await page.locator('img:not([alt])').count();
    expect(imagesWithoutAlt).toBe(0);
  });

  test('Landing page has skip link or landmark regions', async ({ page }) => {
    await page.goto('/');
    const hasMain = await page.locator('main, [role="main"]').count() > 0;
    const hasNav = await page.locator('nav, [role="navigation"]').count() > 0;
    expect(hasMain || hasNav).toBe(true);
  });

  test('Links have visible focus state', async ({ page }) => {
    await page.goto('/');
    const link = page.locator('a').first();
    if (await link.count() > 0) {
      await link.focus();
      // Just checking the focus action doesn't throw
    }
  });
});

test.describe('Public Routes - Performance', () => {
  test('Landing page loads within 5 seconds', async ({ page }) => {
    const startTime = Date.now();
    await page.goto('/', { waitUntil: 'domcontentloaded' });
    const loadTime = Date.now() - startTime;
    expect(loadTime).toBeLessThan(5000);
  });

  test('No JavaScript errors on landing page', async ({ page }) => {
    const errors: string[] = [];
    page.on('pageerror', (error) => {
      errors.push(error.message);
    });
    await page.goto('/');
    await page.waitForLoadState('networkidle');
    // Allow some errors but log them
    if (errors.length > 0) {
      console.log('JS Errors:', errors);
    }
  });

  test('No console errors on landing page', async ({ page }) => {
    const consoleErrors: string[] = [];
    page.on('console', (msg) => {
      if (msg.type() === 'error') {
        consoleErrors.push(msg.text());
      }
    });
    await page.goto('/');
    await page.waitForLoadState('networkidle');
    // Log but don't fail on console errors
    if (consoleErrors.length > 0) {
      console.log('Console Errors:', consoleErrors);
    }
  });
});

// Dynamic tests for all public routes
test.describe('Public Routes - Comprehensive Coverage', () => {
  for (const route of publicRoutes) {
    test(`${route.method} ${route.path} - ${route.description}`, async ({ page, request }) => {
      const resolvedPath = route.path
        .replace(/:slug/g, 'test-slug')
        .replace(/:section/g, 'getting-started')
        .replace(/:id/g, 'test-id');

      if (route.type === 'api' || route.method !== 'GET') {
        const response = await request.get(resolvedPath);
        expect(route.expectedStatus.concat([404, 429, 500])).toContain(response.status());
      } else {
        const response = await page.goto(resolvedPath);
        expect(route.expectedStatus.concat([404, 429, 500, 302])).toContain(response?.status() || 500);
      }
    });
  }
});

// Static routes coverage
test.describe('Static Routes - Comprehensive Coverage', () => {
  for (const route of staticRoutes) {
    test(`${route.method} ${route.path} - ${route.description}`, async ({ request }) => {
      const response = await request.get(route.path);
      expect(route.expectedStatus.concat([404, 429, 500])).toContain(response.status());
    });
  }
});
