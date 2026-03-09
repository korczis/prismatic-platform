/**
 * Test Helper Utilities
 *
 * Comprehensive test utilities for Chart.js integration testing.
 * Provides mocks for Canvas, WebSocket, SSE, and DOM manipulation.
 *
 * Created: 2026-03-09
 * Version: 1.0.0
 */

/**
 * Create mock Canvas and CanvasRenderingContext2D
 */
export function createMockCanvas() {
  const mockContext = {
    // Canvas 2D API methods
    clearRect: jest.fn(),
    fillRect: jest.fn(),
    strokeRect: jest.fn(),
    beginPath: jest.fn(),
    moveTo: jest.fn(),
    lineTo: jest.fn(),
    arc: jest.fn(),
    stroke: jest.fn(),
    fill: jest.fn(),
    save: jest.fn(),
    restore: jest.fn(),
    translate: jest.fn(),
    rotate: jest.fn(),
    scale: jest.fn(),
    drawImage: jest.fn(),
    createImageData: jest.fn(() => ({
      data: new Uint8ClampedArray(4),
      width: 1,
      height: 1
    })),
    getImageData: jest.fn(() => ({
      data: new Uint8ClampedArray(4),
      width: 1,
      height: 1
    })),
    putImageData: jest.fn(),

    // Text methods
    fillText: jest.fn(),
    strokeText: jest.fn(),
    measureText: jest.fn(() => ({ width: 0 })),

    // Path methods
    closePath: jest.fn(),
    clip: jest.fn(),
    quadraticCurveTo: jest.fn(),
    bezierCurveTo: jest.fn(),
    arcTo: jest.fn(),
    rect: jest.fn(),

    // Gradient methods
    createLinearGradient: jest.fn(() => ({
      addColorStop: jest.fn()
    })),
    createRadialGradient: jest.fn(() => ({
      addColorStop: jest.fn()
    })),
    createPattern: jest.fn(),

    // Properties
    canvas: {
      width: 400,
      height: 300,
      style: {},
      addEventListener: jest.fn(),
      removeEventListener: jest.fn(),
      getBoundingClientRect: jest.fn(() => ({
        left: 0,
        top: 0,
        right: 400,
        bottom: 300,
        width: 400,
        height: 300
      }))
    },

    // Styling properties
    fillStyle: '#000000',
    strokeStyle: '#000000',
    globalAlpha: 1,
    lineWidth: 1,
    lineCap: 'butt',
    lineJoin: 'miter',
    miterLimit: 10,
    globalCompositeOperation: 'source-over',
    font: '10px sans-serif',
    textAlign: 'start',
    textBaseline: 'alphabetic',
    shadowColor: 'rgba(0, 0, 0, 0)',
    shadowBlur: 0,
    shadowOffsetX: 0,
    shadowOffsetY: 0
  };

  const mockCanvas = {
    width: 400,
    height: 300,
    style: {},
    getContext: jest.fn(() => mockContext),
    toDataURL: jest.fn(() => 'data:image/png;base64,mock'),
    toBlob: jest.fn((callback) => callback(new Blob())),
    addEventListener: jest.fn(),
    removeEventListener: jest.fn(),
    getBoundingClientRect: jest.fn(() => ({
      left: 0,
      top: 0,
      right: 400,
      bottom: 300,
      width: 400,
      height: 300
    }))
  };

  // Link canvas to context
  mockContext.canvas = mockCanvas;

  return { mockCanvas, mockContext };
}

/**
 * Create mock WebSocket for real-time testing
 */
export function createMockWebSocket() {
  const mockWebSocket = {
    // WebSocket states
    CONNECTING: 0,
    OPEN: 1,
    CLOSING: 2,
    CLOSED: 3,

    // Current state
    readyState: 0, // CONNECTING

    // Event handlers
    onopen: null,
    onmessage: null,
    onerror: null,
    onclose: null,

    // Methods
    send: jest.fn(),
    close: jest.fn(),

    // Test utilities
    simulateOpen: function() {
      this.readyState = this.OPEN;
      if (this.onopen) {
        this.onopen({ type: 'open', target: this });
      }
    },

    simulateMessage: function(data) {
      if (this.onmessage) {
        this.onmessage({
          type: 'message',
          data: data,
          target: this
        });
      }
    },

    simulateError: function(error) {
      if (this.onerror) {
        this.onerror({
          type: 'error',
          error: error,
          target: this
        });
      }
    },

    simulateClose: function(code = 1000, reason = 'Normal closure') {
      this.readyState = this.CLOSED;
      if (this.onclose) {
        this.onclose({
          type: 'close',
          code: code,
          reason: reason,
          wasClean: code === 1000,
          target: this
        });
      }
    }
  };

  return mockWebSocket;
}

/**
 * Create mock EventSource for SSE testing
 */
export function createMockSSE() {
  const mockEventSource = {
    // EventSource states
    CONNECTING: 0,
    OPEN: 1,
    CLOSED: 2,

    // Current state
    readyState: 0, // CONNECTING
    url: '',
    withCredentials: false,

    // Event handlers
    onopen: null,
    onmessage: null,
    onerror: null,

    // Methods
    close: jest.fn(function() {
      this.readyState = this.CLOSED;
    }),

    addEventListener: jest.fn(),
    removeEventListener: jest.fn(),
    dispatchEvent: jest.fn(),

    // Test utilities
    simulateOpen: function() {
      this.readyState = this.OPEN;
      if (this.onopen) {
        this.onopen({ type: 'open', target: this });
      }
    },

    simulateMessage: function(type, data) {
      if (this.onmessage) {
        this.onmessage({
          type: type || 'message',
          data: data,
          target: this
        });
      }
    },

    simulateError: function(error) {
      if (this.onerror) {
        this.onerror({
          type: 'error',
          error: error,
          target: this
        });
      }
    }
  };

  return mockEventSource;
}

/**
 * Create mock DOM elements with Chart.js compatibility
 */
export function createMockDOM() {
  // Mock document methods
  const createElement = document.createElement.bind(document);
  document.createElement = jest.fn((tagName) => {
    const element = createElement(tagName);

    if (tagName.toLowerCase() === 'canvas') {
      const { mockCanvas } = createMockCanvas();
      return mockCanvas;
    }

    return element;
  });

  // Mock ResizeObserver
  global.ResizeObserver = jest.fn().mockImplementation(() => ({
    observe: jest.fn(),
    unobserve: jest.fn(),
    disconnect: jest.fn()
  }));

  // Mock IntersectionObserver
  global.IntersectionObserver = jest.fn().mockImplementation(() => ({
    observe: jest.fn(),
    unobserve: jest.fn(),
    disconnect: jest.fn()
  }));

  // Mock MutationObserver
  global.MutationObserver = jest.fn().mockImplementation(() => ({
    observe: jest.fn(),
    disconnect: jest.fn(),
    takeRecords: jest.fn(() => [])
  }));

  return {
    cleanup: () => {
      document.createElement = createElement;
      delete global.ResizeObserver;
      delete global.IntersectionObserver;
      delete global.MutationObserver;
    }
  };
}

/**
 * Create mock Animation APIs
 */
export function createMockAnimations() {
  // Mock requestAnimationFrame
  global.requestAnimationFrame = jest.fn((callback) => {
    return setTimeout(callback, 16); // ~60fps
  });

  global.cancelAnimationFrame = jest.fn((id) => {
    clearTimeout(id);
  });

  // Mock Web Animations API
  global.Animation = jest.fn().mockImplementation(() => ({
    play: jest.fn(),
    pause: jest.fn(),
    cancel: jest.fn(),
    finish: jest.fn(),
    reverse: jest.fn(),
    currentTime: 0,
    playbackRate: 1,
    playState: 'idle',
    ready: Promise.resolve(),
    finished: Promise.resolve()
  }));

  Element.prototype.animate = jest.fn(() => new global.Animation());

  return {
    cleanup: () => {
      delete global.requestAnimationFrame;
      delete global.cancelAnimationFrame;
      delete global.Animation;
      delete Element.prototype.animate;
    }
  };
}

/**
 * Create mock Fetch API with network simulation
 */
export function createMockFetch() {
  const originalFetch = global.fetch;

  const mockFetch = jest.fn((url, options = {}) => {
    // Simulate network delay
    const delay = options.timeout || 100;

    return new Promise((resolve, reject) => {
      setTimeout(() => {
        // Default successful response
        const mockResponse = {
          ok: true,
          status: 200,
          statusText: 'OK',
          headers: new Map([
            ['content-type', 'application/json']
          ]),
          json: () => Promise.resolve({
            success: true,
            data: 'mock response',
            url: url
          }),
          text: () => Promise.resolve('{"success": true}'),
          blob: () => Promise.resolve(new Blob()),
          arrayBuffer: () => Promise.resolve(new ArrayBuffer(0))
        };

        resolve(mockResponse);
      }, delay);
    });
  });

  global.fetch = mockFetch;

  return {
    mockFetch,
    simulateNetworkError: () => {
      global.fetch = jest.fn().mockRejectedValue(new Error('Network Error'));
    },
    simulateTimeout: (timeout = 5000) => {
      global.fetch = jest.fn(() => {
        return new Promise((_, reject) => {
          setTimeout(() => reject(new Error('Timeout')), timeout);
        });
      });
    },
    restore: () => {
      global.fetch = originalFetch;
    }
  };
}

/**
 * Create mock Storage APIs
 */
export function createMockStorage() {
  const storage = {};

  const mockStorage = {
    getItem: jest.fn((key) => storage[key] || null),
    setItem: jest.fn((key, value) => {
      storage[key] = String(value);
    }),
    removeItem: jest.fn((key) => {
      delete storage[key];
    }),
    clear: jest.fn(() => {
      Object.keys(storage).forEach(key => delete storage[key]);
    }),
    key: jest.fn((index) => Object.keys(storage)[index] || null),
    get length() {
      return Object.keys(storage).length;
    }
  };

  // Mock both localStorage and sessionStorage
  Object.defineProperty(global, 'localStorage', {
    value: mockStorage,
    writable: true
  });

  Object.defineProperty(global, 'sessionStorage', {
    value: mockStorage,
    writable: true
  });

  return mockStorage;
}

/**
 * Create mock Console for testing output
 */
export function createMockConsole() {
  const originalConsole = global.console;

  const mockConsole = {
    log: jest.fn(),
    warn: jest.fn(),
    error: jest.fn(),
    info: jest.fn(),
    debug: jest.fn(),
    trace: jest.fn(),
    group: jest.fn(),
    groupCollapsed: jest.fn(),
    groupEnd: jest.fn(),
    table: jest.fn(),
    time: jest.fn(),
    timeEnd: jest.fn(),
    clear: jest.fn(),
    count: jest.fn(),
    countReset: jest.fn(),
    assert: jest.fn()
  };

  global.console = mockConsole;

  return {
    mockConsole,
    getLogCalls: () => mockConsole.log.mock.calls,
    getErrorCalls: () => mockConsole.error.mock.calls,
    getWarnCalls: () => mockConsole.warn.mock.calls,
    restore: () => {
      global.console = originalConsole;
    }
  };
}

/**
 * Create mock Chart.js plugins for testing
 */
export function createMockChartPlugins() {
  return {
    // Mock tooltip plugin
    tooltip: {
      id: 'tooltip',
      afterInit: jest.fn(),
      beforeUpdate: jest.fn(),
      afterUpdate: jest.fn(),
      beforeDraw: jest.fn(),
      afterDraw: jest.fn()
    },

    // Mock legend plugin
    legend: {
      id: 'legend',
      afterInit: jest.fn(),
      beforeUpdate: jest.fn(),
      afterUpdate: jest.fn(),
      beforeDraw: jest.fn(),
      afterDraw: jest.fn()
    },

    // Mock title plugin
    title: {
      id: 'title',
      afterInit: jest.fn(),
      beforeUpdate: jest.fn(),
      afterUpdate: jest.fn(),
      beforeDraw: jest.fn(),
      afterDraw: jest.fn()
    }
  };
}

/**
 * Wait for async operations to complete
 */
export async function waitForAsync(ms = 0) {
  return new Promise(resolve => setTimeout(resolve, ms));
}

/**
 * Wait for condition to be true
 */
export async function waitForCondition(condition, timeout = 5000, interval = 100) {
  const startTime = Date.now();

  while (Date.now() - startTime < timeout) {
    if (condition()) {
      return true;
    }
    await waitForAsync(interval);
  }

  throw new Error(`Condition not met within ${timeout}ms`);
}

/**
 * Create comprehensive test environment
 */
export function createTestEnvironment() {
  const mockDOM = createMockDOM();
  const mockAnimations = createMockAnimations();
  const mockStorage = createMockStorage();
  const mockConsole = createMockConsole();
  const mockFetch = createMockFetch();

  return {
    cleanup: () => {
      mockDOM.cleanup();
      mockAnimations.cleanup();
      mockConsole.restore();
      mockFetch.restore();
    },
    mocks: {
      dom: mockDOM,
      animations: mockAnimations,
      storage: mockStorage,
      console: mockConsole,
      fetch: mockFetch
    }
  };
}