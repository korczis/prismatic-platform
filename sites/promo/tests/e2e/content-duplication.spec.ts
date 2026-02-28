import { test, expect } from '@playwright/test';

/**
 * Content Duplication Prevention Tests
 *
 * Prevents Bug #2: Duplicate rendering of section.content in templates.
 *
 * When a template renders {{ section.content | safe }} more than once,
 * the entire markdown content block appears duplicated on the page.
 * This test validates that substantial text content appears exactly once.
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

for (const sectionPage of SECTION_PAGES) {
  test.describe(`${sectionPage.label} content duplication (${sectionPage.path})`, () => {

    test('section.content appears at most once', async ({ page }) => {
      await page.goto(sectionPage.path);
      await page.waitForLoadState('domcontentloaded');

      const duplicates = await page.evaluate(() => {
        const results: string[] = [];

        // Collect all substantial text nodes (100+ chars) outside <script>, <style>,
        // and Alpine.js template elements. Alpine x-for templates create card AND table
        // views of the same data, so duplicate text inside [x-data] regions is expected.
        const textBlocks: string[] = [];
        const walker = document.createTreeWalker(
          document.body,
          NodeFilter.SHOW_TEXT,
          {
            acceptNode(node) {
              const parent = node.parentElement;
              if (!parent) return NodeFilter.FILTER_REJECT;
              const tag = parent.tagName.toLowerCase();
              if (tag === 'script' || tag === 'style' || tag === 'noscript' || tag === 'template') {
                return NodeFilter.FILTER_REJECT;
              }
              // Skip text inside Alpine.js x-data components (card/table dual views)
              if (parent.closest('[x-data]')) {
                return NodeFilter.FILTER_REJECT;
              }
              // Only substantial text
              const text = (node.textContent || '').trim();
              if (text.length > 80) {
                return NodeFilter.FILTER_ACCEPT;
              }
              return NodeFilter.FILTER_SKIP;
            },
          }
        );

        while (walker.nextNode()) {
          const text = (walker.currentNode.textContent || '').trim();
          // Normalize whitespace for comparison
          const normalized = text.replace(/\s+/g, ' ');
          textBlocks.push(normalized);
        }

        // Check for duplicates
        const seen = new Map<string, number>();
        for (const block of textBlocks) {
          const count = seen.get(block) || 0;
          seen.set(block, count + 1);
        }

        for (const [block, count] of seen.entries()) {
          if (count > 1) {
            results.push(
              `Text appears ${count} times: "${block.substring(0, 100)}..."`
            );
          }
        }

        return results;
      });

      expect(
        duplicates,
        `Found duplicated content blocks:\n${duplicates.join('\n')}`
      ).toHaveLength(0);
    });

    test('hero section content is not repeated in page body', async ({ page }) => {
      await page.goto(sectionPage.path);
      await page.waitForLoadState('domcontentloaded');

      const duplication = await page.evaluate(() => {
        // Find the hero section (first <section> with gradient background)
        const sections = document.querySelectorAll('section');
        if (sections.length < 2) return null;

        const heroSection = sections[0];
        const bodySection = sections[1];

        // Get text content from hero (excluding navigation)
        const heroText = heroSection.textContent?.trim().replace(/\s+/g, ' ') || '';
        const bodyText = bodySection.textContent?.trim().replace(/\s+/g, ' ') || '';

        if (heroText.length < 100) return null;

        // Check if hero content is substantially duplicated in body
        // Extract meaningful phrases (20+ chars) from hero
        const heroPhrases = heroText.match(/.{20,60}/g) || [];
        let matchCount = 0;
        for (const phrase of heroPhrases.slice(0, 10)) {
          if (bodyText.includes(phrase)) {
            matchCount++;
          }
        }

        // If more than 50% of hero phrases appear in body, it is duplicated
        const ratio = heroPhrases.length > 0 ? matchCount / Math.min(heroPhrases.length, 10) : 0;
        if (ratio > 0.5) {
          return {
            heroLength: heroText.length,
            matchRatio: ratio,
            sample: heroText.substring(0, 100),
          };
        }

        return null;
      });

      expect(
        duplication,
        duplication
          ? `Hero content duplicated in body (${Math.round(duplication.matchRatio * 100)}% match): "${duplication.sample}..."`
          : ''
      ).toBeNull();
    });
  });
}

test.describe('Cross-page content consistency', () => {
  test('no page renders the same prose block more than once', async ({ page }) => {
    const issues: string[] = [];

    for (const sectionPage of SECTION_PAGES) {
      await page.goto(sectionPage.path);
      await page.waitForLoadState('domcontentloaded');

      const proseBlocks = await page.evaluate(() => {
        const blocks: string[] = [];
        const proseElements = document.querySelectorAll('.prose, [class*="prose"]');
        for (const el of proseElements) {
          const text = el.textContent?.trim().replace(/\s+/g, ' ') || '';
          if (text.length > 50) {
            blocks.push(text);
          }
        }
        return blocks;
      });

      // Check for duplicate prose blocks on the same page
      const seen = new Set<string>();
      for (const block of proseBlocks) {
        // Use first 200 chars as fingerprint
        const fingerprint = block.substring(0, 200);
        if (seen.has(fingerprint)) {
          issues.push(`${sectionPage.path}: Duplicate prose block: "${fingerprint.substring(0, 80)}..."`);
        }
        seen.add(fingerprint);
      }
    }

    expect(issues, `Duplicate prose blocks found:\n${issues.join('\n')}`).toHaveLength(0);
  });
});
