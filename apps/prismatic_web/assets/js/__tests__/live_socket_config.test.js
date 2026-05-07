/**
 * Regression spec: LiveSocket WebSocket-only configuration.
 *
 * Asserts that app.js does NOT silently downgrade to long-polling on
 * WebSocket failure (long-polling masks proxy/CSP/port misconfig).
 *
 * Source-level grep beats integration mocking: cheaper, no DOM/jsdom
 * lifecycle, and survives bundler refactors. If app.js is ever re-bundled
 * into multiple files, point READ_PATHS at all files that compose the
 * LiveSocket constructor.
 */

const fs = require('fs');
const path = require('path');

const APP_JS = path.resolve(__dirname, '../../js/app.js');

describe('LiveSocket configuration (regression)', () => {
  let source;

  beforeAll(() => {
    source = fs.readFileSync(APP_JS, 'utf8');
  });

  test('does NOT use longPollFallbackMs (WebSocket-only)', () => {
    expect(source).not.toMatch(/longPollFallbackMs/);
  });

  test('does NOT use longPollFallback option', () => {
    expect(source).not.toMatch(/longPollFallback\s*:/);
  });

  test('CSRF token read is null-guarded', () => {
    // Forbid the unsafe `querySelector(...).getAttribute(...)` chain.
    // Match any whitespace between segments so reformatting can't bypass.
    expect(source).not.toMatch(
      /document\.querySelector\(\s*"meta\[name='csrf-token'\]"\s*\)\s*\.getAttribute/
    );
    // Require a guard pattern: either `&& csrfMeta.getAttribute` or
    // `csrfMeta?.getAttribute(...)`.
    expect(source).toMatch(/csrfMeta\s*(&&|\?\.)/);
  });

  test('exposes diagnostic flag on window', () => {
    expect(source).toMatch(/window\.__PRISMATIC_LIVE_SOCKET__\s*=/);
    expect(source).toMatch(/transport:\s*['"]websocket-only['"]/);
  });

  test('disableDebug() runs before connect()', () => {
    const disableIdx = source.indexOf('liveSocket.disableDebug()');
    const connectIdx = source.indexOf('liveSocket.connect()');
    expect(disableIdx).toBeGreaterThan(-1);
    expect(connectIdx).toBeGreaterThan(-1);
    expect(disableIdx).toBeLessThan(connectIdx);
  });
});
