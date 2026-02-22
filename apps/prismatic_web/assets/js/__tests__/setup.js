/**
 * Academy JavaScript Test Setup
 *
 * Configures Jest environment for testing Alpine.js components and Chart.js integration
 * with comprehensive mocking and test utilities.
 */

import '@testing-library/jest-dom';

// Mock Chart.js with comprehensive API
const createMockChart = (config = {}) => ({
  data: config.data || { labels: [], datasets: [] },
  options: config.options || {},
  config: config,
  canvas: document.createElement('canvas'),
  ctx: null,
  update: jest.fn(),
  destroy: jest.fn(),
  render: jest.fn(),
  clear: jest.fn(),
  toBase64Image: jest.fn().mockReturnValue('data:image/png;base64,mock'),
  getElementsAtEventForMode: jest.fn().mockReturnValue([]),
  getDatasetAtEvent: jest.fn().mockReturnValue([]),
  resize: jest.fn(),
  reset: jest.fn(),
  isPointInArea: jest.fn().mockReturnValue(false)
});

global.Chart = jest.fn().mockImplementation((ctx, config) => createMockChart(config));

// Chart.js static methods and constructors
global.Chart.register = jest.fn();
global.Chart.defaults = {
  responsive: true,
  maintainAspectRatio: false,
  plugins: {
    legend: { display: true },
    tooltip: { enabled: true }
  },
  scales: {}
};

// Mock Alpine.js framework
global.Alpine = {
  data: jest.fn(),
  store: jest.fn().mockReturnValue({}),
  directive: jest.fn(),
  plugin: jest.fn(),
  start: jest.fn(),
  stop: jest.fn()
};

// Alpine.js store mock
global.Alpine.store = jest.fn().mockImplementation((name, data) => {
  if (!global.Alpine._stores) {
    global.Alpine._stores = {};
  }

  if (data) {
    global.Alpine._stores[name] = data;
    return data;
  }

  return global.Alpine._stores[name] || {};
});

// Mock DOM methods and properties
Object.defineProperty(window, 'getComputedStyle', {
  value: jest.fn().mockImplementation(() => ({
    getPropertyValue: jest.fn().mockReturnValue(''),
    width: '100px',
    height: '100px',
    display: 'block'
  }))
});

// Mock localStorage with change events
const createMockStorage = () => {
  let storage = {};

  return {
    getItem: jest.fn((key) => storage[key] || null),
    setItem: jest.fn((key, value) => {
      storage[key] = value.toString();
    }),
    removeItem: jest.fn((key) => {
      delete storage[key];
    }),
    clear: jest.fn(() => {
      storage = {};
    }),
    get length() {
      return Object.keys(storage).length;
    },
    key: jest.fn((index) => Object.keys(storage)[index] || null)
  };
};

Object.defineProperty(window, 'localStorage', { value: createMockStorage() });
Object.defineProperty(window, 'sessionStorage', { value: createMockStorage() });

// Mock fetch with configurable responses
global.fetchMock = {
  responses: new Map(),

  mockResponse: function(url, response) {
    this.responses.set(url, response);
  },

  clearMocks: function() {
    this.responses.clear();
  }
};

global.fetch = jest.fn().mockImplementation((url, options) => {
  const mockedResponse = global.fetchMock.responses.get(url);

  if (mockedResponse) {
    return Promise.resolve({
      ok: mockedResponse.ok !== false,
      status: mockedResponse.status || 200,
      statusText: mockedResponse.statusText || 'OK',
      json: () => Promise.resolve(mockedResponse.data || {}),
      text: () => Promise.resolve(JSON.stringify(mockedResponse.data || {}))
    });
  }

  // Default successful response
  return Promise.resolve({
    ok: true,
    status: 200,
    statusText: 'OK',
    json: () => Promise.resolve({}),
    text: () => Promise.resolve('{}')
  });
});

// Mock URL.createObjectURL for file downloads
global.URL.createObjectURL = jest.fn().mockReturnValue('blob:mock-url');
global.URL.revokeObjectURL = jest.fn();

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

// Mock requestAnimationFrame and cancelAnimationFrame
global.requestAnimationFrame = jest.fn().mockImplementation((cb) => {
  return setTimeout(cb, 16); // ~60fps
});

global.cancelAnimationFrame = jest.fn().mockImplementation((id) => {
  return clearTimeout(id);
});

// Mock Element.getBoundingClientRect
Element.prototype.getBoundingClientRect = jest.fn().mockReturnValue({
  top: 0,
  left: 0,
  bottom: 100,
  right: 100,
  width: 100,
  height: 100,
  x: 0,
  y: 0
});

// Mock Element.scrollIntoView
Element.prototype.scrollIntoView = jest.fn();

// Mock Canvas 2D context for Chart.js
HTMLCanvasElement.prototype.getContext = jest.fn().mockImplementation((type) => {
  if (type === '2d') {
    return {
      fillStyle: '',
      strokeStyle: '',
      lineWidth: 1,
      font: '10px sans-serif',
      textAlign: 'start',
      textBaseline: 'alphabetic',
      fillRect: jest.fn(),
      clearRect: jest.fn(),
      strokeRect: jest.fn(),
      fillText: jest.fn(),
      strokeText: jest.fn(),
      measureText: jest.fn().mockReturnValue({ width: 0 }),
      beginPath: jest.fn(),
      closePath: jest.fn(),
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
      createLinearGradient: jest.fn().mockReturnValue({
        addColorStop: jest.fn()
      }),
      getImageData: jest.fn().mockReturnValue({
        data: new Uint8ClampedArray(4)
      }),
      putImageData: jest.fn(),
      canvas: {
        width: 300,
        height: 150
      }
    };
  }
  return null;
});

// Alpine.js component testing utilities
export const createAlpineComponent = (componentName, initialData = {}) => {
  const component = global.Alpine.data.mock.calls
    .find(call => call[0] === componentName)?.[1];

  if (!component) {
    throw new Error(`Alpine component '${componentName}' not found. Make sure it's registered.`);
  }

  // Create component instance with mock $el, $dispatch, $watch, etc.
  const mockElement = document.createElement('div');
  mockElement.dataset.testid = componentName;

  const instance = {
    ...component(),
    ...initialData,
    $el: mockElement,
    $dispatch: jest.fn(),
    $watch: jest.fn(),
    $nextTick: jest.fn((callback) => {
      return Promise.resolve().then(callback);
    })
  };

  // Initialize the component if it has an init method
  if (typeof instance.init === 'function') {
    instance.init();
  }

  return { instance, element: mockElement };
};

// Chart.js testing utilities
export const createMockCanvasElement = () => {
  const canvas = document.createElement('canvas');
  canvas.width = 300;
  canvas.height = 150;
  canvas.getContext = jest.fn().mockReturnValue({
    fillStyle: '',
    strokeStyle: '',
    clearRect: jest.fn(),
    fillRect: jest.fn(),
    fillText: jest.fn(),
    measureText: jest.fn().mockReturnValue({ width: 50 }),
    canvas: canvas
  });
  return canvas;
};

// Utility for testing async operations with proper cleanup
export const waitForAsyncOperations = () => {
  return new Promise(resolve => setTimeout(resolve, 0));
};

// Custom matchers for Alpine.js components
expect.extend({
  toHaveDispatchedEvent(received, eventName, eventData) {
    const dispatchCalls = received.$dispatch.mock.calls;
    const matchingCall = dispatchCalls.find(call =>
      call[0] === eventName &&
      (!eventData || JSON.stringify(call[1]) === JSON.stringify(eventData))
    );

    return {
      message: () =>
        matchingCall
          ? `Expected component not to have dispatched event "${eventName}"${eventData ? ` with data ${JSON.stringify(eventData)}` : ''}`
          : `Expected component to have dispatched event "${eventName}"${eventData ? ` with data ${JSON.stringify(eventData)}` : ''}`,
      pass: !!matchingCall
    };
  },

  toHaveWatchedProperty(received, propertyName) {
    const watchCalls = received.$watch.mock.calls;
    const matchingCall = watchCalls.find(call => call[0] === propertyName);

    return {
      message: () =>
        matchingCall
          ? `Expected component not to be watching property "${propertyName}"`
          : `Expected component to be watching property "${propertyName}"`,
      pass: !!matchingCall
    };
  }
});

// Global test cleanup
beforeEach(() => {
  // Clear all mocks
  jest.clearAllMocks();
  global.fetchMock.clearMocks();

  // Clear Alpine stores
  if (global.Alpine._stores) {
    global.Alpine._stores = {};
  }

  // Reset DOM safely
  while (document.body.firstChild) {
    document.body.removeChild(document.body.firstChild);
  }
  while (document.head.firstChild) {
    document.head.removeChild(document.head.firstChild);
  }

  // Clear localStorage and sessionStorage
  window.localStorage.clear();
  window.sessionStorage.clear();
});

afterEach(() => {
  // Clean up any created object URLs
  jest.clearAllTimers();
});

// Console suppression for cleaner test output
const originalError = console.error;
const originalWarn = console.warn;

beforeAll(() => {
  console.error = (...args) => {
    if (args[0]?.includes?.('Warning: ReactDOM.render is deprecated')) {
      return;
    }
    originalError.call(console, ...args);
  };

  console.warn = (...args) => {
    if (args[0]?.includes?.('deprecated')) {
      return;
    }
    originalWarn.call(console, ...args);
  };
});

afterAll(() => {
  console.error = originalError;
  console.warn = originalWarn;
});