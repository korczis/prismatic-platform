'use strict';

/**
 * Copies tracked static images into the served (gitignored) priv/static tree.
 *
 * esbuild writes only priv/static/assets and externalises /images/*, so without this
 * step a clean release build serves no file under /images/og/ (#2147). A missing or
 * empty source throws instead of returning an empty list, so a `node build.js` run
 * fails rather than shipping pages that name an image the release does not contain.
 * Only builds that go through build.js call this; the Mix asset aliases do not.
 */

const fs = require('fs');
const path = require('path');

class StaticCopyError extends Error {
  constructor(code, message) {
    super(message);
    this.name = 'StaticCopyError';
    this.code = code;
  }
}

// Dotfiles (.gitkeep, .DS_Store) and symlinks are neither content nor shipped. The
// listing and the cpSync filter both use this, so what is verified is what is copied.
function isShippable(fullPath) {
  if (path.basename(fullPath).startsWith('.')) {
    return false;
  }
  const stat = fs.lstatSync(fullPath);
  return stat.isFile() || stat.isDirectory();
}

function listFiles(dir) {
  return fs
    .readdirSync(dir, { withFileTypes: true })
    .map((entry) => path.join(dir, entry.name))
    .filter(isShippable)
    .flatMap((fullPath) =>
      fs.statSync(fullPath).isDirectory() ? listFiles(fullPath) : [fullPath]
    );
}

function isSameOrInside(child, parent) {
  const relative = path.relative(path.resolve(parent), path.resolve(child));
  if (relative === '') {
    return true;
  }
  const escapes = relative === '..' || relative.startsWith(`..${path.sep}`);
  return !escapes && !path.isAbsolute(relative);
}

// destDir is deleted before the copy, so it must not overlap srcDir either way.
function overlaps(a, b) {
  return isSameOrInside(a, b) || isSameOrInside(b, a);
}

/**
 * Recursively copies every shippable file under srcDir into destDir.
 *
 * destDir is generated output and is DELETED first, so an image deleted or renamed in
 * srcDir is not served from an earlier build. A destDir that overlaps srcDir (equal,
 * containing it, or inside it) is refused before anything is deleted.
 *
 * @param {string} srcDir - tracked source directory, e.g. assets/static/images/og
 * @param {string} destDir - served directory, e.g. priv/static/images/og
 * @returns {string[]} absolute destination paths of the copied files
 * @throws {StaticCopyError} STATIC_SOURCE_MISSING, STATIC_SOURCE_EMPTY,
 *   STATIC_DEST_INVALID or STATIC_COPY_INCOMPLETE
 */
function copyStaticImages(srcDir, destDir) {
  if (!fs.existsSync(srcDir) || !fs.statSync(srcDir).isDirectory()) {
    throw new StaticCopyError(
      'STATIC_SOURCE_MISSING',
      `Static image source directory is missing: ${srcDir}`
    );
  }

  const sources = listFiles(srcDir);
  if (sources.length === 0) {
    throw new StaticCopyError(
      'STATIC_SOURCE_EMPTY',
      `Static image source directory is empty: ${srcDir}`
    );
  }

  if (overlaps(srcDir, destDir)) {
    throw new StaticCopyError(
      'STATIC_DEST_INVALID',
      `Static image destination ${destDir} overlaps the source ${srcDir}`
    );
  }

  fs.rmSync(destDir, { recursive: true, force: true });
  fs.mkdirSync(destDir, { recursive: true });
  fs.cpSync(srcDir, destDir, {
    recursive: true,
    // cpSync hands the filter the root exactly as srcDir was given, then joined children.
    filter: (source) => source === srcDir || isShippable(source),
  });

  const copied = sources.map((source) => path.join(destDir, path.relative(srcDir, source)));
  const missing = copied.filter((file) => !fs.existsSync(file));
  if (missing.length > 0) {
    throw new StaticCopyError(
      'STATIC_COPY_INCOMPLETE',
      `Static image copy left ${missing.length} file(s) missing: ${missing.join(', ')}`
    );
  }

  return copied;
}

// The tracked Open Graph images and the served location Plug.Static reads them from.
const OG_IMAGES_SRC = path.join(__dirname, 'static', 'images', 'og');
const OG_IMAGES_DEST = path.join(__dirname, '..', 'priv', 'static', 'images', 'og');

module.exports = { copyStaticImages, StaticCopyError, OG_IMAGES_SRC, OG_IMAGES_DEST };
