// AppIde - LiveView Client with Socket Initialization
//
// Phoenix and Phoenix LiveView are loaded from CDN in the root layout.
// This file initializes the LiveSocket connection, registers hooks,
// and provides error handling with reconnection logic.
//
// Enhanced with:
// - Keyboard navigation and shortcuts
// - Connection state management with visual feedback
// - Theme persistence
// - Focus management for accessibility
// - Mobile-first touch event handling
// - Viewport reporting for adaptive UI
// - Device detection
// - Swipe gesture recognition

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
  // Device Detection
  // ---------------------------------------------------------------------------

  var DeviceInfo = {
    isMobile: /iPhone|iPod|Android.*Mobile|Windows Phone|BlackBerry|Opera Mini|IEMobile/i.test(navigator.userAgent),
    isTablet: /iPad|Android(?!.*Mobile)|Tablet|Kindle|Silk/i.test(navigator.userAgent),
    isIOS: /iPhone|iPad|iPod/i.test(navigator.userAgent),
    isAndroid: /Android/i.test(navigator.userAgent),
    isMac: navigator.platform.toUpperCase().indexOf("MAC") >= 0,
    hasTouchScreen: ("ontouchstart" in window) || (navigator.maxTouchPoints > 0),
    supportsHover: window.matchMedia("(hover: hover)").matches,
    viewportWidth: window.innerWidth,
    viewportHeight: window.innerHeight,

    getClass: function () {
      if (this.viewportWidth < 640 || this.isMobile) return "mobile";
      if (this.viewportWidth < 1024 || this.isTablet) return "tablet";
      return "desktop";
    },

    update: function () {
      this.viewportWidth = window.innerWidth;
      this.viewportHeight = window.innerHeight;
    }
  };

  // Set device class on body for CSS targeting
  document.body.dataset.device = DeviceInfo.getClass();
  if (DeviceInfo.hasTouchScreen) {
    document.body.classList.add("touch-device");
  }

  // Update on resize with debounce
  var resizeTimer;
  window.addEventListener("resize", function () {
    clearTimeout(resizeTimer);
    resizeTimer = setTimeout(function () {
      DeviceInfo.update();
      document.body.dataset.device = DeviceInfo.getClass();
    }, 150);
  });

  // Expose for debugging
  window.AppIdeDevice = DeviceInfo;

  // ---------------------------------------------------------------------------
  // Hooks
  // ---------------------------------------------------------------------------

  var Hooks = {};

  /**
   * ScrollBottom hook - auto-scrolls a container to the bottom when new
   * content is appended (used by the Claude output stream and terminal).
   *
   * Behavior:
   * - On mount: scrolls to bottom immediately.
   * - On DOM update: scrolls to bottom only if the user was already near
   *   the bottom (within 80px threshold), preserving manual scroll position.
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
        requestAnimationFrame(function () {
          this._scrollToBottom();
        }.bind(this));
      }
    }
  };

  /**
   * FlashAutoDismiss hook - automatically hides flash messages after a delay.
   * Enhanced with smooth animation and pause-on-hover.
   */
  Hooks.FlashAutoDismiss = {
    mounted: function () {
      var el = this.el;
      var delay = parseInt(el.dataset.dismissAfter, 10) || 5000;
      var paused = false;

      el.addEventListener("mouseenter", function () {
        paused = true;
      });

      el.addEventListener("mouseleave", function () {
        paused = false;
        scheduleHide();
      });

      var scheduleHide = function () {
        this._timeout = setTimeout(function () {
          if (paused) return;
          el.style.transition = "opacity 200ms ease-out, transform 200ms ease-out";
          el.style.opacity = "0";
          el.style.transform = "translateX(16px)";
          setTimeout(function () {
            el.style.display = "none";
          }, 200);
        }, delay);
      }.bind(this);

      scheduleHide();
    },

    destroyed: function () {
      if (this._timeout) {
        clearTimeout(this._timeout);
      }
    }
  };

  /**
   * FocusTrap hook - traps focus within a modal/dialog element.
   * Used for the keyboard shortcuts overlay.
   */
  Hooks.FocusTrap = {
    mounted: function () {
      var el = this.el;
      var focusableElements = el.querySelectorAll(
        'button, [href], input, select, textarea, [tabindex]:not([tabindex="-1"])'
      );
      var firstFocusable = focusableElements[0];
      var lastFocusable = focusableElements[focusableElements.length - 1];

      if (firstFocusable) {
        firstFocusable.focus();
      }

      this._handler = function (e) {
        if (e.key === "Tab") {
          if (e.shiftKey) {
            if (document.activeElement === firstFocusable) {
              e.preventDefault();
              lastFocusable.focus();
            }
          } else {
            if (document.activeElement === lastFocusable) {
              e.preventDefault();
              firstFocusable.focus();
            }
          }
        }
      };

      el.addEventListener("keydown", this._handler);
    },

    destroyed: function () {
      if (this._handler) {
        this.el.removeEventListener("keydown", this._handler);
      }
    }
  };

  /**
   * ViewportReporter hook - reports viewport dimensions to the LiveView
   * for adaptive UI decisions.
   *
   * Sends viewport_width and viewport_height on mount and resize.
   */
  Hooks.ViewportReporter = {
    mounted: function () {
      this._reportViewport();

      this._resizeHandler = function () {
        clearTimeout(this._debounce);
        this._debounce = setTimeout(function () {
          this._reportViewport();
        }.bind(this), 250);
      }.bind(this);

      window.addEventListener("resize", this._resizeHandler);
    },

    _reportViewport: function () {
      this.pushEvent("viewport_changed", {
        width: window.innerWidth,
        height: window.innerHeight,
        device_class: DeviceInfo.getClass(),
        touch_enabled: DeviceInfo.hasTouchScreen,
        orientation: window.innerWidth > window.innerHeight ? "landscape" : "portrait"
      });
    },

    destroyed: function () {
      window.removeEventListener("resize", this._resizeHandler);
      if (this._debounce) clearTimeout(this._debounce);
    }
  };

  /**
   * TouchSwipe hook - detects swipe gestures on an element.
   *
   * Dispatches custom events:
   * - swipe-left: swipe from right to left (threshold: 60px)
   * - swipe-right: swipe from left to right
   * - swipe-up: swipe from bottom to top
   * - swipe-down: swipe from top to bottom
   * - long-press: press and hold for 500ms
   */
  Hooks.TouchSwipe = {
    mounted: function () {
      var el = this.el;
      var startX = 0;
      var startY = 0;
      var startTime = 0;
      var longPressTimer = null;
      var threshold = 60;
      var longPressDelay = 500;

      el.addEventListener("touchstart", function (e) {
        startX = e.touches[0].clientX;
        startY = e.touches[0].clientY;
        startTime = Date.now();

        longPressTimer = setTimeout(function () {
          el.dispatchEvent(new CustomEvent("long-press", {
            bubbles: true,
            detail: { x: startX, y: startY }
          }));
        }, longPressDelay);
      }, { passive: true });

      el.addEventListener("touchmove", function () {
        // Cancel long press if finger moves
        if (longPressTimer) {
          clearTimeout(longPressTimer);
          longPressTimer = null;
        }
      }, { passive: true });

      el.addEventListener("touchend", function (e) {
        if (longPressTimer) {
          clearTimeout(longPressTimer);
          longPressTimer = null;
        }

        var endX = e.changedTouches[0].clientX;
        var endY = e.changedTouches[0].clientY;
        var dx = endX - startX;
        var dy = endY - startY;
        var elapsed = Date.now() - startTime;

        // Only register swipes that are fast enough (<500ms)
        if (elapsed > 500) return;

        if (Math.abs(dx) > Math.abs(dy) && Math.abs(dx) > threshold) {
          if (dx > 0) {
            el.dispatchEvent(new CustomEvent("swipe-right", { bubbles: true }));
          } else {
            el.dispatchEvent(new CustomEvent("swipe-left", { bubbles: true }));
          }
        } else if (Math.abs(dy) > Math.abs(dx) && Math.abs(dy) > threshold) {
          if (dy > 0) {
            el.dispatchEvent(new CustomEvent("swipe-down", { bubbles: true }));
          } else {
            el.dispatchEvent(new CustomEvent("swipe-up", { bubbles: true }));
          }
        }
      }, { passive: true });
    }
  };

  /**
   * MobilePanel hook - manages mobile panel visibility with swipe gestures.
   *
   * Supports swiping between panels and handles panel transitions.
   */
  Hooks.MobilePanel = {
    mounted: function () {
      var el = this.el;
      var self = this;

      el.addEventListener("swipe-left", function () {
        self.pushEvent("mobile_swipe", { direction: "left" });
      });

      el.addEventListener("swipe-right", function () {
        self.pushEvent("mobile_swipe", { direction: "right" });
      });
    }
  };

  /**
   * MonacoEditor hook - integrates Monaco Editor for code editing.
   *
   * Loads Monaco from CDN on first mount, creates an editor instance,
   * and handles content updates and save events.
   */
  Hooks.MonacoEditor = {
    mounted: function () {
      var el = this.el;
      var self = this;
      var path = el.dataset.path || "";
      var content = el.dataset.content || "";

      // Language detection from file extension
      var ext = path.split(".").pop() || "";
      var languageMap = {
        ex: "elixir", exs: "elixir", heex: "html", eex: "html",
        js: "javascript", ts: "typescript", jsx: "javascript", tsx: "typescript",
        json: "json", md: "markdown", html: "html", css: "css",
        py: "python", rb: "ruby", rs: "rust", go: "go",
        sh: "shell", bash: "shell", zsh: "shell",
        yml: "yaml", yaml: "yaml", toml: "toml",
        sql: "sql", xml: "xml", lean: "plaintext",
        lock: "plaintext", txt: "plaintext"
      };
      var language = languageMap[ext] || "plaintext";

      function initEditor() {
        if (!window.monaco) {
          // Retry if Monaco is not loaded yet
          setTimeout(initEditor, 100);
          return;
        }

        // Clear any loading state
        el.innerHTML = "";

        self._editor = window.monaco.editor.create(el, {
          value: content,
          language: language,
          theme: "vs-dark",
          fontSize: 13,
          fontFamily: "'JetBrains Mono', 'Fira Code', 'Cascadia Code', Menlo, Monaco, monospace",
          fontLigatures: true,
          minimap: { enabled: false },
          lineNumbers: "on",
          wordWrap: "on",
          scrollBeyondLastLine: false,
          automaticLayout: true,
          tabSize: 2,
          renderWhitespace: "selection",
          padding: { top: 8, bottom: 8 },
          scrollbar: {
            verticalScrollbarSize: 6,
            horizontalScrollbarSize: 6
          },
          overviewRulerBorder: false,
          hideCursorInOverviewRuler: true,
          renderLineHighlight: "line",
          cursorBlinking: "smooth",
          cursorSmoothCaretAnimation: "on",
          smoothScrolling: true,
          bracketPairColorization: { enabled: true },
          guides: { bracketPairs: true, indentation: true }
        });

        // Save on Ctrl+S / Cmd+S
        self._editor.addCommand(
          window.monaco.KeyMod.CtrlCmd | window.monaco.KeyCode.KeyS,
          function () {
            var currentValue = self._editor.getValue();
            self.pushEvent("save_file", { path: path, value: currentValue });
          }
        );

        // Track content changes for dirty state
        self._editor.onDidChangeModelContent(function () {
          self.pushEvent("editor_content_changed", {
            path: path,
            value: self._editor.getValue()
          });
        });
      }

      // Load Monaco if not already available
      if (!window.monaco && !window._monacoLoading) {
        window._monacoLoading = true;
        var loaderScript = document.createElement("script");
        loaderScript.src = "https://cdn.jsdelivr.net/npm/monaco-editor@0.45.0/min/vs/loader.js";
        loaderScript.onload = function () {
          window.require.config({
            paths: { vs: "https://cdn.jsdelivr.net/npm/monaco-editor@0.45.0/min/vs" }
          });
          window.require(["vs/editor/editor.main"], function () {
            window._monacoLoading = false;
            initEditor();
          });
        };
        document.head.appendChild(loaderScript);
      } else {
        initEditor();
      }
    },

    updated: function () {
      var newContent = this.el.dataset.content || "";
      var newPath = this.el.dataset.path || "";

      if (this._editor) {
        var currentContent = this._editor.getValue();

        // Only update if content actually changed (prevents cursor jump)
        if (currentContent !== newContent) {
          this._editor.setValue(newContent);
        }

        // Update language if file changed
        var ext = newPath.split(".").pop() || "";
        var languageMap = {
          ex: "elixir", exs: "elixir", heex: "html", eex: "html",
          js: "javascript", ts: "typescript", json: "json", md: "markdown",
          html: "html", css: "css", py: "python", rs: "rust", go: "go",
          yml: "yaml", yaml: "yaml", sh: "shell"
        };
        var lang = languageMap[ext] || "plaintext";
        var model = this._editor.getModel();
        if (model) {
          window.monaco.editor.setModelLanguage(model, lang);
        }
      }
    },

    destroyed: function () {
      if (this._editor) {
        this._editor.dispose();
        this._editor = null;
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
    params: {
      _csrf_token: csrfToken,
      viewport_width: window.innerWidth,
      viewport_height: window.innerHeight,
      device_class: DeviceInfo.getClass(),
      touch_enabled: DeviceInfo.hasTouchScreen
    },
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

  var connectionState = {
    connected: false,
    reconnectAttempts: 0,
    maxReconnectAttempts: 20,
    lastError: null,
    lastConnectedAt: null
  };

  function updateConnectionUI(connected) {
    if (connected) {
      document.body.classList.remove("phx-disconnected");
      document.body.classList.add("phx-connected");
    } else {
      document.body.classList.remove("phx-connected");
      document.body.classList.add("phx-disconnected");
    }
  }

  // Progress bar on navigation / form submission
  window.addEventListener("phx:page-loading-start", function (_info) {
    document.body.classList.add("phx-loading");
  });

  window.addEventListener("phx:page-loading-stop", function (_info) {
    document.body.classList.remove("phx-loading");
  });

  // Handle server-pushed events
  window.addEventListener("phx:ide:flash", function (event) {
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
      connectionState.lastConnectedAt = new Date();
      updateConnectionUI(true);
    });

    socket.onClose(function () {
      connectionState.connected = false;
      updateConnectionUI(false);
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
  // Keyboard Shortcuts (desktop only, hidden on touch devices)
  // ---------------------------------------------------------------------------

  function isModKey(e) {
    return DeviceInfo.isMac ? e.metaKey : e.ctrlKey;
  }

  document.addEventListener("keydown", function (e) {
    // Escape key - close modals/overlays
    if (e.key === "Escape") {
      var overlay = document.querySelector("[role='dialog']");
      if (overlay) {
        e.preventDefault();
        var shortcutsBtn = document.querySelector("[phx-click='toggle_shortcuts']");
        if (shortcutsBtn) shortcutsBtn.click();
        return;
      }
    }

    // Ctrl+S / Cmd+S - prevent default browser save
    if (isModKey(e) && e.key === "s") {
      e.preventDefault();
    }

    // Ctrl+` / Cmd+` - toggle terminal
    if (isModKey(e) && e.key === "`") {
      e.preventDefault();
      var terminalBtn = document.querySelector("[phx-click='toggle_terminal']");
      if (terminalBtn) {
        terminalBtn.click();
      } else {
        var visBtn = document.querySelector("[phx-click='toggle_terminal_visible']");
        if (visBtn) visBtn.click();
      }
    }

    // Ctrl+B / Cmd+B - toggle sidebar
    if (isModKey(e) && e.key === "b") {
      e.preventDefault();
      var sidebarBtn = document.querySelector("[phx-click='toggle_sidebar']");
      if (sidebarBtn) sidebarBtn.click();
    }

    // Ctrl+J / Cmd+J - toggle Claude panel
    if (isModKey(e) && e.key === "j") {
      e.preventDefault();
      var claudeBtn = document.querySelector("[phx-click='toggle_claude_panel']");
      if (claudeBtn) claudeBtn.click();
    }

    // Ctrl+Shift+P / Cmd+Shift+P - command palette (shortcuts overlay)
    if (isModKey(e) && e.shiftKey && e.key === "P") {
      e.preventDefault();
      var paletteBtn = document.querySelector("[phx-click='toggle_shortcuts']");
      if (paletteBtn) paletteBtn.click();
    }

    // Ctrl+K / Cmd+K - focus Claude prompt input
    if (isModKey(e) && e.key === "k") {
      e.preventDefault();
      var claudeInput = document.querySelector("[aria-label='Claude prompt input']");
      if (claudeInput) {
        claudeInput.focus();
      }
    }
  });

  // ---------------------------------------------------------------------------
  // File tree keyboard navigation
  // ---------------------------------------------------------------------------

  document.addEventListener("keydown", function (e) {
    var activeEl = document.activeElement;
    if (!activeEl || activeEl.getAttribute("role") !== "treeitem") return;

    var allItems = Array.from(document.querySelectorAll("[role='treeitem']"));
    var idx = allItems.indexOf(activeEl);

    if (e.key === "ArrowDown" && idx < allItems.length - 1) {
      e.preventDefault();
      allItems[idx + 1].focus();
    } else if (e.key === "ArrowUp" && idx > 0) {
      e.preventDefault();
      allItems[idx - 1].focus();
    } else if (e.key === "Enter" || e.key === " ") {
      e.preventDefault();
      activeEl.click();
    }
  });

  // ---------------------------------------------------------------------------
  // Mobile: Prevent iOS bounce/rubber-band scrolling on body
  // ---------------------------------------------------------------------------

  if (DeviceInfo.isIOS) {
    document.addEventListener("touchmove", function (e) {
      // Allow scrolling within scrollable containers
      var target = e.target;
      while (target && target !== document.body) {
        var style = window.getComputedStyle(target);
        if (style.overflow === "auto" || style.overflow === "scroll" ||
            style.overflowY === "auto" || style.overflowY === "scroll") {
          return;
        }
        target = target.parentElement;
      }
      // Prevent body scroll
      if (e.touches.length === 1) {
        e.preventDefault();
      }
    }, { passive: false });
  }

  // ---------------------------------------------------------------------------
  // Mobile: Handle orientation change
  // ---------------------------------------------------------------------------

  window.addEventListener("orientationchange", function () {
    // Small delay to let the browser settle
    setTimeout(function () {
      DeviceInfo.update();
      document.body.dataset.device = DeviceInfo.getClass();
      // Force recalculation of vh units
      document.documentElement.style.setProperty("--vh", window.innerHeight * 0.01 + "px");
    }, 100);
  });

  // Set initial --vh custom property for mobile viewport height
  document.documentElement.style.setProperty("--vh", window.innerHeight * 0.01 + "px");
  window.addEventListener("resize", function () {
    document.documentElement.style.setProperty("--vh", window.innerHeight * 0.01 + "px");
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
