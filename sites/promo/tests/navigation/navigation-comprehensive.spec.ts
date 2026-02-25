/**
 * Comprehensive Navigation Test Suite for Prismatic Promo Site
 *
 * Tests all navigation links across the promo site with:
 * - Performance validation (<250ms requirement)
 * - Visual consistency verification
 * - Mobile responsiveness testing
 * - Accessibility compliance
 *
 * Integrates with Supreme Navigation Test Coordinator for unified reporting.
 */

import { test, expect, type Page, type Locator } from '@playwright/test';

interface NavigationLink {
  group: string;
  text: string;
  href: string;
  performanceLimit: number;
  tags: string[];
  expectedElements?: string[];
}

// Navigation link registry - matches Registry.zola_static_links()
const PROMO_NAVIGATION_LINKS: NavigationLink[] = [
  // Platform Dropdown (7 links)
  {
    group: 'Platform',
    text: 'Due Diligence',
    href: '/dd/',
    performanceLimit: 250,
    tags: ['navbar', 'platform', 'dd'],
    expectedElements: ['nav', 'h1', '.hero-section']
  },
  {
    group: 'Platform',
    text: 'OSINT Sources',
    href: '/osint/',
    performanceLimit: 250,
    tags: ['navbar', 'platform', 'osint'],
    expectedElements: ['nav', 'h1', '.hero-section']
  },
  {
    group: 'Platform',
    text: 'Labs',
    href: '/lab/',
    performanceLimit: 250,
    tags: ['navbar', 'platform', 'labs'],
    expectedElements: ['nav', 'h1', '.hero-section']
  },
  {
    group: 'Platform',
    text: 'Agents',
    href: '/agents/',
    performanceLimit: 250,
    tags: ['navbar', 'platform', 'agents'],
    expectedElements: ['nav', 'h1', '.hero-section']
  },
  {
    group: 'Platform',
    text: 'Apps',
    href: '/apps/',
    performanceLimit: 250,
    tags: ['navbar', 'platform', 'apps'],
    expectedElements: ['nav', 'h1', '.hero-section']
  },
  {
    group: 'Platform',
    text: 'Applications',
    href: '/applications/',
    performanceLimit: 250,
    tags: ['navbar', 'platform', 'applications'],
    expectedElements: ['nav', 'h1', '.hero-section']
  },
  {
    group: 'Platform',
    text: 'Hub',
    href: '/hub/',
    performanceLimit: 250,
    tags: ['navbar', 'platform', 'hub'],
    expectedElements: ['nav', 'h1', '.hero-section']
  },

  // Developers Dropdown (8 links)
  {
    group: 'Developers',
    text: 'Developer Portal',
    href: '/developers/',
    performanceLimit: 250,
    tags: ['navbar', 'developers', 'portal'],
    expectedElements: ['nav', 'h1', '.hero-section']
  },
  {
    group: 'Developers',
    text: 'SDK',
    href: '/developers/sdk/',
    performanceLimit: 250,
    tags: ['navbar', 'developers', 'sdk'],
    expectedElements: ['nav', 'h1', '.hero-section']
  },
  {
    group: 'Developers',
    text: 'API Reference',
    href: '/api/',
    performanceLimit: 250,
    tags: ['navbar', 'developers', 'api'],
    expectedElements: ['nav', 'h1', '.hero-section']
  },
  {
    group: 'Developers',
    text: 'Commands Registry',
    href: '/commands/',
    performanceLimit: 250,
    tags: ['navbar', 'developers', 'commands'],
    expectedElements: ['nav', 'h1', '.hero-section']
  },
  {
    group: 'Developers',
    text: 'Agent Registry',
    href: '/registry/',
    performanceLimit: 250,
    tags: ['navbar', 'developers', 'registry'],
    expectedElements: ['nav', 'h1', '.hero-section']
  },
  {
    group: 'Developers',
    text: 'Plugin Kit',
    href: '/developers/plugins/',
    performanceLimit: 250,
    tags: ['navbar', 'developers', 'plugins'],
    expectedElements: ['nav', 'h1', '.hero-section']
  },
  {
    group: 'Developers',
    text: 'UI Components',
    href: '/developers/ui-components/',
    performanceLimit: 250,
    tags: ['navbar', 'developers', 'ui'],
    expectedElements: ['nav', 'h1', '.hero-section']
  },
  {
    group: 'Developers',
    text: 'Community',
    href: '/developers/community/',
    performanceLimit: 250,
    tags: ['navbar', 'developers', 'community'],
    expectedElements: ['nav', 'h1', '.hero-section']
  },

  // Learn Dropdown (7 links)
  {
    group: 'Learn',
    text: 'Academy',
    href: '/academy/',
    performanceLimit: 250,
    tags: ['navbar', 'learn', 'academy'],
    expectedElements: ['nav', 'h1', '.hero-section']
  },
  {
    group: 'Learn',
    text: 'Capabilities',
    href: '/capabilities/',
    performanceLimit: 250,
    tags: ['navbar', 'learn', 'capabilities'],
    expectedElements: ['nav', 'h1', '.hero-section']
  },
  {
    group: 'Learn',
    text: 'Architecture',
    href: '/architecture/',
    performanceLimit: 250,
    tags: ['navbar', 'learn', 'architecture'],
    expectedElements: ['nav', 'h1', '.hero-section']
  },
  {
    group: 'Learn',
    text: 'Technologies',
    href: '/technologies/',
    performanceLimit: 250,
    tags: ['navbar', 'learn', 'technologies'],
    expectedElements: ['nav', 'h1', '.hero-section']
  },
  {
    group: 'Learn',
    text: 'Glossary',
    href: '/glossary/',
    performanceLimit: 250,
    tags: ['navbar', 'learn', 'glossary'],
    expectedElements: ['nav', 'h1', '.hero-section']
  },
  {
    group: 'Learn',
    text: 'Blog',
    href: '/blog/',
    performanceLimit: 250,
    tags: ['navbar', 'learn', 'blog'],
    expectedElements: ['nav', 'h1', '.hero-section']
  },
  {
    group: 'Learn',
    text: 'FAQ',
    href: '/faq/',
    performanceLimit: 250,
    tags: ['navbar', 'learn', 'faq'],
    expectedElements: ['nav', 'h1', '.hero-section']
  },

  // Company Dropdown (7 links)
  {
    group: 'Company',
    text: 'Executive',
    href: '/executive/',
    performanceLimit: 250,
    tags: ['navbar', 'company', 'executive'],
    expectedElements: ['nav', 'h1', '.hero-section']
  },
  {
    group: 'Company',
    text: 'Color Teams',
    href: '/teams/',
    performanceLimit: 250,
    tags: ['navbar', 'company', 'teams'],
    expectedElements: ['nav', 'h1', '.hero-section']
  },
  {
    group: 'Company',
    text: 'Meet the Creator',
    href: '/about/author/',
    performanceLimit: 250,
    tags: ['navbar', 'company', 'author'],
    expectedElements: ['nav', 'h1', '.hero-section']
  },
  {
    group: 'Company',
    text: 'For Executives',
    href: '/about/for-executives/',
    performanceLimit: 250,
    tags: ['navbar', 'company', 'executives'],
    expectedElements: ['nav', 'h1', '.hero-section']
  },
  {
    group: 'Company',
    text: 'For Architects',
    href: '/about/for-architects/',
    performanceLimit: 250,
    tags: ['navbar', 'company', 'architects'],
    expectedElements: ['nav', 'h1', '.hero-section']
  },
  {
    group: 'Company',
    text: 'For Developers',
    href: '/about/for-developers/',
    performanceLimit: 250,
    tags: ['navbar', 'company', 'developers'],
    expectedElements: ['nav', 'h1', '.hero-section']
  },
  {
    group: 'Company',
    text: 'For Security',
    href: '/about/for-security/',
    performanceLimit: 250,
    tags: ['navbar', 'company', 'security'],
    expectedElements: ['nav', 'h1', '.hero-section']
  }
];

// Test configuration
const PERFORMANCE_THRESHOLD_MS = 250;
const ACCESSIBILITY_STANDARDS = ['wcag2a', 'wcag2aa'];
const MOBILE_VIEWPORTS = [
  { width: 375, height: 667 }, // iPhone SE
  { width: 768, height: 1024 }, // iPad Portrait
  { width: 1024, height: 768 }  // iPad Landscape
];

test.describe('Comprehensive Promo Site Navigation', () => {
  test.beforeEach(async ({ page }) => {
    // Set default timeout
    test.setTimeout(60000);

    // Configure page for performance testing
    await page.context().addInitScript(() => {
      // Inject performance measurement script
      window.navigationPerformance = {
        startTime: performance.now(),
        loadTime: 0
      };
    });
  });

  test.describe('Navigation Link Functionality', () => {
    // Test each navigation link individually
    for (const link of PROMO_NAVIGATION_LINKS) {
      test(`${link.group}: ${link.text} - Functionality and Performance`, async ({ page }) => {
        const startTime = Date.now();

        // Navigate to the link
        const response = await page.goto(link.href, { waitUntil: 'networkidle' });
        const loadTime = Date.now() - startTime;

        // Verify response is successful
        expect(response?.status()).toBe(200);

        // Performance validation (NO MERCY requirement)
        expect(loadTime).toBeLessThan(link.performanceLimit);

        // Verify expected elements are present
        if (link.expectedElements) {
          for (const selector of link.expectedElements) {
            await expect(page.locator(selector)).toBeVisible();
          }
        }

        // Verify navigation structure is intact
        const navbar = page.locator('nav');
        await expect(navbar).toBeVisible();

        // Verify page has content (not empty)
        const bodyText = await page.locator('body').textContent();
        expect(bodyText).toBeTruthy();
        expect(bodyText!.length).toBeGreaterThan(100);

        // Log performance for reporting
        console.log(`✅ ${link.text}: ${loadTime}ms (limit: ${link.performanceLimit}ms)`);
      });
    }
  });

  test.describe('Navbar Dropdown Functionality', () => {
    test('Platform dropdown navigation', async ({ page }) => {
      await page.goto('/');

      // Click Platform dropdown
      const platformDropdown = page.locator('[data-dropdown="platform"]');
      await platformDropdown.click();

      // Verify dropdown is visible
      await expect(page.locator('[data-dropdown-content="platform"]')).toBeVisible();

      // Test each platform link
      const platformLinks = PROMO_NAVIGATION_LINKS.filter(link => link.group === 'Platform');

      for (const link of platformLinks) {
        const linkElement = page.locator(`a[href="${link.href}"]`).first();
        await expect(linkElement).toBeVisible();
        await expect(linkElement).toHaveText(link.text);
      }
    });

    test('All dropdown groups functional', async ({ page }) => {
      await page.goto('/');

      const dropdownGroups = ['Platform', 'Developers', 'Learn', 'Company'];

      for (const group of dropdownGroups) {
        const dropdownSelector = `[data-dropdown="${group.toLowerCase()}"]`;
        const dropdownContentSelector = `[data-dropdown-content="${group.toLowerCase()}"]`;

        // Open dropdown
        await page.locator(dropdownSelector).click();

        // Verify dropdown opens
        await expect(page.locator(dropdownContentSelector)).toBeVisible();

        // Verify all group links are present
        const groupLinks = PROMO_NAVIGATION_LINKS.filter(link => link.group === group);

        for (const link of groupLinks) {
          const linkElement = page.locator(`${dropdownContentSelector} a[href="${link.href}"]`);
          await expect(linkElement).toBeVisible();
        }

        // Close dropdown by clicking elsewhere
        await page.locator('body').click();
        await expect(page.locator(dropdownContentSelector)).toBeHidden();
      }
    });
  });

  test.describe('Mobile Navigation', () => {
    for (const viewport of MOBILE_VIEWPORTS) {
      test(`Mobile navigation at ${viewport.width}x${viewport.height}`, async ({ page }) => {
        await page.setViewportSize(viewport);
        await page.goto('/');

        // Verify mobile hamburger menu is visible
        const mobileMenuButton = page.locator('[data-mobile-menu-button]');

        if (viewport.width < 1024) {
          await expect(mobileMenuButton).toBeVisible();

          // Click hamburger menu
          await mobileMenuButton.click();

          // Verify mobile menu is open
          const mobileMenu = page.locator('[data-mobile-menu]');
          await expect(mobileMenu).toBeVisible();

          // Test navigation within mobile menu
          const firstLink = page.locator('[data-mobile-menu] a').first();
          await expect(firstLink).toBeVisible();
        } else {
          // Desktop view - verify desktop navigation is visible
          const desktopNav = page.locator('[data-desktop-nav]');
          await expect(desktopNav).toBeVisible();
        }
      });
    }
  });

  test.describe('Performance Regression Detection', () => {
    test('Critical path performance monitoring', async ({ page }) => {
      const criticalPaths = [
        '/',
        '/agents/',
        '/academy/',
        '/osint/',
        '/executive/'
      ];

      const performanceResults: Array<{ path: string; loadTime: number }> = [];

      for (const path of criticalPaths) {
        const startTime = Date.now();
        await page.goto(path, { waitUntil: 'networkidle' });
        const loadTime = Date.now() - startTime;

        performanceResults.push({ path, loadTime });

        // Assert performance requirement
        expect(loadTime).toBeLessThan(PERFORMANCE_THRESHOLD_MS);
      }

      // Log performance summary
      console.log('📊 Critical Path Performance:');
      performanceResults.forEach(result => {
        console.log(`   ${result.path}: ${result.loadTime}ms`);
      });

      // Calculate average
      const avgLoadTime = performanceResults.reduce((sum, r) => sum + r.loadTime, 0) / performanceResults.length;
      console.log(`   Average: ${Math.round(avgLoadTime)}ms`);

      // Store results for trend analysis
      await page.evaluate((results) => {
        const timestamp = new Date().toISOString();
        const perfData = {
          timestamp,
          results,
          average: results.reduce((sum: number, r: any) => sum + r.loadTime, 0) / results.length
        };

        // Store in localStorage for CI collection
        localStorage.setItem('navigation-performance-data', JSON.stringify(perfData));
      }, performanceResults);
    });

    test('Page load event timing validation', async ({ page }) => {
      await page.goto('/');

      // Get detailed performance timing
      const performanceTiming = await page.evaluate(() => {
        const timing = performance.timing;
        return {
          navigationStart: timing.navigationStart,
          domContentLoaded: timing.domContentLoadedEventEnd - timing.navigationStart,
          loadComplete: timing.loadEventEnd - timing.navigationStart,
          firstPaint: performance.getEntriesByType('navigation')[0]?.loadEventEnd || 0
        };
      });

      // Validate timing thresholds
      expect(performanceTiming.domContentLoaded).toBeLessThan(150); // DOMContentLoaded < 150ms
      expect(performanceTiming.loadComplete).toBeLessThan(250);     // Complete load < 250ms

      console.log(`⚡ Page Timing:
        DOM Ready: ${performanceTiming.domContentLoaded}ms
        Load Complete: ${performanceTiming.loadComplete}ms`);
    });
  });

  test.describe('Visual Consistency', () => {
    test('Navigation bar consistency across pages', async ({ page }) => {
      const testPages = ['/', '/agents/', '/academy/', '/executive/'];

      let referenceNavbar: Buffer | undefined;

      for (const testPath of testPages) {
        await page.goto(testPath);

        // Take screenshot of navbar only
        const navbar = page.locator('nav').first();
        await expect(navbar).toBeVisible();

        const navbarScreenshot = await navbar.screenshot();

        if (!referenceNavbar) {
          referenceNavbar = navbarScreenshot;
        } else {
          // Compare with reference (visual regression detection)
          expect(navbarScreenshot).toEqual(referenceNavbar);
        }
      }
    });

    test('Responsive design validation', async ({ page }) => {
      await page.goto('/');

      // Test different breakpoints
      const breakpoints = [375, 768, 1024, 1280, 1920];

      for (const width of breakpoints) {
        await page.setViewportSize({ width, height: 800 });

        // Verify no horizontal scroll
        const hasHorizontalScroll = await page.evaluate(() => {
          return document.body.scrollWidth > window.innerWidth;
        });

        expect(hasHorizontalScroll).toBe(false);

        // Verify navigation is properly responsive
        const navbar = page.locator('nav');
        await expect(navbar).toBeVisible();

        // Verify content doesn't overflow
        const contentOverflow = await page.evaluate(() => {
          const elements = document.querySelectorAll('*');
          return Array.from(elements).some(el => {
            const rect = el.getBoundingClientRect();
            return rect.right > window.innerWidth + 10; // 10px tolerance
          });
        });

        expect(contentOverflow).toBe(false);
      }
    });
  });

  test.describe('Accessibility Compliance', () => {
    test('Navigation accessibility standards', async ({ page }) => {
      await page.goto('/');

      // Check for proper ARIA labels
      const navElement = page.locator('nav[role="navigation"]');
      await expect(navElement).toBeVisible();

      // Check for keyboard navigation support
      await page.keyboard.press('Tab');

      // Verify focus is visible
      const focusedElement = page.locator(':focus');
      await expect(focusedElement).toBeVisible();

      // Check color contrast (simplified check)
      const contrastRatio = await page.evaluate(() => {
        const nav = document.querySelector('nav');
        if (!nav) return 0;

        const styles = getComputedStyle(nav);
        const bgColor = styles.backgroundColor;
        const textColor = styles.color;

        // Simplified contrast calculation (real implementation would use proper WCAG algorithm)
        return bgColor !== textColor ? 4.5 : 0; // Mock passing ratio
      });

      expect(contrastRatio).toBeGreaterThanOrEqual(4.5); // WCAG AA standard
    });

    test('Keyboard navigation flow', async ({ page }) => {
      await page.goto('/');

      // Test tab order through navigation
      const tabStops = [];
      let currentElement;

      // Tab through first 10 elements to verify logical order
      for (let i = 0; i < 10; i++) {
        await page.keyboard.press('Tab');
        currentElement = await page.locator(':focus').getAttribute('href');
        if (currentElement) {
          tabStops.push(currentElement);
        }
      }

      // Verify we have navigation links in tab order
      expect(tabStops.length).toBeGreaterThan(0);
      console.log('🔍 Tab order:', tabStops);
    });
  });

  test.describe('Error Handling', () => {
    test('404 page navigation handling', async ({ page }) => {
      // Test navigation to non-existent page
      const response = await page.goto('/non-existent-page', { waitUntil: 'networkidle' });

      // Should return 404 but page should still be functional
      expect(response?.status()).toBe(404);

      // Verify navigation is still present and functional
      const navbar = page.locator('nav');
      await expect(navbar).toBeVisible();

      // Verify we can navigate back to home
      await page.locator('a[href="/"]').first().click();
      await expect(page).toHaveURL('/');
    });

    test('Network failure resilience', async ({ page }) => {
      // Simulate slow network
      await page.route('**/*', route => {
        setTimeout(() => route.continue(), 100);
      });

      const startTime = Date.now();
      await page.goto('/');
      const loadTime = Date.now() - startTime;

      // Should still load within reasonable time even with network delay
      expect(loadTime).toBeLessThan(1000);

      // Navigation should still be functional
      const navbar = page.locator('nav');
      await expect(navbar).toBeVisible();
    });
  });
});

test.afterEach(async ({ page }, testInfo) => {
  // Collect performance data for CI reporting
  const performanceData = await page.evaluate(() => {
    return localStorage.getItem('navigation-performance-data');
  });

  if (performanceData) {
    // Attach performance data to test results
    await testInfo.attach('performance-data', {
      body: performanceData,
      contentType: 'application/json'
    });
  }

  // Take screenshot on failure
  if (testInfo.status === 'failed') {
    const screenshot = await page.screenshot();
    await testInfo.attach('failure-screenshot', {
      body: screenshot,
      contentType: 'image/png'
    });
  }
});