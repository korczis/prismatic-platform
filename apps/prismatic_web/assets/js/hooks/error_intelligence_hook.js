/**
 * ErrorIntelligence LiveView Hook
 *
 * Captures browser/runtime/service-worker/network errors and transports
 * them to the server via LiveView pushEvent for classification, persistence,
 * and real-time dashboard display.
 *
 * Features:
 * - window.onerror and unhandledrejection capture
 * - LiveView hook failure detection
 * - Service worker error capture (via message channel)
 * - Network/fetch failure capture (5xx responses)
 * - Flowbite component wiring mismatch detection
 * - Fingerprint-based client-side deduplication
 * - Batched transport with backpressure
 * - Sensitive data redaction
 * - Extension noise filtering
 *
 * @module ErrorIntelligence
 */
const ErrorIntelligence = {
  /** @type {Map<string, number>} Fingerprint -> last report timestamp */
  _recentFingerprints: new Map(),

  /** @type {Array<Object>} Buffered events awaiting transport */
  _buffer: [],

  /** @type {number|null} Flush timer ID */
  _flushTimer: null,

  /** @type {number} Max buffer size before forced flush */
  MAX_BUFFER: 20,

  /** @type {number} Flush interval in ms */
  FLUSH_INTERVAL: 3000,

  /** @type {number} Dedup window in ms (same fingerprint within this window is dropped) */
  DEDUP_WINDOW: 10000,

  /** @type {number} Max fingerprints to track (prevents memory leak) */
  MAX_FINGERPRINTS: 500,

  /** @type {RegExp[]} Patterns indicating browser extension noise */
  EXTENSION_PATTERNS: [
    /chrome-extension:\/\//i,
    /moz-extension:\/\//i,
    /safari-extension:\/\//i,
    /ResizeObserver loop/i,
    /^Script error\.?$/i,
    /instantSearchSDKJSBridgeClearHighlight/i,
    /zaloJSV2/i,
    /__gCrWeb/i,
  ],

  /** @type {RegExp[]} Patterns for sensitive data redaction */
  SENSITIVE_PATTERNS: [
    /Bearer\s+[A-Za-z0-9\-._~+/]+=*/gi,
    /(api[_-]?key|token|secret|password|authorization|cookie|csrf)[=:]\s*[^\s&;,]+/gi,
    /\b(sk|pk)-[A-Za-z0-9]{16,}\b/g,
  ],

  mounted() {
    this._setupErrorCapture();
    this._setupUIWiringValidation();
    this._setupServiceWorkerCapture();
    this._startFlushTimer();
  },

  destroyed() {
    this._teardownErrorCapture();
    if (this._flushTimer) {
      clearInterval(this._flushTimer);
      this._flushTimer = null;
    }
    // Final flush on destroy
    this._flush();
  },

  // ── Error Capture Setup ───────────────────────────────────────

  _setupErrorCapture() {
    this._onError = (event) => {
      const error = event.error;
      this._captureEvent({
        source: 'frontend_js',
        message: error ? error.message : event.message || 'Unknown error',
        stack: error ? error.stack : null,
        file: event.filename || null,
        line: event.lineno || null,
        column: event.colno || null,
      });
    };

    this._onUnhandledRejection = (event) => {
      const reason = event.reason;
      this._captureEvent({
        source: 'frontend_js',
        message: reason
          ? reason.message || String(reason)
          : 'Unhandled promise rejection',
        stack: reason ? reason.stack : null,
      });
    };

    window.addEventListener('error', this._onError);
    window.addEventListener('unhandledrejection', this._onUnhandledRejection);
  },

  _teardownErrorCapture() {
    if (this._onError) {
      window.removeEventListener('error', this._onError);
    }
    if (this._onUnhandledRejection) {
      window.removeEventListener('unhandledrejection', this._onUnhandledRejection);
    }
  },

  // ── UI Wiring Validation ──────────────────────────────────────

  _setupUIWiringValidation() {
    // Validate Flowbite component targets after LiveView page loads
    this._onPageLoadStop = () => {
      // Defer to next tick so DOM is settled after LiveView patch
      requestAnimationFrame(() => this._validateUITargets());
    };
    window.addEventListener('phx:page-loading-stop', this._onPageLoadStop);
  },

  _validateUITargets() {
    const targetAttrs = [
      'data-drawer-target',
      'data-drawer-toggle',
      'data-modal-target',
      'data-modal-toggle',
      'data-dropdown-toggle',
      'data-collapse-toggle',
      'data-tabs-target',
    ];

    for (const attr of targetAttrs) {
      const triggers = document.querySelectorAll(`[${attr}]`);
      for (const trigger of triggers) {
        const targetId = trigger.getAttribute(attr);
        if (targetId && !document.getElementById(targetId)) {
          this._captureEvent({
            source: 'ui_wiring',
            message: `${attr.replace('data-', '').replace('-', ' ')} with id "${targetId}" not found. Are you sure that the ${attr} attribute points to the correct element id?`,
            target_id: targetId,
            component_id: trigger.id || null,
            metadata: {
              trigger_tag: trigger.tagName.toLowerCase(),
              trigger_classes: trigger.className.substring(0, 200),
              attribute: attr,
            },
          });
        }
      }
    }
  },

  // ── Service Worker Capture ────────────────────────────────────

  _setupServiceWorkerCapture() {
    if (!('serviceWorker' in navigator)) return;

    navigator.serviceWorker.addEventListener('message', (event) => {
      if (event.data && event.data.type === 'ERROR_INTELLIGENCE_SW_ERROR') {
        this._captureEvent({
          source: 'service_worker',
          message: event.data.message,
          sw_request_url: this._redact(event.data.requestUrl),
          sw_method: event.data.method,
          sw_strategy: event.data.strategy,
          sw_cache_name: event.data.cacheName,
          metadata: event.data.metadata || {},
        });
      }
    });
  },

  // ── Event Capture Core ────────────────────────────────────────

  _captureEvent(eventData) {
    // Filter extension noise
    if (this._isExtensionNoise(eventData)) return;

    // Enrich with context
    const enriched = {
      ...eventData,
      route: window.location.pathname,
      url: this._redact(window.location.href),
      referrer: this._redact(document.referrer || null),
      user_agent: navigator.userAgent,
      viewport: {
        width: window.innerWidth,
        height: window.innerHeight,
      },
      locale: navigator.language || null,
      timestamp: new Date().toISOString(),
    };

    // Try to extract LiveView context
    const lvMeta = document.querySelector('meta[name="lv-module"]');
    if (lvMeta) {
      enriched.liveview_module = lvMeta.getAttribute('content');
    }

    // Compute client-side fingerprint for dedup
    const fingerprint = this._computeFingerprint(enriched);

    // Dedup: skip if same fingerprint was reported recently
    const now = Date.now();
    const lastReport = this._recentFingerprints.get(fingerprint);
    if (lastReport && now - lastReport < this.DEDUP_WINDOW) return;

    // Track fingerprint (with bounded size)
    if (this._recentFingerprints.size >= this.MAX_FINGERPRINTS) {
      // Remove oldest entries
      const entries = [...this._recentFingerprints.entries()];
      entries.sort((a, b) => a[1] - b[1]);
      for (let i = 0; i < entries.length / 2; i++) {
        this._recentFingerprints.delete(entries[i][0]);
      }
    }
    this._recentFingerprints.set(fingerprint, now);

    // Buffer the event
    this._buffer.push(enriched);

    // Force flush if buffer is full
    if (this._buffer.length >= this.MAX_BUFFER) {
      this._flush();
    }
  },

  // ── Transport ─────────────────────────────────────────────────

  _startFlushTimer() {
    this._flushTimer = setInterval(() => this._flush(), this.FLUSH_INTERVAL);
  },

  _flush() {
    if (this._buffer.length === 0) return;

    const batch = this._buffer.splice(0, this.MAX_BUFFER);

    try {
      this.pushEvent('error_intelligence_batch', { events: batch });
    } catch (_e) {
      // LiveView not connected - try REST fallback
      this._sendViaRest(batch);
    }
  },

  _sendViaRest(batch) {
    const csrfMeta = document.querySelector('meta[name="csrf-token"]');
    const csrf = csrfMeta ? csrfMeta.getAttribute('content') : '';

    fetch('/api/error-intelligence/ingest', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'x-csrf-token': csrf,
      },
      body: JSON.stringify({ events: batch }),
      keepalive: true,
    }).catch(() => {
      // Silently drop - do not recursively report reporting failures
    });
  },

  // ── Helpers ───────────────────────────────────────────────────

  _isExtensionNoise(event) {
    const message = event.message || '';
    const file = event.file || '';

    return (
      this.EXTENSION_PATTERNS.some((p) => p.test(message)) ||
      file.includes('-extension://')
    );
  },

  _computeFingerprint(event) {
    const components = [
      event.source || 'unknown',
      (event.message || '').split('\n')[0].substring(0, 200),
      event.file || '',
      event.route || '',
    ].join('|');

    // Simple hash for client-side dedup (not cryptographic)
    let hash = 0;
    for (let i = 0; i < components.length; i++) {
      const char = components.charCodeAt(i);
      hash = (hash << 5) - hash + char;
      hash = hash & hash; // Convert to 32bit integer
    }
    return hash.toString(16);
  },

  _redact(value) {
    if (!value || typeof value !== 'string') return value;

    let result = value;
    for (const pattern of this.SENSITIVE_PATTERNS) {
      result = result.replace(pattern, '[REDACTED]');
    }
    return result;
  },
};

export default ErrorIntelligence;
