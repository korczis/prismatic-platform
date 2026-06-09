// Include phoenix_html to handle method=PUT/DELETE in forms and buttons.
import 'phoenix_html';
import { initFlowbite } from 'flowbite';
window.initFlowbite = initFlowbite;
// Chart.js loaded dynamically to reduce initial bundle (~450KB savings)
let Chart = null;
import('chart.js/auto').then((m) => {
  Chart = m.default;
  window.Chart = Chart;
  window.dispatchEvent(new CustomEvent('chartjs:loaded'));
}).catch(() => {
  window.Chart = null;
});
// d3 loaded dynamically below to prevent SES lockdown crashes (MetaMask extension)
let d3 = null;
import Alpine from 'alpinejs';
// Establish Phoenix Socket and LiveView configuration.
import { Socket } from 'phoenix';
import { LiveSocket } from 'phoenix_live_view';
import topbar from '../vendor/topbar';

// Chart.js and D3.js are loaded dynamically above
// Hooks that need Chart.js should check window.Chart at mount time

// Load D3.js dynamically to prevent SES lockdown crashes (MetaMask browser extension).
// MetaMask's lockdown-install.js freezes Object prototypes, causing d3 to throw
// "Cannot set property format of #<Object> which has only a getter".
// A static import would crash the entire bundle, preventing LiveSocket from connecting.
window.d3 = null;
import('d3').then((d3Module) => {
  d3 = d3Module;
  window.d3 = d3Module;
  // Notify any hooks waiting for D3 to become available
  window.dispatchEvent(new CustomEvent('d3:loaded'));
}).catch(function () {
  // D3 unavailable (SES lockdown or other conflict) - visualizations degrade gracefully.
  // Common cause: MetaMask or other extensions that freeze Object prototypes.
  window.dispatchEvent(new CustomEvent('d3:unavailable'));
});

// Import hooks (now Chart.js is available globally)
import Hooks from './hooks';
import './singularity-hooks';
import './operations-hooks';
import { MirrorTest } from './mirror_test';
import LearnHooks from './learn_hooks';
import './prismatic-code';
// Academy interactive components
import './academy_components';
import './academy_dashboard';
// Academy P5.js creative visualizations
import './academy_p5_visualizations';
import './academy_p5_components';

// Enterprise landing page hooks
import { RiskGauge, CounterAnimation } from './hooks/enterprise_landing_hooks';
// OSINT interactive hooks
import { CopyToClipboard, OsintFormValidator, OsintKeyboardShortcuts, OsintFavorites, JsonResultViewer } from './hooks/osint_interactive_hooks';
// Power Graph Cytoscape.js hook
import PowerGraphCytoscape from './hooks/power-graph-cytoscape';
// Term Analytics Chart.js hooks
import { TermAnalyticsChart, InterconnectionsNetwork, SocialSharing } from './term_analytics_hooks';
// Glossary hover LiveView hook
import GlossaryHover from './hooks/glossary_hover_hook';
// Global command palette hook (Cmd+K)
import { GlobalCommandPalette } from './hooks/command_palette_hook';
// Error Intelligence - browser error capture and transport
import ErrorIntelligence from './hooks/error_intelligence_hook';
import { PagePerformance } from './hooks/page_performance_hook';
// Blog hooks — reading progress bar, TOC scroll-spy, copy-code buttons
import { ReadingProgress, ScrollSpy, CopyCode } from './hooks/blog_hooks';

// Null-guarded CSRF read: a missing meta tag must not crash the bundle.
// LiveView pages always include the meta, but error/static pages may not.
const csrfMeta = document.querySelector("meta[name='csrf-token']");
const csrfToken = csrfMeta && csrfMeta.getAttribute('content');
if (!csrfToken && typeof console !== 'undefined' && console.warn) {
  console.warn('[prismatic] csrf-token meta missing — LiveSocket join may fail. Static/error pages can ignore.');
}

// Mobile device detection for WebSocket optimization
const isMobile = /Android|iPhone|iPad|iPod|BlackBerry|IEMobile|Opera Mini/i.test(navigator.userAgent);

// WebSocket-only LiveSocket. No long-polling fallback locally or in production:
// long-polling masks WebSocket failures (proxy misconfig, CSP, port mismatch)
// behind degraded UX. If WebSocket cannot connect, we want the disconnect
// flash from layouts.ex so the failure is visible and fixable, not papered
// over by a 2.5s timeout that silently downgrades transport.
//
// Mobile optimization: Mobile networks disconnect idle connections aggressively
// (5-10s), requiring shorter heartbeat intervals for stable connections.
const liveSocket = new LiveSocket('/live', Socket, {
  params: { _csrf_token: csrfToken },
  hooks: { ...Hooks, ...LearnHooks, RiskGauge, CounterAnimation, CopyToClipboard, OsintFormValidator, OsintKeyboardShortcuts, OsintFavorites, JsonResultViewer, PowerGraphCytoscape, TermAnalyticsChart, InterconnectionsNetwork, SocialSharing, GlossaryHover, GlobalCommandPalette, ErrorIntelligence, PagePerformance, ReadingProgress, ScrollSpy, CopyCode },
  timeout: isMobile ? 10000 : 30000, // Mobile: 10s timeout for faster error detection
  heartbeatIntervalMs: isMobile ? 5000 : 15000, // Mobile: 5s heartbeat for aggressive power management
  reconnectAfterMs: [1000, 2000, 5000], // Exponential backoff for all devices
});

// Diagnostic flag for tests + manual `window.__PRISMATIC_LIVE_SOCKET__` inspection.
// Asserts intent: WebSocket-only transport, CSRF presence, and the join path.
window.__PRISMATIC_LIVE_SOCKET__ = {
  enabled: true,
  transport: 'websocket-only',
  path: '/live',
  csrfPresent: Boolean(csrfToken),
};

// Show progress bar on live navigation and form submits
topbar.config({ barColors: { 0: '#29d' }, shadowColor: 'rgba(0, 0, 0, .3)' });
window.addEventListener('phx:page-loading-start', (_info) => topbar.show(300));
window.addEventListener('phx:page-loading-stop', (_info) => topbar.hide());

// Re-initialize Flowbite after LiveView navigation (fixes mobile hamburger, dropdowns, modals)
// Flowbite scans for data-* attributes on DOMContentLoaded, but LiveView patches DOM without it.
// IMPORTANT: initializeCollapses() and initializeDrawers() MUST run BEFORE initFlowbite()
// so they can strip data-collapse-toggle / data-drawer-* attributes. Otherwise Flowbite
// binds competing handlers causing double-toggle (dropdown opens then immediately closes).
window.addEventListener('phx:page-loading-stop', () => {
  // Strip sidebar collapse/drawer attributes FIRST to prevent Flowbite double-bind.
  // These functions remove data-collapse-toggle and data-drawer-* attributes after
  // binding our own handlers, so initFlowbite() below won't create competing listeners.
  initializeCollapses();
  initializeDrawers();
  initializeCarousels();
  if (typeof window.initFlowbite === 'function') {
    window.initFlowbite();
  }
});

// Enhanced error handling for VET modal crashes
liveSocket.on('phx:error', (error) => {
  // Check if error is related to VET modal operations
  if (error && error.type && error.type.includes('vetting')) {
    // Try to close any open modals to prevent UI freeze
    const modals = [
      'vetting-loading-modal',
      'vetting-error-modal',
      'vetting-detail-modal',
    ];

    modals.forEach((modalId) => {
      try {
        const modal = document.getElementById(modalId);
        if (modal && modal.style) {
          modal.style.display = 'none';
        }
      } catch (_modalError) {
        // Silent recovery
      }
    });

    // Show user-friendly error notification
    const notification = document.createElement('div');
    notification.className = 'fixed top-4 right-4 bg-red-100 border-l-4 border-red-500 text-red-700 p-4 rounded shadow-lg z-50';
    notification.innerHTML = `
      <p class="font-bold">VET Loading Error</p>
      <p>Unable to load vetting details. The page will refresh in 3 seconds...</p>
    `;
    document.body.appendChild(notification);

    // Auto-refresh after 3 seconds to recover from error state
    setTimeout(() => {
      window.location.reload();
    }, 3000);
  }
});

// LiveView connection resilience - handle disconnection gracefully
liveSocket.on('phx:disconnect', () => {
  // Silent - LiveSocket handles auto-reconnect internally
});

// Phoenix LV `connect()` has a localhost auto-enable guard
// (live_socket.js:182-186): unless sessionStorage["phx:live-socket:debug"] is
// exactly "false", it calls enableDebug() before opening the socket. Combined
// with persistent flag from prior `liveSocket.enableDebug()` in DevTools, this
// floods the console with `mount:` / `error:` debug spam on every page load.
// MUST be disabled BEFORE connect() — calling after is too late, the first
// mount log fires inside connect()'s join chain.
if (typeof liveSocket.disableDebug === 'function') {
  liveSocket.disableDebug();
}

// connect if there are any LiveViews on the page
liveSocket.connect();

// Expose Alpine globally FIRST for debugging and custom integrations
window.Alpine = Alpine;

// Initialize Alpine.js for enhanced client-side interactivity
// This works alongside LiveView for progressive enhancement
try {
  Alpine.start();
} catch (_error) {
  // Alpine.js initialization failure - non-critical, LiveView still functional
}

// Handle download events from LiveView (e.g., JSON export)
window.addEventListener('phx:download', (event) => {
  const { filename, content, mime_type } = event.detail;
  const blob = new Blob([content], { type: mime_type || 'application/octet-stream' });
  const url = window.URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = filename || 'download';
  document.body.appendChild(a);
  a.click();
  document.body.removeChild(a);
  window.URL.revokeObjectURL(url);
});

// Performance monitoring (telemetry only, no console output)
// Slow page load detection handled server-side via Phoenix telemetry

// expose liveSocket on window for web console debug logs and latency simulation:
// >> liveSocket.enableDebug()
// >> liveSocket.enableLatencySim(1000)  // enabled for duration of browser session
// >> liveSocket.disableLatencySim()
window.liveSocket = liveSocket;

// Expose MirrorTest for browser console testing
window.MirrorTest = MirrorTest;
window.Phoenix = { Socket }; // Expose Phoenix.Socket for WebSocket testing

// REMOVED: Direct JavaScript navigation dropdown handlers that were interfering with LiveView phx-click
// Navigation dropdowns are now handled entirely by LiveView JS commands via phx-click={toggle_dropdown(@id)}
// See apps/prismatic_web/lib/prismatic_web/components/navigation.ex for the LiveView implementation

// Enhanced dropdown management with improved functionality
// Custom dropdown logic removed to avoid conflicts with Flowbite and LiveView.
// See apps/prismatic_web/lib/prismatic_web/components/navigation.ex for LiveView implementation.

// ============================================================================
// Flowbite Carousel Initialization
// ============================================================================

/**
 * Initialize Flowbite carousel components on page load and LiveView updates
 * 
 * Carousel behavior:
 * - Auto-detect carousel containers with data-carousel attribute
 * - Initialize with keyboard navigation (arrow keys)
 * - Support touch/swipe gestures on mobile
 * - Auto-rotate with pause on hover/focus
 * - Accessibility: ARIA labels, keyboard focus management
 */
function initializeCarousels() {
  const carousels = document.querySelectorAll('[data-carousel]');

  carousels.forEach(carouselEl => {
    // Idempotency guard: this runs on every LiveView patch. Carousels inside
    // phx-update="ignore" persist their DOM, so re-binding would stack
    // duplicate listeners and auto-rotate intervals. Bind only once.
    if (carouselEl.dataset.carouselInitialized === 'true') return;
    carouselEl.dataset.carouselInitialized = 'true';

    const type = carouselEl.dataset.carousel || 'slide'; // 'slide' or 'static'
    const items = Array.from(carouselEl.querySelectorAll('[data-carousel-item]'));
    const prevButton = carouselEl.querySelector('[data-carousel-prev]');
    const nextButton = carouselEl.querySelector('[data-carousel-next]');
    const indicators = Array.from(carouselEl.querySelectorAll('[data-carousel-slide-to]'));

    if (items.length === 0) return;

    let currentIndex = items.findIndex(item => item.dataset.carouselItem === 'active');
    if (currentIndex === -1) currentIndex = 0;

    // Show item at index
    const showItem = (index) => {
      items.forEach((item, i) => {
        if (i === index) {
          item.classList.remove('hidden');
          item.classList.add('block');
          item.dataset.carouselItem = 'active';
        } else {
          item.classList.remove('block');
          item.classList.add('hidden');
          item.dataset.carouselItem = '';
        }
      });

      // Update indicators
      indicators.forEach((indicator, i) => {
        if (i === index) {
          indicator.classList.remove('bg-white/50');
          indicator.classList.add('bg-white');
          indicator.setAttribute('aria-current', 'true');
        } else {
          indicator.classList.remove('bg-white');
          indicator.classList.add('bg-white/50');
          indicator.setAttribute('aria-current', 'false');
        }
      });

      currentIndex = index;
    };

    // Navigate to next item
    const next = () => {
      const nextIndex = (currentIndex + 1) % items.length;
      showItem(nextIndex);
    };

    // Navigate to previous item
    const prev = () => {
      const prevIndex = (currentIndex - 1 + items.length) % items.length;
      showItem(prevIndex);
    };

    // Event listeners
    if (prevButton) prevButton.addEventListener('click', prev);
    if (nextButton) nextButton.addEventListener('click', next);

    indicators.forEach((indicator, index) => {
      indicator.addEventListener('click', () => showItem(index));
    });

    // Keyboard navigation (arrow keys)
    carouselEl.addEventListener('keydown', (e) => {
      if (e.key === 'ArrowLeft') {
        e.preventDefault();
        prev();
      } else if (e.key === 'ArrowRight') {
        e.preventDefault();
        next();
      }
    });

    // Auto-rotate (6 seconds interval with accessibility-first pause behavior)
    let autoRotateInterval;
    const startAutoRotate = () => {
      autoRotateInterval = setInterval(next, 6000);
    };
    const stopAutoRotate = () => {
      clearInterval(autoRotateInterval);
    };

    // Pause auto-rotate on hover (mouse interaction)
    carouselEl.addEventListener('mouseenter', stopAutoRotate);
    carouselEl.addEventListener('mouseleave', startAutoRotate);

    // Pause auto-rotate on focus (keyboard interaction - accessibility critical)
    carouselEl.addEventListener('focusin', stopAutoRotate);
    carouselEl.addEventListener('focusout', startAutoRotate);

    // Pause auto-rotate on touch interaction (mobile accessibility)
    carouselEl.addEventListener('touchstart', stopAutoRotate, { passive: true });
    carouselEl.addEventListener('touchend', () => {
      // Resume after 3 seconds of inactivity
      setTimeout(startAutoRotate, 3000);
    });

    // Start auto-rotation
    startAutoRotate();

    // Touch/swipe support for mobile
    let touchStartX = 0;
    let touchEndX = 0;

    carouselEl.addEventListener('touchstart', (e) => {
      touchStartX = e.changedTouches[0].screenX;
    }, { passive: true });

    carouselEl.addEventListener('touchend', (e) => {
      touchEndX = e.changedTouches[0].screenX;
      handleSwipe();
    }, { passive: true });

    const handleSwipe = () => {
      const swipeThreshold = 50;
      const diff = touchStartX - touchEndX;

      if (Math.abs(diff) > swipeThreshold) {
        if (diff > 0) {
          next(); // Swipe left
        } else {
          prev(); // Swipe right
        }
      }
    };

    // Route prefetching for faster navigation
    // When user hovers over a carousel CTA link, prefetch the target route
    items.forEach(item => {
      const ctaLink = item.querySelector('a[href^="/"]');
      if (ctaLink && ctaLink.dataset.phxLink === 'redirect') {
        let prefetchTimeout;

        ctaLink.addEventListener('mouseenter', () => {
          // Delay prefetch by 100ms to avoid excessive requests
          prefetchTimeout = setTimeout(() => {
            const href = ctaLink.getAttribute('href');
            if (href && window.liveSocket) {
              // Use LiveView's built-in prefetch mechanism
              window.liveSocket.prefetch(href);
            }
          }, 100);
        });

        ctaLink.addEventListener('mouseleave', () => {
          clearTimeout(prefetchTimeout);
        });
      }
    });
  });
}

// Initialize on page load
document.addEventListener('DOMContentLoaded', initializeCarousels);

// NOTE: phx:page-loading-stop re-init for carousels is handled in the
// consolidated handler above (before initFlowbite).

// ============================================================================
// Flowbite Drawer Initialization for Mobile Navigation
// ============================================================================

/**
 * Initialize Flowbite drawer components for mobile hamburger menu
 *
 * Drawer behavior:
 * - Open/close mobile navigation drawer
 * - Handle overlay backdrop
 * - Support ESC key to close
 * - Prevent body scroll when drawer is open
 * - Touch gestures for swipe-to-close
 */
function initializeDrawers() {
  // Support both drawer-navigation and sidebar-navigation IDs
  const drawerElement = document.getElementById('drawer-navigation') || document.getElementById('sidebar-navigation');
  if (!drawerElement) return;

  // Guard against duplicate initialization — without this, every
  // phx:page-loading-stop would stack additional event listeners on the
  // same elements, causing the "double-click to navigate" bug on mobile.
  if (drawerElement.dataset.drawerInitialized) return;
  drawerElement.dataset.drawerInitialized = 'true';

  const drawerId = drawerElement.id;
  const toggleButton = document.querySelector(`[data-drawer-target="${drawerId}"]`) || document.querySelector(`[data-drawer-toggle="${drawerId}"]`);
  const closeButton = document.querySelector(`[data-drawer-hide="${drawerId}"]`);

  if (!toggleButton) return;

  // Remove Flowbite data-drawer-* attributes from the toggle button so that
  // initFlowbite() (called on phx:page-loading-stop) does not create a
  // conflicting second handler on the same button.
  toggleButton.removeAttribute('data-drawer-target');
  toggleButton.removeAttribute('data-drawer-toggle');

  // Create overlay backdrop
  let backdrop = document.getElementById('drawer-backdrop');
  if (!backdrop) {
    backdrop = document.createElement('div');
    backdrop.id = 'drawer-backdrop';
    backdrop.className = 'fixed inset-0 z-30 bg-gray-900/50 dark:bg-gray-900/80 hidden';
    document.body.appendChild(backdrop);
  }

  const isDrawerOpen = () => !drawerElement.classList.contains('-translate-x-full');

  const openDrawer = () => {
    drawerElement.classList.remove('-translate-x-full');
    backdrop.classList.remove('hidden');
    document.body.style.overflow = 'hidden'; // Prevent body scroll
    toggleButton.setAttribute('aria-expanded', 'true');
  };

  const closeDrawer = () => {
    drawerElement.classList.add('-translate-x-full');
    backdrop.classList.add('hidden');
    document.body.style.overflow = ''; // Restore body scroll
    toggleButton.setAttribute('aria-expanded', 'false');
  };

  // Toggle button click
  toggleButton.addEventListener('click', (e) => {
    e.stopPropagation();
    // Prevent Flowbite's own drawer handler from also firing
    e.preventDefault();
    if (isDrawerOpen()) {
      closeDrawer();
    } else {
      openDrawer();
    }
  });

  // Close button click
  if (closeButton) {
    closeButton.addEventListener('click', (e) => {
      e.stopPropagation();
      closeDrawer();
    });
  }

  // Backdrop click to close
  backdrop.addEventListener('click', closeDrawer);

  // ESC key to close
  document.addEventListener('keydown', (e) => {
    if (e.key === 'Escape' && isDrawerOpen()) {
      closeDrawer();
    }
  });

  // Close drawer on navigation (LiveView link clicks inside the sidebar).
  // Uses a single delegated handler. On mobile, a sidebar link tap should
  // both navigate AND close the drawer — no second tap required.
  drawerElement.addEventListener('click', (e) => {
    const link = e.target.closest('a[data-phx-link]');
    if (link) {
      // Close immediately so the user sees the drawer slide away
      closeDrawer();
    }
  });

  // Touch gestures for swipe-to-close (mobile)
  let touchStartX = 0;

  drawerElement.addEventListener('touchstart', (e) => {
    touchStartX = e.changedTouches[0].screenX;
  }, { passive: true });

  drawerElement.addEventListener('touchend', (e) => {
    const touchEndX = e.changedTouches[0].screenX;
    const swipeThreshold = 100;
    // Swipe left to close
    if (touchStartX - touchEndX > swipeThreshold) {
      closeDrawer();
    }
  }, { passive: true });
}

// Initialize drawers on DOMContentLoaded. Our initializeDrawers() strips
// data-drawer-* attributes from the toggle button so Flowbite's own
// DOMContentLoaded handler will NOT find the drawer and create a conflicting
// second handler. The drawerInitialized guard prevents re-initialization on
// subsequent phx:page-loading-stop events.
// NOTE: phx:page-loading-stop re-init is handled in the single consolidated
// handler above (before initFlowbite) to prevent double-bind race conditions.
document.addEventListener('DOMContentLoaded', initializeDrawers);

// ============================================================================
// Flowbite Collapse Re-initialization for Sidebar Submenus
// ============================================================================

/**
 * Re-initialize Flowbite collapse toggles after LiveView DOM patches.
 *
 * Flowbite's `data-collapse-toggle` binds event listeners on initial page load.
 * After LiveView navigation (which patches the DOM), those listeners are lost.
 * This function rebinds them so sidebar submenus (OSINT, DD, Academy, Perimeter)
 * continue to expand/collapse correctly.
 */
function initializeCollapses() {
  const collapseToggles = document.querySelectorAll('[data-collapse-toggle]');

  collapseToggles.forEach(button => {
    // Skip if already initialized by us
    if (button.dataset.collapseInitialized) return;

    const targetId = button.getAttribute('data-collapse-toggle');
    const target = document.getElementById(targetId);

    if (!target) return;

    button.addEventListener('click', (e) => {
      e.preventDefault();

      if (target.classList.contains('hidden')) {
        target.classList.remove('hidden');
        button.setAttribute('aria-expanded', 'true');
      } else {
        target.classList.add('hidden');
        button.setAttribute('aria-expanded', 'false');
      }
    });

    // Remove data-collapse-toggle so Flowbite's initFlowbite() (which runs
    // on phx:page-loading-stop) does not add a conflicting second handler
    // that would cause double-toggle (expand then immediately collapse).
    button.dataset.collapseTarget = targetId;
    button.removeAttribute('data-collapse-toggle');
    button.dataset.collapseInitialized = 'true';
  });
}

// Initialize collapses on DOMContentLoaded so we strip data-collapse-toggle
// before Flowbite's own DOMContentLoaded handler can bind conflicting handlers.
// NOTE: phx:page-loading-stop re-init is handled in the single consolidated
// handler above (before initFlowbite) to prevent double-bind race conditions.
document.addEventListener('DOMContentLoaded', initializeCollapses);

