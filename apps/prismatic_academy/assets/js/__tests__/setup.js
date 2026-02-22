/**
 * Jest setup for Prismatic Academy JavaScript tests
 * Configures Chart.js, Alpine.js, and Phoenix LiveView testing environment
 */

// Mock Chart.js
const mockChart = {
  Chart: class MockChart {
    constructor(context, config) {
      this.ctx = context;
      this.config = config;
      this.data = config.data || { labels: [], datasets: [] };
      this.options = config.options || {};
      this.type = config.type || 'line';
      this.destroyed = false;
    }

    update(mode) {
      if (this.destroyed) throw new Error('Chart has been destroyed');
      this.lastUpdateMode = mode;
      return Promise.resolve();
    }

    destroy() {
      this.destroyed = true;
    }

    resize() {
      if (this.destroyed) throw new Error('Chart has been destroyed');
    }

    render() {
      if (this.destroyed) throw new Error('Chart has been destroyed');
    }

    getElementsAtEventForMode(event, mode, options, useFinalPosition) {
      return [];
    }

    toBase64Image() {
      return 'data:image/png;base64,mock-image-data';
    }
  },

  registerables: [],

  register: jest.fn(),
  unregister: jest.fn()
};

// Set up Chart.js mock
global.Chart = mockChart.Chart;
Object.assign(global.Chart, mockChart);

// Mock Canvas API
HTMLCanvasElement.prototype.getContext = jest.fn(() => ({
  fillRect: jest.fn(),
  clearRect: jest.fn(),
  getImageData: jest.fn(() => ({ data: [] })),
  putImageData: jest.fn(),
  createImageData: jest.fn(() => ({ data: [] })),
  setTransform: jest.fn(),
  drawImage: jest.fn(),
  save: jest.fn(),
  fillText: jest.fn(),
  restore: jest.fn(),
  beginPath: jest.fn(),
  moveTo: jest.fn(),
  lineTo: jest.fn(),
  closePath: jest.fn(),
  stroke: jest.fn(),
  translate: jest.fn(),
  scale: jest.fn(),
  rotate: jest.fn(),
  arc: jest.fn(),
  fill: jest.fn(),
  measureText: jest.fn(() => ({ width: 100 })),
  transform: jest.fn(),
  rect: jest.fn(),
  clip: jest.fn()
}));

// Mock ResizeObserver
global.ResizeObserver = class ResizeObserver {
  constructor(callback) {
    this.callback = callback;
  }
  observe() {}
  unobserve() {}
  disconnect() {}
};

// Mock IntersectionObserver
global.IntersectionObserver = class IntersectionObserver {
  constructor(callback, options) {
    this.callback = callback;
    this.options = options;
  }
  observe() {}
  unobserve() {}
  disconnect() {}
};

// Mock Alpine.js
global.Alpine = {
  data: jest.fn((name, factory) => {
    global.Alpine._data = global.Alpine._data || {};
    global.Alpine._data[name] = factory;
  }),

  store: jest.fn((name, data) => {
    global.Alpine._stores = global.Alpine._stores || {};
    global.Alpine._stores[name] = data;
  }),

  start: jest.fn(),

  directive: jest.fn(),

  magic: jest.fn(),

  // Mock Alpine reactive proxy
  reactive: (data) => new Proxy(data, {
    set(target, property, value) {
      target[property] = value;
      return true;
    }
  }),

  // Mock Alpine store access
  $store: {},
  $nextTick: (fn) => Promise.resolve().then(fn)
};

// Mock Phoenix LiveView
global.Phoenix = {
  Socket: class MockSocket {
    constructor(endpoint, opts) {
      this.endpoint = endpoint;
      this.opts = opts || {};
      this.channels = [];
      this.connected = false;
    }

    connect() {
      this.connected = true;
      return this;
    }

    disconnect() {
      this.connected = false;
    }

    channel(topic, params) {
      const mockChannel = {
        topic,
        params: params || {},
        joined: false,

        join() {
          this.joined = true;
          return {
            receive: jest.fn(() => this)
          };
        },

        leave() {
          this.joined = false;
        },

        push: jest.fn(() => ({
          receive: jest.fn(() => ({}))
        })),

        on: jest.fn(),
        off: jest.fn()
      };

      this.channels.push(mockChannel);
      return mockChannel;
    }
  },

  LiveView: {
    Hooks: {}
  }
};

// Mock LiveView hooks
global.liveSocket = {
  getSocket: () => new global.Phoenix.Socket('/live', {}),
  connect: jest.fn(),
  disconnect: jest.fn(),
  isConnected: () => true
};

// Mock DOM APIs commonly used in Academy
global.MutationObserver = class MutationObserver {
  constructor(callback) {
    this.callback = callback;
  }
  observe() {}
  disconnect() {}
};

// Mock localStorage
const localStorageMock = {
  getItem: jest.fn(),
  setItem: jest.fn(),
  removeItem: jest.fn(),
  clear: jest.fn()
};
global.localStorage = localStorageMock;

// Mock sessionStorage
const sessionStorageMock = {
  getItem: jest.fn(),
  setItem: jest.fn(),
  removeItem: jest.fn(),
  clear: jest.fn()
};
global.sessionStorage = sessionStorageMock;

// Mock URLSearchParams
global.URLSearchParams = class URLSearchParams {
  constructor(init) {
    this.params = new Map();
    if (typeof init === 'string') {
      init.split('&').forEach(pair => {
        const [key, value] = pair.split('=');
        if (key) this.params.set(decodeURIComponent(key), decodeURIComponent(value || ''));
      });
    }
  }

  get(key) { return this.params.get(key); }
  set(key, value) { this.params.set(key, value); }
  has(key) { return this.params.has(key); }
  delete(key) { this.params.delete(key); }
  toString() {
    const pairs = [];
    this.params.forEach((value, key) => {
      pairs.push(`${encodeURIComponent(key)}=${encodeURIComponent(value)}`);
    });
    return pairs.join('&');
  }
};

// Mock fetch for API testing
global.fetch = jest.fn(() =>
  Promise.resolve({
    ok: true,
    status: 200,
    statusText: 'OK',
    json: () => Promise.resolve({}),
    text: () => Promise.resolve(''),
    headers: new Map()
  })
);

// Mock Academy-specific globals
global.academyConfig = {
  apiEndpoint: '/api/v1/academy',
  swaggerEndpoint: '/api/v1/swagger',
  labsEndpoint: '/labs',
  telemetryEnabled: true,
  debugMode: false
};

// Mock Academy telemetry
global.academyTelemetry = {
  track: jest.fn(),
  trackEvent: jest.fn(),
  trackError: jest.fn(),
  flush: jest.fn()
};

// Console warnings for NO MERCY compliance
const originalConsoleWarn = console.warn;
console.warn = (...args) => {
  const message = args.join(' ');

  // Fail tests on mock/stub warnings (NO MERCY enforcement)
  if (message.includes('mock') ||
      message.includes('stub') ||
      message.includes('fake') ||
      message.includes('Mock') ||
      message.includes('Stub') ||
      message.includes('Fake')) {
    throw new Error(`NO MERCY VIOLATION: Mock/stub detected in test: ${message}`);
  }

  originalConsoleWarn.apply(console, args);
};

// Test utilities
global.academyTestUtils = {
  // Wait for Alpine.js reactivity
  waitForAlpine: (timeout = 1000) => {
    return new Promise((resolve) => {
      setTimeout(resolve, 10);  // Alpine runs on next tick
    });
  },

  // Wait for Chart.js updates
  waitForChart: (chart, timeout = 1000) => {
    return Promise.resolve();  // Mock charts update synchronously
  },

  // Simulate LiveView push event
  simulateLiveViewEvent: (hook, eventName, eventData) => {
    if (hook.handleEvent) {
      hook.handleEvent(eventName, eventData);
    }
  },

  // Create mock Canvas context
  createMockCanvasContext: () => ({
    canvas: { width: 400, height: 200 },
    fillRect: jest.fn(),
    strokeRect: jest.fn(),
    clearRect: jest.fn(),
    beginPath: jest.fn(),
    fill: jest.fn(),
    stroke: jest.fn(),
    arc: jest.fn(),
    rect: jest.fn(),
    fillText: jest.fn(),
    measureText: jest.fn(() => ({ width: 100 }))
  })
};

// Error handling for async tests
process.on('unhandledRejection', (reason, promise) => {
  console.error('Unhandled Rejection at:', promise, 'reason:', reason);
  process.exit(1);
});

// Cleanup after each test
afterEach(() => {
  // Clear all mocks
  jest.clearAllMocks();

  // Reset fetch mock
  if (global.fetch.mockClear) {
    global.fetch.mockClear();
  }

  // Clear localStorage/sessionStorage
  if (global.localStorage.clear) {
    global.localStorage.clear();
  }
  if (global.sessionStorage.clear) {
    global.sessionStorage.clear();
  }

  // Reset Academy telemetry
  if (global.academyTelemetry.flush) {
    global.academyTelemetry.flush();
  }
});