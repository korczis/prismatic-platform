// node --test sites/promo/tests/unit/nda_scan_output_test.js
// Regression test for #2231: the promo build shipped case dashboards and investigated names.
'use strict';
const assert = require('node:assert/strict');
const { execFileSync, spawnSync } = require('node:child_process');
const { mkdirSync, mkdtempSync, writeFileSync } = require('node:fs');
const { homedir, tmpdir } = require('node:os');
const { dirname, join } = require('node:path');
const { before, test } = require('node:test');

let compile, denylistFiles, loadNames, main, scan;
before(async () => {
  ({ compile, denylistFiles, loadNames, main, scan } = await import('../../scripts/nda-scan-output.mjs'));
});

const SCRIPT = join(__dirname, '../../scripts/nda-scan-output.mjs');
const ENV = { NDA_DENYLIST: 'Jan Novák\nAcme\n# a comment\nx' };

function site(files) {
  const root = mkdtempSync(join(tmpdir(), 'nda-scan-'));
  for (const [path, body] of Object.entries(files)) {
    mkdirSync(dirname(join(root, path)), { recursive: true });
    writeFileSync(join(root, path), body);
  }
  return root;
}

const quiet = { error: () => {} };

test('names load from NDA_DENYLIST, comments and one-letter entries dropped', () => {
  assert.deepEqual(loadNames(ENV), ['Jan Novák', 'Acme']);
});

test('the default denylists are the owner files outside every repository', () => {
  const files = denylistFiles({});
  assert.equal(files.length, 2);
  for (const f of files) assert.ok(f.startsWith(homedir()) && f.endsWith('nda-denylist.txt'), f);
});

test('names load from the denylist files when the variable is absent', () => {
  const dir = site({ 'a.txt': 'Jan Novák\n', 'b.txt': 'Acme\n' });
  const env = { PROMO_NDA_DENYLIST_FILES: `${join(dir, 'a.txt')}:${join(dir, 'missing.txt')}:${join(dir, 'b.txt')}` };
  assert.deepEqual(loadNames(env), ['Jan Novák', 'Acme']);
});

test('a name matches across separators and diacritics, whole words only', () => {
  const t = compile(['Jan Novák', 'Acme']);
  for (const hit of ['Jan Novák', 'jan-novak', 'JAN_NOVAK', 'jan.novak', 'see ACME today']) assert.ok(t(hit), hit);
  for (const miss of ['Jana Nováková', 'Acmes', 'janovak']) assert.ok(!t(miss), miss);
});

test('scan reports case dashboards, names in paths and names in text, never in .git', () => {
  const root = site({
    'index.html': '<p>clean</p>\n<p>by Jan Novák</p>',
    'cases/2026-01-01-x/index.html': 'x',
    'blog/jan-novak/index.html': 'clean',
    'img/acme.png': 'Acme',
    '.git/config': 'Acme',
  });
  const found = scan(root, compile(['Jan Novák', 'Acme'])).map((f) => `${f.file}:${f.line}:${f.why}`).sort();
  assert.deepEqual(found, [
    'blog/jan-novak/index.html:0:name in path',
    'cases/2026-01-01-x/:0:case dashboard',
    'img/acme.png:0:name in path',
    'index.html:2:name in text',
  ]);
});

test('main: clean build passes, a named build is refused with exit 8', () => {
  assert.equal(main([site({ 'index.html': 'clean' })], ENV, quiet), 0);
  assert.equal(main([site({ 'index.html': 'Jan Novák' })], ENV, quiet), 8);
});

test('main: lists at most 40 findings and counts the rest', () => {
  const lines = [];
  const body = Array.from({ length: 45 }, () => 'Acme').join('\n');
  assert.equal(main([site({ 'a.html': body })], ENV, { error: (l) => lines.push(l) }), 8);
  assert.ok(lines.some((l) => l.includes('...and 5 more')));
});

test('main: without a denylist a publishing build fails closed, a local one is skipped', () => {
  const empty = { PROMO_NDA_DENYLIST_FILES: '/nonexistent' };
  const root = site({ 'index.html': 'Jan Novák' });
  assert.equal(main([root, '--require'], empty, quiet), 3);
  assert.equal(main([root], empty, quiet), 0);
});

test('main: a missing directory is a usage error', () => {
  assert.equal(main([], ENV, quiet), 2);
  assert.equal(main(['/nonexistent/build'], ENV, quiet), 2);
});

test('the script as a command: exit codes and no name in its output', () => {
  const env = { ...process.env, ...ENV };
  const clean = spawnSync(process.execPath, [SCRIPT, site({ 'i.html': 'ok' }), '--require'], { env });
  assert.equal(clean.status, 0);
  const dirty = spawnSync(process.execPath, [SCRIPT, site({ 'i.html': 'ok\njan-novak' }), '--require'], { env });
  assert.equal(dirty.status, 8);
  const out = dirty.stderr.toString();
  assert.match(out, /i\.html:2/);
  assert.doesNotMatch(out, /nov/i);
  assert.ok(execFileSync('bash', ['-n', join(dirname(SCRIPT), 'safe-zola-build.sh')]) !== null);
});
