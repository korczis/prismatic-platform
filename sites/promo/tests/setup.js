/**
 * Jest Setup for Chart.js Integration Tests
 *
 * Configures testing environment for comprehensive Chart.js integration testing.
 * Includes DOM setup, Chart.js mocking, and security test configuration.
 *
 * Created: 2026-03-09
 * Version: 1.0.0
 */

require('@testing-library/jest-dom');

// Mock Chart.js for testing
global.Chart = class MockChart {
  constructor(context, config) {
    this.ctx = context;
    this.config = config;
    this.data = config.data;
    this.options = config.options;

    // Add to instances registry
    MockChart.instances = MockChart.instances || [];
    MockChart.instances.push(this);
  }

  destroy() {
    const index = MockChart.instances.indexOf(this);
    if (index > -1) {
      MockChart.instances.splice(index, 1);
    }
  }

  update(mode) {
    // Mock update functionality
  }

  static get instances() {
    return MockChart._instances || [];
  }

  static set instances(value) {
    MockChart._instances = value;
  }
};

// Mock defaults for Chart.js
global.Chart.defaults = {
  reset: jest.fn()
};

// Setup performance API mock
global.performance = global.performance || {};
if (!global.performance.now) {
  global.performance.now = jest.fn(() => Date.now());
}

// Setup fetch mock
global.fetch = jest.fn();

// Setup console methods to avoid test noise
const originalError = console.error;
console.error = (...args) => {
  // Suppress specific Chart.js warnings in tests
  if (args[0] && args[0].includes && args[0].includes('Chart.js')) {
    return;
  }
  originalError(...args);
};

// Setup DOM environment
Object.defineProperty(window, 'innerWidth', {
  writable: true,
  configurable: true,
  value: 1024,
});

Object.defineProperty(window, 'innerHeight', {
  writable: true,
  configurable: true,
  value: 768,
});

// Mock localStorage
const localStorageMock = {
  getItem: jest.fn(),
  setItem: jest.fn(),
  removeItem: jest.fn(),
  clear: jest.fn(),
};
global.localStorage = localStorageMock;

// Mock sessionStorage
global.sessionStorage = localStorageMock;

// Setup test environment cleanup
afterEach(() => {
  // Clean up Chart instances
  if (global.Chart && global.Chart.instances) {
    global.Chart.instances.forEach(chart => chart.destroy());
    global.Chart.instances = [];
  }

  // Clear fetch mock
  if (global.fetch && global.fetch.mockClear) {
    global.fetch.mockClear();
  }

  // Clear localStorage mock
  localStorageMock.getItem.mockClear();
  localStorageMock.setItem.mockClear();
  localStorageMock.removeItem.mockClear();
  localStorageMock.clear.mockClear();
});
