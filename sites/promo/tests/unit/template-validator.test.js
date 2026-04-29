/**
 * Regression test for the template-regression validator's Alpine 3.x
 * recognition (fix(promo): validator recognizes Alpine.data 3.x form).
 *
 * Bug:
 *   The Bug #3 detector in scripts/test-template-regression.sh only
 *   accepted legacy `function name() { return {...} }` declarations.
 *   Templates using Alpine.data('name', () => ({...})) — the canonical
 *   Alpine 3.x form — were falsely flagged as "function not defined".
 *   index.html, about/page.html, and kompendium/page.html each emitted
 *   FAILs on functions that resolved correctly at runtime.
 *
 * Guards against:
 *   1. Validator regressing to legacy-only detection (re-introduces 7 FAILs).
 *   2. Drop of Bug #3 PASS line (e.g. someone removes the test function).
 *   3. Script exiting non-zero when all tests should pass on current main.
 */
const { execFileSync } = require('child_process');
const path = require('path');

const SITE_ROOT = path.join(__dirname, '..', '..');
const SCRIPT = path.join(SITE_ROOT, 'scripts', 'test-template-regression.sh');

describe('template regression validator', () => {
  let output;
  let exitCode;

  beforeAll(() => {
    try {
      output = execFileSync(SCRIPT, [], {
        cwd: SITE_ROOT,
        encoding: 'utf8',
        env: { ...process.env, NO_COLOR: '1' },
      });
      exitCode = 0;
    } catch (e) {
      output = `${e.stdout || ''}\n${e.stderr || ''}`;
      exitCode = e.status ?? 1;
    }
  });

  test('exits 0 (all checks pass)', () => {
    expect(exitCode).toBe(0);
  });

  test('Bug #3 (Alpine x-data) reports PASS', () => {
    expect(output).toMatch(
      /All Alpine\.js x-data functions are properly defined/
    );
  });

  test('does not flag known Alpine.data 3.x components as missing', () => {
    const knownArrowComponents = [
      'readingProgress',
      'authorPageInteractivity',
      'riskGauge',
      'counterAnimation',
      'riskRadar',
    ];
    for (const name of knownArrowComponents) {
      expect(output).not.toMatch(
        new RegExp(`x-data references "${name}\\(\\)" but function not defined`)
      );
    }
  });
});
