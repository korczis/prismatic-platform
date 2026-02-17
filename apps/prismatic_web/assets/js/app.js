// Include phoenix_html to handle method=PUT/DELETE in forms and buttons.
import 'phoenix_html';
import 'flowbite';
import Chart from 'chart.js/auto';
// Establish Phoenix Socket and LiveView configuration.
import { Socket } from 'phoenix';
import { LiveSocket } from 'phoenix_live_view';
import topbar from '../vendor/topbar';

// Expose Chart.js globally BEFORE importing hooks that depend on it
window.Chart = Chart;

// Import hooks (now Chart.js is available globally)
import Hooks from './hooks';
import './singularity-hooks';
import './operations-hooks';
import { MirrorTest } from './mirror_test';
import LearnHooks from './learn_hooks';

const csrfToken = document.querySelector("meta[name='csrf-token']").getAttribute('content');

const liveSocket = new LiveSocket('/live', Socket, {
  longPollFallbackMs: 2500,
  params: { _csrf_token: csrfToken },
  hooks: { ...Hooks, ...LearnHooks },
  timeout: 30000, // Increase push event timeout to 30 seconds for VET modal loading
});

// Show progress bar on live navigation and form submits
topbar.config({ barColors: { 0: '#29d' }, shadowColor: 'rgba(0, 0, 0, .3)' });
window.addEventListener('phx:page-loading-start', (_info) => topbar.show(300));
window.addEventListener('phx:page-loading-stop', (_info) => topbar.hide());

// ARCHER SUPREME: Enhanced error handling for VET modal crashes
liveSocket.on('phx:error', (error) => {
  console.error('ARCHER: LiveSocket error detected:', error);

  // Check if error is related to VET modal operations
  if (error && error.type && error.type.includes('vetting')) {
    console.error('ARCHER: VET modal error - attempting graceful recovery');

    // Try to close any open modals to prevent UI freeze
    const modals = [
      'vetting-loading-modal',
      'vetting-error-modal',
      'vetting-detail-modal'
    ];

    modals.forEach(modalId => {
      const modal = document.getElementById(modalId);
      if (modal) {
        modal.style.display = 'none';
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

// connect if there are any LiveViews on the page
liveSocket.connect();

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

// expose liveSocket on window for web console debug logs and latency simulation:
// >> liveSocket.enableDebug()
// >> liveSocket.enableLatencySim(1000)  // enabled for duration of browser session
// >> liveSocket.disableLatencySim()
window.liveSocket = liveSocket;

// Expose MirrorTest for browser console testing
window.MirrorTest = MirrorTest;
window.Phoenix = {Socket}; // Expose Phoenix.Socket for WebSocket testing

// REMOVED: Direct JavaScript navigation dropdown handlers that were interfering with LiveView phx-click
// Navigation dropdowns are now handled entirely by LiveView JS commands via phx-click={toggle_dropdown(@id)}
// See apps/prismatic_web/lib/prismatic_web/components/navigation.ex for the LiveView implementation

// Enhanced dropdown management with improved functionality
document.addEventListener('click', (e) => {
  // Handle dropdown button clicks
  const clickedDropdownButton = e.target.closest('[data-dropdown-toggle]');

  if (clickedDropdownButton) {
    e.preventDefault();
    const targetId = clickedDropdownButton.getAttribute('data-dropdown-toggle');
    const targetDropdown = document.getElementById(targetId);

    if (targetDropdown) {
      const isOpen = !targetDropdown.classList.contains('hidden');

      // Close all other dropdowns first
      closeAllDropdowns();

      // Toggle the clicked dropdown
      if (!isOpen) {
        openDropdown(targetDropdown, clickedDropdownButton);
      }
    } else {
      // Log warning only if element is truly missing (not just a reference issue)
      console.debug(`Dropdown element with id '${targetId}' not found (may be dynamically loaded)`);
    }
    return;
  }

  // Close dropdowns when clicking outside
  const clickedInsideDropdown = e.target.closest('[id$="-menu"], [id*="dropdown"]');
  if (!clickedInsideDropdown) {
    closeAllDropdowns();
  }
});

// Enhanced dropdown functions with animations and accessibility
function openDropdown(dropdown, button) {
  dropdown.classList.remove('hidden', 'opacity-0', 'scale-95', 'pointer-events-none');
  dropdown.classList.add('opacity-100', 'scale-100');

  if (button) {
    button.setAttribute('aria-expanded', 'true');
  }

  // Focus first menu item for keyboard navigation
  setTimeout(() => {
    const firstMenuItem = dropdown.querySelector('[role="menuitem"]');
    if (firstMenuItem) {
      firstMenuItem.setAttribute('tabindex', '0');
    }
  }, 100);
}

function closeAllDropdowns() {
  document.querySelectorAll('[id$="-menu"], [id*="dropdown"]').forEach((dropdown) => {
    if (!dropdown.classList.contains('hidden')) {
      dropdown.classList.add('hidden', 'opacity-0', 'scale-95', 'pointer-events-none');
      dropdown.classList.remove('opacity-100', 'scale-100');

      const button = document.querySelector(`[data-dropdown-toggle="${dropdown.id}"]`);
      if (button) {
        button.setAttribute('aria-expanded', 'false');
      }

      // Reset menu item tabindex
      dropdown.querySelectorAll('[role="menuitem"]').forEach((item) => {
        item.setAttribute('tabindex', '-1');
      });
    }
  });
}

// Enhanced keyboard navigation for dropdowns
document.addEventListener('keydown', (e) => {
  if (e.key === 'Escape') {
    closeAllDropdowns();
    return;
  }

  // Handle keyboard navigation in open dropdowns
  const openDropdown = document.querySelector('[id$="-menu"]:not(.hidden), [id*="dropdown"]:not(.hidden)');
  if (!openDropdown) return;

  const menuItems = Array.from(openDropdown.querySelectorAll('[role="menuitem"]'));
  const currentFocusIndex = menuItems.findIndex(item => item.getAttribute('tabindex') === '0');

  let nextIndex = currentFocusIndex;

  switch (e.key) {
    case 'ArrowDown':
      e.preventDefault();
      nextIndex = (currentFocusIndex + 1) % menuItems.length;
      break;
    case 'ArrowUp':
      e.preventDefault();
      nextIndex = (currentFocusIndex - 1 + menuItems.length) % menuItems.length;
      break;
    case 'Home':
      e.preventDefault();
      nextIndex = 0;
      break;
    case 'End':
      e.preventDefault();
      nextIndex = menuItems.length - 1;
      break;
    case 'Enter':
    case ' ':
      if (currentFocusIndex >= 0) {
        e.preventDefault();
        menuItems[currentFocusIndex].click();
      }
      return;
  }

  // Update focus
  if (nextIndex !== currentFocusIndex && nextIndex >= 0) {
    menuItems.forEach((item, index) => {
      item.setAttribute('tabindex', index === nextIndex ? '0' : '-1');
    });
    menuItems[nextIndex].focus();
  }
});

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

// Re-initialize after LiveView updates (e.g., navigation)
window.addEventListener('phx:page-loading-stop', () => {
  setTimeout(initializeCarousels, 50);
});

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

  const drawerId = drawerElement.id;
  const toggleButton = document.querySelector(`[data-drawer-target="${drawerId}"]`) || document.querySelector(`[data-drawer-toggle="${drawerId}"]`);
  const closeButton = document.querySelector(`[data-drawer-hide="${drawerId}"]`);

  if (!toggleButton) return;

  // Create overlay backdrop
  let backdrop = document.getElementById('drawer-backdrop');
  if (!backdrop) {
    backdrop = document.createElement('div');
    backdrop.id = 'drawer-backdrop';
    backdrop.className = 'fixed inset-0 z-30 bg-gray-900/50 dark:bg-gray-900/80 hidden';
    document.body.appendChild(backdrop);
  }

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
    if (drawerElement.classList.contains('-translate-x-full')) {
      openDrawer();
    } else {
      closeDrawer();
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
    if (e.key === 'Escape' && !drawerElement.classList.contains('-translate-x-full')) {
      closeDrawer();
    }
  });

  // Close drawer on navigation (LiveView link clicks)
  document.addEventListener('click', (e) => {
    const link = e.target.closest('a[href]');
    if (link && drawerElement.contains(link)) {
      // Small delay to allow LiveView navigation to start
      setTimeout(closeDrawer, 100);
    }
  });

  // Touch gestures for swipe-to-close (mobile)
  let touchStartX = 0;
  let touchEndX = 0;

  drawerElement.addEventListener('touchstart', (e) => {
    touchStartX = e.changedTouches[0].screenX;
  }, { passive: true });

  drawerElement.addEventListener('touchend', (e) => {
    touchEndX = e.changedTouches[0].screenX;
    handleDrawerSwipe();
  }, { passive: true });

  const handleDrawerSwipe = () => {
    const swipeThreshold = 100;
    const diff = touchStartX - touchEndX;

    // Swipe left to close
    if (diff > swipeThreshold) {
      closeDrawer();
    }
  };
}

// Initialize drawers on page load
document.addEventListener('DOMContentLoaded', initializeDrawers);

// Re-initialize after LiveView updates
window.addEventListener('phx:page-loading-stop', () => {
  setTimeout(initializeDrawers, 50);
});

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
      e.stopPropagation();

      if (target.classList.contains('hidden')) {
        target.classList.remove('hidden');
        button.setAttribute('aria-expanded', 'true');
      } else {
        target.classList.add('hidden');
        button.setAttribute('aria-expanded', 'false');
      }
    });

    button.dataset.collapseInitialized = 'true';
  });
}

// Initialize collapses on page load
document.addEventListener('DOMContentLoaded', initializeCollapses);

// Re-initialize after LiveView updates (critical for sidebar submenu toggles)
window.addEventListener('phx:page-loading-stop', () => {
  setTimeout(initializeCollapses, 50);
});

