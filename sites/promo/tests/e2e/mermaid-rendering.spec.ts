import { test, expect } from '@playwright/test';

/**
 * Mermaid diagram rendering smoke tests.
 *
 * Regression guard for the loader-gate selector bug fixed 2026-05-03:
 * Zola with `[markdown.highlighting] style = "class"` emits
 * `<code data-lang="mermaid">`, NOT `class="language-mermaid"`. The base.html
 * conditional loader was checking only the latter, so mermaid-init.js never
 * loaded on any page that used ```mermaid code fences (~47 markdown files
 * across glossary/, architecture/, teams/, commands/, executive/, dd/, lab/,
 * capabilities/, technologies/).
 *
 * The 1-line fix added `pre code[data-lang="mermaid"]` to the gate selector.
 * These tests verify the integration end-to-end:
 *  1. mermaid-init.js loads when the page contains ```mermaid blocks
 *  2. The init script wraps `<pre><code data-lang="mermaid">` into the
 *     `.diagram-toggle-wrapper` UI with `.mermaid` div for rendering
 *  3. Mermaid CDN script loads and renders an SVG into the `.mermaid` div
 */

const ROUTES_WITH_MERMAID = [
  '/kompendium/aiad-integration/',
  '/kompendium/05-kolektivni-rozmer/',
  '/kompendium/03-zakladni-kategorie/scenar-l/',
  '/kompendium/06-klinicke-aplikace/dd-ea-psychoza/',
  '/kompendium/aiad-integration/supreme-commander-ea-strategy/',
];

test.describe('Mermaid rendering', () => {
  for (const route of ROUTES_WITH_MERMAID) {
    test(`${route} loads mermaid-init.js and renders SVG diagrams`, async ({ page }) => {
      const response = await page.goto(route);
      if (response?.status() === 404) {
        test.skip(true, `route ${route} not built (404) — likely partial build`);
      }

      // Pre-condition: Zola actually emitted code blocks with the mermaid lang
      // attribute. If this fails, the page does NOT have mermaid content
      // and the rest of the test is moot — we want a clear signal.
      const codeBlockCount = await page
        .locator('pre code[data-lang="mermaid"], pre code.language-mermaid')
        .count();
      expect(
        codeBlockCount,
        `expected at least one mermaid code block on ${route}`,
      ).toBeGreaterThan(0);

      // mermaid-init.js must load (the gate selector bug). Once it runs, it
      // replaces the original <pre> with a .diagram-toggle-wrapper. So either
      // we observe the loader script tag in <head>/<body>, OR (equivalently)
      // we observe the wrapper after init runs. We assert the latter because
      // it proves the script not only loaded but also executed correctly.
      await expect(page.locator('.diagram-toggle-wrapper').first()).toBeVisible({
        timeout: 5000,
      });

      // Mermaid CDN must download and render at least one SVG. This catches
      // CDN outages, init errors, and silent rendering failures. The init
      // script falls back to source view on render error, so absence of SVG
      // means rendering failed.
      const svgLocator = page.locator('.diagram-toggle-wrapper .mermaid svg').first();
      await expect(svgLocator, `mermaid SVG should render on ${route}`).toBeVisible({
        timeout: 15000,
      });

      // Rendered SVG must have non-zero dimensions. A 0×0 SVG indicates
      // mermaid parsed the source but produced empty output (usually a
      // malformed diagram syntax).
      const box = await svgLocator.boundingBox();
      expect(box?.width ?? 0, 'rendered SVG must have non-zero width').toBeGreaterThan(0);
      expect(box?.height ?? 0, 'rendered SVG must have non-zero height').toBeGreaterThan(0);
    });
  }

  test('/ (homepage) renders direct <div class="mermaid"> diagram', async ({ page }) => {
    // Regression guard for the loader-gate bug fixed 2026-05-04:
    // mermaid-init.js previously had `if (processed.length === 0) return`
    // after processMermaidBlocks(). That function only processes <pre>
    // code blocks (markdown-emitted). Pages with direct template-emitted
    // <div class="mermaid"> (like the homepage 3NL architecture diagram)
    // produced 0 processed pre blocks → early-return → mermaid library
    // never loaded → diagram displayed as raw text.
    //
    // Fix: removed the gate; loadMermaid() always runs when hasMermaidContent()
    // returns true, then renderDiagrams() picks up direct .mermaid divs.
    const response = await page.goto('/');
    if (response?.status() === 404) {
      test.skip(true, 'homepage not built (404)');
    }

    // Pre-condition: homepage has at least one direct .mermaid div
    const directDivCount = await page.locator('div.mermaid').count();
    expect(
      directDivCount,
      'homepage should contain at least one <div class="mermaid"> (architecture diagram)',
    ).toBeGreaterThan(0);

    // mermaid-init.js must execute and renderDiagrams() must produce SVG
    const svgLocator = page.locator('div.mermaid svg').first();
    await expect(svgLocator, 'mermaid SVG should render in homepage diagram').toBeVisible({
      timeout: 15000,
    });

    // SVG must have non-zero dimensions (catches empty render output)
    const box = await svgLocator.boundingBox();
    expect(box?.width ?? 0, 'rendered SVG must have non-zero width').toBeGreaterThan(0);
    expect(box?.height ?? 0, 'rendered SVG must have non-zero height').toBeGreaterThan(0);
  });

  test('homepage loads mermaid from same-origin /js/vendor/ (CSP-clean)', async ({ page }) => {
    // Regression guard for CSP-vs-CDN bug fixed 2026-05-05:
    // The page's <meta http-equiv="Content-Security-Policy"> declares
    // `script-src 'self' 'unsafe-inline' 'unsafe-eval'`. mermaid-init.js's
    // legacy fallback dynamically injected
    // <script src="https://cdn.jsdelivr.net/npm/mermaid@11/...">
    // which the browser silently rejected → window.mermaid never defined
    // → every <div class="mermaid"> rendered as raw graph source text.
    //
    // Fix: base.html now pre-loads the self-hosted vendor bundle from
    // /js/vendor/mermaid-11.min.js BEFORE injecting mermaid-init.js. The
    // init script's `typeof mermaid !== 'undefined'` short-circuit then
    // skips the CDN fallback path entirely.
    //
    // This test asserts the same-origin invariant: no external mermaid
    // script tags, vendor bundle present, and no CSP violations logged.
    const cspViolations: string[] = [];
    page.on('console', (msg) => {
      const text = msg.text();
      if (msg.type() === 'error' && /Content Security Policy|Refused to load/i.test(text)) {
        cspViolations.push(text);
      }
    });

    const response = await page.goto('/');
    if (response?.status() === 404) {
      test.skip(true, 'homepage not built (404)');
    }

    // Wait for diagram render to ensure all script chains fired
    await expect(page.locator('div.mermaid svg').first()).toBeVisible({ timeout: 15000 });

    // Self-hosted vendor bundle must be on the page
    const vendorScripts = await page
      .locator('script[src*="/js/vendor/mermaid-11.min.js"]')
      .count();
    expect(
      vendorScripts,
      'self-hosted mermaid vendor bundle must be loaded from /js/vendor/',
    ).toBeGreaterThan(0);

    // No external CDN script tags
    const cdnScripts = await page
      .locator('script[src*="cdn.jsdelivr"], script[src*="unpkg.com"], script[src*="cdnjs.cloudflare"]')
      .count();
    expect(cdnScripts, 'no external CDN scripts should be injected').toBe(0);

    // No CSP violations in console
    expect(
      cspViolations,
      `unexpected CSP violations: ${cspViolations.join(' | ')}`,
    ).toHaveLength(0);
  });

  test('homepage falls back to source-pre when vendor mermaid bundle 404s', async ({ page }) => {
    // Regression guard for the 404-fallback bug surfaced by code review 2026-05-05:
    // Originally, base.html had only `mlib.onload` — if /js/vendor/mermaid-11.min.js
    // returned 404 (deploy artifact missing), `mermaid-init.js` was never injected,
    // the .mermaid div kept its raw graph text, and the user saw the EXACT
    // bug we just fixed (raw graph source bleed). Same failure mode, silent.
    //
    // Fix: base.html now has `mlib.onerror` that injects mermaid-init.js anyway.
    // mermaid-init.js's loadMermaid() detects mermaid is undefined, then replaces
    // .mermaid div content with a <pre> showing the source. This test mocks the
    // vendor URL to 404 and asserts the user sees a non-empty pre instead of
    // raw text content.
    await page.route('**/js/vendor/mermaid-11.min.js', (route) => route.fulfill({ status: 404, body: '' }));

    const response = await page.goto('/');
    if (response?.status() === 404) {
      test.skip(true, 'homepage not built (404)');
    }

    // Wait for the fallback path to run
    await page.waitForLoadState('networkidle');

    // mermaid-init.js MUST still have loaded (via mlib.onerror chain)
    const initScript = await page.locator('script[src*="/js/mermaid-init.js"]').count();
    expect(initScript, 'mermaid-init.js must load even when vendor 404s').toBeGreaterThan(0);

    // The .mermaid div MUST be marked processed (loadMermaid ran the fallback)
    const processedDiv = page.locator('div.mermaid[data-processed="true"]').first();
    await expect(processedDiv, '.mermaid div must be marked processed').toBeVisible({
      timeout: 10000,
    });

    // The processed div MUST contain a <pre> with the source (not raw text)
    await expect(
      processedDiv.locator('pre'),
      'processed .mermaid must wrap source in <pre> (graceful fallback)',
    ).toBeVisible();
  });

  test('mermaid pages inject diagram-toggle.css before tab UI renders', async ({ page }) => {
    // Regression guard for the missing-stylesheet bug fixed 2026-05-06:
    // mermaid-init.js builds a Source/Interactive tab bar with classes
    // (.diagram-toggle-bar, .diagram-toggle-buttons, .diagram-toggle-btn,
    // .diagram-toggle-label) defined in static/css/diagram-toggle.css, but
    // base.html never linked the stylesheet. Result: every page with mermaid
    // (e.g. /dd/platform-architecture/) showed the tab bar unstyled — visible
    // "Diagram / SourceInteractive" plain-text + raw inline icons.
    //
    // Fix: base.html now lazy-injects <link id="diagram-toggle-css"> alongside
    // the mermaid script chain when the page contains mermaid content. This
    // test asserts the link is present AND the buttons receive the expected
    // styling (display: inline-flex from .diagram-toggle-btn).
    const response = await page.goto('/');
    if (response?.status() === 404) {
      test.skip(true, 'homepage not built (404)');
    }

    // Wait for the toggle wrapper to be built (proves loader ran)
    await expect(page.locator('.diagram-toggle-wrapper').first()).toBeVisible({
      timeout: 15000,
    });

    // The stylesheet link must be in <head>
    const cssLink = await page.locator('link#diagram-toggle-css').count();
    expect(
      cssLink,
      'diagram-toggle.css <link> must be injected when mermaid is present',
    ).toBe(1);

    // The .diagram-toggle-btn buttons must receive the inline-flex layout
    // from diagram-toggle.css (the symptom of the bug was UA default
    // `display: inline` causing labels to run together as "SourceInteractive").
    const btnDisplay = await page
      .locator('.diagram-toggle-btn')
      .first()
      .evaluate((el) => getComputedStyle(el).display);
    expect(
      btnDisplay,
      'diagram-toggle-btn must compute to inline-flex (CSS loaded)',
    ).toBe('inline-flex');
  });

  test('pages without mermaid content do NOT load mermaid-init.js', async ({ page }) => {
    // Performance/correctness guard: the conditional loader must skip pages
    // that have no mermaid content. Otherwise we'd be downloading the script
    // (and chaining a CDN request) on every page across the site.
    //
    // NOTE: this test used to target `/` but the homepage now intentionally
    // contains a <div class="mermaid"> with the 3NL architecture diagram.
    // We pick a known-mermaid-free section instead. /faq/ uses the standard
    // section template without diagrams.
    const response = await page.goto('/faq/');
    if (response?.status() === 404) {
      test.skip(true, '/faq/ not built (404) — likely partial build');
    }

    // Wait for the inline gate-script in base.html to have run.
    await page.waitForLoadState('domcontentloaded');

    const mermaidScripts = await page
      .locator('script[src*="mermaid-init.js"], script[src*="mermaid"][src*="cdn.jsdelivr"]')
      .count();
    expect(
      mermaidScripts,
      '/faq/ has no mermaid blocks → no mermaid scripts should be injected',
    ).toBe(0);
  });
});
