/**
 * Regression tests for copy_static.js (#2147).
 *
 * build.js writes into the gitignored priv/static; nothing else copies the tracked
 * Open Graph images from assets/static/images/og there, so /images/og/*.png returned
 * 404 in a clean release build. copyStaticImages must land every file under the
 * destination and must throw, never return an empty list, when there is nothing to copy.
 */

const fs = require('fs');
const os = require('os');
const path = require('path');

const {
  copyStaticImages,
  StaticCopyError,
  OG_IMAGES_SRC,
  OG_IMAGES_DEST,
} = require('../../copy_static');

const ASSETS_DIR = path.resolve(__dirname, '..', '..');

describe('copyStaticImages', () => {
  let tmpRoot;

  beforeEach(() => {
    tmpRoot = fs.mkdtempSync(path.join(os.tmpdir(), 'copy-static-'));
  });

  afterEach(() => {
    fs.rmSync(tmpRoot, { recursive: true, force: true });
  });

  function seedSource() {
    const src = path.join(tmpRoot, 'static', 'images', 'og');
    fs.mkdirSync(path.join(src, 'nested'), { recursive: true });
    fs.writeFileSync(path.join(src, 'card.png'), Buffer.from([0x89, 0x50, 0x4e, 0x47]));
    fs.writeFileSync(path.join(src, 'card.svg'), '<svg xmlns="http://www.w3.org/2000/svg"/>');
    fs.writeFileSync(path.join(src, 'nested', 'deep.png'), Buffer.from([0x89, 0x50]));
    return src;
  }

  test('copies the png and svg files, recursively, under the destination', () => {
    const src = seedSource();
    const dest = path.join(tmpRoot, 'priv', 'static', 'images', 'og');

    const copied = copyStaticImages(src, dest);

    const pngPath = path.join(dest, 'card.png');
    const svgPath = path.join(dest, 'card.svg');
    const deepPath = path.join(dest, 'nested', 'deep.png');

    expect(fs.readFileSync(pngPath)).toEqual(fs.readFileSync(path.join(src, 'card.png')));
    expect(fs.readFileSync(svgPath, 'utf8')).toBe(
      fs.readFileSync(path.join(src, 'card.svg'), 'utf8')
    );
    expect(fs.existsSync(deepPath)).toBe(true);
    expect([...copied].sort()).toEqual([pngPath, svgPath, deepPath].sort());
  });

  test('leaves dotfiles and symlinks next to real images out of the destination', () => {
    const src = seedSource();
    fs.writeFileSync(path.join(src, '.DS_Store'), 'junk');
    fs.writeFileSync(path.join(src, 'nested', '.gitkeep'), '');
    fs.symlinkSync(path.join(src, 'card.png'), path.join(src, 'alias.png'));
    const dest = path.join(tmpRoot, 'dest');

    const copied = copyStaticImages(src, dest);

    expect(fs.existsSync(path.join(dest, '.DS_Store'))).toBe(false);
    expect(fs.existsSync(path.join(dest, 'nested', '.gitkeep'))).toBe(false);
    expect(fs.existsSync(path.join(dest, 'alias.png'))).toBe(false);
    expect(copied).toHaveLength(3);
  });

  test('removes a file an earlier build left in the destination', () => {
    const src = seedSource();
    const dest = path.join(tmpRoot, 'dest');
    fs.mkdirSync(dest, { recursive: true });
    fs.writeFileSync(path.join(dest, 'renamed-away.png'), 'stale');

    copyStaticImages(src, dest);

    expect(fs.existsSync(path.join(dest, 'renamed-away.png'))).toBe(false);
    expect(fs.existsSync(path.join(dest, 'card.png'))).toBe(true);
  });

  test('refuses a destination that is or contains the source, and deletes nothing', () => {
    const src = seedSource();

    for (const dest of [src, path.dirname(src), path.join(src, 'nested', 'out')]) {
      let caught;
      try {
        copyStaticImages(src, dest);
      } catch (error) {
        caught = error;
      }
      expect(caught).toBeInstanceOf(StaticCopyError);
      expect(caught.code).toBe('STATIC_DEST_INVALID');
    }
    expect(fs.existsSync(path.join(src, 'card.png'))).toBe(true);
  });

  test('refuses a destination inside the source whose name starts with two dots', () => {
    const src = seedSource();
    const dest = path.join(src, '..og-out');

    expect(() => copyStaticImages(src, dest)).toThrow(/overlaps the source/);
    expect(fs.existsSync(path.join(src, 'card.png'))).toBe(true);
  });

  test('copies from a dot-named source root given as a non-normalised path', () => {
    const src = path.join(tmpRoot, '.og-root');
    fs.mkdirSync(src, { recursive: true });
    fs.writeFileSync(path.join(src, 'card.png'), Buffer.from([0x89, 0x50]));
    const dest = path.join(tmpRoot, 'dest');

    const copied = copyStaticImages(`${src}${path.sep}`, dest);

    expect(copied).toHaveLength(1);
    expect(fs.existsSync(path.join(dest, 'card.png'))).toBe(true);
  });

  test('accepts a sibling destination outside the source', () => {
    const src = seedSource();
    const dest = path.join(path.dirname(src), '..og-out');

    expect(copyStaticImages(src, dest)).toHaveLength(3);
  });

  test('throws a StaticCopyError when the source directory is missing', () => {
    const src = path.join(tmpRoot, 'does-not-exist');
    const dest = path.join(tmpRoot, 'dest');

    expect(() => copyStaticImages(src, dest)).toThrow(StaticCopyError);
    expect(() => copyStaticImages(src, dest)).toThrow(/missing/);
    expect(fs.existsSync(dest)).toBe(false);
  });

  test('throws a StaticCopyError when the source directory holds no files', () => {
    const src = path.join(tmpRoot, 'empty');
    fs.mkdirSync(path.join(src, 'only-a-subdir'), { recursive: true });
    fs.writeFileSync(path.join(src, '.gitkeep'), '');
    const dest = path.join(tmpRoot, 'dest');

    expect(() => copyStaticImages(src, dest)).toThrow(StaticCopyError);
    expect(() => copyStaticImages(src, dest)).toThrow(/empty/);
    expect(fs.existsSync(dest)).toBe(false);
  });

  test('the error carries a machine-readable code', () => {
    let caught;
    try {
      copyStaticImages(path.join(tmpRoot, 'nope'), path.join(tmpRoot, 'dest'));
    } catch (error) {
      caught = error;
    }

    expect(caught).toBeInstanceOf(Error);
    expect(caught.name).toBe('StaticCopyError');
    expect(caught.code).toBe('STATIC_SOURCE_MISSING');
  });
});

describe('build.js wiring (#2147)', () => {
  const buildSource = fs.readFileSync(path.join(ASSETS_DIR, 'build.js'), 'utf8');

  test('the og paths point at the tracked images and the served tree', () => {
    expect(fs.existsSync(path.join(OG_IMAGES_SRC, 'prismatic-early-access.png'))).toBe(true);
    expect(OG_IMAGES_DEST).toBe(path.join(ASSETS_DIR, '..', 'priv', 'static', 'images', 'og'));
  });

  test('build.js copies the og images in both the watch and the one-shot branch', () => {
    const call = 'copyStaticImages(OG_IMAGES_SRC, OG_IMAGES_DEST);';
    const watchBranch = buildSource.indexOf('if (isWatch) {');
    const oneShotBranch = buildSource.indexOf('} else {', watchBranch);
    const firstCall = buildSource.indexOf(call);
    const secondCall = buildSource.indexOf(call, firstCall + 1);

    expect(watchBranch).toBeGreaterThan(-1);
    expect(firstCall).toBeGreaterThan(watchBranch);
    expect(firstCall).toBeLessThan(oneShotBranch);
    expect(secondCall).toBeGreaterThan(oneShotBranch);
  });

  test('a build failure is written to stderr before the non-zero exit', () => {
    expect(buildSource).toMatch(
      /process\.stderr\.write\(`\[build\] \$\{error\.name\}: \$\{error\.message\}\\n`\);\s*process\.exit\(1\);/
    );
  });
});
