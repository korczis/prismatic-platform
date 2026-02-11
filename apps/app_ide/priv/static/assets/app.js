// AppIde - LiveView Client with Socket Initialization
//
// Phoenix and Phoenix LiveView are loaded from CDN in the root layout.
// This file initializes the LiveSocket connection, registers hooks,
// and provides error handling with reconnection logic.

(function () {
  "use strict";

  // ---------------------------------------------------------------------------
  // Guard: Ensure Phoenix and LiveView globals are available from CDN scripts
  // ---------------------------------------------------------------------------

  if (typeof window.Phoenix === "undefined" || typeof window.LiveView === "undefined") {
    console.error(
      "[AppIde] Phoenix or LiveView not loaded. " +
      "Ensure CDN scripts are included before app.js."
    );
    return;
  }

  var Socket = window.Phoenix.Socket;
  var LiveSocket = window.LiveView.LiveSocket;

  // ---------------------------------------------------------------------------
  // Hooks
  // ---------------------------------------------------------------------------

  var Hooks = {};

  /**
   * ScrollBottom hook - auto-scrolls a container to the bottom when new
   * content is appended (used by the Claude output stream panel).
   *
   * Behavior:
   * - On mount: scrolls to bottom immediately.
   * - On DOM update: scrolls to bottom only if the user was already near
   *   the bottom (within 80px threshold), preserving manual scroll position
   *   when the user is reading earlier output.
   * - Respects a data-auto-scroll="false" attribute to disable.
   */
  Hooks.ScrollBottom = {
    _isNearBottom: function () {
      var threshold = 80;
      return (
        this.el.scrollHeight - this.el.scrollTop - this.el.clientHeight < threshold
      );
    },

    _scrollToBottom: function () {
      this.el.scrollTop = this.el.scrollHeight;
    },

    mounted: function () {
      this._userNearBottom = true;

      this.el.addEventListener("scroll", function () {
        this._userNearBottom = this._isNearBottom();
      }.bind(this));

      this._scrollToBottom();
    },

    updated: function () {
      if (this.el.dataset.autoScroll === "false") {
        return;
      }

      if (this._userNearBottom) {
        this._scrollToBottom();
      }
    }
  };

  /**
   * FlashAutoDismiss hook - automatically hides flash messages after a delay.
   */
  Hooks.FlashAutoDismiss = {
    mounted: function () {
      var el = this.el;
      var delay = parseInt(el.dataset.dismissAfter, 10) || 5000;

      this._timeout = setTimeout(function () {
        el.style.transition = "opacity 300ms ease-out";
        el.style.opacity = "0";
        setTimeout(function () {
          el.style.display = "none";
        }, 300);
      }, delay);
    },

    destroyed: function () {
      if (this._timeout) {
        clearTimeout(this._timeout);
      }
    }
  };

  // Expose hooks globally so they can be extended by other scripts if needed
  window.Hooks = Hooks;

  // ---------------------------------------------------------------------------
  // LiveSocket Initialization
  // ---------------------------------------------------------------------------

  var csrfTokenMeta = document.querySelector("meta[name='csrf-token']");
  var csrfToken = csrfTokenMeta ? csrfTokenMeta.getAttribute("content") : "";

  var liveSocket = new LiveSocket("/live", Socket, {
    longPollFallbackMs: 2500,
    params: { _csrf_token: csrfToken },
    hooks: Hooks,
    timeout: 45000,
    // Alpine.js integration: pass Alpine to dom option if available
    dom: {
      onBeforeElUpdated: function (fromEl, toEl) {
        // Preserve Alpine.js state across LiveView patches
        if (fromEl._x_dataStack) {
          window.Alpine && window.Alpine.clone(fromEl, toEl);
        }
      }
    }
  });

  // ---------------------------------------------------------------------------
  // Connection Management & Error Handling
  // ---------------------------------------------------------------------------

  // Track connection state for UI feedback
  var connectionState = {
    connected: false,
    reconnectAttempts: 0,
    maxReconnectAttempts: 20,
    lastError: null
  };

  // Progress bar on navigation / form submission
  window.addEventListener("phx:page-loading-start", function (_info) {
    document.body.classList.add("phx-loading");
  });

  window.addEventListener("phx:page-loading-stop", function (_info) {
    document.body.classList.remove("phx-loading");
  });

  // Handle server-pushed events
  window.addEventListener("phx:ide:flash", function (event) {
    // Server can push flash messages via push_event
    var detail = event.detail || {};
    if (detail.message) {
      console.info("[AppIde] Server flash:", detail.kind, detail.message);
    }
  });

  // ---------------------------------------------------------------------------
  // Connect
  // ---------------------------------------------------------------------------

  liveSocket.connect();

  // Bind socket lifecycle events after connect() to ensure getSocket() is safe
  try {
    var socket = liveSocket.getSocket();

    socket.onOpen(function () {
      connectionState.connected = true;
      connectionState.reconnectAttempts = 0;
      connectionState.lastError = null;
      document.body.classList.remove("phx-disconnected");
      document.body.classList.add("phx-connected");
    });

    socket.onClose(function () {
      connectionState.connected = false;
      document.body.classList.remove("phx-connected");
      document.body.classList.add("phx-disconnected");
    });

    socket.onError(function (error) {
      connectionState.lastError = error;
      connectionState.reconnectAttempts += 1;

      if (connectionState.reconnectAttempts >= connectionState.maxReconnectAttempts) {
        console.error(
          "[AppIde] Max reconnection attempts reached (" +
          connectionState.maxReconnectAttempts +
          "). Reloading page."
        );
        window.location.reload();
      }
    });
  } catch (e) {
    console.warn("[AppIde] Could not bind socket lifecycle events:", e.message);
  }

  // ---------------------------------------------------------------------------
  // Keyboard Shortcuts
  // ---------------------------------------------------------------------------

  document.addEventListener("keydown", function (e) {
    // Ctrl+S / Cmd+S - prevent default browser save
    if ((e.ctrlKey || e.metaKey) && e.key === "s") {
      e.preventDefault();
    }

    // Ctrl+` / Cmd+` - toggle terminal
    if ((e.ctrlKey || e.metaKey) && e.key === "`") {
      e.preventDefault();
      var terminalBtn = document.querySelector("[phx-click='toggle_terminal']");
      if (terminalBtn) terminalBtn.click();
    }

    // Ctrl+B / Cmd+B - toggle sidebar
    if ((e.ctrlKey || e.metaKey) && e.key === "b") {
      e.preventDefault();
      var sidebarBtn = document.querySelector("[phx-click='toggle_sidebar']");
      if (sidebarBtn) sidebarBtn.click();
    }

    // Ctrl+J / Cmd+J - toggle Claude panel
    if ((e.ctrlKey || e.metaKey) && e.key === "j") {
      e.preventDefault();
      var claudeBtn = document.querySelector("[phx-click='toggle_claude_panel']");
      if (claudeBtn) claudeBtn.click();
    }
  });

  // ---------------------------------------------------------------------------
  // Debug / Development Utilities
  // ---------------------------------------------------------------------------

  // Expose liveSocket on window for console debugging:
  //   liveSocket.enableDebug()
  //   liveSocket.enableLatencySim(1000)
  //   liveSocket.disableLatencySim()
  window.liveSocket = liveSocket;

  // Expose connection state for diagnostics
  window.ideConnectionState = connectionState;
})();
