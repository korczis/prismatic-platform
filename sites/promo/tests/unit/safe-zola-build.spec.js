/**
 * Regression test for safe-zola-build.sh resolve_out_abs() helper.
 *
 * Bug fixed 2026-05-04 (#1596): three call sites used
 *   local out_abs="$PROMO_DIR/$OUTPUT_DIR"
 * Joining unconditionally broke when OUTPUT_DIR was absolute (deploy script
 * use case: /private/tmp/prismatic-promo-fresh) — bash collapsed the resulting
 * "$PROMO_DIR//private/..." double-slash to single, leaving the absolute path
 * tail interpreted as relative-under-PROMO_DIR. verify_output() then died with
 * a spurious "verification failed: ... does not exist" AFTER a successful
 * build (rc=0) and successful prismatic-promo deploy push.
 *
 * Fix: resolve_out_abs() helper handles both absolute and relative OUTPUT_DIR.
 * This test mirrors the helper's logic in JS (case-stmt over leading slash)
 * and verifies the script wiring (3 call sites, no legacy pattern).
 */

const fs = require('fs');
const path = require('path');

const SCRIPT_DIR = path.join(__dirname, '..', '..', 'scripts');
const SAFE_ZOLA = path.join(SCRIPT_DIR, 'safe-zola-build.sh');

// Mirror of the bash helper:
//   case "$OUTPUT_DIR" in
//       /*) echo "$OUTPUT_DIR" ;;
//       *)  echo "$PROMO_DIR/$OUTPUT_DIR" ;;
//   esac
function resolveOutAbs(outputDir, promoDir) {
  return outputDir.startsWith('/') ? outputDir : `${promoDir}/${outputDir}`;
}

describe('safe-zola-build.sh resolve_out_abs()', () => {
  if (!fs.existsSync(SAFE_ZOLA)) {
    test.skip('safe-zola-build.sh not found — skipping', () => {});
    return;
  }

  test('relative OUTPUT_DIR (default "public") joins under PROMO_DIR', () => {
    expect(resolveOutAbs('public', '/srv/promo')).toBe('/srv/promo/public');
  });

  test('relative OUTPUT_DIR with subpath joins under PROMO_DIR', () => {
    expect(resolveOutAbs('build/output', '/srv/promo')).toBe(
      '/srv/promo/build/output',
    );
  });

  test('absolute OUTPUT_DIR (deploy use case) is used as-is', () => {
    // The bug: joining produced "/srv/promo//private/tmp/prismatic-promo-fresh"
    // which bash collapses to "/srv/promo/private/tmp/prismatic-promo-fresh"
    // (relative under PROMO_DIR — does not exist → spurious FATAL).
    expect(
      resolveOutAbs('/private/tmp/prismatic-promo-fresh', '/srv/promo'),
    ).toBe('/private/tmp/prismatic-promo-fresh');
  });

  test('absolute OUTPUT_DIR with deep path is preserved', () => {
    expect(resolveOutAbs('/tmp/some/deep/output', '/srv/promo')).toBe(
      '/tmp/some/deep/output',
    );
  });

  test('safe-zola-build.sh wires resolve_out_abs() at 3 call sites', () => {
    const src = fs.readFileSync(SAFE_ZOLA, 'utf8');
    const matches = src.match(/"\$\(resolve_out_abs\)"/g) || [];
    // guard_recursion(), run_build(), verify_output()
    expect(matches.length).toBe(3);
  });

  test('legacy bug pattern is absent (regression guard)', () => {
    // The helper definition itself uses "$PROMO_DIR/$OUTPUT_DIR" in its
    // relative-path branch — that is correct. We only guard against the
    // legacy bare assignment that previously appeared at three call sites.
    const src = fs.readFileSync(SAFE_ZOLA, 'utf8');
    const legacy = src.match(/local out_abs="\$PROMO_DIR\/\$OUTPUT_DIR"/g) || [];
    expect(legacy.length).toBe(0);
  });

  // Allowlist guard regression tests (added 2026-05-04)
  // Bug: case stmt `"$PROMO_DIR"/*) ;; *) die ...` refused all absolute paths,
  // breaking the deploy chain (deploy-to-github-pages.sh defaults DEPLOY_DIR
  // to /private/tmp/prismatic-promo-fresh, which got rejected even though
  // resolve_out_abs() correctly resolved it).
  // Fix: allowlist /tmp/, /private/tmp/, /var/folders/ in addition to PROMO_DIR.
  test('allowlist accepts /private/tmp/* deploy paths (regression for deploy chain)', () => {
    const src = fs.readFileSync(SAFE_ZOLA, 'utf8');
    expect(src).toMatch(/\/private\/tmp\/\*/);
  });

  test('allowlist accepts /tmp/* and /var/folders/* (macOS scratch)', () => {
    const src = fs.readFileSync(SAFE_ZOLA, 'utf8');
    expect(src).toMatch(/\/tmp\/\*/);
    expect(src).toMatch(/\/var\/folders\/\*/);
  });

  test('empty/root OUTPUT_DIR is rejected (defense against unset envs)', () => {
    const src = fs.readFileSync(SAFE_ZOLA, 'utf8');
    expect(src).toMatch(/Refusing: resolved OUTPUT_DIR is empty or root/);
  });

  test('non-directory existing OUTPUT_DIR is rejected (no rm -rf on file)', () => {
    const src = fs.readFileSync(SAFE_ZOLA, 'utf8');
    expect(src).toMatch(/OUTPUT_DIR exists but is not a directory/);
  });

  test('path-traversal "../" in OUTPUT_DIR is rejected (bash glob bypass guard)', () => {
    // Without this, /tmp/../etc would match /tmp/* in the case stmt and rm -rf /etc.
    const src = fs.readFileSync(SAFE_ZOLA, 'utf8');
    expect(src).toMatch(/contains path traversal/);
    expect(src).toMatch(/\*"\/\.\.\/"\*/);
  });
});
