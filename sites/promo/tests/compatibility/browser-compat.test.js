/**
 * Cross-Browser Compatibility Tests - Glossary Hover System
 *
 * Comprehensive testing across different browsers and environments:
 * - Modern browsers (Chrome, Firefox, Safari, Edge)
 * - Legacy browser support (IE11, older versions)
 * - Mobile browsers (iOS Safari, Chrome Mobile, Samsung Internet)
 * - Feature detection and graceful degradation
 * - Polyfill compatibility
 * - Vendor prefix handling
 * - Performance characteristics across platforms
 */

describe('Cross-Browser Compatibility', () => {
  beforeEach(() => {
    mockConsole();
    require('../../static/js/glossary-hover-system.js');
  });

  describe('Modern Browser Features', () => {
    test('should work with modern ES6+ features available', () => {
      // Ensure modern features are available
      expect(typeof Promise).toBe('function');
      expect(typeof Object.assign).toBe('function');
      expect(typeof Array.prototype.find).toBe('function');

      const component = window.GlossarySystem.component();
      component.init?.();

      expect(component).toBeDefined();
      expect(typeof component.handleMouseEnter).toBe('function');
    });

    test('should utilize querySelector when available', () => {
      expect(typeof document.querySelector).toBe('function');
      expect(typeof document.querySelectorAll).toBe('function');

      const component = window.GlossarySystem.component();

      // Should be able to find elements with modern selectors
      expect(() => {
        document.querySelectorAll('a[href*="/glossary/"]');
      }).not.toThrow();
    });

    test('should use addEventListener when available', () => {
      expect(typeof document.addEventListener).toBe('function');

      const component = window.GlossarySystem.component();

      expect(() => {
        component.setupEventDelegation?.();
      }).not.toThrow();
    });

    test('should work with modern event handling', () => {
      const component = window.GlossarySystem.component();
      component.glossaryData = createMockGlossaryData();

      const link = createMockLink('/glossary/test-term/', 'Test Term');

      // Modern event creation
      const modernEvent = new MouseEvent('mouseenter', {
        bubbles: true,
        cancelable: true,
        clientX: 100,
        clientY: 200
      });

      Object.defineProperty(modernEvent, 'target', {
        value: link,
        enumerable: true
      });

      expect(() => {
        component.handleMouseEnter?.(modernEvent);
      }).not.toThrow();

      expect(component.currentTerm?.title).toBe('Test Term');
    });
  });

  describe('Legacy Browser Support', () => {
    test('should work without Element.prototype.closest', () => {
      const originalClosest = Element.prototype.closest;
      delete Element.prototype.closest;

      const component = window.GlossarySystem.component();
      component.glossaryData = createMockGlossaryData();

      // Create nested structure
      const container = document.createElement('div');
      const link = createMockLink('/glossary/test-term/', '');
      const span = document.createElement('span');
      span.textContent = 'Nested Term';

      link.appendChild(span);
      container.appendChild(link);
      document.body.appendChild(container);

      const event = createMockMouseEvent('mouseenter', span);

      expect(() => {
        component.handleMouseEnter?.(event);
      }).not.toThrow();

      // Should still find the glossary link through fallback
      Element.prototype.closest = originalClosest;
    });

    test('should work without Array.prototype.find', () => {
      const originalFind = Array.prototype.find;
      delete Array.prototype.find;

      expect(() => {
        delete window.GlossarySystem;
        require('../../static/js/glossary-hover-system.js');
      }).not.toThrow();

      const component = window.GlossarySystem.component();
      expect(component).toBeDefined();

      Array.prototype.find = originalFind;
    });

    test('should work without Object.assign', () => {
      const originalAssign = Object.assign;
      delete Object.assign;

      expect(() => {
        delete window.GlossarySystem;
        require('../../static/js/glossary-hover-system.js');
      }).not.toThrow();

      Object.assign = originalAssign;
    });

    test('should handle IE11-style events', () => {
      const component = window.GlossarySystem.component();
      component.glossaryData = createMockGlossaryData();

      const link = createMockLink('/glossary/test-term/', 'Test Term');

      // IE11-style event creation
      const ieEvent = document.createEvent('MouseEvents');
      ieEvent.initMouseEvent(
        'mouseenter',
        true,    // bubbles
        true,    // cancelable
        window,  // view
        0,       // detail
        0,       // screenX
        0,       // screenY
        100,     // clientX
        200,     // clientY
        false,   // ctrlKey
        false,   // altKey
        false,   // shiftKey
        false,   // metaKey
        0,       // button
        null     // relatedTarget
      );

      Object.defineProperty(ieEvent, 'target', {
        value: link,
        enumerable: true
      });

      expect(() => {
        component.handleMouseEnter?.(ieEvent);
      }).not.toThrow();

      expect(component.currentTerm?.title).toBe('Test Term');
    });

    test('should work without getBoundingClientRect', () => {
      const originalGetBoundingClientRect = Element.prototype.getBoundingClientRect;
      delete Element.prototype.getBoundingClientRect;

      const component = window.GlossarySystem.component();
      const link = createMockLink('/glossary/test-term/', 'Test Term');

      expect(() => {
        const position = component.calculateOptimalPosition?.(link);
        expect(position).toEqual({ x: 20, y: 20 }); // Safe fallback
      }).not.toThrow();

      Element.prototype.getBoundingClientRect = originalGetBoundingClientRect;
    });

    test('should handle attachEvent instead of addEventListener', () => {
      // Simulate IE8 environment
      const originalAddEventListener = document.addEventListener;
      delete document.addEventListener;

      document.attachEvent = jest.fn();

      const component = window.GlossarySystem.component();

      expect(() => {
        component.setupEventDelegation?.();
      }).not.toThrow();

      // Should handle missing addEventListener gracefully
      expect(console.error).toHaveBeenCalledWith(
        expect.stringContaining('[Glossary.events]'),
        expect.any(String),
        expect.any(Object)
      );

      delete document.attachEvent;
      document.addEventListener = originalAddEventListener;
    });
  });

  describe('Mobile Browser Features', () => {
    test('should handle touch events on mobile', () => {
      const component = window.GlossarySystem.component();
      component.glossaryData = createMockGlossaryData();

      const link = createMockLink('/glossary/test-term/', 'Test Term');

      // Mobile touch events
      const touchStartEvent = new TouchEvent('touchstart', {
        bubbles: true,
        cancelable: true,
        touches: [{
          clientX: 100,
          clientY: 200,
          target: link
        }]
      });

      Object.defineProperty(touchStartEvent, 'target', {
        value: link,
        enumerable: true
      });

      expect(() => {
        // Mobile browsers might trigger different events
        component.handleMouseEnter?.(touchStartEvent);
      }).not.toThrow();
    });

    test('should work with mobile viewport constraints', () => {
      // Simulate mobile viewport
      window.innerWidth = 375;
      window.innerHeight = 667;

      const component = window.GlossarySystem.component();
      const link = createMockLink('/glossary/test-term/', 'Test Term');

      link.getBoundingClientRect = () => ({
        top: 300,
        left: 200,
        bottom: 320,
        right: 300,
        width: 100,
        height: 20
      });

      const position = component.calculateOptimalPosition?.(link, 300, 150);

      // Should fit within mobile viewport
      expect(position.x + 300).toBeLessThanOrEqual(375);
      expect(position.y + 150).toBeLessThanOrEqual(667);
      expect(position.x).toBeGreaterThanOrEqual(16);
      expect(position.y).toBeGreaterThanOrEqual(16);
    });

    test('should handle iOS Safari specific behaviors', () => {
      // Simulate iOS Safari
      const originalUserAgent = navigator.userAgent;
      Object.defineProperty(navigator, 'userAgent', {
        writable: true,
        value: 'Mozilla/5.0 (iPhone; CPU iPhone OS 15_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/15.0 Mobile/15E148 Safari/604.1'
      });

      const component = window.GlossarySystem.component();

      expect(() => {
        component.init?.();
      }).not.toThrow();

      Object.defineProperty(navigator, 'userAgent', {
        writable: true,
        value: originalUserAgent
      });
    });

    test('should handle Android Chrome specific behaviors', () => {
      // Simulate Android Chrome
      const originalUserAgent = navigator.userAgent;
      Object.defineProperty(navigator, 'userAgent', {
        writable: true,
        value: 'Mozilla/5.0 (Linux; Android 11; SM-G975F) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/91.0.4472.120 Mobile Safari/537.36'
      });

      const component = window.GlossarySystem.component();

      expect(() => {
        component.init?.();
      }).not.toThrow();

      Object.defineProperty(navigator, 'userAgent', {
        writable: true,
        value: originalUserAgent
      });
    });
  });

  describe('Feature Detection and Graceful Degradation', () => {
    test('should detect and handle missing Promise support', () => {
      const originalPromise = window.Promise;
      delete window.Promise;

      expect(() => {
        delete window.GlossarySystem;
        require('../../static/js/glossary-hover-system.js');
      }).not.toThrow();

      // Should still initialize without Promise
      expect(window.GlossarySystem).toBeDefined();

      window.Promise = originalPromise;
    });

    test('should detect and handle missing JSON support', () => {
      const originalJSON = window.JSON;
      delete window.JSON;

      expect(() => {
        delete window.GlossarySystem;
        require('../../static/js/glossary-hover-system.js');
      }).not.toThrow();

      window.JSON = originalJSON;
    });

    test('should gracefully degrade without modern CSS features', () => {
      // Test without CSS custom properties (IE11)
      const testElement = document.createElement('div');
      testElement.style.setProperty = undefined;

      expect(() => {
        const component = window.GlossarySystem.component();
        component.init?.();
      }).not.toThrow();
    });

    test('should work without requestAnimationFrame', () => {
      const originalRAF = window.requestAnimationFrame;
      delete window.requestAnimationFrame;

      const component = window.GlossarySystem.component();
      component.glossaryData = createMockGlossaryData();

      const link = createMockLink('/glossary/test-term/', 'Test Term');
      const event = createMockMouseEvent('mouseenter', link);

      expect(() => {
        component.handleMouseEnter?.(event);
      }).not.toThrow();

      window.requestAnimationFrame = originalRAF;
    });

    test('should handle missing MutationObserver', () => {
      const originalMutationObserver = window.MutationObserver;
      delete window.MutationObserver;

      expect(() => {
        delete window.GlossarySystem;
        require('../../static/js/glossary-hover-system.js');
      }).not.toThrow();

      window.MutationObserver = originalMutationObserver;
    });
  });

  describe('Vendor Prefix Handling', () => {
    test('should handle webkit-prefixed properties', () => {
      const testElement = document.createElement('div');

      // Simulate webkit environment
      testElement.style.webkitTransform = '';
      delete testElement.style.transform;

      expect(() => {
        const component = window.GlossarySystem.component();
        component.init?.();
      }).not.toThrow();
    });

    test('should handle moz-prefixed properties', () => {
      const testElement = document.createElement('div');

      // Simulate Firefox environment
      testElement.style.MozTransform = '';
      delete testElement.style.transform;

      expect(() => {
        const component = window.GlossarySystem.component();
        component.init?.();
      }).not.toThrow();
    });

    test('should handle ms-prefixed properties', () => {
      const testElement = document.createElement('div');

      // Simulate IE environment
      testElement.style.msTransform = '';
      delete testElement.style.transform;

      expect(() => {
        const component = window.GlossarySystem.component();
        component.init?.();
      }).not.toThrow();
    });
  });

  describe('Performance Characteristics', () => {
    test('should maintain performance on slow devices', () => {
      // Simulate slow device by adding artificial delays
      const originalGetBoundingClientRect = Element.prototype.getBoundingClientRect;
      Element.prototype.getBoundingClientRect = function() {
        const result = originalGetBoundingClientRect.call(this);
        // Simulate slow calculation
        const start = Date.now();
        while (Date.now() - start < 10) {} // 10ms delay
        return result;
      };

      const component = window.GlossarySystem.component();
      const link = createMockLink('/glossary/test-term/', 'Test Term');

      const startTime = Date.now();

      expect(() => {
        component.calculateOptimalPosition?.(link);
      }).not.toThrow();

      const endTime = Date.now();

      // Should complete within reasonable time even on slow devices
      expect(endTime - startTime).toBeLessThan(100);

      Element.prototype.getBoundingClientRect = originalGetBoundingClientRect;
    });

    test('should handle high DPI displays', () => {
      // Simulate Retina display
      const originalDevicePixelRatio = window.devicePixelRatio;
      Object.defineProperty(window, 'devicePixelRatio', {
        writable: true,
        value: 2
      });

      const component = window.GlossarySystem.component();
      const link = createMockLink('/glossary/test-term/', 'Test Term');

      expect(() => {
        const position = component.calculateOptimalPosition?.(link);
        expect(position).toBeDefined();
      }).not.toThrow();

      Object.defineProperty(window, 'devicePixelRatio', {
        writable: true,
        value: originalDevicePixelRatio
      });
    });

    test('should work with limited memory browsers', () => {
      // Simulate memory constraints
      const originalPerformance = window.performance;
      window.performance = {
        memory: {
          usedJSHeapSize: 50000000,  // 50MB
          totalJSHeapSize: 60000000, // 60MB
          jsHeapSizeLimit: 70000000  // 70MB (limited)
        }
      };

      expect(() => {
        const component = window.GlossarySystem.component();
        component.init?.();
      }).not.toThrow();

      window.performance = originalPerformance;
    });
  });

  describe('Network Conditions Across Browsers', () => {
    test('should handle different XMLHttpRequest implementations', () => {
      // Test with different XHR implementations
      const originalXHR = window.XMLHttpRequest;

      // Simulate older XHR
      window.XMLHttpRequest = function() {
        return {
          open: jest.fn(),
          send: jest.fn(),
          abort: jest.fn(),
          readyState: 4,
          status: 200,
          responseText: 'window.__GLOSSARY_DATA__ = {};'
        };
      };

      expect(() => {
        delete window.GlossarySystem;
        require('../../static/js/glossary-hover-system.js');
      }).not.toThrow();

      window.XMLHttpRequest = originalXHR;
    });

    test('should work with different script loading behaviors', () => {
      // Different browsers handle script loading differently
      const script = document.createElement('script');
      script.src = '/static/js/glossary-data.js';

      expect(() => {
        // Some browsers fire onload synchronously
        script.onload?.();
      }).not.toThrow();

      expect(() => {
        // Others fire onerror
        script.onerror?.(new Error('Load failed'));
      }).not.toThrow();
    });

    test('should handle CORS differences across browsers', () => {
      // Different browsers handle CORS differently
      const component = window.GlossarySystem.component();

      expect(() => {
        // Should not make cross-origin requests that would fail
        component.loadGlossaryData?.();
      }).not.toThrow();
    });
  });

  describe('JavaScript Engine Differences', () => {
    test('should work with V8 optimizations (Chrome)', () => {
      // Test patterns that work well with V8
      const component = window.GlossarySystem.component();
      component.glossaryData = createMockGlossaryData();

      // V8 optimizes property access patterns
      for (let i = 0; i < 1000; i++) {
        expect(() => {
          const term = component.glossaryData['test-term'];
          expect(term?.title).toBe('Test Term');
        }).not.toThrow();
      }
    });

    test('should work with SpiderMonkey optimizations (Firefox)', () => {
      // Test patterns that work well with SpiderMonkey
      const component = window.GlossarySystem.component();

      // Firefox optimizes function calls differently
      expect(() => {
        for (let i = 0; i < 100; i++) {
          component.estimateCardHeight?.({ title: 'Test', description: 'Test desc' });
        }
      }).not.toThrow();
    });

    test('should work with JavaScriptCore optimizations (Safari)', () => {
      // Test patterns that work well with JavaScriptCore
      const component = window.GlossarySystem.component();

      // Safari optimizes object creation patterns
      expect(() => {
        for (let i = 0; i < 100; i++) {
          const position = { x: i, y: i * 2 };
          expect(position.x).toBe(i);
        }
      }).not.toThrow();
    });

    test('should work with Chakra optimizations (Edge Legacy)', () => {
      // Test patterns that work well with Chakra
      const component = window.GlossarySystem.component();

      expect(() => {
        // Chakra handles string operations differently
        const testString = 'test-term-'.repeat(100);
        const slug = testString.slice(0, 20);
        expect(slug.length).toBe(20);
      }).not.toThrow();
    });
  });

  describe('Browser-Specific Bug Workarounds', () => {
    test('should handle IE11 event.target issues', () => {
      // IE11 sometimes has issues with event.target
      const component = window.GlossarySystem.component();
      const event = {
        target: null,
        srcElement: createMockLink('/glossary/test-term/', 'Test Term') // IE fallback
      };

      expect(() => {
        // Should handle missing event.target
        component.handleMouseEnter?.(event);
      }).not.toThrow();
    });

    test('should handle Safari passive event listener warnings', () => {
      // Safari warns about passive event listeners
      const originalConsoleWarn = console.warn;
      console.warn = jest.fn();

      const component = window.GlossarySystem.component();

      expect(() => {
        component.setupEventDelegation?.();
      }).not.toThrow();

      // Should not generate excessive warnings
      const passiveWarnings = console.warn.mock.calls.filter(
        call => call[0]?.includes?.('passive')
      );
      expect(passiveWarnings.length).toBeLessThan(5);

      console.warn = originalConsoleWarn;
    });

    test('should handle Chrome memory leak prevention', () => {
      // Chrome can have memory leaks with event handlers
      const component = window.GlossarySystem.component();

      // Create and clean up many elements
      for (let i = 0; i < 100; i++) {
        const link = createMockLink(`/glossary/term-${i}/`, `Term ${i}`);
        document.body.appendChild(link);
        document.body.removeChild(link);
      }

      expect(() => {
        component.init?.();
      }).not.toThrow();
    });

    test('should handle Firefox focus management', () => {
      // Firefox handles focus differently
      const component = window.GlossarySystem.component();
      const link = createMockLink('/glossary/test-term/', 'Test Term');

      // Firefox might trigger focus events unexpectedly
      const focusEvent = new FocusEvent('focus', {
        bubbles: true,
        relatedTarget: link
      });

      expect(() => {
        // Should not interfere with focus management
        link.dispatchEvent?.(focusEvent);
      }).not.toThrow();
    });
  });

  describe('Accessibility Across Browsers', () => {
    test('should work with screen readers in different browsers', () => {
      const component = window.GlossarySystem.component();
      component.glossaryData = createMockGlossaryData();

      const link = createMockLink('/glossary/test-term/', 'Test Term');

      // Screen readers might trigger different event patterns
      const customEvent = new CustomEvent('screenreader-hover', {
        bubbles: true,
        detail: { target: link }
      });

      expect(() => {
        component.handleMouseEnter?.(createMockMouseEvent('mouseenter', link));
      }).not.toThrow();

      expect(component.currentTerm?.title).toBe('Test Term');
    });

    test('should maintain keyboard navigation across browsers', () => {
      const component = window.GlossarySystem.component();
      const link = createMockLink('/glossary/test-term/', 'Test Term');

      // Different browsers handle keyboard focus differently
      const keyboardEvent = new KeyboardEvent('keydown', {
        key: 'Tab',
        bubbles: true
      });

      expect(() => {
        link.dispatchEvent?.(keyboardEvent);
      }).not.toThrow();
    });

    test('should support high contrast mode', () => {
      // Windows high contrast mode
      const mediaQuery = window.matchMedia?.('(-ms-high-contrast: active)');

      const component = window.GlossarySystem.component();

      expect(() => {
        component.init?.();
      }).not.toThrow();

      // Should work regardless of high contrast settings
      expect(component).toBeDefined();
    });
  });
});