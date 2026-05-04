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
  // Cycle-4 fixes: 14 leaf pages explicitly declared `template = "page.html"`
  // (root-relative) which Zola couldn't find → 1.5KB fallback. Removing that
  // line from frontmatter let Zola inherit parent _index.md's correct
  // page_template. Sample one route per affected section to lock the fix.
  '/technologies/zero-downtime-evolution/',
  '/architecture/adaptive-architecture/',
  '/developers/data-visualization/',
  '/kompendium/08-prilohy/diagnosticke-nastroje/',
  // Cycle-5 fixes: 4 additional leaf pages with the same broken
  // `template = "page.html"` frontmatter that were missed in cycle 4
  // (capabilities/* and agents/*).
  '/capabilities/self-adaptive-systems/',
  '/agents/adaptive-systems-architect/',
  // DD page hardening (this cycle): /dd/ section index uses dd/list.html
  // (md:-breakpoint hero + stats grid eliminated, progressive scale added).
  // Topic pages use dd/page.html (breadcrumb flex-wrap, hero progressive
  // scale, glossary chip flex-wrap). Sample 5 topics covering different
  // content shapes: methodology (long prose), czech-registries (registry
  // tables), risk-assessment (A-F grade tables), compliance (NIS2/ZKB
  // mapping), platform-architecture (deepest depth-2 architecture page).
  '/dd/',
  '/dd/methodology/',
  '/dd/czech-registries/',
  '/dd/risk-assessment/',
  '/dd/compliance/',
  '/dd/platform-architecture/',
  // Applications mobile-first hardening (this cycle): /applications/ uses
  // applications/list.html (progressive hero scale, sm:grid-cols-2 cards,
  // sm:flex-row controls). Category pages use applications/category-list.html
  // (breadcrumbs::page macro, sm:grid-cols-2 lg:grid-cols-3, ssr_total
  // progress bar). Detail pages use applications/detail.html (variable-depth
  // breadcrumb with break-words, sidebar revealed on all viewports via
  // lg:sticky scope, animations dropped, dt/dd alignment fixed). Sample
  // categories cover different content shapes: academic-research-epistemology
  // (long category title), engineering-systems-design (largest pages count),
  // crisis-intervention-negotiation (long page titles).
  '/applications/',
  '/applications/academic-research-epistemology/',
  '/applications/engineering-systems-design/',
  '/applications/crisis-intervention-negotiation/',
  '/applications/academic-research-epistemology/agent-society-field-studies/',
  '/applications/engineering-systems-design/actor-model-verification/',
  '/applications/crisis-intervention-negotiation/multiple-hostage-taker-negotiation/',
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
