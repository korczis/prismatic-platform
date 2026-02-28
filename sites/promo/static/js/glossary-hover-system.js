/**
 * Prismatic Platform - Glossary Hover System
 *
 * Shows hover cards with title and description when users hover over
 * glossary links (/glossary/term-slug/). Uses Alpine.js for reactivity
 * and event delegation for dynamic content support.
 *
 * @version 3.0.0
 */

(function () {
  'use strict';

  var IS_DEBUG = window.location.hostname === 'localhost';

  // ---------------------------------------------------------------------------
  // Logging
  // ---------------------------------------------------------------------------

  function log(level, component, message, data) {
    if (IS_DEBUG || level === 'error') {
      var method = level === 'error' ? 'error' : (level === 'warn' ? 'warn' : 'log');
      console[method]('[Glossary.' + component + ']', message, data || {});
    }
  }

  // ---------------------------------------------------------------------------
  // Public diagnostics API
  // ---------------------------------------------------------------------------

  window.GlossarySystem = {
    version: '3.0.0',
    debug: IS_DEBUG,
    errors: [],

    log: function (level, component, message, data) {
      if (level === 'error') {
        this.errors.push({
          timestamp: new Date().toISOString(),
          level: level,
          component: 'glossary.' + component,
          message: message
        });
      }
      log(level, component, message, data);
    },

    getHealthStatus: function () {
      return {
        version: this.version,
        dataLoaded: !!window.__GLOSSARY_DATA__,
        dataEntries: window.__GLOSSARY_DATA__ ? Object.keys(window.__GLOSSARY_DATA__).length : 0,
        alpineDetected: !!window.Alpine,
        errorsCount: this.errors.length,
        lastError: this.errors[this.errors.length - 1] || null
      };
    }
  };

  // ---------------------------------------------------------------------------
  // Data loading
  // ---------------------------------------------------------------------------

  function loadGlossaryData() {
    if (window.__GLOSSARY_DATA__ && typeof window.__GLOSSARY_DATA__ === 'object') {
      log('info', 'data', 'Glossary data already loaded', {
        entries: Object.keys(window.__GLOSSARY_DATA__).length
      });
      return Promise.resolve(window.__GLOSSARY_DATA__);
    }

    return new Promise(function (resolve, reject) {
      var script = document.createElement('script');
      var timeout = setTimeout(function () {
        script.remove();
        log('error', 'data', 'Data loading timeout after 10s');
        reject(new Error('Glossary data loading timeout'));
      }, 10000);

      script.onload = function () {
        clearTimeout(timeout);
        if (window.__GLOSSARY_DATA__ && typeof window.__GLOSSARY_DATA__ === 'object') {
          log('info', 'data', 'Glossary data loaded successfully', {
            entries: Object.keys(window.__GLOSSARY_DATA__).length
          });
          resolve(window.__GLOSSARY_DATA__);
        } else {
          log('error', 'data', 'Data malformed after script load');
          reject(new Error('Glossary data malformed or missing'));
        }
      };

      script.onerror = function () {
        clearTimeout(timeout);
        log('error', 'data', 'Script loading failed', { src: script.src });
        reject(new Error('Glossary data script failed to load'));
      };

      script.src = '/js/glossary-data.js';
      script.async = true;
      document.head.appendChild(script);
    });
  }

  // ---------------------------------------------------------------------------
  // Slug extraction
  // ---------------------------------------------------------------------------

  function extractGlossarySlug(link) {
    if (!link || !link.href) {
      return null;
    }

    try {
      var href = link.getAttribute('href') || link.href;

      // /glossary/term-slug/ format (primary)
      var standardMatch = href.match(/\/glossary\/([^\/\#\?]+)/);
      if (standardMatch) {
        return standardMatch[1];
      }

      // #glossary-term format
      var hashMatch = href.match(/#glossary-([^\/\#\?]+)/);
      if (hashMatch) {
        return hashMatch[1];
      }

      // ?glossary=term format
      var queryMatch = href.match(/[?&]glossary=([^&]+)/);
      if (queryMatch) {
        return decodeURIComponent(queryMatch[1]);
      }

      return null;
    } catch (error) {
      log('error', 'extraction', 'Slug extraction failed', {
        href: link.href,
        error: error.message
      });
      return null;
    }
  }

  // ---------------------------------------------------------------------------
  // Positioning
  // ---------------------------------------------------------------------------

  var CARD_MARGIN = 16;
  var CARD_GAP = 8;

  function calculateOptimalPosition(element, cardWidth, cardHeight) {
    cardWidth = cardWidth || 320;
    cardHeight = cardHeight || 160;

    try {
      var rect = element.getBoundingClientRect();
      var vw = window.innerWidth || document.documentElement.clientWidth;
      var vh = window.innerHeight || document.documentElement.clientHeight;

      // Center horizontally on target, clamp to viewport
      var x = rect.left + (rect.width / 2) - (cardWidth / 2);
      x = Math.max(CARD_MARGIN, Math.min(x, vw - cardWidth - CARD_MARGIN));

      // Prefer below target
      var y = rect.bottom + CARD_GAP;

      // If overflows bottom, try above
      if (y + cardHeight > vh - CARD_MARGIN) {
        var aboveY = rect.top - cardHeight - CARD_GAP;
        if (aboveY >= CARD_MARGIN) {
          y = aboveY;
        } else {
          // Last resort: center vertically
          y = (vh - cardHeight) / 2;
        }
      }

      // Final vertical clamp
      y = Math.max(CARD_MARGIN, Math.min(y, vh - cardHeight - CARD_MARGIN));

      return { x: x, y: y };
    } catch (error) {
      log('error', 'positioning', 'Position calculation failed', {
        error: error.message
      });
      return { x: 20, y: 20 };
    }
  }

  // ---------------------------------------------------------------------------
  // Height estimation
  // ---------------------------------------------------------------------------

  var BASE_HEIGHT = 80;
  var MIN_HEIGHT = 100;
  var MAX_HEIGHT = 300;
  var DEFAULT_HEIGHT = 160;

  function estimateCardHeight(term) {
    if (!term) {
      return DEFAULT_HEIGHT;
    }

    try {
      var titleHeight = Math.ceil(term.title.length / 30) * 20;
      var descHeight = Math.ceil(term.description.length / 50) * 16;
      var total = BASE_HEIGHT + titleHeight + descHeight;

      return Math.min(Math.max(total, MIN_HEIGHT), MAX_HEIGHT);
    } catch (error) {
      return DEFAULT_HEIGHT;
    }
  }

  // ---------------------------------------------------------------------------
  // Alpine.js component
  // ---------------------------------------------------------------------------

  function glossaryHoverComponent() {
    return {
      isVisible: false,
      currentTerm: null,
      position: { x: 0, y: 0 },
      glossaryData: {},

      async init() {
        try {
          this.glossaryData = await loadGlossaryData();
        } catch (error) {
          log('error', 'component', 'Failed to load glossary data', {
            error: error.message
          });
          this.glossaryData = {};
        }

        this.$nextTick(() => {
          this.setupEventDelegation();
          this.performHealthCheck();
        });
      },

      setupEventDelegation() {
        try {
          document.addEventListener('mouseenter', this.handleMouseEnter.bind(this), true);
          document.addEventListener('mouseleave', this.handleMouseLeave.bind(this), true);

          var linkCount = document.querySelectorAll('a[href*="/glossary/"]').length;
          log('info', 'events', 'Event delegation configured', { linksFound: linkCount });
        } catch (error) {
          log('error', 'events', 'Event delegation setup failed', {
            error: error.message
          });
        }
      },

      handleMouseEnter(event) {
        var link = event.target && event.target.closest
          ? event.target.closest('a[href*="/glossary/"], a[data-glossary]')
          : null;

        if (link) {
          this.showTooltip(event, link);
        }
      },

      handleMouseLeave(event) {
        var link = event.target && event.target.closest
          ? event.target.closest('a[href*="/glossary/"], a[data-glossary]')
          : null;

        if (link) {
          this.hideTooltip();
        }
      },

      showTooltip(event, link) {
        try {
          var slug = extractGlossarySlug(link);
          if (!slug) {
            return;
          }

          var termData = this.glossaryData[slug];
          if (termData) {
            this.currentTerm = termData;
          } else {
            this.currentTerm = {
              title: link.textContent.trim(),
              description: 'This term is being added to our glossary database.',
              isPlaceholder: true
            };
            log('warn', 'display', 'Term not found in database', { slug: slug });
          }

          var height = estimateCardHeight(this.currentTerm);
          this.position = calculateOptimalPosition(link, 320, height);
          this.isVisible = true;
        } catch (error) {
          log('error', 'display', 'Show tooltip failed', { error: error.message });
        }
      },

      hideTooltip() {
        this.isVisible = false;
        this.currentTerm = null;
      },

      performHealthCheck() {
        var status = window.GlossarySystem.getHealthStatus();

        if (!status.dataLoaded) {
          log('error', 'health', 'Glossary data not loaded');
        }

        if (status.dataEntries === 0) {
          log('warn', 'health', 'No glossary entries found');
        }

        log('info', 'health', 'Health check completed', status);
      }
    };
  }

  // ---------------------------------------------------------------------------
  // Initialization
  // ---------------------------------------------------------------------------

  var initialized = false;

  function initializeGlossarySystem() {
    if (initialized) {
      return;
    }

    if (!window.Alpine) {
      return;
    }

    initialized = true;
    Alpine.data('glossaryHover', glossaryHoverComponent);
    log('info', 'init', 'Alpine component registered successfully');
  }

  // Register when Alpine is ready via the standard alpine:init event.
  // Also handle the case where Alpine loaded before this script.
  document.addEventListener('alpine:init', initializeGlossarySystem);

  if (window.Alpine) {
    initializeGlossarySystem();
  }

  // Fallback: retry after DOMContentLoaded in case alpine:init was missed
  document.addEventListener('DOMContentLoaded', function () {
    setTimeout(function () {
      if (!initialized && window.Alpine) {
        initializeGlossarySystem();
      }
    }, 100);
  });

  // Expose internals for testing and debugging
  window.GlossarySystem.component = glossaryHoverComponent;
  window.GlossarySystem.reinitialize = function () {
    initialized = false;
    initializeGlossarySystem();
  };
  window.GlossarySystem._extractGlossarySlug = extractGlossarySlug;
  window.GlossarySystem._calculateOptimalPosition = calculateOptimalPosition;
  window.GlossarySystem._estimateCardHeight = estimateCardHeight;
  window.GlossarySystem._loadGlossaryData = loadGlossaryData;
})();
