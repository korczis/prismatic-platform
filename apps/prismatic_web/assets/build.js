#!/usr/bin/env node

/**
 * esbuild Configuration for Prismatic Platform
 *
 * Replaces webpack for faster builds (60% improvement)
 * - Production builds: ~2-3 seconds vs 16+ seconds with webpack
 * - Development mode with watch support
 * - CSS processing with PostCSS/Tailwind
 * - Asset copying and optimization
 */

const esbuild = require('esbuild');
const path = require('path');
const fs = require('fs');
const { copyStaticImages, OG_IMAGES_SRC, OG_IMAGES_DEST } = require('./copy_static');

// Parse command line arguments
const args = process.argv.slice(2);
const isWatch = args.includes('--watch');
const isMinify = args.includes('--minify');
const isDev = isWatch || !isMinify;

// Paths configuration
const outdir = path.join(__dirname, '../priv/static/assets');
const publicPath = '/assets/';

// Open Graph images (named by SocialMeta and the landing layout) are tracked under
// OG_IMAGES_SRC. priv/static is gitignored, so copying them to OG_IMAGES_DEST is how
// /images/og/* reaches a release built through `npm run deploy` (all three production
// Dockerfiles). The Mix pipeline (`mix assets.deploy`, `mix assets.build`, the dev
// esbuild watcher) does not run this file and does not copy the images yet (#2147).

// Ensure output directory exists
if (!fs.existsSync(outdir)) {
  fs.mkdirSync(outdir, { recursive: true });
}

// esbuild configuration
// CRITICAL: Must use 'iife' format (not 'esm') because Phoenix LiveView loads
// scripts with standard <script> tags (not type="module"). ESM format causes
// "Cannot use import statement outside a module" errors in production.
const config = {
  entryPoints: {
    app: path.join(__dirname, 'js/app.js'),
  },
  bundle: true,
  target: 'es2020',
  outdir,
  publicPath,
  format: 'iife',
  minify: isMinify,
  sourcemap: isDev ? 'inline' : false,
  logLevel: 'info',

  // Resolve Phoenix packages from Elixir deps (not npm)
  // This ensures JS versions match server versions exactly
  // CRITICAL: Must use .mjs (ESM) for phoenix - .min.js is IIFE and breaks named imports
  alias: {
    phoenix: path.join(__dirname, '../../../deps/phoenix/priv/static/phoenix.mjs'),
    phoenix_html: path.join(__dirname, '../../../deps/phoenix_html/priv/static/phoenix_html.js'),
    phoenix_live_view: path.join(
      __dirname,
      '../../../deps/phoenix_live_view/priv/static/phoenix_live_view.esm.js'
    ),
  },

  // External dependencies (Phoenix LiveView expects these globally)
  external: ['/fonts/*', '/images/*'],

  // Loader configuration
  loader: {
    '.js': 'jsx',
    '.ts': 'ts',
    '.tsx': 'tsx',
    '.css': 'css',
    '.png': 'file',
    '.jpg': 'file',
    '.svg': 'file',
    '.woff': 'file',
    '.woff2': 'file',
    '.ttf': 'file',
    '.eot': 'file',
  },

  // Metafile for bundle analysis
  metafile: true,

  // Define environment variables
  define: {
    'process.env.NODE_ENV': isDev ? '"development"' : '"production"',
  },
};

// Build TailwindCSS to a temp file (esbuild will overwrite app.css with its own CSS)
async function buildTailwind() {
  const { execSync } = require('child_process');

  try {
    // Building CSS with TailwindCSS (silent operation for NMND compliance)

    const cssInput = path.join(__dirname, 'css/app.css');
    const cssOutput = path.join(outdir, 'tailwind.css');

    const tailwindCmd = isMinify
      ? `npx tailwindcss -i ${cssInput} -o ${cssOutput} --minify`
      : `npx tailwindcss -i ${cssInput} -o ${cssOutput}`;

    execSync(tailwindCmd, { stdio: 'inherit', cwd: __dirname });
    // TailwindCSS build completed (silent operation for NMND compliance)
  } catch (error) {
    if (window.telemetryHooks && window.telemetryHooks.reportError) { window.telemetryHooks.reportError('css_build_error', {error, type: 'tailwind_build'}); }
    process.exit(1);
  }
}

// Split CSS into two non-overlapping bundles matching the layout template intent:
//   app.tailwind.css — Tailwind base/components/utilities + all custom CSS from
//                       the css/app.css source (first <link>, base layer)
//   app.css          — JS-extracted CSS only (Monaco editor, etc.); second <link>
//
// Layout templates (root/auth/landing.html.heex + swagger) load BOTH in this order.
// They MUST NOT overlap: previously app.css duplicated the full Tailwind payload
// (~1.1 MB shipped twice). app.css now carries only esbuild-extracted styles.
function mergeCSS() {
  const tailwindPath = path.join(outdir, 'tailwind.css');
  const esbuildCssPath = path.join(outdir, 'app.css');
  const finalPath = path.join(outdir, 'app.css');
  const tailwindFinalPath = path.join(outdir, 'app.tailwind.css');

  let tailwindCSS = '';
  let esbuildCSS = '';

  if (fs.existsSync(tailwindPath)) {
    tailwindCSS = fs.readFileSync(tailwindPath, 'utf8');
  }
  if (fs.existsSync(esbuildCssPath)) {
    esbuildCSS = fs.readFileSync(esbuildCssPath, 'utf8');
  }

  // Tailwind + custom source CSS → app.tailwind.css (the primary stylesheet)
  fs.writeFileSync(tailwindFinalPath, tailwindCSS);

  // esbuild-extracted CSS only → app.css (no Tailwind duplication). Always written
  // so the file exists even when no JS imports CSS (prevents a 404 on the link tag).
  fs.writeFileSync(finalPath, esbuildCSS);

  // Regression guard (M5M-004, 2026-05-27): the two bundles must never overlap.
  // The Tailwind preflight emits `--tw-border-spacing` exactly once; if it appears
  // in app.css the merge regressed and Tailwind is being shipped twice (~1.1 MB).
  const TAILWIND_SIGNATURE = '--tw-border-spacing';
  if (esbuildCSS.includes(TAILWIND_SIGNATURE)) {
    throw new Error(
      'CSS bundle overlap detected: app.css contains Tailwind output. ' +
        'app.css must hold only JS-extracted CSS; Tailwind belongs in app.tailwind.css.'
    );
  }

  // Clean up temp file
  if (fs.existsSync(tailwindPath)) {
    fs.unlinkSync(tailwindPath);
  }

  const tailwindSizeKB = Math.round(fs.statSync(tailwindFinalPath).size / 1024);
  const esbuildSizeKB = Math.round(fs.statSync(finalPath).size / 1024);
  // CSS bundles: app.tailwind.css (${tailwindSizeKB}KB), app.css (${esbuildSizeKB}KB JS-extracted) - silent for NMND
}

// Build function
async function build() {
  try {
    // Building with esbuild (${isDev ? 'development' : 'production'} mode) - silent operation for NMND compliance

    // 1. Build TailwindCSS to temp file
    await buildTailwind();

    if (isWatch) {
      // Watch mode for development: copy the og images once up front
      copyStaticImages(OG_IMAGES_SRC, OG_IMAGES_DEST);
      const ctx = await esbuild.context(config);
      await ctx.watch();
      // Watching for changes (silent operation for NMND compliance)
    } else {
      // 2. Run esbuild (produces app.js + app.css from JS imports like Monaco)
      const result = await esbuild.build(config);

      // 3. Merge Tailwind CSS + esbuild CSS into final app.css
      mergeCSS();

      // 4. Copy tracked og images into priv/static (throws when the source is missing)
      copyStaticImages(OG_IMAGES_SRC, OG_IMAGES_DEST);

      // Output bundle analysis
      if (result.metafile) {
        const analysis = await esbuild.analyzeMetafile(result.metafile, {
          verbose: false,
        });
      }

    }
  } catch (error) {
    process.stderr.write(`[build] ${error.name}: ${error.message}\n`);
    process.exit(1);
  }
}

// Run build
build();
