/**
 * Regression guard: every chart_inline shortcode in content/ must have a
 * matching JSON file in static/data/charts/. Without this, Zola build fails
 * mid-render with "load_data file doesn't exist", silently kills the entire
 * deploy pipeline.
 *
 * Background (2026-05-05): Two chart data files were missing from source
 * tree but referenced by content. They were preserved in public-deploy/
 * (a deploy artifact) so deploys appeared to work for cached output, but
 * any fresh build would fail at the missing-file step.
 *
 * This test parses content/ for chart_inline(slug=...) calls and asserts
 * a corresponding JSON file exists in static/data/charts/.
 */
const fs = require('fs');
const path = require('path');

const PROMO_ROOT = path.resolve(__dirname, '../..');
const CONTENT_DIR = path.join(PROMO_ROOT, 'content');
const CHARTS_DIR = path.join(PROMO_ROOT, 'static/data/charts');

function walkContent(dir, results = []) {
  if (!fs.existsSync(dir)) return results;
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) walkContent(full, results);
    else if (entry.name.endsWith('.md')) results.push(full);
  }
  return results;
}

function extractChartSlugs(mdContent) {
  const slugs = [];
  const re = /chart_inline\s*\(\s*[\s\S]*?slug\s*=\s*"([a-z0-9-]+)"/g;
  let m;
  while ((m = re.exec(mdContent)) !== null) slugs.push(m[1]);
  return slugs;
}

describe('chart_inline source-of-truth', () => {
  const allMd = walkContent(CONTENT_DIR);
  const referenced = new Map();
  for (const file of allMd) {
    const slugs = extractChartSlugs(fs.readFileSync(file, 'utf8'));
    for (const s of slugs) {
      if (!referenced.has(s)) referenced.set(s, []);
      referenced.get(s).push(path.relative(PROMO_ROOT, file));
    }
  }

  test('every referenced chart slug has corresponding JSON in static/data/charts/', () => {
    const missing = [];
    for (const [slug, refs] of referenced) {
      const jsonPath = path.join(CHARTS_DIR, slug + '.json');
      if (!fs.existsSync(jsonPath)) {
        missing.push('  - "' + slug + '" (referenced by: ' + refs.join(', ') + ')');
      }
    }
    expect(
      missing,
      'Chart data files missing — Zola build will fail. Missing slugs:\n' + missing.join('\n')
    ).toEqual([]);
  });

  test('discovered at least one chart_inline reference (sentinel)', () => {
    expect(referenced.size).toBeGreaterThan(0);
  });
});
