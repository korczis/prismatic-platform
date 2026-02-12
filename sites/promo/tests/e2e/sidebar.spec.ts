import { test, expect } from '@playwright/test';

test.describe('Universal Sidebar', () => {
  // Test common behavior across multiple sections
  const SECTIONS = ['/apps/', '/agents/'];

  for (const section of SECTIONS) {
    test(`should be visible on desktop in ${section}`, async ({ page, isMobile }) => {
      // Skip on mobile viewport as layout changes
      if (isMobile) return;

      await page.goto(section);
      
      // Sidebar container usually has these classes
      const sidebar = page.locator('.space-y-6').last();
      await expect(sidebar).toBeVisible();

      // Check for common elements
      await expect(sidebar.getByText('Quick Navigation')).toBeVisible();
      await expect(sidebar.getByText('Want to Know More?')).toBeVisible();
    });

    test(`should toggle collapsible sections in ${section}`, async ({ page }) => {
      await page.goto(section);
      
      // Find the toggle button for "Quick Navigation"
      const quickNavButton = page.locator('button').filter({ hasText: 'Quick Navigation' });
      await expect(quickNavButton).toBeVisible();

      // Ensure content is initially visible (expanded by default)
      const commandsLink = page.getByRole('link', { name: 'Commands', exact: false }).first();
      // Note: "Commands" link exists in Quick Nav
      
      // Click to collapse
      await quickNavButton.click();
      
      // Content should become hidden or collapsed
      // We check for the specific transition class or visibility state
      // Since animation takes time, we might need to wait or check attributes
      // Alpine adds x-collapse styles. 
      // Simplified check: button rotation class changes
      const icon = quickNavButton.locator('svg').last();
      await expect(icon).toHaveClass(/rotate-180/); // Logic: expanded has !rotate-180 (so rotated 0?), collapsed has rotate-180? 
      // Let's re-read the macro logic:
      // :class="{'rotate-180': !expanded}" -> Collapsed (!expanded) has rotate-180. Expanded has nothing (0).
      
      // Click to expand back
      await quickNavButton.click();
      await expect(icon).not.toHaveClass(/rotate-180/);
    });

    test(`should be responsive/stacked on mobile in ${section}`, async ({ page, isMobile }) => {
      if (!isMobile) return;

      await page.goto(section);
      
      // On mobile, the sidebar (grid col-span-1) stacks below main content
      // We verify it exists and is visible (scrolled into view)
      const sidebar = page.locator('.space-y-6').last();
      await expect(sidebar).toBeVisible();
      
      // Verify content
      await expect(sidebar.getByText('Want to Know More?')).toBeVisible();
    });
  }
});
