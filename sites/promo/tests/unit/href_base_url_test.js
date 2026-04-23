/**
 * Regression test for "fix(promo): absolute-ize bare root-relative hrefs".
 *
 * The promo site deploys under a GitHub Pages subpath
 * (https://prismatic-reality-com.github.io/prismatic-promo/), so any
 * template emitting a bare href="/blog/" produces a 404 in production.
 *
 * Templates must use one of:
 *   - {{ config.base_url | safe }}/<path>
 *   - {{ get_url(path='<path>') | safe }}
 *   - relative links inside prose content (./ or ../)
 *
 * This test scans the template directory for bare root-relative hrefs
 * that aren't wrapped in a Zola helper, and fails if any are found —
 * so a future refactor reintroducing bare hrefs breaks CI.
 */
const fs = require('fs');
const path = require('path');

const TEMPLATES_DIR = path.join(__dirname, '..', '..', 'templates');

// Templates that intentionally carry bare hrefs (e.g. external docs
// fragments that never ship as rendered HTML). Empty whitelist for now.
const WHITELIST = new Set([]);

function collectTemplates(dir) {
  let out = [];
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      out = out.concat(collectTemplates(p));
    } else if (entry.isFile() && entry.name.endsWith('.html')) {
      out.push(p);
    }
  }
  return out;
}

function findBareHrefs(source) {
  // Match href="/x..." or src="/x..." where x is a letter (kebab slugs,
  // section names, file paths) — NOT starting with a `{` (template tag)
  // NOT a hash fragment, NOT a template-emitted URL.
  const pattern = /(href|src)=["']\/[a-zA-Z][^"'{}]*["']/g;
  return source.match(pattern) || [];
}

describe('no bare root-relative href in promo templates', () => {
  const files = collectTemplates(TEMPLATES_DIR);
  expect(files.length).toBeGreaterThan(0);

  files.forEach((file) => {
    const relative = path.relative(TEMPLATES_DIR, file);
    if (WHITELIST.has(relative)) return;

    test(`${relative} has no bare root-relative hrefs`, () => {
      const source = fs.readFileSync(file, 'utf8');
      const bare = findBareHrefs(source);
      if (bare.length > 0) {
        const msg = `Found bare root-relative links in ${relative}:\n  ` +
          bare.join('\n  ') +
          '\n\nWrap each in {{ config.base_url | safe }}/path or {{ get_url(path=\'...\') | safe }}';
        throw new Error(msg);
      }
    });
  });
});
