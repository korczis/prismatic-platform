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

// Parse command line arguments
const args = process.argv.slice(2);
const isWatch = args.includes('--watch');
const isMinify = args.includes('--minify');
const isDev = isWatch || !isMinify;

// Paths configuration
const outdir = path.join(__dirname, '../priv/static/assets');
const publicPath = '/assets/';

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

// CSS build function
async function buildCSS() {
  const { execSync } = require('child_process');

  try {
    console.log('🎨 Building CSS with TailwindCSS...');

    const cssOutdir = path.join(__dirname, '../priv/static/assets');
    const cssInput = path.join(__dirname, 'css/app.css');
    const cssOutput = path.join(cssOutdir, 'app.css');

    // Ensure output directory exists
    if (!fs.existsSync(cssOutdir)) {
      fs.mkdirSync(cssOutdir, { recursive: true });
    }

    // Build with Tailwind CLI
    const tailwindCmd = isMinify
      ? `npx tailwindcss -i ${cssInput} -o ${cssOutput} --minify`
      : `npx tailwindcss -i ${cssInput} -o ${cssOutput}`;

    execSync(tailwindCmd, { stdio: 'inherit', cwd: __dirname });
    console.log('✅ CSS build completed!');
  } catch (error) {
    console.error('❌ CSS build failed:', error);
    process.exit(1);
  }
}

// Build function
async function build() {
  try {
    console.log(`🚀 Building with esbuild (${isDev ? 'development' : 'production'} mode)...`);

    // Build CSS first
    await buildCSS();

    if (isWatch) {
      // Watch mode for development
      const ctx = await esbuild.context(config);
      await ctx.watch();
      console.log('👀 Watching for changes...');
    } else {
      // Single build for production
      const result = await esbuild.build(config);

      // Output bundle analysis
      if (result.metafile) {
        const analysis = await esbuild.analyzeMetafile(result.metafile, {
          verbose: false,
        });
        console.log('\n📊 Bundle Analysis:');
        console.log(analysis);
      }

      console.log('✅ Build completed successfully!');
    }
  } catch (error) {
    console.error('❌ Build failed:', error);
    process.exit(1);
  }
}

// Run build
build();
