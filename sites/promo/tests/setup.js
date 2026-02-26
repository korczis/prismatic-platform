/**
 * Jest Test Setup for Glossary Hover System
 */

// Mock Alpine.js
global.Alpine = {
  data: jest.fn(),
  version: '3.13.0'
};

// Mock viewport dimensions
Object.defineProperty(window, 'innerWidth', {
  writable: true,
  configurable: true,
  value: 1024
});

Object.defineProperty(window, 'innerHeight', {
  writable: true,
  configurable: true,
  value: 768
});

Object.defineProperty(window, 'pageXOffset', {
  writable: true,
  configurable: true,
  value: 0
});

Object.defineProperty(window, 'pageYOffset', {
  writable: true,
  configurable: true,
  value: 0
});

// Mock getBoundingClientRect with a sensible default
Element.prototype.getBoundingClientRect = jest.fn(function () {
  return {
    top: 100,
    left: 200,
    bottom: 120,
    right: 300,
    width: 100,
    height: 20,
    x: 200,
    y: 100
  };
});

window.scrollTo = jest.fn();

// ---------------------------------------------------------------------------
// Console mock utilities
// ---------------------------------------------------------------------------

global.mockConsole = function () {
  jest.spyOn(console, 'log').mockImplementation();
  jest.spyOn(console, 'warn').mockImplementation();
  jest.spyOn(console, 'error').mockImplementation();
};

global.restoreConsole = function () {
  if (console.log.mockRestore) { console.log.mockRestore(); }
  if (console.warn.mockRestore) { console.warn.mockRestore(); }
  if (console.error.mockRestore) { console.error.mockRestore(); }
};

// ---------------------------------------------------------------------------
// Test factories
// ---------------------------------------------------------------------------

global.createMockLink = function (href, text) {
  var link = document.createElement('a');
  link.href = href || '/glossary/test-term/';
  link.textContent = text || 'Test Term';
  link.setAttribute('href', href || '/glossary/test-term/');
  return link;
};

global.createMockGlossaryData = function () {
  return {
    'test-term': {
      title: 'Test Term',
      description: 'A test term for unit testing purposes.'
    },
    'long-term': {
      title: 'Long Term Name That Wraps',
      description: 'This is a very long description that would wrap across multiple lines in the hover card and is used for testing height calculations and positioning edge cases in various viewport configurations.'
    },
    'special-chars': {
      title: 'Special & Characters',
      description: 'Term with special characters that need proper escaping and sanitization.'
    }
  };
};

global.createMockMouseEvent = function (type, target) {
  var event = new MouseEvent(type || 'mouseenter', {
    bubbles: true,
    cancelable: true,
    clientX: 250,
    clientY: 150
  });

  if (target) {
    Object.defineProperty(event, 'target', {
      value: target,
      enumerable: true
    });
  }

  return event;
};

// ---------------------------------------------------------------------------
// Mock error tracker
// ---------------------------------------------------------------------------

global.mockErrorTracker = {
  captureException: jest.fn(),
  captureMessage: jest.fn()
};

// ---------------------------------------------------------------------------
// Per-test reset
// ---------------------------------------------------------------------------

beforeEach(function () {
  // Reset DOM
  document.body.innerHTML = '';
  document.head.innerHTML = '';

  // Reset viewport
  window.innerWidth = 1024;
  window.innerHeight = 768;
  window.pageXOffset = 0;
  window.pageYOffset = 0;

  // Reset globals
  window.__GLOSSARY_DATA__ = createMockGlossaryData();
  window.GlossarySystem = undefined;
  window.errorTracker = mockErrorTracker;

  // Reset Alpine mock
  Alpine.data.mockClear();

  restoreConsole();
});

afterEach(function () {
  jest.clearAllTimers();
  restoreConsole();
});
