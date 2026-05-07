import { test, expect, type Page } from '@playwright/test';

/**
 * Top Navbar E2E Tests — Prismatic Platform (apps/prismatic_web)
 *
 * Source: apps/prismatic_web/lib/prismatic_web/components/navigation.ex
 *
 * Coverage (per /orchestrate request):
 *   - Brand logo
 *   - GitHub external link
 *   - Version badge (-> /hub/commits)
 *   - Language switcher dropdown (POST /locale/switch with en/cs)
 *   - Sign In button (-> /login) for unauth users
 *   - MCP status indicator (-> /hub/mcp)
 *   - 4 main dropdowns: Platform, Developers, Learn, System
 *     totaling 26 internal routes
 *
 * Tests:
 *   - Structure: brand, version, GitHub, locale, sign-in, MCP indicator visible
 *   - Dropdown behavior: open on click, close on outside click, chevron rotation,
 *     only one dropdown open at a time
 *   - Link reachability: every internal href returns HTTP 200 (no 404/500)
 *   - GitHub external link has correct attributes (target=_blank, rel=noopener)
 *   - Locale switcher form posts to /locale/switch
 *   - Mobile/tablet: hamburger visible, dropdown collapsed
 */

// ---------------------------------------------------------------------------
// Canonical navbar reference (mirrors navigation.ex)
// ---------------------------------------------------------------------------

interface NavLink {
  text: string;
  href: string;
}

interface NavDropdown {
  label: string;
  links: NavLink[];
}

const NAVBAR_DROPDOWNS: NavDropdown[] = [
  {
    label: 'Platform',
    links: [
      { text: 'Due Diligence', href: '/hub/dd' },
      { text: 'OSINT', href: '/hub/osint' },
      { text: 'Interactive Labs', href: '/labs' },
      { text: 'Apps', href: '/hub/dashboard' },
      { text: 'Perimeter (EASM)', href: '/hub/perimeter' },
      { text: 'MCP Dashboard', href: '/hub/mcp' },
      { text: 'Ops Center', href: '/hub/ops/center' },
      { text: 'Health', href: '/hub/health-dashboard' },
      { text: 'Platform Health', href: '/hub/health/platform' },
    ],
  },
  {
    label: 'Developers',
    links: [
      { text: 'Developer Hub', href: '/hub/dashboard' },
      { text: 'Agents', href: '/hub/agents' },
      { text: 'API Reference', href: '/hub/api' },
      { text: 'IDE', href: '/hub/ide-revamped' },
      { text: 'Prompts', href: '/hub/prompts' },
      { text: 'LLM Tools', href: '/hub/llm' },
      { text: 'Analytics', href: '/hub/analytics/dashboard' },
    ],
  },
  {
    label: 'Learn',
    links: [
      { text: 'Academy', href: '/hub/academy' },
      { text: 'Glossary', href: '/hub/glossary' },
      { text: 'Blog', href: '/blog' },
      { text: 'Investigations', href: '/hub/investigations' },
      { text: 'Blackboard', href: '/hub/blackboard' },
    ],
  },
  {
    label: 'System',
    links: [
      { text: 'Living Intelligence', href: '/hub/mycelial/living' },
      { text: 'System CPU', href: '/hub/system/cpu' },
      { text: 'System Memory', href: '/hub/system/memory' },
      { text: 'System Storage', href: '/hub/system/storage' },
      { text: 'Operations Analytics', href: '/hub/analytics/operations' },
      { text: 'Latency Analytics', href: '/hub/analytics/latency' },
    ],
  },
];

// Top-level controls outside the dropdown groups
const TOP_LEVEL_LINKS: NavLink[] = [
  { text: 'Version Badge', href: '/hub/commits' },
  { text: 'MCP Status', href: '/hub/mcp' },
  { text: 'Sign In', href: '/login' },
];

const GITHUB_URL = 'https://github.com/korczis/prismatic-platform';

// Deduplicated set of every internal route the navbar can navigate to
const ALL_INTERNAL_HREFS = Array.from(
  new Set([
    ...NAVBAR_DROPDOWNS.flatMap((d) => d.links.map((l) => l.href)),
    ...TOP_LEVEL_LINKS.map((l) => l.href),
  ]),
);

// Pre-warm Phoenix dev server once per worker before parallel tests stampede
// the cold-compile path. Without this, the first batch of parallel navigations
// thrashes the build lock and causes spurious 30s timeouts.
let prewarmed = false;
async function prewarm(request: import('@playwright/test').APIRequestContext): Promise<void> {
  if (prewarmed) return;
  prewarmed = true;
  // Sequential — we want the compiler to do one route at a time, hot for the rest
  for (const href of ALL_INTERNAL_HREFS) {
    await request.get(href, { timeout: 60_000 }).catch(() => undefined);
  }
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

async function gotoHome(page: Page): Promise<void> {
  await page.goto('/');
  await page.waitForLoadState('domcontentloaded');
  // Allow Alpine.js to hydrate
  await page.waitForTimeout(200);
}

function dropdownButton(page: Page, label: string) {
  return page.locator(`#navbar-menu li[x-data] > button:has-text("${label}")`).first();
}

// Scope a locator to the specific dropdown's <li> container so links shared
// across multiple dropdowns (e.g. /hub/dashboard appears in both Platform and
// Developers) are not falsely matched in a hidden sibling panel.
function dropdownPanel(page: Page, label: string) {
  return page
    .locator('#navbar-menu li[x-data]')
    .filter({ has: page.locator(`button:has-text("${label}")`) })
    .first();
}

function dropdownLink(page: Page, label: string, href: string, text?: string) {
  let link = dropdownPanel(page, label).locator(`a[href="${href}"]`);
  if (text) link = link.filter({ hasText: text });
  return link.first();
}

async function openDropdown(page: Page, label: string): Promise<void> {
  const btn = dropdownButton(page, label);
  await btn.click();
  // Wait for Alpine x-show + x-transition to settle
  await page.waitForTimeout(150);
}

// ---------------------------------------------------------------------------
// Structure
// ---------------------------------------------------------------------------

test.describe('Top navbar — structure', () => {
  test.use({ viewport: { width: 1440, height: 900 } });

  test('navbar element exists', async ({ page }) => {
    await gotoHome(page);
    await expect(page.locator('#navbar-menu')).toHaveCount(1);
  });

  test('brand logo present and links to /', async ({ page }) => {
    await gotoHome(page);
    const brand = page.locator('nav a[href="/"]').filter({ hasText: 'Prismatic' }).first();
    await expect(brand).toBeVisible();
  });

  test('GitHub link points to github.com/korczis/prismatic-platform', async ({ page }) => {
    await gotoHome(page);
    const gh = page.locator(`nav a[href="${GITHUB_URL}"]`);
    await expect(gh).toHaveCount(1);
    await expect(gh).toHaveAttribute('target', '_blank');
    const rel = await gh.getAttribute('rel');
    expect(rel).toContain('noopener');
    expect(rel).toContain('noreferrer');
  });

  test('version badge links to /hub/commits', async ({ page }) => {
    await gotoHome(page);
    const badge = page.locator('nav a[href="/hub/commits"]');
    await expect(badge).toHaveCount(1);
    // Badge text starts with "v" (e.g. "v0.6.0 (1d559de7e0)")
    await expect(badge).toContainText(/v\d+\.\d+\.\d+/);
  });

  test('MCP status indicator links to /hub/mcp', async ({ page }) => {
    await gotoHome(page);
    const mcp = page.locator('nav a[href="/hub/mcp"][title="MCP Dashboard"]');
    await expect(mcp).toHaveCount(1);
  });

  test('language switcher form posts to /locale/switch', async ({ page }) => {
    await gotoHome(page);
    const forms = page.locator('nav form[action="/locale/switch"]');
    const count = await forms.count();
    expect(count, 'Should have at least one locale switcher form (en/cs)').toBeGreaterThanOrEqual(1);
    // Verify at least one form posts via POST method
    const method = await forms.first().getAttribute('method');
    expect(method?.toLowerCase()).toBe('post');
  });

  test('Sign In button visible to unauthenticated user, links to /login', async ({ page }) => {
    await gotoHome(page);
    const signIn = page.locator('nav a[href="/login"]').filter({ hasText: 'Sign In' });
    await expect(signIn).toHaveCount(1);
  });

  test('exactly 4 dropdown buttons (Platform, Developers, Learn, System)', async ({ page }) => {
    await gotoHome(page);
    const count = await page.evaluate(() => {
      const navMenu = document.querySelector('#navbar-menu');
      return navMenu ? navMenu.querySelectorAll('li[x-data] > button').length : 0;
    });
    expect(count).toBe(4);
  });

  for (const dropdown of NAVBAR_DROPDOWNS) {
    test(`"${dropdown.label}" dropdown button exists`, async ({ page }) => {
      await gotoHome(page);
      await expect(dropdownButton(page, dropdown.label)).toBeVisible();
    });
  }
});

// ---------------------------------------------------------------------------
// Dropdown interactions
// ---------------------------------------------------------------------------

test.describe('Top navbar — dropdown interactions', () => {
  test.use({ viewport: { width: 1440, height: 900 } });

  for (const dropdown of NAVBAR_DROPDOWNS) {
    test(`"${dropdown.label}" opens on click and reveals all links`, async ({ page }) => {
      await gotoHome(page);
      await openDropdown(page, dropdown.label);

      for (const link of dropdown.links) {
        const locator = dropdownLink(page, dropdown.label, link.href, link.text);
        await expect(
          locator,
          `"${dropdown.label}" should reveal link "${link.text}" -> ${link.href}`,
        ).toBeVisible();
      }
    });

    test(`"${dropdown.label}" closes on click outside`, async ({ page }) => {
      await gotoHome(page);
      await openDropdown(page, dropdown.label);

      const firstLink = dropdown.links[0];
      const linkLocator = dropdownLink(page, dropdown.label, firstLink.href, firstLink.text);
      await expect(linkLocator).toBeVisible();

      // Click into the page body well below the navbar to fire @click.outside
      // without triggering Phoenix LiveView navigation.
      await page.mouse.click(50, 500);
      await page.waitForTimeout(200);

      await expect(linkLocator).not.toBeVisible();
    });

    test(`"${dropdown.label}" chevron rotates when open`, async ({ page }) => {
      await gotoHome(page);
      await openDropdown(page, dropdown.label);

      const rotated = await page.evaluate((label: string) => {
        const navMenu = document.querySelector('#navbar-menu');
        if (!navMenu) return false;
        for (const btn of navMenu.querySelectorAll('li[x-data] > button')) {
          if (btn.textContent?.includes(label)) {
            const svgs = btn.querySelectorAll('svg');
            const chevron = svgs[svgs.length - 1];
            return chevron?.classList.contains('rotate-180') ?? false;
          }
        }
        return false;
      }, dropdown.label);

      expect(rotated, `"${dropdown.label}" chevron should have rotate-180 when open`).toBe(true);
    });
  }

  test('only one dropdown open at a time', async ({ page }) => {
    await gotoHome(page);

    await openDropdown(page, 'Platform');
    const ddLink = dropdownLink(page, 'Platform', '/hub/dd');
    await expect(ddLink).toBeVisible();

    // Opening another dropdown is an outside click for Platform
    await openDropdown(page, 'Developers');
    const agentsLink = dropdownLink(page, 'Developers', '/hub/agents');
    await expect(agentsLink).toBeVisible();

    await expect(ddLink).not.toBeVisible();
  });
});

// ---------------------------------------------------------------------------
// Link reachability (HTTP 200, no 404 / 500)
// ---------------------------------------------------------------------------

test.describe('Top navbar — link reachability', () => {
  test.beforeAll(async ({ request }) => {
    await prewarm(request);
  });

  test('all internal navbar routes return HTTP 200', async ({ page }) => {
    // Phoenix dev server can stall on cold-compile; allow generous timeout
    test.setTimeout(180_000);

    const errors: string[] = [];
    // Sequential to avoid overwhelming the dev server with parallel cold-compile requests
    for (const href of ALL_INTERNAL_HREFS) {
      const res = await page.request.get(href, { timeout: 30_000 });
      if (res.status() !== 200) {
        errors.push(`${href}: HTTP ${res.status()}`);
      }
    }
    expect(
      errors,
      `Broken navbar routes (must all return 200):\n${errors.join('\n')}`,
    ).toHaveLength(0);
  });

  test('GitHub external link href is well-formed', async ({ page }) => {
    // Don't fetch github.com from a headless browser — GitHub rate-limits
    // unauthenticated headless requests. Verify the href shape only.
    await gotoHome(page);
    const gh = page.locator(`nav a[href="${GITHUB_URL}"]`);
    await expect(gh).toHaveCount(1);
    const href = await gh.getAttribute('href');
    expect(href).toMatch(/^https:\/\/github\.com\/[\w-]+\/[\w-]+$/);
  });

  test('every dropdown link href in DOM matches the canonical reference', async ({ page }) => {
    await gotoHome(page);

    // Collect every <a href> inside li[x-data] containers (i.e. inside dropdowns)
    const domHrefs = await page.evaluate(() => {
      const navMenu = document.querySelector('#navbar-menu');
      if (!navMenu) return [] as string[];
      const set = new Set<string>();
      for (const a of navMenu.querySelectorAll('li[x-data] a[href]')) {
        const h = a.getAttribute('href');
        if (h) set.add(h);
      }
      return Array.from(set);
    });

    const expected = new Set(NAVBAR_DROPDOWNS.flatMap((d) => d.links.map((l) => l.href)));
    const missing: string[] = [];
    for (const href of expected) {
      if (!domHrefs.includes(href)) missing.push(href);
    }

    expect(missing, `Expected dropdown hrefs missing in DOM:\n${missing.join('\n')}`).toHaveLength(
      0,
    );
  });
});

// ---------------------------------------------------------------------------
// Navigation actually works (real-world click + URL change)
// ---------------------------------------------------------------------------

test.describe('Top navbar — real navigation per dropdown link', () => {
  test.use({ viewport: { width: 1440, height: 900 } });

  test.beforeAll(async ({ request }) => {
    await prewarm(request);
  });

  for (const dropdown of NAVBAR_DROPDOWNS) {
    for (const link of dropdown.links) {
      test(`${dropdown.label} > "${link.text}" navigates to ${link.href}`, async ({ page }) => {
        await gotoHome(page);
        await openDropdown(page, dropdown.label);

        const linkLocator = dropdownLink(page, dropdown.label, link.href, link.text);

        await expect(linkLocator).toBeVisible();
        await Promise.all([
          page.waitForURL((url) => url.pathname === link.href, { timeout: 30_000 }),
          linkLocator.click(),
        ]);

        // Page should not be a 404 or 500
        const title = await page.title();
        expect(title.toLowerCase()).not.toContain('not found');
        expect(title.toLowerCase()).not.toContain('internal server error');
      });
    }
  }

  test('Sign In button navigates to /login', async ({ page }) => {
    await gotoHome(page);
    const signIn = page.locator('nav a[href="/login"]').filter({ hasText: 'Sign In' });
    await Promise.all([
      page.waitForURL((url) => url.pathname === '/login', { timeout: 15000 }),
      signIn.click(),
    ]);
  });

  test('Version badge navigates to /hub/commits', async ({ page }) => {
    await gotoHome(page);
    const badge = page.locator('nav a[href="/hub/commits"]');
    await Promise.all([
      page.waitForURL((url) => url.pathname === '/hub/commits', { timeout: 15000 }),
      badge.click(),
    ]);
  });

  test('MCP indicator navigates to /hub/mcp', async ({ page }) => {
    await gotoHome(page);
    const mcp = page.locator('nav a[href="/hub/mcp"][title="MCP Dashboard"]');
    await Promise.all([
      page.waitForURL((url) => url.pathname === '/hub/mcp', { timeout: 15000 }),
      mcp.click(),
    ]);
  });
});

// ---------------------------------------------------------------------------
// Locale switcher (POST /locale/switch)
// ---------------------------------------------------------------------------

test.describe('Top navbar — locale switcher', () => {
  test.use({ viewport: { width: 1440, height: 900 } });

  test('locale switcher exposes a form for the alternate locale', async ({ page }) => {
    await gotoHome(page);

    // The locale switcher is an Alpine dropdown that may only render the OTHER
    // locale (the one not currently active). Open it first to ensure forms render.
    const switcherTrigger = page
      .locator('nav [x-data] button')
      .filter({ hasText: /English|Czech|Čeština|EN|CS/i })
      .first();

    if (await switcherTrigger.count()) {
      await switcherTrigger.click().catch(() => undefined);
      await page.waitForTimeout(200);
    }

    const allLocaleForms = page.locator('nav form[action="/locale/switch"]');
    const total = await allLocaleForms.count();

    // Phoenix renders 1 form for the alternate locale (current is skipped).
    // Some layouts render both; either is acceptable.
    expect(
      total,
      'navbar should expose at least one locale switch form (alternate locale)',
    ).toBeGreaterThanOrEqual(1);

    // Each form should carry CSRF token + locale input
    for (let i = 0; i < total; i++) {
      const f = allLocaleForms.nth(i);
      await expect(f.locator('input[name="_csrf_token"]')).toHaveCount(1);
      await expect(f.locator('input[name="locale"]')).toHaveCount(1);
      const localeValue = await f.locator('input[name="locale"]').getAttribute('value');
      expect(['en', 'cs']).toContain(localeValue);
    }
  });

  test('locale switcher form posts to /locale/switch (POST method)', async ({ page }) => {
    await gotoHome(page);
    const switcherTrigger = page
      .locator('nav [x-data] button')
      .filter({ hasText: /English|Czech|Čeština|EN|CS/i })
      .first();
    if (await switcherTrigger.count()) {
      await switcherTrigger.click().catch(() => undefined);
      await page.waitForTimeout(200);
    }

    const form = page.locator('nav form[action="/locale/switch"]').first();
    await expect(form).toHaveCount(1);
    const method = await form.getAttribute('method');
    expect(method?.toLowerCase()).toBe('post');
  });
});

// ---------------------------------------------------------------------------
// Responsive behavior
// ---------------------------------------------------------------------------

test.describe('Top navbar — mobile (375px)', () => {
  test.use({ viewport: { width: 375, height: 812 } });

  test('brand logo visible', async ({ page }) => {
    await gotoHome(page);
    const brand = page.locator('nav a[href="/"]').filter({ hasText: 'Prismatic' }).first();
    await expect(brand).toBeVisible();
  });

  test('hamburger button hidden at 375px (sm breakpoint hides it)', async ({ page }) => {
    // The button has `hidden sm:inline-flex` — at <640px it's hidden because the
    // sidebar hamburger handles small phones. We just verify the navbar dropdown
    // panel itself is collapsed.
    await gotoHome(page);
    const navMenu = page.locator('#navbar-menu');
    await expect(navMenu).not.toBeVisible();
  });
});

test.describe('Top navbar — tablet (768px)', () => {
  test.use({ viewport: { width: 768, height: 1024 } });

  test('navbar menu collapsed (lg breakpoint hides it)', async ({ page }) => {
    await gotoHome(page);
    const navMenu = page.locator('#navbar-menu');
    await expect(navMenu).not.toBeVisible();
  });

  test('hamburger button visible at sm-lg range', async ({ page }) => {
    await gotoHome(page);
    const hamburger = page.locator('nav button[aria-controls="navbar-menu"]');
    await expect(hamburger).toBeVisible();
  });

  test('hamburger toggle reveals navbar dropdowns', async ({ page }) => {
    await gotoHome(page);
    const hamburger = page.locator('nav button[aria-controls="navbar-menu"]');
    await hamburger.click();
    await page.waitForTimeout(200);
    await expect(page.locator('#navbar-menu')).toBeVisible();
  });
});

test.describe('Top navbar — desktop (1440px)', () => {
  test.use({ viewport: { width: 1440, height: 900 } });

  test('navbar menu visible (lg breakpoint)', async ({ page }) => {
    await gotoHome(page);
    await expect(page.locator('#navbar-menu')).toBeVisible();
  });

  test('all 4 dropdown buttons visible', async ({ page }) => {
    await gotoHome(page);
    for (const dropdown of NAVBAR_DROPDOWNS) {
      await expect(dropdownButton(page, dropdown.label)).toBeVisible();
    }
  });
});
