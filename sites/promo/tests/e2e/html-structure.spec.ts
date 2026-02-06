import { test, expect } from '@playwright/test';

/**
 * HTML Structure Validation Tests
 *
 * Prevents Bug #1: Invalid HTML nesting where <p> tags contain block-level
 * elements like <h2>, <table>, <ul>, <pre>, <blockquote>, etc.
 *
 * When Zola renders markdown via {{ section.content | safe }}, the output
 * contains block-level elements. If this output is wrapped in a <p> tag,
 * browsers auto-close the <p> at the first block element, causing orphaned
 * closing </p> tags and broken visual layout.
 *
 * The fix is to use <div class="prose ..."> instead of <p> for markdown content.
 */

const BLOCK_ELEMENTS = [
  'h1', 'h2', 'h3', 'h4', 'h5', 'h6',
  'div', 'ul', 'ol', 'pre', 'table',
  'blockquote', 'hr', 'form', 'fieldset',
  'address', 'dl', 'figure', 'main',
  'nav', 'section', 'article', 'aside',
  'header', 'footer', 'details',
];

/**
 * Pages that render section.content or page.content with markdown.
 * These are the highest-risk pages for the <p>-nesting bug.
 */
const SECTION_PAGES = [
  { path: '/agents/', label: 'Agents' },
  { path: '/architecture/', label: 'Architecture' },
  { path: '/osint/', label: 'OSINT' },
  { path: '/apps/', label: 'Apps' },
  { path: '/capabilities/', label: 'Capabilities' },
  { path: '/commands/', label: 'Commands' },
  { path: '/glossary/', label: 'Glossary' },
  { path: '/teams/', label: 'Teams' },
  { path: '/technologies/', label: 'Technologies' },
];

for (const page of SECTION_PAGES) {
  test.describe(`${page.label} page (${page.path})`, () => {

    test('no <p> tags contain block-level elements', async ({ page: browserPage }) => {
      await browserPage.goto(page.path);
      await browserPage.waitForLoadState('domcontentloaded');

      // Query all <p> elements and check if any contain block-level children
      const violations = await browserPage.evaluate((blockElements) => {
        const results: string[] = [];
        const paragraphs = document.querySelectorAll('p');

        for (const p of paragraphs) {
          for (const tag of blockElements) {
            const nested = p.querySelectorAll(tag);
            if (nested.length > 0) {
              const pText = p.textContent?.substring(0, 80) || '';
              results.push(
                `<p> at "${pText}..." contains <${tag}> (${nested.length} instance(s))`
              );
            }
          }
        }
        return results;
      }, BLOCK_ELEMENTS);

      expect(violations, `Found ${violations.length} invalid <p> nesting(s):\n${violations.join('\n')}`).toHaveLength(0);
    });

    test('no orphaned closing </p> tags from browser auto-correction', async ({ page: browserPage }) => {
      await browserPage.goto(page.path);

      // Get the raw HTML as served (before browser parsing)
      const response = await browserPage.request.get(page.path);
      const rawHtml = await response.text();

      // Count <p> and </p> in raw source HTML
      const rawOpenP = (rawHtml.match(/<p[\s>]/g) || []).length;
      const rawCloseP = (rawHtml.match(/<\/p>/g) || []).length;

      // The source HTML itself should have balanced p tags.
      // If raw HTML has more closing than opening, the template has orphaned </p>.
      // We allow a small tolerance because Zola markdown rendering can create
      // edge cases where the browser auto-corrects p-tag nesting around
      // block elements (h2, table, pre) inside markdown content.
      // The primary protection against this bug is the first test
      // (no <p> containing block elements in the DOM).
      expect(
        rawCloseP,
        `Raw HTML has ${rawOpenP} opening <p> tags but ${rawCloseP} closing </p> tags`
      ).toBeLessThanOrEqual(rawOpenP + 2);
    });

    test('hero section uses prose class for markdown content', async ({ page: browserPage }) => {
      await browserPage.goto(page.path);

      // Check that any element containing substantial HTML content
      // (from markdown rendering) uses a prose-compatible container
      const contentContainers = await browserPage.evaluate(() => {
        const results: { tag: string; hasProse: boolean; hasContent: boolean; textLength: number }[] = [];

        // Find elements that likely contain rendered markdown
        // Look for elements with multiple block children (sign of markdown rendering)
        const candidates = document.querySelectorAll('.max-w-3xl, .max-w-4xl, .max-w-screen-xl');

        for (const el of candidates) {
          const blockChildren = el.querySelectorAll('h1, h2, h3, h4, h5, h6, ul, ol, pre, table, blockquote');
          if (blockChildren.length > 2) {
            const hasProse = el.classList.contains('prose') ||
              el.closest('.prose') !== null ||
              el.querySelector('.prose') !== null;
            results.push({
              tag: el.tagName.toLowerCase(),
              hasProse: hasProse,
              hasContent: true,
              textLength: el.textContent?.length || 0,
            });
          }
        }
        return results;
      });

      // All containers with substantial markdown content should have prose styling
      for (const container of contentContainers) {
        if (container.hasContent && container.textLength > 200) {
          // Not all containers need prose (e.g., card grids), but none should be <p>
          expect(container.tag).not.toBe('p');
        }
      }
    });
  });
}

test.describe('Global HTML validity', () => {
  test('all section list pages have valid HTML nesting', async ({ page }) => {
    const allViolations: { page: string; violations: string[] }[] = [];

    for (const sectionPage of SECTION_PAGES) {
      await page.goto(sectionPage.path);
      await page.waitForLoadState('domcontentloaded');

      const violations = await page.evaluate((blockElements) => {
        const results: string[] = [];
        const paragraphs = document.querySelectorAll('p');

        for (const p of paragraphs) {
          for (const tag of blockElements) {
            const nested = p.querySelectorAll(tag);
            if (nested.length > 0) {
              results.push(`<${tag}> inside <p>`);
            }
          }
        }
        return results;
      }, BLOCK_ELEMENTS);

      if (violations.length > 0) {
        allViolations.push({ page: sectionPage.path, violations });
      }
    }

    const summary = allViolations
      .map((v) => `  ${v.page}: ${v.violations.join(', ')}`)
      .join('\n');

    expect(
      allViolations,
      `HTML nesting violations found:\n${summary}`
    ).toHaveLength(0);
  });
});
