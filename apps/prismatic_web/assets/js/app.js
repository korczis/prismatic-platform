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

// REMOVED: Direct JavaScript navigation dropdown handlers that were interfering with LiveView phx-click
// Navigation dropdowns are now handled entirely by LiveView JS commands via phx-click={toggle_dropdown(@id)}
// See apps/prismatic_web/lib/prismatic_web/components/navigation.ex for the LiveView implementation

// Close dropdowns when clicking outside (this is safe and doesn't interfere with phx-click)
document.addEventListener('click', (e) => {
  const clickedDropdownButton = e.target.closest('[data-dropdown-toggle]');
  const clickedDropdownMenu = e.target.closest('[id$="-dropdown"], [id*="dropdown"]');

  // Only close dropdowns if clicking completely outside any dropdown UI
  if (!clickedDropdownButton && !clickedDropdownMenu) {
    // Find only OPEN dropdowns (not hidden)
    document
      .querySelectorAll('[id$="-dropdown"]:not(.hidden), [id*="dropdown"]:not(.hidden)')
      .forEach((dropdown) => {
        dropdown.classList.add('hidden');

        const button = document.querySelector(`[data-dropdown-toggle="${dropdown.id}"]`);
        if (button) {
          button.setAttribute('aria-expanded', 'false');
        }
      });
  }
});
