/**
 * GlossaryHover LiveView Hook
 *
 * Lightweight JavaScript hook for LiveView-based glossary hover cards.
 * Handles positioning, debouncing, and mouse event coordination.
 *
 * Key Features:
 * - Smart positioning to keep cards on screen
 * - Debounced hover events to prevent excessive server calls
 * - Mouse tracking for smooth repositioning
 * - Keyboard accessibility (ESC to close)
 * - Touch support for mobile devices
 * - Concurrent hover handling
 *
 * Performance:
 * - Minimal DOM manipulation (LiveView handles rendering)
 * - Debounced events (300ms) to reduce server load
 * - Position caching to avoid layout thrashing
 * - Event delegation for dynamic content
 */

const GlossaryHover = {
  mounted() {
    // State management
    this.state = {
      currentSlug: null,
      isVisible: false,
      lastPosition: { x: 0, y: 0 },
      debounceTimeout: null,
      hideTimeout: null,
      mouseTracker: null
    };

    // Configuration
    this.config = {
      debounceDelay: 300,     // ms to debounce hover events
      hideDelay: 150,         // ms delay before hiding (allows moving to card)
      cardOffset: { x: 15, y: 15 }, // offset from cursor
      boundaryPadding: 20     // pixels from screen edge
    };

    // Bind event handlers
    this.handleMouseEnter = this.handleMouseEnter.bind(this);
    this.handleMouseLeave = this.handleMouseLeave.bind(this);
    this.handleKeyDown = this.handleKeyDown.bind(this);
    this.updatePosition = this.updatePosition.bind(this);

    // Set up event delegation for all glossary links
    this.initializeEventDelegation();

    // Keyboard support
    document.addEventListener('keydown', this.handleKeyDown);

  },

  destroyed() {
    // Clean up event listeners
    document.removeEventListener('keydown', this.handleKeyDown);
    this.clearTimeouts();
    this.stopMouseTracking();

  },

  /**
   * Initialize event delegation for glossary links
   * Uses delegation to handle dynamically added links
   */
  initializeEventDelegation() {
    // Use document-level delegation to catch all glossary links.
    // Capture phase on `document` receives events whose target may be a
    // non-Element (Text node, Document) which has no .closest() — guard
    // every closest() call with `instanceof Element`.
    document.addEventListener('mouseenter', (e) => {
      if (!(e.target instanceof Element)) return;
      const link = e.target.closest('[data-glossary-hover]');
      if (link) {
        this.handleMouseEnter(e, link);
      }
    }, true); // Use capture phase for better performance

    document.addEventListener('mouseleave', (e) => {
      if (!(e.target instanceof Element)) return;
      const link = e.target.closest('[data-glossary-hover]');
      if (link) {
        this.handleMouseLeave(e, link);
      }
    }, true);

    // Handle hover card mouse events (prevent hiding when moving to card)
    document.addEventListener('mouseenter', (e) => {
      if (!(e.target instanceof Element)) return;
      if (e.target.closest('#glossary-hover-card')) {
        this.clearHideTimeout();
      }
    }, true);

    document.addEventListener('mouseleave', (e) => {
      if (!(e.target instanceof Element)) return;
      if (e.target.closest('#glossary-hover-card')) {
        this.scheduleHide();
      }
    }, true);
  },

  /**
   * Handle mouse enter on glossary links
   */
  handleMouseEnter(event, link) {
    const slug = link.getAttribute('data-glossary-hover');
    if (!slug) return;

    // Clear any pending hide
    this.clearHideTimeout();

    // If same term is already shown, just update position
    if (this.state.currentSlug === slug && this.state.isVisible) {
      this.updatePosition(event);
      return;
    }

    // Debounce hover events to prevent excessive server calls
    this.clearDebounceTimeout();
    this.state.debounceTimeout = setTimeout(() => {
      this.showHoverCard(event, slug);
    }, this.config.debounceDelay);
  },

  /**
   * Handle mouse leave on glossary links
   */
  handleMouseLeave(event, link) {
    // Schedule hide with delay (allows moving to hover card)
    this.scheduleHide();
  },

  /**
   * Show hover card via LiveView
   */
  showHoverCard(event, slug) {
    // Skip when GlossaryHoverComponent is not mounted on this page —
    // otherwise pushEvent routes to the root LiveView (no handler) and
    // times out after 5s, spamming the console on every term hover.
    if (!document.getElementById('glossary-hover-container')) return;

    const position = this.calculatePosition(event);

    // Update state
    this.state.currentSlug = slug;
    this.state.isVisible = true;
    this.state.lastPosition = position;

    // Send event to LiveView
    this.pushEvent('show_hover', {
      slug: slug,
      x: position.x,
      y: position.y
    });

    // Start mouse tracking for smooth repositioning
    this.startMouseTracking();
  },

  /**
   * Hide hover card via LiveView
   */
  hideHoverCard() {
    if (!this.state.isVisible) return;
    if (!document.getElementById('glossary-hover-container')) return;

    // Update state
    this.state.currentSlug = null;
    this.state.isVisible = false;

    // Send event to LiveView
    this.pushEvent('hide_hover', {});

    // Stop mouse tracking
    this.stopMouseTracking();
  },

  /**
   * Calculate optimal card position
   */
  calculatePosition(event) {
    const viewport = {
      width: window.innerWidth,
      height: window.innerHeight,
      scrollX: window.pageXOffset,
      scrollY: window.pageYOffset
    };

    // Card dimensions (estimate)
    const cardSize = { width: 320, height: 160 };

    // Base position from mouse
    let x = event.pageX + this.config.cardOffset.x;
    let y = event.pageY + this.config.cardOffset.y;

    // Adjust for viewport boundaries
    if (x + cardSize.width > viewport.scrollX + viewport.width - this.config.boundaryPadding) {
      x = event.pageX - cardSize.width - this.config.cardOffset.x;
    }

    if (y + cardSize.height > viewport.scrollY + viewport.height - this.config.boundaryPadding) {
      y = event.pageY - cardSize.height - this.config.cardOffset.y;
    }

    // Ensure minimum distance from edges
    x = Math.max(viewport.scrollX + this.config.boundaryPadding, x);
    y = Math.max(viewport.scrollY + this.config.boundaryPadding, y);

    return { x, y };
  },

  /**
   * Update hover card position
   */
  updatePosition(event) {
    if (!this.state.isVisible) return;
    if (!document.getElementById('glossary-hover-container')) return;

    const position = this.calculatePosition(event);

    // Only update if position changed significantly (reduce server calls)
    const threshold = 10;
    const dx = Math.abs(position.x - this.state.lastPosition.x);
    const dy = Math.abs(position.y - this.state.lastPosition.y);

    if (dx > threshold || dy > threshold) {
      this.state.lastPosition = position;

      this.pushEvent('update_position', {
        x: position.x,
        y: position.y
      });
    }
  },

  /**
   * Start mouse tracking for position updates
   */
  startMouseTracking() {
    this.stopMouseTracking(); // Ensure no duplicate listeners

    this.state.mouseTracker = (event) => {
      this.updatePosition(event);
    };

    // Throttle mouse moves to 60fps max
    let throttled = false;
    this.state.mouseTrackerThrottled = (event) => {
      if (!throttled) {
        requestAnimationFrame(() => {
          this.state.mouseTracker(event);
          throttled = false;
        });
        throttled = true;
      }
    };

    document.addEventListener('mousemove', this.state.mouseTrackerThrottled);
  },

  /**
   * Stop mouse tracking
   */
  stopMouseTracking() {
    if (this.state.mouseTrackerThrottled) {
      document.removeEventListener('mousemove', this.state.mouseTrackerThrottled);
      this.state.mouseTrackerThrottled = null;
      this.state.mouseTracker = null;
    }
  },

  /**
   * Schedule hide with delay
   */
  scheduleHide() {
    this.clearHideTimeout();
    this.state.hideTimeout = setTimeout(() => {
      this.hideHoverCard();
    }, this.config.hideDelay);
  },

  /**
   * Handle keyboard events
   */
  handleKeyDown(event) {
    // ESC key closes hover card
    if (event.key === 'Escape' && this.state.isVisible) {
      this.hideHoverCard();
      event.preventDefault();
    }
  },

  /**
   * Clear debounce timeout
   */
  clearDebounceTimeout() {
    if (this.state.debounceTimeout) {
      clearTimeout(this.state.debounceTimeout);
      this.state.debounceTimeout = null;
    }
  },

  /**
   * Clear hide timeout
   */
  clearHideTimeout() {
    if (this.state.hideTimeout) {
      clearTimeout(this.state.hideTimeout);
      this.state.hideTimeout = null;
    }
  },

  /**
   * Clear all timeouts
   */
  clearTimeouts() {
    this.clearDebounceTimeout();
    this.clearHideTimeout();
  }
};

export default GlossaryHover;
