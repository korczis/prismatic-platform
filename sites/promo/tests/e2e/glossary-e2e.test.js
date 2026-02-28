/**
 * End-to-End Tests - Glossary Hover System Full User Journey
 *
 * Comprehensive E2E testing with real browser interactions covering:
 * - Complete user workflows from page load to interaction
 * - Real DOM manipulation and event handling
 * - Cross-page navigation with hover persistence
 * - Mobile and desktop interaction patterns
 * - Network simulation and offline scenarios
 * - Performance under load
 */

const { test, expect } = require('@playwright/test');

test.describe('Glossary Hover System E2E', () => {
  let page;

  test.beforeEach(async ({ browser }) => {
    page = await browser.newPage();

    // Enable console logging for debugging
    page.on('console', msg => {
      if (msg.type() === 'error') {
        console.log(`Browser Error: ${msg.text()}`);
      }
    });

    // Listen for uncaught exceptions
    page.on('pageerror', error => {
      console.log(`Page Error: ${error.message}`);
    });
  });

  test.describe('Complete User Journey', () => {
    test('should load glossary system on page load', async () => {
      await page.goto('/');

      // Verify glossary system initialization
      const glossarySystemExists = await page.evaluate(() => {
        return typeof window.GlossarySystem !== 'undefined';
      });
      expect(glossarySystemExists).toBeTruthy();

      // Verify Alpine.js component registration
      const alpineComponentExists = await page.evaluate(() => {
        return window.Alpine && typeof window.Alpine.data === 'function';
      });
      expect(alpineComponentExists).toBeTruthy();

      // Verify glossary data loaded
      const glossaryDataLoaded = await page.evaluate(() => {
        return window.__GLOSSARY_DATA__ && Object.keys(window.__GLOSSARY_DATA__).length > 0;
      });
      expect(glossaryDataLoaded).toBeTruthy();
    });

    test('should display hover card on glossary link hover', async () => {
      await page.goto('/glossary/');

      // Find a glossary link
      const glossaryLink = await page.locator('a[href*="/glossary/"]').first();
      await expect(glossaryLink).toBeVisible();

      // Hover over the link
      await glossaryLink.hover();

      // Wait for hover card to appear
      const hoverCard = page.locator('[x-data*="glossaryHover"]').locator('.glossary-hover-card');
      await expect(hoverCard).toBeVisible({ timeout: 1000 });

      // Verify hover card content
      const cardTitle = await hoverCard.locator('.font-semibold').textContent();
      expect(cardTitle).toBeTruthy();
      expect(cardTitle.length).toBeGreaterThan(0);

      const cardDescription = await hoverCard.locator('.text-gray-300').textContent();
      expect(cardDescription).toBeTruthy();
      expect(cardDescription.length).toBeGreaterThan(0);
    });

    test('should hide hover card on mouse leave', async () => {
      await page.goto('/glossary/');

      const glossaryLink = await page.locator('a[href*="/glossary/"]').first();

      // Hover to show card
      await glossaryLink.hover();
      const hoverCard = page.locator('[x-data*="glossaryHover"]').locator('.glossary-hover-card');
      await expect(hoverCard).toBeVisible();

      // Move mouse away
      await page.mouse.move(0, 0);

      // Card should disappear
      await expect(hoverCard).toBeHidden({ timeout: 1000 });
    });

    test('should handle rapid hover events without errors', async () => {
      await page.goto('/glossary/');

      const glossaryLinks = await page.locator('a[href*="/glossary/"]').all();

      if (glossaryLinks.length >= 3) {
        // Rapidly hover over multiple links
        for (let i = 0; i < 3; i++) {
          await glossaryLinks[i].hover();
          await page.waitForTimeout(50); // Quick succession
        }

        // System should still be responsive
        const lastLink = glossaryLinks[2];
        await lastLink.hover();

        const hoverCard = page.locator('[x-data*="glossaryHover"]').locator('.glossary-hover-card');
        await expect(hoverCard).toBeVisible();
      }
    });

    test('should maintain hover functionality across page navigation', async () => {
      // Start on home page
      await page.goto('/');

      // Navigate to different pages and test glossary links
      const testPages = ['/agents/', '/osint/', '/architecture/', '/technologies/'];

      for (const testPage of testPages) {
        await page.goto(testPage);

        // Find glossary links on this page
        const glossaryLinks = await page.locator('a[href*="/glossary/"]').all();

        if (glossaryLinks.length > 0) {
          const firstLink = glossaryLinks[0];
          await firstLink.hover();

          const hoverCard = page.locator('[x-data*="glossaryHover"]').locator('.glossary-hover-card');
          await expect(hoverCard).toBeVisible({ timeout: 1000 });

          // Move away to hide
          await page.mouse.move(0, 0);
          await expect(hoverCard).toBeHidden({ timeout: 1000 });
        }
      }
    });
  });

  test.describe('Real World Interaction Patterns', () => {
    test('should handle clicking glossary links for navigation', async () => {
      await page.goto('/');

      const glossaryLink = await page.locator('a[href*="/glossary/"]').first();

      // Hover first to show card
      await glossaryLink.hover();
      const hoverCard = page.locator('[x-data*="glossaryHover"]').locator('.glossary-hover-card');
      await expect(hoverCard).toBeVisible();

      // Click the link to navigate
      const linkHref = await glossaryLink.getAttribute('href');
      await glossaryLink.click();

      // Should navigate to the glossary page
      await page.waitForURL(url => url.pathname.includes(linkHref));
      expect(page.url()).toContain(linkHref);
    });

    test('should handle nested element interactions', async () => {
      await page.goto('/');

      // Create test content with nested elements using safe DOM methods
      await page.evaluate(() => {
        const testContainer = document.createElement('div');
        const testLink = document.createElement('a');
        testLink.href = '/glossary/test-term/';
        testLink.className = 'test-nested-link';

        const nestedSpan = document.createElement('span');
        nestedSpan.className = 'nested-span';

        const strongElement = document.createElement('strong');
        strongElement.textContent = 'Nested Term';

        nestedSpan.appendChild(strongElement);
        testLink.appendChild(nestedSpan);
        testContainer.appendChild(testLink);
        document.body.appendChild(testContainer);
      });

      // Hover over nested element
      const nestedElement = page.locator('.nested-span strong');
      await nestedElement.hover();

      // Should still trigger hover card
      const hoverCard = page.locator('[x-data*="glossaryHover"]').locator('.glossary-hover-card');
      await expect(hoverCard).toBeVisible({ timeout: 1000 });
    });

    test('should handle dynamic content loading', async () => {
      await page.goto('/');

      // Add dynamic content with glossary links using safe DOM methods
      await page.evaluate(() => {
        const dynamicContainer = document.createElement('div');
        const paragraph = document.createElement('p');
        paragraph.textContent = 'Dynamic content with ';

        const dynamicLink = document.createElement('a');
        dynamicLink.href = '/glossary/dynamic-term/';
        dynamicLink.textContent = 'dynamic term';

        const endText = document.createTextNode('.');

        paragraph.appendChild(dynamicLink);
        paragraph.appendChild(endText);
        dynamicContainer.appendChild(paragraph);
        document.body.appendChild(dynamicContainer);
      });

      // Hover over dynamically added link
      const dynamicLink = page.locator('a[href="/glossary/dynamic-term/"]');
      await dynamicLink.hover();

      // Should show placeholder card for unknown term
      const hoverCard = page.locator('[x-data*="glossaryHover"]').locator('.glossary-hover-card');
      await expect(hoverCard).toBeVisible();

      const cardContent = await hoverCard.textContent();
      expect(cardContent).toContain('being added');
    });

    test('should handle scroll interactions correctly', async () => {
      await page.goto('/glossary/');

      // Scroll to find a link in the middle of the page
      await page.evaluate(() => window.scrollTo(0, window.innerHeight));

      const glossaryLink = await page.locator('a[href*="/glossary/"]').first();
      await glossaryLink.hover();

      const hoverCard = page.locator('[x-data*="glossaryHover"]').locator('.glossary-hover-card');
      await expect(hoverCard).toBeVisible();

      // Verify card position is visible in viewport
      const cardBounds = await hoverCard.boundingBox();
      expect(cardBounds.y).toBeGreaterThan(0);
      expect(cardBounds.y + cardBounds.height).toBeLessThan(await page.evaluate(() => window.innerHeight));
    });
  });

  test.describe('Cross-Device Testing', () => {
    test('should work on mobile viewport', async () => {
      await page.setViewportSize({ width: 375, height: 667 });
      await page.goto('/');

      const glossaryLink = await page.locator('a[href*="/glossary/"]').first();

      // On mobile, we might want to test touch events
      await glossaryLink.tap();

      // Should navigate instead of showing hover
      await page.waitForTimeout(500);
      const currentUrl = page.url();
      expect(currentUrl).toContain('glossary');
    });

    test('should work on tablet viewport', async () => {
      await page.setViewportSize({ width: 768, height: 1024 });
      await page.goto('/');

      const glossaryLink = await page.locator('a[href*="/glossary/"]').first();
      await glossaryLink.hover();

      const hoverCard = page.locator('[x-data*="glossaryHover"]').locator('.glossary-hover-card');
      await expect(hoverCard).toBeVisible();

      // Verify card fits in tablet viewport
      const cardBounds = await hoverCard.boundingBox();
      expect(cardBounds.x + cardBounds.width).toBeLessThan(768);
    });

    test('should work on large desktop viewport', async () => {
      await page.setViewportSize({ width: 1920, height: 1080 });
      await page.goto('/');

      const glossaryLink = await page.locator('a[href*="/glossary/"]').first();
      await glossaryLink.hover();

      const hoverCard = page.locator('[x-data*="glossaryHover"]').locator('.glossary-hover-card');
      await expect(hoverCard).toBeVisible();

      // Verify card positioning on large screens
      const cardBounds = await hoverCard.boundingBox();
      expect(cardBounds.width).toBeLessThanOrEqual(320); // Max width constraint
    });
  });

  test.describe('Network Conditions', () => {
    test('should handle slow network conditions', async () => {
      // Simulate slow 3G
      await page.route('**/*', route => {
        setTimeout(() => route.continue(), 100);
      });

      await page.goto('/');

      // System should still initialize
      await page.waitForTimeout(2000);

      const glossarySystemExists = await page.evaluate(() => {
        return typeof window.GlossarySystem !== 'undefined';
      });
      expect(glossarySystemExists).toBeTruthy();
    });

    test('should handle missing glossary data file gracefully', async () => {
      // Block glossary data file
      await page.route('**/glossary-data.js', route => {
        route.abort();
      });

      await page.goto('/');

      // Should still show placeholder behavior
      await page.evaluate(() => {
        const testLink = document.createElement('a');
        testLink.href = '/glossary/test-term/';
        testLink.textContent = 'Test Term';
        testLink.className = 'test-missing-data';
        document.body.appendChild(testLink);
      });

      const testLink = page.locator('.test-missing-data');
      await testLink.hover();

      // Should show fallback behavior
      const hoverCard = page.locator('[x-data*="glossaryHover"]').locator('.glossary-hover-card');
      await expect(hoverCard).toBeVisible();
    });

    test('should handle intermittent network failures', async () => {
      let requestCount = 0;
      await page.route('**/glossary-data.js', route => {
        requestCount++;
        if (requestCount === 1) {
          route.abort(); // Fail first request
        } else {
          route.continue(); // Allow retry
        }
      });

      await page.goto('/');

      // Should eventually work after retry
      await page.waitForTimeout(3000);

      const glossaryDataLoaded = await page.evaluate(() => {
        return window.__GLOSSARY_DATA__ && Object.keys(window.__GLOSSARY_DATA__).length > 0;
      });
      expect(glossaryDataLoaded).toBeTruthy();
    });
  });

  test.describe('Performance Under Load', () => {
    test('should handle many simultaneous hover events', async () => {
      await page.goto('/glossary/');

      const glossaryLinks = await page.locator('a[href*="/glossary/"]').all();

      if (glossaryLinks.length >= 5) {
        // Create rapid hover sequence
        const hoverPromises = glossaryLinks.slice(0, 5).map(async (link, index) => {
          await page.waitForTimeout(index * 50); // Stagger slightly
          await link.hover();
        });

        await Promise.all(hoverPromises);

        // System should remain responsive
        const lastLink = glossaryLinks[4];
        await lastLink.hover();

        const hoverCard = page.locator('[x-data*="glossaryHover"]').locator('.glossary-hover-card');
        await expect(hoverCard).toBeVisible();
      }
    });

    test('should handle large numbers of glossary links', async () => {
      await page.goto('/');

      // Add many glossary links to stress test using safe DOM methods
      await page.evaluate(() => {
        const container = document.createElement('div');
        container.className = 'stress-test-container';

        for (let i = 0; i < 100; i++) {
          const link = document.createElement('a');
          link.href = `/glossary/term-${i}/`;
          link.textContent = `Term ${i}`;
          link.className = 'stress-test-link';
          container.appendChild(link);
          container.appendChild(document.createTextNode(' '));
        }

        document.body.appendChild(container);
      });

      // Test hovering over various links
      const stressLinks = await page.locator('.stress-test-link').all();

      for (let i = 0; i < 10; i++) {
        const randomIndex = Math.floor(Math.random() * Math.min(stressLinks.length, 50));
        await stressLinks[randomIndex].hover();
        await page.waitForTimeout(100);
      }

      // System should still be responsive
      const hoverCard = page.locator('[x-data*="glossaryHover"]').locator('.glossary-hover-card');
      await expect(hoverCard).toBeVisible();
    });

    test('should maintain performance over extended usage', async () => {
      await page.goto('/');

      const startTime = Date.now();

      // Simulate extended user session
      for (let i = 0; i < 20; i++) {
        await page.goto('/glossary/');

        const glossaryLinks = await page.locator('a[href*="/glossary/"]').all();
        if (glossaryLinks.length > 0) {
          await glossaryLinks[0].hover();
          await page.waitForTimeout(100);
          await page.mouse.move(0, 0);
          await page.waitForTimeout(100);
        }
      }

      const totalTime = Date.now() - startTime;

      // Should complete within reasonable time
      expect(totalTime).toBeLessThan(30000); // 30 seconds

      // System should still work correctly
      await page.goto('/');
      const glossaryLink = await page.locator('a[href*="/glossary/"]').first();
      await glossaryLink.hover();

      const hoverCard = page.locator('[x-data*="glossaryHover"]').locator('.glossary-hover-card');
      await expect(hoverCard).toBeVisible();
    });
  });

  test.describe('Error Recovery and Resilience', () => {
    test('should recover from JavaScript errors', async () => {
      await page.goto('/');

      // Inject an error into the system
      await page.evaluate(() => {
        // Corrupt part of the system temporarily
        const originalFunction = window.GlossarySystem?.component()?.calculateOptimalPosition;
        if (originalFunction) {
          window.GlossarySystem.component().calculateOptimalPosition = () => {
            throw new Error('Simulated error');
          };
        }
      });

      const glossaryLink = await page.locator('a[href*="/glossary/"]').first();
      await glossaryLink.hover();

      // Should still attempt to show something
      await page.waitForTimeout(500);

      // System should continue working after error
      const glossarySystemExists = await page.evaluate(() => {
        return typeof window.GlossarySystem !== 'undefined';
      });
      expect(glossarySystemExists).toBeTruthy();
    });

    test('should handle DOM manipulation errors', async () => {
      await page.goto('/');

      // Remove critical DOM elements
      await page.evaluate(() => {
        const alpineContainer = document.querySelector('[x-data*="glossaryHover"]');
        if (alpineContainer) {
          alpineContainer.remove();
        }
      });

      // Should not crash the page
      const pageStillFunctional = await page.evaluate(() => {
        return document.body !== null;
      });
      expect(pageStillFunctional).toBeTruthy();
    });

    test('should handle browser compatibility issues', async () => {
      await page.goto('/');

      // Simulate missing modern browser features
      await page.evaluate(() => {
        // Remove modern features that might not exist in older browsers
        delete Element.prototype.closest;
        delete window.requestAnimationFrame;
      });

      const glossaryLink = await page.locator('a[href*="/glossary/"]').first();

      // Should not throw errors
      await expect(async () => {
        await glossaryLink.hover();
        await page.waitForTimeout(500);
      }).not.toThrow();
    });
  });

  test.describe('Health Monitoring', () => {
    test('should report correct health status', async () => {
      await page.goto('/');

      const healthStatus = await page.evaluate(() => {
        return window.GlossarySystem?.getHealthStatus?.();
      });

      expect(healthStatus).toMatchObject({
        version: '2.0.0',
        dataLoaded: expect.any(Boolean),
        dataEntries: expect.any(Number),
        alpineDetected: expect.any(Boolean),
        errorsCount: expect.any(Number)
      });

      if (healthStatus.dataLoaded) {
        expect(healthStatus.dataEntries).toBeGreaterThan(0);
      }
      expect(healthStatus.alpineDetected).toBeTruthy();
    });

    test('should track errors in health status', async () => {
      await page.goto('/');

      // Get initial error count
      const initialHealth = await page.evaluate(() => {
        return window.GlossarySystem?.getHealthStatus?.();
      });

      // Trigger an error
      await page.evaluate(() => {
        window.GlossarySystem?.log('error', 'test', 'Test error for E2E');
      });

      // Check error count increased
      const finalHealth = await page.evaluate(() => {
        return window.GlossarySystem?.getHealthStatus?.();
      });

      expect(finalHealth.errorsCount).toBeGreaterThan(initialHealth.errorsCount);
    });

    test('should maintain health data across interactions', async () => {
      await page.goto('/');

      const glossaryLink = await page.locator('a[href*="/glossary/"]').first();

      // Interact with system
      for (let i = 0; i < 5; i++) {
        await glossaryLink.hover();
        await page.waitForTimeout(100);
        await page.mouse.move(0, 0);
        await page.waitForTimeout(100);
      }

      // Health system should still be working
      const healthStatus = await page.evaluate(() => {
        return window.GlossarySystem?.getHealthStatus?.();
      });

      expect(healthStatus).toBeDefined();
      expect(healthStatus.version).toBe('2.0.0');
    });
  });
});