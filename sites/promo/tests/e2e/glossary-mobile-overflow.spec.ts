import { test, expect } from '@playwright/test';

/**
 * Mobile horizontal-overflow tests for /glossary/**, /academy/**, /lab/**.
 *
 * Each route is asserted at the spec'd device widths. On failure we log the
 * viewport width, the documentElement scrollWidth, and the first ~30
 * elements that extend past the viewport so the regression can be diagnosed
 * without re-running locally.
 *
 * Routes selected to stress different content shapes:
 *  - /, /glossary/, /academy/, /lab/  — section index pages
 *  - /glossary/observability/         — markdown table + long technical IDs
 *  - /glossary/property-based-testing/ — long-form code-heavy content
 *  - /academy/monte-carlo-fundamentals/ — long article (~51 KB)
 *  - /lab/color-team-simulation/      — largest lab content (~50 KB)
 *
 * Filename retains "glossary-mobile-overflow" for backward compatibility
 * with the prior cycle's CI wiring; the matrix has expanded.
 */

const ROUTES = [
  '/',
  '/glossary/',
  '/glossary/observability/',
  '/glossary/property-based-testing/',
  '/academy/',
  '/academy/monte-carlo-fundamentals/',
  '/lab/',
  '/lab/color-team-simulation/',
  '/kompendium/',
  // Subsection index that was rendering Zola's 1.5KB "couldn't find a template"
  // fallback before the templates/section.html shim was added.
  '/kompendium/recovery-protocols/',
  // Leaf page deep in the section — exercises kompendium/page.html.
  '/kompendium/recovery-protocols/acute-safety-establishment/',
];

const VIEWPORT_WIDTHS = [320, 375, 390, 414, 768, 1024, 1280];

interface OverflowingElement {
  tag: string;
  className: string;
  id: string;
  left: number;
  right: number;
  width: number;
  text: string;
}

async function findOverflowingElements(page: import('@playwright/test').Page): Promise<{
  scrollWidth: number;
  innerWidth: number;
  offenders: OverflowingElement[];
}> {
  return await page.evaluate(() => {
    const innerWidth = window.innerWidth;
    const scrollWidth = document.documentElement.scrollWidth;
    const offenders = Array.from(document.querySelectorAll('body *'))
      .map((el) => {
        const rect = el.getBoundingClientRect();
        return {
          tag: el.tagName,
          className: typeof el.className === 'string' ? el.className : '',
          id: el.id,
          left: rect.left,
          right: rect.right,
          width: rect.width,
          text: (el.textContent || '').slice(0, 80).replace(/\s+/g, ' ').trim(),
        };
      })
      .filter((x) => x.right > innerWidth + 1 || x.left < -1)
      .slice(0, 30);
    return { scrollWidth, innerWidth, offenders };
  });
}

test.describe('Glossary / Academy / Lab mobile overflow', () => {
  // 1px tolerance covers sub-pixel rounding across browser engines.
  const TOLERANCE_PX = 1;

  for (const width of VIEWPORT_WIDTHS) {
    for (const route of ROUTES) {
      test(`${route} fits at ${width}px`, async ({ page }) => {
        await page.setViewportSize({ width, height: 800 });
        const response = await page.goto(route);
        // Skip routes that 404 (test fixtures may not all be built locally).
        if (response && response.status() === 404) {
          test.skip();
          return;
        }
        await page.waitForLoadState('domcontentloaded');
        // Allow Alpine.js x-show transitions and font/CSS load to settle.
        await page.waitForTimeout(500);

        const { scrollWidth, innerWidth, offenders } = await findOverflowingElements(page);

        if (scrollWidth > innerWidth + TOLERANCE_PX) {
          // Surface diagnostics in the test report so failures are
          // actionable without re-running locally.
          console.error(
            `OVERFLOW on ${route} @ ${width}px: ` +
              `scrollWidth=${scrollWidth} innerWidth=${innerWidth} ` +
              `excess=${scrollWidth - innerWidth}px`,
          );
          for (const el of offenders.slice(0, 10)) {
            console.error(
              `  <${el.tag.toLowerCase()}` +
                (el.id ? ` id="${el.id}"` : '') +
                ` class="${el.className.slice(0, 80)}">` +
                ` rect=[${el.left.toFixed(1)},${el.right.toFixed(1)}]` +
                ` w=${el.width.toFixed(1)}` +
                (el.text ? ` text="${el.text}"` : ''),
            );
          }
        }

        expect(
          scrollWidth,
          `${route} @ ${width}px: documentElement.scrollWidth (${scrollWidth}) ` +
            `exceeded window.innerWidth (${innerWidth}). ` +
            `First offenders: ${JSON.stringify(offenders.slice(0, 5))}`,
        ).toBeLessThanOrEqual(innerWidth + TOLERANCE_PX);
      });
    }
  }
});
