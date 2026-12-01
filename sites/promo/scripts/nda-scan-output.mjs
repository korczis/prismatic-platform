#!/usr/bin/env node
// NDA gate over a built promo site: refuses a build that ships a case dashboard or a name from
// the owner's NDA denylist. The denylist lives outside the repository (never committed), in
// NDA_DENYLIST (one name per line) or in the files below; sites/promo/.deny-terms stays the
// repository's own list of regexes and is checked separately by safe-zola-build.sh.
//
// A name matches whatever joins its words (space, hyphen in a slug, underscore, dot) and
// matches with or without diacritics, because the 2026-11 leak shipped names as URL slugs that
// a space-only grep never saw.
//
// Usage: node nda-scan-output.mjs <build-dir> [--require]
//   --require  fail (exit 3) when no denylist is available; set for every publishing build.
// Exit: 0 clean (or no denylist without --require), 8 hits, 3 no denylist, 2 usage.
// Output names files and line numbers only, never the matched name.

import { existsSync, readdirSync, readFileSync, statSync } from 'node:fs';
import { homedir } from 'node:os';
import { join, relative } from 'node:path';

const TEXT = /\.(html?|xml|json|js|mjs|txt|md|css|svg|ya?ml|csv)$/i;

export function denylistFiles(env = process.env) {
  if (env.PROMO_NDA_DENYLIST_FILES) return env.PROMO_NDA_DENYLIST_FILES.split(':').filter(Boolean);
  return [
    join(homedir(), '.config/korczis-hub/nda-denylist.txt'),
    join(homedir(), '.config/prismatic-site/nda-denylist.txt'),
  ];
}

const lines = (text) => text.split('\n').map((l) => l.trim()).filter((l) => l && !l.startsWith('#'));

export function loadNames(env = process.env) {
  const names = new Set();
  if (env.NDA_DENYLIST) lines(env.NDA_DENYLIST).forEach((n) => names.add(n));
  else for (const f of denylistFiles(env)) if (existsSync(f)) lines(readFileSync(f, 'utf8')).forEach((n) => names.add(n));
  return [...names].filter((n) => n.length >= 2);
}

const strip = (text) => text.normalize('NFD').replace(/\p{M}/gu, '');
const escapeRe = (s) => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');

export function compile(names) {
  const alternation = names
    .map((n) => escapeRe(strip(n)).replace(/ +/g, '[\\s_.-]+'))
    .sort((a, b) => b.length - a.length)
    .join('|');
  const re = new RegExp(`(?<![\\p{L}\\p{N}])(?:${alternation})(?![\\p{L}\\p{N}])`, 'iu');
  return (text) => re.test(strip(text));
}

function* walk(dir) {
  for (const entry of readdirSync(dir, { withFileTypes: true })) {
    const path = join(dir, entry.name);
    if (entry.isDirectory()) { if (entry.name !== '.git') yield* walk(path); }
    else if (entry.isFile()) yield path;
  }
}

export function scan(root, test) {
  const findings = [];
  const cases = join(root, 'cases');
  if (existsSync(cases) && statSync(cases).isDirectory()) {
    for (const entry of readdirSync(cases, { withFileTypes: true })) {
      if (entry.isDirectory()) findings.push({ file: `cases/${entry.name}/`, line: 0, why: 'case dashboard' });
    }
  }
  for (const file of walk(root)) {
    const rel = relative(root, file);
    if (test(rel)) findings.push({ file: rel, line: 0, why: 'name in path' });
    if (!TEXT.test(file)) continue;
    readFileSync(file, 'utf8').split('\n').forEach((text, i) => {
      if (test(text)) findings.push({ file: rel, line: i + 1, why: 'name in text' });
    });
  }
  return findings;
}

export function main(argv = process.argv.slice(2), env = process.env, out = console) {
  const dir = argv.find((a) => !a.startsWith('--'));
  if (!dir || !existsSync(dir)) {
    out.error('usage: nda-scan-output.mjs <build-dir> [--require]');
    return 2;
  }
  const names = loadNames(env);
  if (!names.length) {
    if (argv.includes('--require')) {
      out.error('nda: no denylist (NDA_DENYLIST or ~/.config/*/nda-denylist.txt); refusing to publish');
      return 3;
    }
    out.error('nda: no denylist available, NDA scan skipped (local build only)');
    return 0;
  }
  const findings = scan(dir, compile(names));
  if (!findings.length) {
    out.error(`nda: ${dir} clean against ${names.length} denylisted name(s)`);
    return 0;
  }
  const files = new Set(findings.map((f) => f.file));
  for (const f of findings.slice(0, 40)) out.error(`  ${f.file}${f.line ? `:${f.line}` : ''}  ${f.why}`);
  if (findings.length > 40) out.error(`  ...and ${findings.length - 40} more`);
  out.error(`nda: ${findings.length} finding(s) in ${files.size} file(s); refusing to publish`);
  return 8;
}

if (import.meta.url === `file://${process.argv[1]}`) process.exit(main());
