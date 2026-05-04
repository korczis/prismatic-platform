import { test, expect } from '@playwright/test';

/**
 * Regression guard for homepage Mermaid 3NL architecture diagram causing
 * horizontal page overflow on narrow mobile viewports.
 *
 * Background (2026-05-05): The .mermaid div on homepage / contains a
 * Mermaid graph with multiple labelled subgraph nodes. Mermaid CDN renders
 * SVG at intrinsic width based on content; on viewports <375px, the SVG
 * was wider than the viewport, causing horizontal page scroll.
 *
 * Fix added: global CSS rule `.mermaid svg { max-width: 100%; height: auto; }`
 * in diagram-toggle.css. Previously this rule only applied to
 * `.diagram-interactive .mermaid svg` — homepage diagram is NOT wrapped in
 * `.diagram-interactive` so the rule didn't reach it.
 *
 * Test verifies: at 320px and 375px viewports, document.documentElement
 * scrollWidth equals or is less than clientWidth (no horizontal scroll).
 */

const NARROW_VIEWPORTS = [
  { name: 'iPhone SE 320', width: 320, height: 568 },
  { name: 'iPhone 12 mini', width: 375, height: 667 },
];

test.describe('Homepage — no Mermaid horizontal overflow at mobile widths', () => {
  for (const vp of NARROW_VIEWPORTS) {
    test(`${vp.name} (${vp.width}px) — no horizontal page scroll`, async ({ page }) => {
      await page.setViewportSize({ width: vp.width, height: vp.height });
      const response = await page.goto('/');
      if (response?.status() === 404) {
        test.skip(true, '/ not built (404) — partial build');
      }
      await page.waitForLoadState('domcontentloaded');

      // Wait for Mermaid to render (CDN load + transform). If it never
      // renders, the test should still pass (no SVG = no overflow).
      await page.waitForTimeout(2000);

      const overflow = await page.evaluate(() => {
        const html = document.documentElement;
        return {
          scrollWidth: html.scrollWidth,
          clientWidth: html.clientWidth,
          delta: html.scrollWidth - html.clientWidth,
        };
      });

      // Allow a small tolerance (1px) for sub-pixel rounding
      expect(
        overflow.delta,
        `Horizontal overflow detected at ${vp.width}px: scrollWidth=${overflow.scrollWidth} clientWidth=${overflow.clientWidth}`
      ).toBeLessThanOrEqual(1);
    });

    test(`${vp.name} — Mermaid SVG (if rendered) fits within viewport`, async ({ page }) => {
      await page.setViewportSize({ width: vp.width, height: vp.height });
      const response = await page.goto('/');
      if (response?.status() === 404) {
        test.skip(true, '/ not built (404) — partial build');
      }
      await page.waitForLoadState('domcontentloaded');
      await page.waitForTimeout(2000);

      const svg = page.locator('.mermaid svg').first();
      const count = await svg.count();
      if (count === 0) {
        test.skip(true, 'Mermaid SVG not rendered (CDN may not have loaded in time)');
      }

      const box = await svg.boundingBox();
      expect(box, 'Mermaid SVG should have a bounding box').not.toBeNull();
      expect(
        box?.width ?? 0,
        `Mermaid SVG width ${box?.width}px exceeds viewport ${vp.width}px`
      ).toBeLessThanOrEqual(vp.width);
    });
  }
});
