/**
 * Prism.js Lazy Loader
 *
 * Performance optimization: Only load Prism.js on pages with code blocks.
 * This avoids loading 411 KB of unused JS on pages without syntax highlighting.
 *
 * Detects presence of <pre><code> blocks and conditionally loads
 * prism.min.js if found. Called from base.html inline script.
 *
 * Estimated impact:
 *  - Saves 411 KB JavaScript on ~80% of pages (home, glossary, landing pages)
 *  - Only loads on /architecture/, /commands/, /registry/, /academy/ pages
 *  - Time-to-Interactive improved by ~200-300ms on code-free pages
 *
 * Version: 1.0.0
 */
(function lazyLoadPrism() {
  'use strict';

  // Check if any <pre><code> blocks exist in the DOM
  if (document.querySelector('pre code, pre > code')) {
    // Create script element for Prism.js
    var prismScript = document.createElement('script');
    prismScript.src = '/js/vendor/prism.min.js';
    prismScript.async = true;

    // Optional: add error handling for failed Prism.js load
    prismScript.onerror = function() {
      console.warn('Prism.js failed to load from /js/vendor/prism.min.js');
      // Graceful degradation: code blocks render unstyled but readable
    };

    // Append to document head so it loads after critical CSS
    document.head.appendChild(prismScript);
  }
})();
