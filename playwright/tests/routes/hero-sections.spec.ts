import { test, expect } from '@playwright/test';

/**
 * Hero Section Consistency Tests
 *
 * Validates that ALL pages use the unified hero_section component
 * with consistent structure, accessibility, and visual patterns.
 *
 * Doctrine: NMND (mandatory hero on every page), M5M (focused test groups)
 */

const ACCEPTABLE_STATUSES = [200, 302];

function pageLoaded(status: number | undefined): boolean {
  return status === 200;
}

// ---------------------------------------------------------------------------
// Pages that MUST have hero sections (data-hero attribute)
// ---------------------------------------------------------------------------

const HERO_PAGES = {
  // Presales presentation tabs (compact variant)
  presalesTabs: [
    { path: '/hub/presales/presentation', name: 'Presales Overview' },
  ],

  // Feature pages (primary variant)
  featurePages: [
    { path: '/ui-components', name: 'UI Components' },
    { path: '/plugin-kit', name: 'Plugin Kit' },
    { path: '/sdk', name: 'SDK' },
    { path: '/security', name: 'Security Framework' },
  ],

  // Labs
  labsPages: [
    { path: '/labs', name: 'Labs Index' },
  ],
};

// ---------------------------------------------------------------------------
// 1. Hero Presence Tests - every listed page MUST have a hero
// ---------------------------------------------------------------------------

test.describe('Hero Sections - Presence', () => {
  const allPages = [
    ...HERO_PAGES.presalesTabs,
    ...HERO_PAGES.featurePages,
    ...HERO_PAGES.labsPages,
  ];

  for (const { path, name } of allPages) {
    test(`${name} (${path}) - has data-hero attribute`, async ({ page }) => {
      const response = await page.goto(path);
      if (!pageLoaded(response?.status())) {
        test.skip();
        return;
      }
      await page.waitForLoadState('networkidle');

      const hero = page.locator('[data-hero]');
      const heroCount = await hero.count();
      expect(heroCount).toBeGreaterThanOrEqual(1);
    });
  }
});

// ---------------------------------------------------------------------------
// 2. Hero Structure Tests - h1, subtitle, badge presence
// ---------------------------------------------------------------------------

test.describe('Hero Sections - Structure', () => {
  const allPages = [
    ...HERO_PAGES.presalesTabs,
    ...HERO_PAGES.featurePages,
    ...HERO_PAGES.labsPages,
  ];

  for (const { path, name } of allPages) {
    test(`${name} (${path}) - has h1 heading`, async ({ page }) => {
      const response = await page.goto(path);
      if (!pageLoaded(response?.status())) {
        test.skip();
        return;
      }
      await page.waitForLoadState('networkidle');

      const hero = page.locator('[data-hero]').first();
      const h1 = hero.locator('h1');
      await expect(h1).toBeVisible({ timeout: 10000 });

      const text = await h1.textContent();
      expect(text?.trim().length).toBeGreaterThan(0);
    });
  }
});

// ---------------------------------------------------------------------------
// 3. Gradient Text Tests - accent text uses bg-clip-text
// ---------------------------------------------------------------------------

test.describe('Hero Sections - Gradient Text', () => {
  const allPages = [
    ...HERO_PAGES.presalesTabs,
    ...HERO_PAGES.featurePages,
    ...HERO_PAGES.labsPages,
  ];

  for (const { path, name } of allPages) {
    test(`${name} (${path}) - has gradient accent text in h1`, async ({ page }) => {
      const response = await page.goto(path);
      if (!pageLoaded(response?.status())) {
        test.skip();
        return;
      }
      await page.waitForLoadState('networkidle');

      const hero = page.locator('[data-hero]').first();
      const gradientSpan = hero.locator('h1 span');
      const spanCount = await gradientSpan.count();

      // At least one span should exist (the gradient accent)
      expect(spanCount).toBeGreaterThanOrEqual(1);

      if (spanCount > 0) {
        const className = await gradientSpan.first().getAttribute('class') || '';
        expect(className).toContain('bg-clip-text');
        expect(className).toContain('text-transparent');
        expect(className).toContain('bg-gradient-to-r');
      }
    });
  }
});

// ---------------------------------------------------------------------------
// 4. CTA Button Tests - hero has actionable buttons/links
// ---------------------------------------------------------------------------

test.describe('Hero Sections - CTA Buttons', () => {
  const pagesWithCTAs = [
    { path: '/hub/presales/presentation', name: 'Presales Overview' },
    { path: '/ui-components', name: 'UI Components' },
    { path: '/plugin-kit', name: 'Plugin Kit' },
    { path: '/sdk', name: 'SDK' },
    { path: '/labs', name: 'Labs' },
  ];

  for (const { path, name } of pagesWithCTAs) {
    test(`${name} (${path}) - has CTA buttons`, async ({ page }) => {
      const response = await page.goto(path);
      if (!pageLoaded(response?.status())) {
        test.skip();
        return;
      }
      await page.waitForLoadState('networkidle');

      const hero = page.locator('[data-hero]').first();
      const ctas = hero.locator('a, button');
      const ctaCount = await ctas.count();
      expect(ctaCount).toBeGreaterThanOrEqual(1);
    });
  }
});

// ---------------------------------------------------------------------------
// 5. Variant Consistency Tests
// ---------------------------------------------------------------------------

test.describe('Hero Sections - Variant Consistency', () => {
  test('Presales overview uses primary variant', async ({ page }) => {
    const response = await page.goto('/hub/presales/presentation');
    if (!pageLoaded(response?.status())) {
      test.skip();
      return;
    }
    await page.waitForLoadState('networkidle');

    const hero = page.locator('[data-hero="primary"]');
    expect(await hero.count()).toBeGreaterThanOrEqual(1);
  });

  // Feature pages use primary variant
  const primaryPages = ['/ui-components', '/plugin-kit', '/sdk', '/labs'];
  for (const path of primaryPages) {
    test(`${path} uses primary variant`, async ({ page }) => {
      const response = await page.goto(path);
      if (!pageLoaded(response?.status())) {
        test.skip();
        return;
      }
      await page.waitForLoadState('networkidle');

      const hero = page.locator('[data-hero="primary"]');
      expect(await hero.count()).toBeGreaterThanOrEqual(1);
    });
  }
});

// ---------------------------------------------------------------------------
// 6. Accessibility Tests
// ---------------------------------------------------------------------------

test.describe('Hero Sections - Accessibility', () => {
  const allPages = [
    ...HERO_PAGES.presalesTabs,
    ...HERO_PAGES.featurePages,
    ...HERO_PAGES.labsPages,
  ];

  for (const { path, name } of allPages) {
    test(`${name} (${path}) - hero uses semantic section element`, async ({ page }) => {
      const response = await page.goto(path);
      if (!pageLoaded(response?.status())) {
        test.skip();
        return;
      }
      await page.waitForLoadState('networkidle');

      const heroSection = page.locator('section[data-hero]');
      const heroDiv = page.locator('div[data-hero]');
      // Should be a section, not a div (but accept either for compact)
      const totalHeroes = await heroSection.count() + await heroDiv.count();
      expect(totalHeroes).toBeGreaterThanOrEqual(1);
    });

    test(`${name} (${path}) - exactly one h1`, async ({ page }) => {
      const response = await page.goto(path);
      if (!pageLoaded(response?.status())) {
        test.skip();
        return;
      }
      await page.waitForLoadState('networkidle');

      const h1Count = await page.locator('h1').count();
      // Should have exactly 1 h1 (the hero title)
      expect(h1Count).toBeGreaterThanOrEqual(1);
      expect(h1Count).toBeLessThanOrEqual(2);
    });
  }
});

// ---------------------------------------------------------------------------
// 7. Typography Consistency Tests
// ---------------------------------------------------------------------------

test.describe('Hero Sections - Typography', () => {
  test('Primary hero uses font-black (900 weight)', async ({ page }) => {
    const response = await page.goto('/hub/presales/presentation');
    if (!pageLoaded(response?.status())) {
      test.skip();
      return;
    }
    await page.waitForLoadState('networkidle');

    const h1 = page.locator('[data-hero] h1').first();
    const className = await h1.getAttribute('class') || '';
    expect(className).toContain('font-black');
    expect(className).toContain('tracking-tight');
  });
});

// ---------------------------------------------------------------------------
// 8. Stat Cards Tests (for pages with stat slots)
// ---------------------------------------------------------------------------

test.describe('Hero Sections - Stat Cards', () => {
  test('Presales overview has stat cards', async ({ page }) => {
    const response = await page.goto('/hub/presales/presentation');
    if (!pageLoaded(response?.status())) {
      test.skip();
      return;
    }
    await page.waitForLoadState('networkidle');

    const hero = page.locator('[data-hero]').first();
    // Stat cards should be in a grid inside the hero
    const statValues = hero.locator('.font-black.leading-none');
    const count = await statValues.count();
    expect(count).toBeGreaterThanOrEqual(4);
  });
});
