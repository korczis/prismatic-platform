/**
 * Regression tests for the JS file syntax + browser-compatibility fixes
 * shipped in "fix(promo): silence browser console errors on live site".
 *
 * Guards against these regressions:
 *   1. Orphaned object-literal fragments that break file parsing
 *      (the original bug: prismatic-chart-manager.js line 56 had
 *      `apiBaseUrl: this.apiBaseUrl, ..., });` with no opening call).
 *   2. Re-introducing hardcoded `ws://` in a file that's served over HTTPS.
 *   3. Direct `window.PrismaticMCP.request(` calls without a presence guard.
 */
const fs = require('fs');
const path = require('path');
const vm = require('vm');

const JS_DIR = path.join(__dirname, '..', '..', 'static', 'js');

const FILES_TO_CHECK = [
  'prismatic-chart-manager.js',
  'chart-data-manager.js',
  'three-scene-manager.js',
  'reading-progress.js',
  'copy-url.js',
  'p5-creative-manager.js',
  'mermaid-init.js',
  'code-copy.js',
  'cross-link-navigator.js',
];

describe('promo JS file syntax', () => {
  FILES_TO_CHECK.forEach((filename) => {
    test(`${filename} parses without SyntaxError`, () => {
      const filePath = path.join(JS_DIR, filename);
      if (!fs.existsSync(filePath)) {
        // File may have been intentionally removed; skip.
        return;
      }
      const source = fs.readFileSync(filePath, 'utf8');
      // new vm.Script() compiles the source — throws SyntaxError on bad
      // JS without actually running any code. Cheaper than node --check
      // and runs inside jest.
      expect(() => new vm.Script(source, { filename })).not.toThrow();
    });
  });
});

describe('prismatic-chart-manager.js — protocol-aware WebSocket URL', () => {
  const filePath = path.join(JS_DIR, 'prismatic-chart-manager.js');
  const source = fs.readFileSync(filePath, 'utf8');

  test('does not hardcode ws:// (must derive from window.location.protocol)', () => {
    // The fix replaces `'ws://' + window.location.host` with a scheme
    // computed from window.location.protocol.
    const bareWsMatches = source.match(/['"]ws:\/\/['"]/g) || [];
    // Allow ws:// inside a ternary / protocol check, but not a bare
    // prefix on the websocketUrl line.
    const badPattern = /this\.websocketUrl\s*=\s*options\.websocketUrl\s*\|\|\s*['"]ws:\/\//;
    expect(source).not.toMatch(badPattern);
  });

  test('branches on window.location.protocol === "https:"', () => {
    expect(source).toMatch(/window\.location\.protocol\s*===\s*['"]https:['"]/);
  });
});

describe('chart-data-manager.js — MCP presence guard', () => {
  const filePath = path.join(JS_DIR, 'chart-data-manager.js');
  const source = fs.readFileSync(filePath, 'utf8');

  test('short-circuits when window.PrismaticMCP is absent', () => {
    // The fix adds an explicit `if (!window.PrismaticMCP || typeof ...)`
    // before the try block.
    expect(source).toMatch(/if\s*\(\s*!window\.PrismaticMCP/);
  });
});
