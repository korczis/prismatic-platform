import { test, expect } from '@playwright/test';

/**
 * Visual Consistency & Cross-Browser Rendering Tests
 *
 * Validates that all section list pages render with consistent visual structure
 * across browsers. These tests validate DOM structure and computed styles
 * that are the root cause of visual inconsistencies.
 *
 * Key checks:
 * - Hero sections have gradient backgrounds
 * - prose-invert styling is applied on dark gradient backgrounds
 * - Grid layouts use consistent column counts
 * - Card components have uniform styling
 * - Consistent section structure across routes
 */

const SECTION_PAGES = [
  { path: '/agents/', label: 'Agents', accentColor: 'purple' },
  { path: '/architecture/', label: 'Architecture', accentColor: 'emerald' },
  { path: '/osint/', label: 'OSINT', accentColor: 'emerald' },
  { path: '/technologies/', label: 'Technologies', accentColor: 'teal' },
  { path: '/apps/', label: 'Apps', accentColor: 'blue' },
  { path: '/commands/', label: 'Commands', accentColor: 'amber' },
];

test.describe('Hero section visual consistency', () => {
  for (const sectionPage of SECTION_PAGES) {
    test(`${sectionPage.label} has a gradient hero section`, async ({ page }) => {
      await page.goto(sectionPage.path);
      await page.waitForLoadState('domcontentloaded');

      // Find any section with gradient background (not necessarily the first one)
      const gradientHero = await page.evaluate(() => {
        const sections = document.querySelectorAll('section');
        for (const section of sections) {
          const cls = section.className || '';
          if (cls.includes('bg-gradient-to')) {
            return {
              found: true,
              classes: cls.substring(0, 120),
              hasH1: section.querySelector('h1') !== null,
            };
          }
        }
        return { found: false, classes: '', hasH1: false };
      });

      expect(gradientHero.found, `${sectionPage.label} has no gradient hero section`).toBe(true);
    });

    test(`${sectionPage.label} hero h1 is white text`, async ({ page }) => {
      await page.goto(sectionPage.path);
      await page.waitForLoadState('domcontentloaded');

      // Find h1 inside gradient section
      const h1Info = await page.evaluate(() => {
        const sections = document.querySelectorAll('section');
        for (const section of sections) {
          if ((section.className || '').includes('bg-gradient-to')) {
            const h1 = section.querySelector('h1');
            if (h1) {
              return { found: true, classes: h1.className };
            }
          }
        }
        return { found: false, classes: '' };
      });

      if (h1Info.found) {
        expect(h1Info.classes).toContain('text-white');
      }
    });

    test(`${sectionPage.label} prose-invert on dark hero background`, async ({ page }) => {
      await page.goto(sectionPage.path);
      await page.waitForLoadState('domcontentloaded');

      // If the gradient hero section contains a .prose element,
      // it must use prose-invert for readability on dark backgrounds
      const proseInfo = await page.evaluate(() => {
        const sections = document.querySelectorAll('section');
        for (const section of sections) {
          if ((section.className || '').includes('bg-gradient-to')) {
            const proseEls = section.querySelectorAll('.prose');
            const results: { classes: string; hasInvert: boolean }[] = [];
            for (const el of proseEls) {
              results.push({
                classes: el.className,
                hasInvert: el.classList.contains('prose-invert'),
              });
            }
            return results;
          }
        }
        return [];
      });

      for (const prose of proseInfo) {
        expect(
          prose.hasInvert,
          `Prose container in ${sectionPage.label} hero missing prose-invert (classes: ${prose.classes})`
        ).toBe(true);
      }
    });
  }

  test('agents page specifically has h1 in gradient section', async ({ page }) => {
    // Individual validation for the key page that triggered the original bug
    await page.goto('/agents/');
    await page.waitForLoadState('domcontentloaded');

    const hasH1InGradient = await page.evaluate(() => {
      const sections = document.querySelectorAll('section');
      for (const section of sections) {
        if ((section.className || '').includes('bg-gradient-to')) {
          return section.querySelector('h1') !== null;
        }
      }
      return false;
    });

    expect(hasH1InGradient, 'Agents page missing h1 in gradient hero').toBe(true);
  });
});

test.describe('Grid layout consistency', () => {
  for (const sectionPage of SECTION_PAGES) {
    test(`${sectionPage.label} card grid uses responsive columns`, async ({ page }) => {
      await page.goto(sectionPage.path);
      await page.waitForLoadState('domcontentloaded');

      // Find card grid containers
      const grids = page.locator('.grid.gap-4');

      if (await grids.count() > 0) {
        const gridClasses = await grids.first().getAttribute('class') || '';

        // Should have responsive column definitions
        const hasResponsiveCols =
          gridClasses.includes('md:grid-cols-') ||
          gridClasses.includes('lg:grid-cols-') ||
          gridClasses.includes('xl:grid-cols-');

        expect(
          hasResponsiveCols,
          `${sectionPage.label} card grid missing responsive column classes`
        ).toBe(true);
      }
    });
  }

  test('agents and architecture use same grid pattern', async ({ page }) => {
    const gridClasses: Record<string, string> = {};

    for (const path of ['/agents/', '/architecture/']) {
      await page.goto(path);
      await page.waitForLoadState('domcontentloaded');

      const grid = page.locator('.grid.gap-4').first();
      if (await grid.count() > 0) {
        gridClasses[path] = (await grid.getAttribute('class')) || '';
      }
    }

    // Both should use the same column pattern
    if (gridClasses['/agents/'] && gridClasses['/architecture/']) {
      const agentCols = gridClasses['/agents/'].match(/xl:grid-cols-\d/)?.[0] || '';
      const archCols = gridClasses['/architecture/'].match(/xl:grid-cols-\d/)?.[0] || '';

      expect(agentCols).toBe(archCols);
    }
  });
});

test.describe('Card component consistency', () => {
  for (const sectionPage of SECTION_PAGES) {
    test(`${sectionPage.label} cards have consistent styling`, async ({ page }) => {
      await page.goto(sectionPage.path);
      await page.waitForLoadState('domcontentloaded');
      await page.waitForTimeout(500);

      // Check cards in the grid
      const cards = page.locator('.grid.gap-4 a.group, .grid.gap-4 > a');

      if (await cards.count() > 0) {
        const firstCardClasses = await cards.first().getAttribute('class') || '';

        // Cards should have consistent base styling
        expect(firstCardClasses).toContain('rounded');
        expect(firstCardClasses).toContain('border');
        expect(firstCardClasses).toContain('hover:');
      }
    });
  }
});

test.describe('Dark mode support', () => {
  for (const sectionPage of SECTION_PAGES) {
    test(`${sectionPage.label} page has dark mode classes somewhere`, async ({ page }) => {
      await page.goto(sectionPage.path);
      await page.waitForLoadState('domcontentloaded');

      // Check that dark: variants exist somewhere on the page (not just the second section)
      const hasDarkMode = await page.evaluate(() => {
        const allElements = document.querySelectorAll('[class*="dark:"]');
        return allElements.length > 0;
      });

      expect(hasDarkMode, `${sectionPage.label} has no dark: classes`).toBe(true);
    });
  }
});

test.describe('Navigation consistency', () => {
  test('all pages have fixed navigation bar', async ({ page }) => {
    for (const sectionPage of SECTION_PAGES) {
      await page.goto(sectionPage.path);
      await page.waitForLoadState('domcontentloaded');

      const nav = page.locator('nav.fixed');
      await expect(nav).toBeVisible();
    }
  });

  test('all pages have footer', async ({ page }) => {
    for (const sectionPage of SECTION_PAGES) {
      await page.goto(sectionPage.path);
      await page.waitForLoadState('domcontentloaded');

      const footer = page.locator('footer');
      await expect(footer).toBeVisible();
    }
  });
});

test.describe('Stats section consistency', () => {
  const pagesWithStats = ['/agents/', '/architecture/'];

  for (const path of pagesWithStats) {
    test(`${path} stats grid displays properly`, async ({ page }) => {
      await page.goto(path);
      await page.waitForLoadState('domcontentloaded');
      await page.waitForTimeout(500);

      // Find the stats grid by looking for grid with grid-cols-2 containing stat cards
      const statsInfo = await page.evaluate(() => {
        // Find grids that have grid-cols-2 in their class
        const grids = document.querySelectorAll('.grid');
        for (const grid of grids) {
          const cls = grid.className || '';
          if (cls.includes('grid-cols-2') && cls.includes('gap-4') && cls.includes('mb-8')) {
            const children = grid.querySelectorAll(':scope > div');
            const hasNumbers = grid.querySelector('.text-3xl') !== null;
            const hasLabels = grid.querySelector('.text-sm') !== null;
            return {
              found: true,
              childCount: children.length,
              hasNumbers,
              hasLabels,
            };
          }
        }
        return { found: false, childCount: 0, hasNumbers: false, hasLabels: false };
      });

      if (statsInfo.found) {
        expect(statsInfo.childCount).toBe(4);
        expect(statsInfo.hasNumbers).toBe(true);
        expect(statsInfo.hasLabels).toBe(true);
      }
    });
  }
});
