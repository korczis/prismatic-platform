import { test, expect } from '@playwright/test';

/**
 * Navbar Dropdown UI Tests
 *
 * Validates the 4-group dropdown navigation bar:
 * - Platform (indigo): DD, OSINT, Labs, Agents, Apps, Applications, Hub
 * - Developers (blue): Portal, SDK, API, Commands, Registry, Plugins, UI Components, Community
 * - Learn (emerald): Academy, Capabilities, Architecture, Technologies, Glossary, Blog, FAQ
 * - Company (violet): Executive, Color Teams, Author, For Executives/Architects/Developers/Security
 *
 * Regression prevention: commit 7f806d6797 replaced dropdowns with flat links.
 * Restored in 9134804106. These tests prevent future navbar regressions.
 */

// Expected dropdown structure - serves as the canonical reference
const NAVBAR_DROPDOWNS = {
  Platform: {
    color: 'indigo',
    links: [
      { text: 'Due Diligence', href: '/dd/' },
      { text: 'OSINT', href: '/osint/' },
      { text: 'Interactive Labs', href: '/lab/' },
      { text: 'Agents', href: '/agents/' },
      { text: 'Apps', href: '/apps/' },
      { text: 'Applications', href: '/applications/' },
      { text: 'Dashboard Hub', href: '/hub/' },
    ],
  },
  Developers: {
    color: 'blue',
    links: [
      { text: 'Developer Portal', href: '/developers/' },
      { text: 'SDK', href: '/developers/sdk/' },
      { text: 'API Reference', href: '/api/' },
      { text: 'Commands', href: '/commands/' },
      { text: 'Registry', href: '/registry/' },
      { text: 'Plugins', href: '/developers/plugins/' },
      { text: 'UI Components', href: '/developers/ui-components/' },
      { text: 'Community', href: '/developers/community/' },
    ],
  },
  Learn: {
    color: 'emerald',
    links: [
      { text: 'Academy', href: '/academy/' },
      { text: 'Capabilities', href: '/capabilities/' },
      { text: 'Architecture', href: '/architecture/' },
      { text: 'Technologies', href: '/technologies/' },
      { text: 'Glossary', href: '/glossary/' },
      { text: 'Blog', href: '/blog/' },
      { text: 'FAQ', href: '/faq/' },
    ],
  },
  Company: {
    color: 'violet',
    links: [
      { text: 'Executive Overview', href: '/executive/' },
      { text: 'Color Teams', href: '/teams/' },
      { text: 'Author', href: '/about/author/' },
      { text: 'For Executives', href: '/about/for-executives/' },
      { text: 'For Architects', href: '/about/for-architects/' },
      { text: 'For Developers', href: '/about/for-developers/' },
      { text: 'For Security', href: '/about/for-security/' },
    ],
  },
};

const ALL_EXPECTED_LINKS = Object.values(NAVBAR_DROPDOWNS).flatMap((d) => d.links);

// Pages to validate navbar consistency across
const SAMPLE_PAGES = ['/', '/agents/', '/osint/', '/developers/', '/executive/'];

test.describe('Navbar structure', () => {
  test.use({ viewport: { width: 1280, height: 720 } });

  test('navbar element exists with correct ID', async ({ page }) => {
    await page.goto('/');
    await page.waitForLoadState('domcontentloaded');

    const navMenu = page.locator('#navbar-menu');
    await expect(navMenu).toHaveCount(1);
    await expect(navMenu).toBeVisible();
  });

  test('has exactly 4 dropdown buttons', async ({ page }) => {
    await page.goto('/');
    await page.waitForLoadState('domcontentloaded');

    // Use evaluate to count Alpine dropdown containers since CSS selectors
    // cannot match @click attributes (the @ is Alpine-specific, not valid CSS)
    const buttonCount = await page.evaluate(() => {
      const navMenu = document.querySelector('#navbar-menu');
      if (!navMenu) return 0;
      return navMenu.querySelectorAll('li[x-data] > button').length;
    });
    expect(buttonCount, 'Should have exactly 4 dropdown buttons').toBe(4);
  });

  test('dropdown buttons have correct labels', async ({ page }) => {
    await page.goto('/');
    await page.waitForLoadState('domcontentloaded');

    for (const groupName of Object.keys(NAVBAR_DROPDOWNS)) {
      const button = page.locator(`#navbar-menu button:has-text("${groupName}")`);
      await expect(button, `Dropdown button "${groupName}" should exist`).toHaveCount(1);
    }
  });

  test('brand logo links to homepage', async ({ page }) => {
    await page.goto('/agents/');
    await page.waitForLoadState('domcontentloaded');

    // Use evaluate to check the brand link exists in the nav without triggering navigation
    const brandExists = await page.evaluate(() => {
      const nav = document.querySelector('nav');
      if (!nav) return false;
      const brandLink = nav.querySelector('a[href="/"]');
      if (!brandLink) return false;
      return brandLink.textContent?.includes('Prismatic') ?? false;
    });
    expect(brandExists, 'Brand logo linking to homepage should exist in nav').toBe(true);
  });

  test('GitHub link exists', async ({ page }) => {
    await page.goto('/');
    await page.waitForLoadState('domcontentloaded');

    const ghLink = page.locator('nav a:has-text("GitHub")');
    await expect(ghLink).toHaveCount(1);
  });

  test('version badge displays', async ({ page }) => {
    await page.goto('/');
    await page.waitForLoadState('domcontentloaded');

    const badge = page.locator('nav span:has-text("v8.0.0")');
    await expect(badge).toHaveCount(1);
  });
});

test.describe('Navbar dropdown interactions', () => {
  test.use({ viewport: { width: 1280, height: 720 } });

  for (const [groupName, group] of Object.entries(NAVBAR_DROPDOWNS)) {
    test(`"${groupName}" dropdown opens on click`, async ({ page }) => {
      await page.goto('/');
      await page.waitForLoadState('domcontentloaded');
      await page.waitForTimeout(300);

      const button = page.locator(`#navbar-menu button:has-text("${groupName}")`);
      await button.click();
      await page.waitForTimeout(200);

      // The dropdown panel should now be visible
      // Check for at least the first link in this dropdown
      const firstLink = group.links[0];
      const link = page.locator(`#navbar-menu a[href="${firstLink.href}"]`);
      await expect(link, `Link "${firstLink.text}" should be visible after opening "${groupName}"`).toBeVisible();
    });

    test(`"${groupName}" dropdown closes on click outside`, async ({ page }) => {
      await page.goto('/');
      await page.waitForLoadState('domcontentloaded');
      await page.waitForTimeout(300);

      const button = page.locator(`#navbar-menu button:has-text("${groupName}")`);
      await button.click();
      await page.waitForTimeout(200);

      // Verify dropdown is open first
      const firstLink = group.links[0];
      const link = page.locator(`#navbar-menu a[href="${firstLink.href}"]`);
      await expect(link).toBeVisible();

      // Click on the brand logo area (a reliable non-dropdown target) to trigger @click.outside
      const brand = page.locator('nav a[href="/"]').first();
      await brand.click({ force: true });
      await page.waitForTimeout(300);

      // The dropdown link should no longer be visible
      await expect(link).not.toBeVisible();
    });

    test(`"${groupName}" dropdown contains all expected links`, async ({ page }) => {
      await page.goto('/');
      await page.waitForLoadState('domcontentloaded');
      await page.waitForTimeout(300);

      const button = page.locator(`#navbar-menu button:has-text("${groupName}")`);
      await button.click();
      await page.waitForTimeout(200);

      for (const expectedLink of group.links) {
        const link = page.locator(`#navbar-menu a[href="${expectedLink.href}"]`);
        await expect(
          link,
          `"${groupName}" dropdown should contain link to "${expectedLink.text}" (${expectedLink.href})`
        ).toBeVisible();
      }
    });

    test(`"${groupName}" dropdown chevron rotates on toggle`, async ({ page }) => {
      await page.goto('/');
      await page.waitForLoadState('domcontentloaded');
      await page.waitForTimeout(300);

      const button = page.locator(`#navbar-menu button:has-text("${groupName}")`);
      await button.click();
      await page.waitForTimeout(300);

      // Alpine.js applies :class dynamically - check via evaluate
      const hasRotation = await page.evaluate((name: string) => {
        const navMenu = document.querySelector('#navbar-menu');
        if (!navMenu) return false;
        const buttons = navMenu.querySelectorAll('li[x-data] > button');
        for (const btn of buttons) {
          if (btn.textContent?.includes(name)) {
            // The chevron is the last SVG in the button
            const svgs = btn.querySelectorAll('svg');
            const chevron = svgs[svgs.length - 1];
            if (!chevron) return false;
            // Check for rotate-180 class applied by Alpine.js
            return chevron.classList.contains('rotate-180');
          }
        }
        return false;
      }, groupName);

      expect(hasRotation, `"${groupName}" chevron should have rotate-180 class when open`).toBe(true);
    });
  }

  test('only one dropdown is open at a time', async ({ page }) => {
    await page.goto('/');
    await page.waitForLoadState('domcontentloaded');
    await page.waitForTimeout(300);

    // Open Platform
    const platformBtn = page.locator('#navbar-menu button:has-text("Platform")');
    await platformBtn.click();
    await page.waitForTimeout(200);

    const ddLink = page.locator('#navbar-menu a[href="/dd/"]');
    await expect(ddLink).toBeVisible();

    // Open Developers - clicking this button is "outside" the Platform dropdown,
    // so @click.outside on Platform fires first, closing it
    const devBtn = page.locator('#navbar-menu button:has-text("Developers")');
    await devBtn.click();
    await page.waitForTimeout(300);

    const sdkLink = page.locator('#navbar-menu a[href="/developers/sdk/"]');
    await expect(sdkLink).toBeVisible();

    // Platform dropdown should now be closed (closed by @click.outside)
    await expect(ddLink).not.toBeVisible();
  });
});

test.describe('Navbar link correctness', () => {
  test.use({ viewport: { width: 1280, height: 720 } });

  test('all dropdown links have valid hrefs', async ({ page }) => {
    await page.goto('/');
    await page.waitForLoadState('domcontentloaded');

    // Get all links inside navbar-menu
    const allLinks = await page.locator('#navbar-menu a[href]').all();
    const hrefs: string[] = [];

    for (const link of allLinks) {
      const href = await link.getAttribute('href');
      if (href) hrefs.push(href);
    }

    // Every expected link should exist in the DOM
    for (const expected of ALL_EXPECTED_LINKS) {
      expect(
        hrefs,
        `Navbar should contain link to ${expected.href} (${expected.text})`
      ).toContain(expected.href);
    }
  });

  test('all 29 section links are reachable (no 404s)', async ({ page }) => {
    const errors: string[] = [];

    for (const link of ALL_EXPECTED_LINKS) {
      const response = await page.request.get(link.href);
      if (!response.ok()) {
        errors.push(`${link.text} (${link.href}): HTTP ${response.status()}`);
      }
    }

    expect(errors, `Broken navbar links:\n${errors.join('\n')}`).toHaveLength(0);
  });
});

test.describe('Navbar consistency across pages', () => {
  test.use({ viewport: { width: 1280, height: 720 } });

  for (const pagePath of SAMPLE_PAGES) {
    test(`${pagePath} has 4 dropdown groups`, async ({ page }) => {
      await page.goto(pagePath);
      await page.waitForLoadState('domcontentloaded');

      // Use evaluate to count Alpine dropdown containers
      // CSS attribute selectors can't match @click (Alpine-specific attribute)
      const buttonCount = await page.evaluate(() => {
        const navMenu = document.querySelector('#navbar-menu');
        if (!navMenu) return 0;
        return navMenu.querySelectorAll('li[x-data] > button').length;
      });

      expect(
        buttonCount,
        `${pagePath} should have 4 dropdown buttons in navbar`
      ).toBe(4);
    });

    test(`${pagePath} navbar has no JS errors`, async ({ page }) => {
      const errors: string[] = [];
      page.on('pageerror', (error) => errors.push(error.message));

      await page.goto(pagePath);
      await page.waitForLoadState('networkidle');
      await page.waitForTimeout(500);

      const critical = errors.filter(
        (e) => !e.includes('favicon') && !e.includes('404') && !e.includes('ERR_FILE_NOT_FOUND')
      );
      expect(critical, `JS errors on ${pagePath}:\n${critical.join('\n')}`).toHaveLength(0);
    });
  }
});

test.describe('Navbar mobile behavior', () => {
  test.use({ viewport: { width: 375, height: 812 } });

  test('desktop nav menu is hidden on mobile', async ({ page }) => {
    await page.goto('/');
    await page.waitForLoadState('domcontentloaded');

    const navMenu = page.locator('#navbar-menu');
    await expect(navMenu).not.toBeVisible();
  });

  test('hamburger button is visible on mobile', async ({ page }) => {
    await page.goto('/');
    await page.waitForLoadState('domcontentloaded');

    const hamburger = page.locator('[data-collapse-toggle="navbar-menu"]');
    await expect(hamburger).toBeVisible();
  });

  test('brand logo is visible on mobile', async ({ page }) => {
    await page.goto('/');
    await page.waitForLoadState('domcontentloaded');

    const brand = page.locator('nav a[href="/"] >> text=Prismatic');
    await expect(brand).toBeVisible();
  });
});

test.describe('Navbar tablet behavior', () => {
  test.use({ viewport: { width: 768, height: 1024 } });

  test('desktop nav menu is hidden on tablet (< lg breakpoint)', async ({ page }) => {
    await page.goto('/');
    await page.waitForLoadState('domcontentloaded');

    // At 768px (below lg=1024px), the nav menu should be hidden
    const navMenu = page.locator('#navbar-menu');
    await expect(navMenu).not.toBeVisible();
  });

  test('hamburger button visible on tablet', async ({ page }) => {
    await page.goto('/');
    await page.waitForLoadState('domcontentloaded');

    const hamburger = page.locator('[data-collapse-toggle="navbar-menu"]');
    await expect(hamburger).toBeVisible();
  });
});

test.describe('Navbar regression prevention', () => {
  test.use({ viewport: { width: 1280, height: 720 } });

  test('navbar does NOT use flat link layout (regression check)', async ({ page }) => {
    await page.goto('/');
    await page.waitForLoadState('domcontentloaded');

    // Flat links regression had individual <li><a> items without dropdown buttons
    // If there are more than 6 direct <li> children with plain <a> tags (no button),
    // the navbar has regressed to flat links
    const flatLinks = await page.evaluate(() => {
      const ul = document.querySelector('#navbar-menu ul');
      if (!ul) return 0;
      let count = 0;
      for (const li of ul.children) {
        // A flat link <li> has an <a> as direct child but no <button>
        if (li.querySelector(':scope > a') && !li.querySelector(':scope > button')) {
          count++;
        }
      }
      return count;
    });

    // With dropdowns, there should be 0 flat top-level links
    // (all links are inside dropdown panels)
    expect(
      flatLinks,
      'Navbar should use dropdown groups, not flat links (regression check)'
    ).toBe(0);
  });

  test('navbar does NOT have rainbow gradient border (regression check)', async ({ page }) => {
    await page.goto('/');
    await page.waitForLoadState('domcontentloaded');

    const hasGradientBorder = await page.evaluate(() => {
      const nav = document.querySelector('nav');
      if (!nav) return false;
      const style = nav.getAttribute('style') || '';
      return style.includes('border-image') || style.includes('linear-gradient');
    });

    expect(
      hasGradientBorder,
      'Navbar should use solid border, not rainbow gradient (regression check)'
    ).toBe(false);
  });

  test('navbar uses border-b border-gray-800', async ({ page }) => {
    await page.goto('/');
    await page.waitForLoadState('domcontentloaded');

    const hasBorder = await page.evaluate(() => {
      const nav = document.querySelector('nav');
      if (!nav) return false;
      return nav.classList.contains('border-b') && nav.classList.contains('border-gray-800');
    });

    expect(hasBorder, 'Navbar should have border-b border-gray-800 classes').toBe(true);
  });

  test('Alpine.js x-data attributes present on dropdown containers', async ({ page }) => {
    await page.goto('/');
    await page.waitForLoadState('domcontentloaded');

    const xDataCount = await page.evaluate(() => {
      const navMenu = document.querySelector('#navbar-menu');
      if (!navMenu) return 0;
      return navMenu.querySelectorAll('[x-data]').length;
    });

    // Should have 4 x-data containers (one per dropdown)
    expect(xDataCount, 'Should have 4 Alpine.js dropdown containers').toBe(4);
  });
});
