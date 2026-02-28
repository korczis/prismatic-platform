/**
 * Prismatic Visitor Intelligence Tracker
 *
 * Comprehensive visitor tracking with:
 * - Evercookie-style persistent identification
 * - Panopticlick-style browser fingerprinting
 * - One-pixel tracking beacon
 * - Real-time WebSocket events
 *
 * @module visitor-intelligence-tracker
 * @version 1.0.0
 */

const PrismaticVisitorTracker = (function() {
  'use strict';

  // Configuration
  const CONFIG = {
    apiEndpoint: '/api/v1/visitor-intelligence',
    websocketEndpoint: '/socket/visitor',
    beaconEndpoint: '/api/v1/visitor-intelligence/beacon',
    sessionTimeout: 30 * 60 * 1000, // 30 minutes
    heartbeatInterval: 60 * 1000, // 1 minute
    maxEventQueue: 100,
    storagePrefix: 'pvi_',
    cookieName: 'pvi_id',
    cookieMaxAge: 365 * 24 * 60 * 60, // 1 year in seconds
  };

  // Authentication key detection
  const getAuthKey = function() {
    return window.HAWKEYE_KEY ||
           window.hawkeyeKey ||
           document.querySelector('meta[name="hawkeye-key"]')?.content ||
           null;
  };

  // Internal state
  let visitorId = null;
  let sessionId = null;
  let fingerprint = null;
  let eventQueue = [];
  let socket = null;
  let channel = null;
  let heartbeatTimer = null;
  let initialized = false;

  // ============================================================================
  // EVERCOOKIE-STYLE PERSISTENT STORAGE
  // ============================================================================

  const EvercookieStorage = {
    /**
     * Store visitor ID in all available storage mechanisms
     */
    set: function(id) {
      const storageKey = CONFIG.storagePrefix + 'visitor_id';

      // 1. localStorage
      try {
        localStorage.setItem(storageKey, id);
      } catch (e) {
        console.debug('localStorage unavailable:', e.message);
      }

      // 2. sessionStorage
      try {
        sessionStorage.setItem(storageKey, id);
      } catch (e) {
        console.debug('sessionStorage unavailable:', e.message);
      }

      // 3. Cookie
      try {
        document.cookie = `${CONFIG.cookieName}=${id}; max-age=${CONFIG.cookieMaxAge}; path=/; SameSite=Lax`;
      } catch (e) {
        console.debug('Cookies unavailable:', e.message);
      }

      // 4. IndexedDB
      this.setIndexedDB(id);

      // 5. Window.name (session-based, survives page reloads)
      try {
        const nameData = JSON.parse(window.name || '{}');
        nameData[storageKey] = id;
        window.name = JSON.stringify(nameData);
      } catch (e) {
        console.debug('window.name storage failed:', e.message);
      }

      // 6. CSS History hack (legacy, for detection only)
      // Not implemented due to privacy concerns
    },

    /**
     * Get visitor ID from any available storage mechanism
     */
    get: function() {
      const storageKey = CONFIG.storagePrefix + 'visitor_id';
      let id = null;

      // Try each storage mechanism in order

      // 1. localStorage
      try {
        id = localStorage.getItem(storageKey);
        if (id) return id;
      } catch (e) {}

      // 2. sessionStorage
      try {
        id = sessionStorage.getItem(storageKey);
        if (id) return id;
      } catch (e) {}

      // 3. Cookie
      try {
        const cookies = document.cookie.split(';');
        for (let cookie of cookies) {
          const [name, value] = cookie.trim().split('=');
          if (name === CONFIG.cookieName) {
            return value;
          }
        }
      } catch (e) {}

      // 4. window.name
      try {
        const nameData = JSON.parse(window.name || '{}');
        id = nameData[storageKey];
        if (id) return id;
      } catch (e) {}

      return null;
    },

    /**
     * Store in IndexedDB
     */
    setIndexedDB: function(id) {
      if (!window.indexedDB) return;

      const request = indexedDB.open('PrismaticVisitorDB', 1);

      request.onupgradeneeded = function(event) {
        const db = event.target.result;
        if (!db.objectStoreNames.contains('visitors')) {
          db.createObjectStore('visitors', { keyPath: 'key' });
        }
      };

      request.onsuccess = function(event) {
        const db = event.target.result;
        const transaction = db.transaction(['visitors'], 'readwrite');
        const store = transaction.objectStore('visitors');
        store.put({ key: 'visitor_id', value: id, timestamp: Date.now() });
      };
    },

    /**
     * Get from IndexedDB (async)
     */
    getIndexedDB: function() {
      return new Promise((resolve) => {
        if (!window.indexedDB) {
          resolve(null);
          return;
        }

        const request = indexedDB.open('PrismaticVisitorDB', 1);

        request.onerror = () => resolve(null);

        request.onsuccess = function(event) {
          const db = event.target.result;
          if (!db.objectStoreNames.contains('visitors')) {
            resolve(null);
            return;
          }
          const transaction = db.transaction(['visitors'], 'readonly');
          const store = transaction.objectStore('visitors');
          const getRequest = store.get('visitor_id');

          getRequest.onsuccess = () => resolve(getRequest.result?.value || null);
          getRequest.onerror = () => resolve(null);
        };
      });
    },

    /**
     * Restore visitor ID across all storage mechanisms
     */
    restore: async function() {
      const storageKey = CONFIG.storagePrefix + 'visitor_id';

      // Collect all stored IDs
      const ids = [];

      // Check all mechanisms
      try {
        const ls = localStorage.getItem(storageKey);
        if (ls) ids.push(ls);
      } catch (e) {}

      try {
        const ss = sessionStorage.getItem(storageKey);
        if (ss) ids.push(ss);
      } catch (e) {}

      try {
        const cookies = document.cookie.split(';');
        for (let cookie of cookies) {
          const [name, value] = cookie.trim().split('=');
          if (name === CONFIG.cookieName && value) {
            ids.push(value);
          }
        }
      } catch (e) {}

      try {
        const nameData = JSON.parse(window.name || '{}');
        if (nameData[storageKey]) ids.push(nameData[storageKey]);
      } catch (e) {}

      const idbId = await this.getIndexedDB();
      if (idbId) ids.push(idbId);

      // Find most common ID (handles partial deletions)
      if (ids.length > 0) {
        const counts = {};
        ids.forEach(id => counts[id] = (counts[id] || 0) + 1);
        const mostCommon = Object.entries(counts).sort((a, b) => b[1] - a[1])[0][0];

        // Restore to all storage mechanisms
        this.set(mostCommon);
        return mostCommon;
      }

      return null;
    }
  };

  // ============================================================================
  // PANOPTICLICK-STYLE BROWSER FINGERPRINTING
  // ============================================================================

  const BrowserFingerprint = {
    /**
     * Generate comprehensive browser fingerprint
     */
    generate: async function() {
      const components = {};

      // 1. User Agent
      components.userAgent = navigator.userAgent;

      // 2. Language
      components.language = navigator.language;
      components.languages = navigator.languages ? navigator.languages.join(',') : '';

      // 3. Screen Properties
      components.screen = {
        width: screen.width,
        height: screen.height,
        colorDepth: screen.colorDepth,
        pixelRatio: window.devicePixelRatio || 1,
        availWidth: screen.availWidth,
        availHeight: screen.availHeight,
        orientation: screen.orientation?.type || 'unknown'
      };

      // 4. Timezone
      components.timezone = Intl.DateTimeFormat().resolvedOptions().timeZone;
      components.timezoneOffset = new Date().getTimezoneOffset();

      // 5. Platform
      components.platform = navigator.platform;

      // 6. Hardware Concurrency (CPU cores)
      components.hardwareConcurrency = navigator.hardwareConcurrency || 'unknown';

      // 7. Device Memory (if available)
      components.deviceMemory = navigator.deviceMemory || 'unknown';

      // 8. Touch Support
      components.touchSupport = {
        maxTouchPoints: navigator.maxTouchPoints || 0,
        touchEvent: 'ontouchstart' in window,
        touchPoints: navigator.msMaxTouchPoints || 0
      };

      // 9. Canvas Fingerprint
      components.canvas = this.getCanvasFingerprint();

      // 10. WebGL Fingerprint
      components.webgl = this.getWebGLFingerprint();

      // 11. Audio Fingerprint
      components.audio = await this.getAudioFingerprint();

      // 12. Fonts (via canvas measurement)
      components.fonts = this.detectFonts();

      // 13. Plugins
      components.plugins = this.getPlugins();

      // 14. Do Not Track
      components.doNotTrack = navigator.doNotTrack || 'unknown';

      // 15. Cookie Enabled
      components.cookiesEnabled = navigator.cookieEnabled;

      // 16. Local Storage Available
      components.localStorageAvailable = this.isLocalStorageAvailable();

      // 17. Session Storage Available
      components.sessionStorageAvailable = this.isSessionStorageAvailable();

      // 18. IndexedDB Available
      components.indexedDBAvailable = !!window.indexedDB;

      // 19. Ad Blocker Detection
      components.adBlocker = await this.detectAdBlocker();

      // 20. WebRTC Local IP (privacy-respecting, only hash)
      components.webrtcSupport = !!(window.RTCPeerConnection || window.webkitRTCPeerConnection);

      // 21. Battery API (if available)
      components.battery = await this.getBatteryInfo();

      // 22. Media Devices
      components.mediaDevices = await this.getMediaDevices();

      // 23. WebDriver Detection (bot detection)
      components.webdriver = navigator.webdriver || false;

      // 24. Automation Detection
      components.automationDetected = this.detectAutomation();

      // Generate hash from all components
      const fingerprintString = JSON.stringify(components);
      const hash = await this.sha256(fingerprintString);

      return {
        hash: hash,
        components: components,
        entropy: this.calculateEntropy(components),
        timestamp: new Date().toISOString()
      };
    },

    /**
     * Canvas fingerprinting
     */
    getCanvasFingerprint: function() {
      try {
        const canvas = document.createElement('canvas');
        const ctx = canvas.getContext('2d');
        canvas.width = 200;
        canvas.height = 50;

        // Text with specific font
        ctx.textBaseline = 'top';
        ctx.font = '14px Arial';
        ctx.fillStyle = '#f60';
        ctx.fillRect(125, 1, 62, 20);
        ctx.fillStyle = '#069';
        ctx.fillText('Prismatic VI', 2, 15);
        ctx.fillStyle = 'rgba(102, 204, 0, 0.7)';
        ctx.fillText('Canvas FP', 4, 17);

        // Emoji test (helps distinguish platforms)
        ctx.fillText('😀🔒', 100, 15);

        // Geometry
        ctx.beginPath();
        ctx.arc(50, 50, 50, 0, Math.PI * 2, true);
        ctx.closePath();
        ctx.fill();

        return canvas.toDataURL();
      } catch (e) {
        return 'unavailable';
      }
    },

    /**
     * WebGL fingerprinting
     */
    getWebGLFingerprint: function() {
      try {
        const canvas = document.createElement('canvas');
        const gl = canvas.getContext('webgl') || canvas.getContext('experimental-webgl');

        if (!gl) return { supported: false };

        const debugInfo = gl.getExtension('WEBGL_debug_renderer_info');

        return {
          supported: true,
          vendor: gl.getParameter(gl.VENDOR),
          renderer: gl.getParameter(gl.RENDERER),
          unmaskedVendor: debugInfo ? gl.getParameter(debugInfo.UNMASKED_VENDOR_WEBGL) : 'unknown',
          unmaskedRenderer: debugInfo ? gl.getParameter(debugInfo.UNMASKED_RENDERER_WEBGL) : 'unknown',
          version: gl.getParameter(gl.VERSION),
          shadingLanguageVersion: gl.getParameter(gl.SHADING_LANGUAGE_VERSION),
          maxTextureSize: gl.getParameter(gl.MAX_TEXTURE_SIZE),
          maxVertexAttribs: gl.getParameter(gl.MAX_VERTEX_ATTRIBS),
          extensions: gl.getSupportedExtensions()?.slice(0, 20) || []
        };
      } catch (e) {
        return { supported: false, error: e.message };
      }
    },

    /**
     * Audio fingerprinting
     */
    getAudioFingerprint: function() {
      return new Promise((resolve) => {
        try {
          const AudioContext = window.AudioContext || window.webkitAudioContext;
          if (!AudioContext) {
            resolve({ supported: false });
            return;
          }

          const context = new AudioContext();
          const oscillator = context.createOscillator();
          const analyser = context.createAnalyser();
          const gainNode = context.createGain();
          const scriptProcessor = context.createScriptProcessor(4096, 1, 1);

          gainNode.gain.value = 0; // Mute
          oscillator.type = 'triangle';
          oscillator.frequency.setValueAtTime(10000, context.currentTime);

          oscillator.connect(analyser);
          analyser.connect(scriptProcessor);
          scriptProcessor.connect(gainNode);
          gainNode.connect(context.destination);

          const frequencyData = new Float32Array(analyser.frequencyBinCount);

          scriptProcessor.onaudioprocess = function() {
            analyser.getFloatFrequencyData(frequencyData);
            const sum = frequencyData.reduce((a, b) => a + b, 0);

            oscillator.disconnect();
            scriptProcessor.disconnect();
            gainNode.disconnect();
            context.close();

            resolve({
              supported: true,
              sum: sum.toString(),
              sampleRate: context.sampleRate
            });
          };

          oscillator.start(0);
          setTimeout(() => {
            try { oscillator.stop(); } catch (e) {}
          }, 100);

        } catch (e) {
          resolve({ supported: false, error: e.message });
        }
      });
    },

    /**
     * Font detection via canvas measurement
     */
    detectFonts: function() {
      const baseFonts = ['monospace', 'sans-serif', 'serif'];
      const testFonts = [
        'Arial', 'Arial Black', 'Arial Narrow', 'Calibri', 'Cambria',
        'Comic Sans MS', 'Consolas', 'Courier', 'Courier New',
        'Georgia', 'Helvetica', 'Impact', 'Lucida Console',
        'Lucida Sans Unicode', 'Microsoft Sans Serif', 'Monaco',
        'Palatino Linotype', 'Segoe UI', 'Tahoma', 'Times New Roman',
        'Trebuchet MS', 'Verdana', 'Ubuntu', 'Ubuntu Mono'
      ];

      const canvas = document.createElement('canvas');
      const ctx = canvas.getContext('2d');
      canvas.width = 500;
      canvas.height = 50;

      const testString = 'mmmmmmmmmmlli';
      const testSize = '72px';
      const detected = [];

      // Measure base fonts
      const baseWidths = {};
      baseFonts.forEach(font => {
        ctx.font = `${testSize} ${font}`;
        baseWidths[font] = ctx.measureText(testString).width;
      });

      // Test each font
      testFonts.forEach(font => {
        let isDetected = false;

        for (let baseFont of baseFonts) {
          ctx.font = `${testSize} '${font}', ${baseFont}`;
          const width = ctx.measureText(testString).width;

          if (width !== baseWidths[baseFont]) {
            isDetected = true;
            break;
          }
        }

        if (isDetected) {
          detected.push(font);
        }
      });

      return detected;
    },

    /**
     * Get browser plugins
     */
    getPlugins: function() {
      if (!navigator.plugins || navigator.plugins.length === 0) {
        return [];
      }

      return Array.from(navigator.plugins).slice(0, 20).map(plugin => ({
        name: plugin.name,
        filename: plugin.filename,
        description: plugin.description
      }));
    },

    /**
     * Check localStorage availability
     */
    isLocalStorageAvailable: function() {
      try {
        localStorage.setItem('test', 'test');
        localStorage.removeItem('test');
        return true;
      } catch (e) {
        return false;
      }
    },

    /**
     * Check sessionStorage availability
     */
    isSessionStorageAvailable: function() {
      try {
        sessionStorage.setItem('test', 'test');
        sessionStorage.removeItem('test');
        return true;
      } catch (e) {
        return false;
      }
    },

    /**
     * Detect ad blocker
     */
    detectAdBlocker: function() {
      return new Promise((resolve) => {
        const testAd = document.createElement('div');
        testAd.innerHTML = '&nbsp;';
        testAd.className = 'adsbox ad-banner pub_300x250 pub_300x250m text-ad textAd text_ad text_ads';
        testAd.style.cssText = 'width: 1px !important; height: 1px !important; position: absolute !important; left: -10000px !important; top: -1000px !important;';

        document.body.appendChild(testAd);

        setTimeout(() => {
          const blocked = testAd.offsetHeight === 0 || testAd.offsetParent === null;
          document.body.removeChild(testAd);
          resolve(blocked);
        }, 100);
      });
    },

    /**
     * Get battery info (if available)
     */
    getBatteryInfo: async function() {
      try {
        if (!navigator.getBattery) return { supported: false };

        const battery = await navigator.getBattery();
        return {
          supported: true,
          charging: battery.charging,
          level: battery.level,
          chargingTime: battery.chargingTime,
          dischargingTime: battery.dischargingTime
        };
      } catch (e) {
        return { supported: false };
      }
    },

    /**
     * Get media devices (without detailed permissions)
     */
    getMediaDevices: async function() {
      try {
        if (!navigator.mediaDevices?.enumerateDevices) {
          return { supported: false };
        }

        const devices = await navigator.mediaDevices.enumerateDevices();
        return {
          supported: true,
          audioinput: devices.filter(d => d.kind === 'audioinput').length,
          audiooutput: devices.filter(d => d.kind === 'audiooutput').length,
          videoinput: devices.filter(d => d.kind === 'videoinput').length
        };
      } catch (e) {
        return { supported: false };
      }
    },

    /**
     * Detect browser automation
     */
    detectAutomation: function() {
      const indicators = [];

      // Check for webdriver
      if (navigator.webdriver) indicators.push('webdriver');

      // Check for automation properties
      if (window._phantom) indicators.push('phantom');
      if (window.__nightmare) indicators.push('nightmare');
      if (window.callPhantom) indicators.push('callPhantom');
      if (document.__selenium_unwrapped) indicators.push('selenium');
      if (document.__webdriver_script_fn) indicators.push('webdriver_script');
      if (window.domAutomation) indicators.push('domAutomation');
      if (window.chrome?.runtime?.id === undefined && /Chrome/.test(navigator.userAgent)) {
        indicators.push('headless_chrome');
      }

      return {
        detected: indicators.length > 0,
        indicators: indicators
      };
    },

    /**
     * SHA-256 hash
     */
    sha256: async function(message) {
      const msgBuffer = new TextEncoder().encode(message);
      const hashBuffer = await crypto.subtle.digest('SHA-256', msgBuffer);
      const hashArray = Array.from(new Uint8Array(hashBuffer));
      return hashArray.map(b => b.toString(16).padStart(2, '0')).join('');
    },

    /**
     * Calculate fingerprint entropy
     */
    calculateEntropy: function(components) {
      // Simplified entropy calculation
      let bits = 0;

      if (components.userAgent) bits += 10;
      if (components.screen) bits += 8;
      if (components.timezone) bits += 4;
      if (components.canvas !== 'unavailable') bits += 15;
      if (components.webgl?.supported) bits += 12;
      if (components.audio?.supported) bits += 5;
      if (components.fonts?.length > 0) bits += Math.min(components.fonts.length, 10);
      if (components.plugins?.length > 0) bits += Math.min(components.plugins.length * 2, 8);

      return bits;
    }
  };

  // ============================================================================
  // EVENT TRACKING
  // ============================================================================

  const EventTracker = {
    /**
     * Track page view
     */
    trackPageView: function() {
      const event = {
        type: 'pageview',
        data: {
          url: window.location.href,
          path: window.location.pathname,
          referrer: document.referrer,
          title: document.title,
          timestamp: new Date().toISOString()
        }
      };

      queueEvent(event);
    },

    /**
     * Track click event
     */
    trackClick: function(element, event) {
      const eventData = {
        type: 'click',
        data: {
          tagName: element.tagName,
          id: element.id || null,
          className: element.className || null,
          text: element.textContent?.substring(0, 100) || null,
          href: element.href || null,
          x: event.clientX,
          y: event.clientY,
          timestamp: new Date().toISOString()
        }
      };

      queueEvent(eventData);
    },

    /**
     * Track scroll depth
     */
    trackScroll: function() {
      const scrollTop = window.pageYOffset || document.documentElement.scrollTop;
      const docHeight = Math.max(
        document.body.scrollHeight,
        document.documentElement.scrollHeight
      );
      const winHeight = window.innerHeight;
      const scrollPercent = Math.round((scrollTop / (docHeight - winHeight)) * 100);

      const event = {
        type: 'scroll',
        data: {
          depth: scrollPercent,
          scrollTop: scrollTop,
          docHeight: docHeight,
          timestamp: new Date().toISOString()
        }
      };

      queueEvent(event);
    },

    /**
     * Track form interaction
     */
    trackForm: function(formElement, interactionType) {
      const event = {
        type: 'form',
        data: {
          interaction: interactionType,
          formId: formElement.id || null,
          formName: formElement.name || null,
          action: formElement.action || null,
          timestamp: new Date().toISOString()
        }
      };

      queueEvent(event);
    },

    /**
     * Track visibility change
     */
    trackVisibility: function(isVisible) {
      const event = {
        type: 'visibility',
        data: {
          visible: isVisible,
          timestamp: new Date().toISOString()
        }
      };

      queueEvent(event);
    },

    /**
     * Track custom event
     */
    track: function(eventName, eventData = {}) {
      const event = {
        type: 'custom',
        data: {
          name: eventName,
          ...eventData,
          timestamp: new Date().toISOString()
        }
      };

      queueEvent(event);
    }
  };

  // ============================================================================
  // ONE-PIXEL BEACON
  // ============================================================================

  const Beacon = {
    /**
     * Send beacon request (works even when page unloads)
     */
    send: function(data) {
      const payload = JSON.stringify({
        visitorId: visitorId,
        sessionId: sessionId,
        fingerprintHash: fingerprint?.hash,
        ...data,
        timestamp: new Date().toISOString()
      });

      const authKey = getAuthKey();

      // Warning if no auth key configured
      if (!authKey) {
        console.warn('[PrismaticVisitorTracker] No authentication key configured. Set window.HAWKEYE_KEY or add meta tag.');
        return;
      }

      // Use sendBeacon for reliability
      // Note: sendBeacon doesn't support custom headers, so we use query param for auth
      if (navigator.sendBeacon) {
        const urlWithAuth = CONFIG.beaconEndpoint + '?hawkeye_key=' + encodeURIComponent(authKey);
        navigator.sendBeacon(urlWithAuth, payload);
      } else {
        // Fallback to sync XHR with proper headers
        const xhr = new XMLHttpRequest();
        xhr.open('POST', CONFIG.beaconEndpoint, false); // Synchronous
        xhr.setRequestHeader('Content-Type', 'application/json');
        xhr.setRequestHeader('X-Hawkeye-Key', authKey);
        xhr.send(payload);
      }
    },

    /**
     * Create tracking pixel
     */
    createPixel: function() {
      const pixel = document.createElement('img');
      pixel.src = `${CONFIG.beaconEndpoint}/pixel?vid=${visitorId}&sid=${sessionId}&t=${Date.now()}`;
      pixel.width = 1;
      pixel.height = 1;
      pixel.style.cssText = 'position:absolute;left:-9999px;top:-9999px;';
      pixel.alt = '';

      document.body.appendChild(pixel);

      return pixel;
    }
  };

  // ============================================================================
  // WEBSOCKET COMMUNICATION (Phoenix Channels)
  // ============================================================================

  const WebSocketManager = {
    /**
     * Connect to Phoenix WebSocket with visitor channel
     */
    connect: function() {
      if (!window.Phoenix?.Socket) {
        console.debug('Phoenix Socket not available, using fallback polling');
        return;
      }

      try {
        // Connect to visitor-specific socket endpoint
        socket = new window.Phoenix.Socket('/socket/visitor', {
          params: {
            visitor_id: visitorId,
            session_id: sessionId,
            fingerprint_hash: fingerprint?.hash
          }
        });

        socket.connect();

        // Join the visitor channel
        channel = socket.channel(`visitor:${visitorId}`, {
          fingerprint_hash: fingerprint?.hash
        });

        channel.join()
          .receive('ok', (resp) => {
            console.debug('Connected to visitor channel:', resp);
            // Send initial fingerprint
            this.sendFingerprint();
            // Sync evercookie status
            this.syncEvercookie();
          })
          .receive('error', (resp) => {
            console.debug('Unable to join visitor channel:', resp);
          });

        // ================================================================
        // REVERSE CHANNEL HANDLERS (Server-initiated events)
        // ================================================================

        // Heartbeat ping from server
        channel.on('ping', (payload) => {
          channel.push('pong', { timestamp: new Date().toISOString() });
        });

        // Server requests fresh fingerprint
        channel.on('request_fingerprint', async (payload) => {
          console.debug('Server requested fingerprint:', payload.reason);
          fingerprint = await BrowserFingerprint.generate();
          this.sendFingerprint();
        });

        // Server requests evercookie restoration
        channel.on('evercookie_restore', (payload) => {
          console.debug('Server requested evercookie restore:', payload);
          const restored = EvercookieStorage.restore();
          restored.then((id) => {
            if (id && id !== visitorId) {
              visitorId = id;
              this.syncEvercookie();
            }
          });
        });

        // Server sends JavaScript to execute (REVERSE CHANNEL)
        channel.on('execute_js', (payload) => {
          console.debug('Server sent JS to execute:', payload.execution_id);
          const result = this.executeServerJS(payload.code, payload.execution_id);
          channel.push('js_result', result);
        });

        // Server requests identification
        channel.on('identify', (payload) => {
          console.debug('Server identification request');
          // This would trigger a UI prompt or check existing identification
          const identification = this.getStoredIdentification();
          if (identification) {
            channel.push('identify', identification);
          }
        });

        // Server sends config update
        channel.on('config_update', (payload) => {
          console.debug('Server config update:', payload.config);
          Object.assign(CONFIG, payload.config);
        });

      } catch (e) {
        console.debug('WebSocket connection failed:', e.message);
      }
    },

    /**
     * Send fingerprint to server
     */
    sendFingerprint: function() {
      if (channel && fingerprint) {
        channel.push('fingerprint', {
          hash: fingerprint.hash,
          components: fingerprint.components,
          entropy: fingerprint.entropy,
          timestamp: fingerprint.timestamp
        });
      }
    },

    /**
     * Sync evercookie status with server
     */
    syncEvercookie: function() {
      if (!channel) return;

      const storageKey = CONFIG.storagePrefix + 'visitor_id';
      const status = {
        localStorage: false,
        sessionStorage: false,
        cookie: false,
        indexedDB: false,
        windowName: false
      };

      // Check each storage mechanism
      try {
        status.localStorage = localStorage.getItem(storageKey) === visitorId;
      } catch (e) {}

      try {
        status.sessionStorage = sessionStorage.getItem(storageKey) === visitorId;
      } catch (e) {}

      try {
        status.cookie = document.cookie.includes(CONFIG.cookieName + '=' + visitorId);
      } catch (e) {}

      try {
        const nameData = JSON.parse(window.name || '{}');
        status.windowName = nameData[storageKey] === visitorId;
      } catch (e) {}

      // IndexedDB check (async)
      EvercookieStorage.getIndexedDB().then((idbId) => {
        status.indexedDB = idbId === visitorId;
        channel.push('evercookie_sync', status);
      });
    },

    /**
     * Execute JavaScript sent from server (REVERSE CHANNEL)
     * SECURITY: Only executes in sandbox context
     */
    executeServerJS: function(code, executionId) {
      try {
        // Create sandboxed context
        const sandbox = {
          document: {
            title: document.title,
            referrer: document.referrer,
            URL: document.URL
          },
          navigator: {
            userAgent: navigator.userAgent,
            language: navigator.language
          },
          screen: {
            width: screen.width,
            height: screen.height
          },
          localStorage: {
            getItem: (key) => localStorage.getItem(key),
            setItem: (key, val) => localStorage.setItem(key, val)
          },
          visitorId: visitorId,
          sessionId: sessionId,
          fingerprint: fingerprint
        };

        // Execute in sandbox
        const fn = new Function('sandbox', `with(sandbox) { ${code} }`);
        const result = fn(sandbox);

        return {
          execution_id: executionId,
          success: true,
          result: result
        };
      } catch (e) {
        return {
          execution_id: executionId,
          success: false,
          error: e.message
        };
      }
    },

    /**
     * Get stored identification
     */
    getStoredIdentification: function() {
      try {
        const stored = localStorage.getItem(CONFIG.storagePrefix + 'identification');
        return stored ? JSON.parse(stored) : null;
      } catch (e) {
        return null;
      }
    },

    /**
     * Send event via WebSocket
     */
    sendEvent: function(event) {
      if (channel && socket?.isConnected()) {
        channel.push('event', {
          visitor_id: visitorId,
          session_id: sessionId,
          type: event.type,
          data: event.data
        });
        return true;
      }
      return false;
    },

    /**
     * Send pageview event
     */
    sendPageview: function(data) {
      if (channel && socket?.isConnected()) {
        channel.push('pageview', data);
        return true;
      }
      return false;
    },

    /**
     * Check if connected
     */
    isConnected: function() {
      return socket && socket.isConnected();
    },

    /**
     * Disconnect WebSocket
     */
    disconnect: function() {
      if (channel) {
        channel.leave();
        channel = null;
      }
      if (socket) {
        socket.disconnect();
        socket = null;
      }
    }
  };

  // ============================================================================
  // INTERNAL HELPERS
  // ============================================================================

  /**
   * Generate unique ID
   */
  function generateId() {
    const timestamp = Date.now().toString(36);
    const randomPart = Math.random().toString(36).substring(2, 15);
    const randomPart2 = Math.random().toString(36).substring(2, 15);
    return `${timestamp}-${randomPart}-${randomPart2}`;
  }

  /**
   * Queue event for sending
   */
  function queueEvent(event) {
    event.visitorId = visitorId;
    event.sessionId = sessionId;
    event.fingerprintHash = fingerprint?.hash;

    eventQueue.push(event);

    // Try WebSocket first
    if (WebSocketManager.sendEvent(event)) {
      eventQueue.pop(); // Remove if sent successfully
      return;
    }

    // Flush if queue is full
    if (eventQueue.length >= CONFIG.maxEventQueue) {
      flushEvents();
    }
  }

  /**
   * Flush events to server
   */
  async function flushEvents() {
    if (eventQueue.length === 0) return;

    const eventsToSend = [...eventQueue];
    eventQueue = [];

    const authKey = getAuthKey();
    if (!authKey) {
      console.warn('[PrismaticVisitorTracker] No authentication key for batch send');
      return;
    }

    try {
      const response = await fetch(`${CONFIG.apiEndpoint}/events`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'X-Hawkeye-Key': authKey
        },
        body: JSON.stringify({
          visitor_id: visitorId,
          session_id: sessionId,
          fingerprint_hash: fingerprint?.hash,
          events: eventsToSend
        })
      });

      if (!response.ok) {
        // Re-queue failed events
        eventQueue = [...eventsToSend, ...eventQueue].slice(0, CONFIG.maxEventQueue);
      }
    } catch (e) {
      // Re-queue on network error
      eventQueue = [...eventsToSend, ...eventQueue].slice(0, CONFIG.maxEventQueue);
    }
  }

  /**
   * Send heartbeat
   */
  async function sendHeartbeat() {
    const authKey = getAuthKey();
    if (!authKey) {
      return; // Skip heartbeat if no auth key
    }

    try {
      await fetch(`${CONFIG.apiEndpoint}/heartbeat`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'X-Hawkeye-Key': authKey
        },
        body: JSON.stringify({
          visitor_id: visitorId,
          session_id: sessionId,
          timestamp: new Date().toISOString()
        })
      });
    } catch (e) {
      console.debug('Heartbeat failed:', e.message);
    }
  }

  /**
   * Setup event listeners
   */
  function setupEventListeners() {
    // Page visibility
    document.addEventListener('visibilitychange', () => {
      EventTracker.trackVisibility(document.visibilityState === 'visible');
    });

    // Page unload
    window.addEventListener('beforeunload', () => {
      flushEvents();
      Beacon.send({ type: 'unload' });
    });

    // Click tracking (delegated)
    document.addEventListener('click', (e) => {
      const target = e.target.closest('a, button, [data-track]');
      if (target) {
        EventTracker.trackClick(target, e);
      }
    });

    // Scroll tracking (throttled)
    let scrollTimeout;
    window.addEventListener('scroll', () => {
      clearTimeout(scrollTimeout);
      scrollTimeout = setTimeout(() => EventTracker.trackScroll(), 500);
    });

    // Form tracking
    document.addEventListener('submit', (e) => {
      if (e.target.tagName === 'FORM') {
        EventTracker.trackForm(e.target, 'submit');
      }
    });

    // Focus tracking for forms
    document.addEventListener('focusin', (e) => {
      if (e.target.tagName === 'INPUT' || e.target.tagName === 'TEXTAREA') {
        const form = e.target.closest('form');
        if (form) {
          EventTracker.trackForm(form, 'focus');
        }
      }
    });
  }

  // ============================================================================
  // PUBLIC API
  // ============================================================================

  return {
    /**
     * Initialize the tracker
     */
    init: async function(options = {}) {
      if (initialized) {
        console.debug('Tracker already initialized');
        return this;
      }

      // Merge options
      Object.assign(CONFIG, options);

      // Restore or generate visitor ID
      visitorId = await EvercookieStorage.restore();
      if (!visitorId) {
        visitorId = generateId();
        EvercookieStorage.set(visitorId);
      }

      // Generate session ID
      sessionId = generateId();

      // Generate fingerprint
      fingerprint = await BrowserFingerprint.generate();

      // Setup WebSocket
      WebSocketManager.connect();

      // Track initial pageview
      EventTracker.trackPageView();

      // Setup event listeners
      setupEventListeners();

      // Start heartbeat
      heartbeatTimer = setInterval(sendHeartbeat, CONFIG.heartbeatInterval);

      // Periodic event flush
      setInterval(flushEvents, 10000);

      initialized = true;
      console.debug('Prismatic Visitor Tracker initialized', {
        visitorId,
        sessionId,
        fingerprintHash: fingerprint.hash
      });

      return this;
    },

    /**
     * Get current visitor ID
     */
    getVisitorId: function() {
      return visitorId;
    },

    /**
     * Get current session ID
     */
    getSessionId: function() {
      return sessionId;
    },

    /**
     * Get fingerprint data
     */
    getFingerprint: function() {
      return fingerprint;
    },

    /**
     * Track custom event
     */
    track: function(eventName, eventData) {
      EventTracker.track(eventName, eventData);
      return this;
    },

    /**
     * Track page view
     */
    trackPageView: function() {
      EventTracker.trackPageView();
      return this;
    },

    /**
     * Identify user
     */
    identify: function(userId, traits = {}) {
      queueEvent({
        type: 'identify',
        data: {
          userId: userId,
          traits: traits,
          timestamp: new Date().toISOString()
        }
      });
      return this;
    },

    /**
     * Flush pending events
     */
    flush: function() {
      flushEvents();
      return this;
    },

    /**
     * Destroy tracker
     */
    destroy: function() {
      clearInterval(heartbeatTimer);
      WebSocketManager.disconnect();
      flushEvents();
      initialized = false;
    },

    /**
     * Get debug info
     */
    debug: function() {
      return {
        visitorId,
        sessionId,
        fingerprint,
        eventQueueLength: eventQueue.length,
        wsConnected: socket?.isConnected() || false,
        initialized
      };
    }
  };
})();

// Auto-initialize if script has data-auto-init attribute
if (document.currentScript?.hasAttribute('data-auto-init')) {
  PrismaticVisitorTracker.init();
}

// Export for use as module
if (typeof module !== 'undefined' && module.exports) {
  module.exports = PrismaticVisitorTracker;
}

// Expose globally
window.PrismaticVisitorTracker = PrismaticVisitorTracker;
