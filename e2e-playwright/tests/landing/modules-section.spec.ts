import { test, expect, type Page } from '@playwright/test';

/**
 * Landing page Modules section — visual + behavioural smoke test.
 *
 * Covers the section rebuilt in commits 10eae4c76c and 48d96828ba:
 *
 *   - <section id="modules"> header "Four systems. One decision authority."
 *   - 2x2 responsive grid (md:grid-cols-2) of <article> cards
 *   - SVG checkmark bullets (no raw "_" markers)
 *   - Outcome panel stacked inside each card
 *   - No console errors during mount
 *   - No horizontal overflow at 375px mobile viewport
 *
 * Server: must be running on http://localhost:4000
 *   $ just serve
 *
 * Run:
 *   $ cd e2e-playwright
 *   $ npx playwright test tests/landing/modules-section.spec.ts \
 *       --project=chromium --no-deps
 *
 * Auth/setup project is bypassed via --no-deps because the root landing
 * page is public (live_session :landing has no on_mount auth hooks).
 */

const FOUR_TITLES = [
  'Due Diligence Engine',
  'Risk Intelligence System',
  'OSINT Investigation Platform',
  'Strategic Decision Layer',
] as const;

// Setup project writes a storageState we don't need. Force-clear it so the
// Chromium browser starts fresh for the public landing page.
test.use({ storageState: { cookies: [], origins: [] } });

// -----------------------------------------------------------------------------
// Helpers
// -----------------------------------------------------------------------------

interface ConsoleCapture {
  errors: string[];
  pageErrors: string[];
}

function captureConsole(page: Page): ConsoleCapture {
  const capture: ConsoleCapture = { errors: [], pageErrors: [] };

  page.on('console', (msg) => {
    if (msg.type() === 'error') {
      capture.errors.push(msg.text());
    }
  });

  page.on('pageerror', (err) => {
    capture.pageErrors.push(err.message);
  });

  return capture;
}

/**
 * Errors that originate from third-party browser extensions (MetaMask SES
 * lockdown, Phantom, etc.) or from Phoenix LiveView's own connection
 * lifecycle (e.g. transient WebSocket reconnect on first paint). Filter
 * them out so the assertion only flags errors caused by application code.
 */
function isApplicationError(text: string): boolean {
  const ignorable = [
    /SES.*lockdown/i,
    /metamask/i,
    /chrome-extension/i,
    /\bextension\b/i,
    /Failed to load resource: the server responded with a status of 404/i, // favicon
    /\bphoenix\b.*reconnect/i,
  ];
  return !ignorable.some((rx) => rx.test(text));
}

// -----------------------------------------------------------------------------
// Tests
// -----------------------------------------------------------------------------

test.describe('Landing / modules section', () => {
  test('root page renders with all four module titles + outcomes', async ({
    page,
  }) => {
    const capture = captureConsole(page);

    await page.goto('/');
    await page.waitForLoadState('domcontentloaded');

    // Section is mounted with its data-test marker.
    const section = page.locator('[data-test="modules-section"]');
    await expect(section).toBeVisible();

    // Headline reads exactly the rebuilt copy.
    await expect(
      section.getByRole('heading', { name: /Four systems\.\s*One decision authority\./ }),
    ).toBeVisible();

    // 4 cards, 4 outcome panels.
    await expect(section.locator('[data-test="module-card"]')).toHaveCount(4);
    await expect(section.locator('[data-test="module-card-outcome"]')).toHaveCount(4);

    // Each named module renders.
    for (const title of FOUR_TITLES) {
      await expect(section.getByRole('heading', { name: title })).toBeVisible();
    }

    // No raw underscore bullet markers anywhere in the section. The
    // previous bug rendered <span aria-hidden="true">_</span> as a bullet.
    const sectionHtml = await section.innerHTML();
    expect(sectionHtml).not.toMatch(/<span[^>]*>_<\/span>/);

    // SVG check icon present at least once (one per bullet, 12 total = 4 cards x 3 bullets).
    const checkmarks = section.locator(
      'svg[aria-hidden="true"] path[d="M5 13l4 4L19 7"]',
    );
    expect(await checkmarks.count()).toBeGreaterThanOrEqual(12);

    // Related-link chip groups render in every card.
    await expect(section.locator('[data-test="module-card-related"]')).toHaveCount(4);

    // No application-level console errors on mount.
    const realErrors = [...capture.errors, ...capture.pageErrors].filter(
      isApplicationError,
    );
    expect(
      realErrors,
      `Console errors during mount:\n${realErrors.join('\n')}`,
    ).toEqual([]);
  });

  test('mobile 375px: no horizontal overflow + cards stacked single-column', async ({
    page,
  }) => {
    await page.setViewportSize({ width: 375, height: 812 });
    await page.goto('/');
    await page.waitForLoadState('domcontentloaded');

    const overflow = await page.evaluate(() => {
      const html = document.documentElement;
      return {
        scrollWidth: html.scrollWidth,
        clientWidth: html.clientWidth,
        delta: html.scrollWidth - html.clientWidth,
      };
    });
    expect(
      overflow.delta,
      `Horizontal overflow detected at 375px: scrollWidth=${overflow.scrollWidth} clientWidth=${overflow.clientWidth}`,
    ).toBeLessThanOrEqual(1);

    // The grid wrapper should NOT have produced two columns at this width.
    // Cards stack vertically: each card's bounding-box top is below the
    // previous card's bounding-box bottom (allowing for a small gap).
    const cards = page.locator('[data-test="module-card"]');
    await expect(cards).toHaveCount(4);

    const boxes = await cards.evaluateAll((els) =>
      els.map((el) => {
        const r = el.getBoundingClientRect();
        return { top: r.top, bottom: r.bottom };
      }),
    );
    for (let i = 1; i < boxes.length; i++) {
      expect(
        boxes[i].top,
        `Card ${i} starts at y=${boxes[i].top}, expected > previous card's bottom y=${boxes[i - 1].bottom} (1-column stack)`,
      ).toBeGreaterThanOrEqual(boxes[i - 1].bottom - 1);
    }

    // locator.screenshot scrolls the element into view automatically
    // and clips to its bounding box — no manual clip-coord math needed.
    await page
      .locator('[data-test="modules-section"]')
      .screenshot({ path: 'test-results/screenshots/landing-modules-mobile-375.png' });
  });

  test('desktop 1440px: 2-column grid + screenshot', async ({ page }) => {
    await page.setViewportSize({ width: 1440, height: 900 });
    await page.goto('/');
    await page.waitForLoadState('domcontentloaded');

    const cards = page.locator('[data-test="module-card"]');
    await expect(cards).toHaveCount(4);

    // At 1440px, md:grid-cols-2 kicks in. Verify by bounding boxes:
    // cards 0 and 1 share roughly the same top edge (row 1),
    // cards 2 and 3 share roughly the same top edge (row 2).
    const boxes = await cards.evaluateAll((els) =>
      els.map((el) => {
        const r = el.getBoundingClientRect();
        return { top: Math.round(r.top), left: Math.round(r.left), width: Math.round(r.width) };
      }),
    );
    expect(Math.abs(boxes[0].top - boxes[1].top), '01 and 02 should be same row').toBeLessThanOrEqual(2);
    expect(Math.abs(boxes[2].top - boxes[3].top), '03 and 04 should be same row').toBeLessThanOrEqual(2);
    expect(boxes[2].top, '03 should be below 01').toBeGreaterThan(boxes[0].top);
    expect(boxes[1].left, '02 should be to the right of 01').toBeGreaterThan(boxes[0].left);

    await page
      .locator('[data-test="modules-section"]')
      .screenshot({ path: 'test-results/screenshots/landing-modules-desktop-1440.png' });
  });
});
