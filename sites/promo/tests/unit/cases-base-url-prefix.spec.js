/**
 * Regression test for: bare /cases/... hrefs 404 on /prismatic-promo/ deploy.
 *
 * The bug: Alpine-rendered hrefs in templates/cases/list.html and the
 * promo-bridge.js back-pill produced absolute paths like '/cases/foo/bar'.
 * Under a project-prefix deploy (https://host/prismatic-promo/), browsers
 * resolve '/cases/...' to https://host/cases/... — 404 because the project
 * prefix is stripped.
 *
 * Fix surface (must NOT regress):
 *   1. templates/cases/list.html injects window.__PROMO_BASE_URL
 *   2. Alpine factory has caseUrl()/absCaseUrl()/baseUrl() helpers
 *   3. All href call sites use the helpers (no bare '/cases/' string concat)
 *   4. promo-bridge.js listingHref() preserves pathname before /cases/
 */

const fs = require('fs');
const path = require('path');

const REPO = path.resolve(__dirname, '../../../..');
const LIST_HTML  = path.join(REPO, 'sites/promo/templates/cases/list.html');
const BRIDGE_JS  = path.join(REPO, 'cases/_shared/promo-bridge.js');
const PROMO_MIRROR_BRIDGE = path.join(REPO, 'sites/promo/static/cases/_shared/promo-bridge.js');
const INDEX_HTML = path.join(REPO, 'sites/promo/templates/index.html');

describe('cases listing — base URL prefix regression guard', () => {
  let listSrc;

  beforeAll(() => {
    listSrc = fs.readFileSync(LIST_HTML, 'utf8');
  });

  test('window.__PROMO_BASE_URL is injected', () => {
    expect(listSrc).toMatch(/window\.__PROMO_BASE_URL\s*=\s*"\{\{\s*config\.base_url/);
  });

  test('Alpine factory exposes baseUrl/caseUrl/absCaseUrl helpers', () => {
    expect(listSrc).toMatch(/baseUrl\(\)\s*\{/);
    expect(listSrc).toMatch(/caseUrl\(c,\s*file\)\s*\{/);
    expect(listSrc).toMatch(/absCaseUrl\(c,\s*file\)\s*\{/);
  });

  test('no Alpine bare /cases/ string concatenation in href bindings', () => {
    // Forbidden patterns that would 404 on project-prefix deploys
    const forbidden = [
      /:href="'\/cases\/'\s*\+\s*c\.slug/,                    // grid card
      /window\.open\s*\(\s*'\/cases\/'\s*\+\s*c\.slug/,        // table row
      /location\.origin\s*\+\s*'\/cases\/'\s*\+\s*c\.slug/,    // copy link
    ];
    for (const pat of forbidden) {
      expect(listSrc).not.toMatch(pat);
    }
  });

  test('all card/table/copy hrefs use caseUrl()/absCaseUrl() helpers', () => {
    // At least 4 occurrences of the helpers across the 4 call sites
    const helperUses = (listSrc.match(/(caseUrl|absCaseUrl)\(c[,)]/g) || []).length;
    expect(helperUses).toBeGreaterThanOrEqual(4);
  });
});

describe('promo-bridge.js — back-pill listing href prefix-aware', () => {
  test.each([
    ['source',       BRIDGE_JS],
    ['promo mirror', PROMO_MIRROR_BRIDGE],
  ])('%s: listingHref preserves pathname before /cases/', (_label, fp) => {
    const src = fs.readFileSync(fp, 'utf8');
    // Must NOT use the bare-return pattern that 404s on project-prefix deploys
    expect(src).not.toMatch(/location\.pathname\.includes\('\/cases\/'\)\s*\)\s*return\s*'\/cases\/';/);
    // Must extract the pathname-before-/cases/ to preserve deploy prefix
    expect(src).toMatch(/p\.indexOf\('\/cases\/'\)/);
    expect(src).toMatch(/p\.substring\(0,\s*idx\)\s*\+\s*'\/cases\/'/);
  });
});

describe('homepage Featured Cases — Tera href uses base_url', () => {
  test('no bare href="/cases/ in homepage template', () => {
    const src = fs.readFileSync(INDEX_HTML, 'utf8');
    // Featured Cases card hrefs MUST include {{ config.base_url | safe }} prefix
    expect(src).not.toMatch(/href="\/cases\/\{\{\s*slug/);
    // Verify positive: at least one href uses base_url + /cases/
    expect(src).toMatch(/href="\{\{\s*config\.base_url\s*\|\s*safe\s*\}\}\/cases\//);
  });
});
