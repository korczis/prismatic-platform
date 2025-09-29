// Include phoenix_html to handle method=PUT/DELETE in forms and buttons.
import 'phoenix_html';

// Establish Phoenix Socket and LiveView configuration.
import { Socket } from 'phoenix';
import { LiveSocket } from 'phoenix_live_view';
import topbar from '../vendor/topbar';

// Import hooks
import Hooks from './hooks';

const csrfToken = document.querySelector("meta[name='csrf-token']").getAttribute('content');

const liveSocket = new LiveSocket('/live', Socket, {
  longPollFallbackMs: 2500,
  params: { _csrf_token: csrfToken },
  hooks: Hooks,
});

// Show progress bar on live navigation and form submits
topbar.config({ barColors: { 0: '#29d' }, shadowColor: 'rgba(0, 0, 0, .3)' });
window.addEventListener('phx:page-loading-start', (_info) => topbar.show(300));
window.addEventListener('phx:page-loading-stop', (_info) => topbar.hide());

// connect if there are any LiveViews on the page
liveSocket.connect();

// expose liveSocket on window for web console debug logs and latency simulation:
// >> liveSocket.enableDebug()
// >> liveSocket.enableLatencySim(1000)  // enabled for duration of browser session
// >> liveSocket.disableLatencySim()
window.liveSocket = liveSocket;

// DIRECT NAVIGATION DROPDOWN SYSTEM - NO HOOKS
function initNavigationDropdowns() {
  console.log('[DROPDOWN-DIRECT] Initializing navigation dropdowns...');

  // Find all dropdown toggle buttons
  const dropdownButtons = document.querySelectorAll('[data-dropdown-toggle]');
  console.log(`[DROPDOWN-DIRECT] Found ${dropdownButtons.length} dropdown buttons`);

  dropdownButtons.forEach((button, index) => {
    if (!button) {
      console.warn('[DROPDOWN-DIRECT] Skipping null button at index', index);
      return;
    }

    const targetId = button.getAttribute('data-dropdown-toggle');

    if (!targetId) {
      console.warn('[DROPDOWN-DIRECT] Button missing data-dropdown-toggle attribute:', button);
      return;
    }

    const dropdown = document.getElementById(targetId);

    if (!dropdown) {
      console.warn(`[DROPDOWN-DIRECT] Target dropdown element not found: ${targetId}`);
      return;
    }

    console.log(`[DROPDOWN-DIRECT] Setting up dropdown: ${targetId}`);

    // Remove any existing event listeners to prevent duplicates
    if (button._directDropdownHandler) {
      button.removeEventListener('click', button._directDropdownHandler);
      delete button._directDropdownHandler;
    }

    // Create click handler
    const clickHandler = (e) => {
      e.preventDefault();
      e.stopPropagation();

      console.log(`[DROPDOWN-DIRECT] Button clicked: ${targetId}`);

      // Get current visibility state
      const isCurrentlyHidden = dropdown.classList.contains('hidden');
      console.log(`[DROPDOWN-DIRECT] ${targetId} is currently hidden: ${isCurrentlyHidden}`);

      // Close all other dropdowns first
      document.querySelectorAll('[id$="-dropdown"], [id*="dropdown"]').forEach((otherDropdown) => {
        if (!otherDropdown || otherDropdown.id === targetId) {
          return;
        }

        if (!otherDropdown.classList.contains('hidden')) {
          console.log(`[DROPDOWN-DIRECT] Closing other dropdown: ${otherDropdown.id}`);
          otherDropdown.classList.add('hidden');
        }

        // Update corresponding button state
        const otherButton = document.querySelector(`[data-dropdown-toggle="${otherDropdown.id}"]`);
        if (otherButton) {
          otherButton.setAttribute('aria-expanded', 'false');
        }
      });

      // Toggle current dropdown
      if (isCurrentlyHidden) {
        console.log(`[DROPDOWN-DIRECT] Opening dropdown: ${targetId}`);
        dropdown.classList.remove('hidden');
        button.setAttribute('aria-expanded', 'true');
      } else {
        console.log(`[DROPDOWN-DIRECT] Closing dropdown: ${targetId}`);
        dropdown.classList.add('hidden');
        button.setAttribute('aria-expanded', 'false');
      }
    };

    // Attach event listener with reference for later cleanup
    button._directDropdownHandler = clickHandler;
    button.addEventListener('click', clickHandler);

    // Initialize ARIA attributes
    button.setAttribute('aria-expanded', 'false');
    button.setAttribute('aria-haspopup', 'true');

    // Set up dropdown links with proper navigation handling
    const dropdownLinks = dropdown.querySelectorAll('a, [navigate]');
    console.log(`[DROPDOWN-DIRECT] Setting up ${dropdownLinks.length} links in ${targetId}`);

    dropdownLinks.forEach((link) => {
      // Remove existing handler if present
      if (link._directNavHandler) {
        link.removeEventListener('click', link._directNavHandler);
        delete link._directNavHandler;
      }

      // Create navigation handler
      link._directNavHandler = (evt) => {
        console.log(`[DROPDOWN-DIRECT] Link clicked in ${targetId}, will close dropdown`);

        // Close dropdown after navigation
        setTimeout(() => {
          dropdown.classList.add('hidden');
          button.setAttribute('aria-expanded', 'false');
          console.log(`[DROPDOWN-DIRECT] Closed dropdown after navigation: ${targetId}`);
        }, 100);
      };

      link.addEventListener('click', link._directNavHandler);
    });
  });

  // Global click handler for closing dropdowns
  if (!document._directGlobalDropdownHandler) {
    document._directGlobalDropdownHandler = (e) => {
      // Check if click is on a dropdown toggle or inside a dropdown
      const clickedDropdownToggle = e.target.closest('[data-dropdown-toggle]');
      const clickedDropdownMenu = e.target.closest('[id$="-dropdown"], [id*="dropdown"]');

      // If click is outside both toggle buttons and dropdown menus, close all dropdowns
      if (!clickedDropdownToggle && !clickedDropdownMenu) {
        let closedAny = false;

        document.querySelectorAll('[id$="-dropdown"], [id*="dropdown"]').forEach((dropdown) => {
          if (!dropdown || dropdown.classList.contains('hidden')) {
            return;
          }

          console.log(`[DROPDOWN-DIRECT] Closing dropdown via outside click: ${dropdown.id}`);
          dropdown.classList.add('hidden');

          const button = document.querySelector(`[data-dropdown-toggle="${dropdown.id}"]`);
          if (button) {
            button.setAttribute('aria-expanded', 'false');
          }

          closedAny = true;
        });

        if (closedAny) {
          console.log('[DROPDOWN-DIRECT] Closed dropdowns due to outside click');
        }
      }
    };

    // Attach global click handler
    document.addEventListener('click', document._directGlobalDropdownHandler);
    console.log('[DROPDOWN-DIRECT] Global click handler attached');
  }

  console.log('[DROPDOWN-DIRECT] Navigation dropdowns initialization complete');
}

// MULTIPLE INITIALIZATION STRATEGIES FOR LIVEVIEW COMPATIBILITY

// 1. Initialize dropdowns on page load
document.addEventListener('DOMContentLoaded', () => {
  console.log('[DROPDOWN] DOM Content Loaded - initializing dropdowns');
  initNavigationDropdowns();
});

// 2. Re-initialize dropdowns after LiveView updates
window.addEventListener('phx:update', () => {
  console.log('[DROPDOWN] LiveView update detected - re-initializing dropdowns');
  setTimeout(initNavigationDropdowns, 50);
});

// 3. Re-initialize after page is fully loaded (backup)
window.addEventListener('load', () => {
  console.log('[DROPDOWN] Window load complete - ensuring dropdowns are initialized');
  setTimeout(initNavigationDropdowns, 100);
});

// 4. Phoenix-specific events (if available)
window.addEventListener('phx:page-loading-stop', () => {
  console.log('[DROPDOWN] Phoenix page loading stopped - re-initializing dropdowns');
  setTimeout(initNavigationDropdowns, 100);
});

// 5. Mutation observer for dynamic content (aggressive approach)
function setupDropdownMutationObserver() {
  const observer = new MutationObserver((mutations) => {
    let needsReinit = false;

    mutations.forEach((mutation) => {
      if (mutation.type === 'childList') {
        mutation.addedNodes.forEach((node) => {
          if (node.nodeType === Node.ELEMENT_NODE) {
            // Check if added node contains dropdown elements
            if (
              node.matches &&
              (node.matches('[data-dropdown-toggle]') ||
                node.matches('[id*="dropdown"]') ||
                node.querySelector('[data-dropdown-toggle]') ||
                node.querySelector('[id*="dropdown"]'))
            ) {
              needsReinit = true;
            }
          }
        });
      }
    });

    if (needsReinit) {
      console.log('[DROPDOWN] DOM mutation detected - re-initializing dropdowns');
      setTimeout(initNavigationDropdowns, 50);
    }
  });

  // Observe the entire document for changes
  observer.observe(document.body, {
    childList: true,
    subtree: true,
  });

  console.log('[DROPDOWN] Mutation observer set up for dynamic content');
}

// Set up mutation observer after DOM is ready
document.addEventListener('DOMContentLoaded', setupDropdownMutationObserver);
