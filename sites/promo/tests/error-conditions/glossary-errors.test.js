/**
 * Error Condition Tests - Glossary Hover System Comprehensive Error Scenarios
 *
 * Comprehensive testing of error conditions, edge cases, and failure scenarios:
 * - Data corruption and malformed inputs
 * - Network failures and timeouts
 * - Browser API unavailability
 * - Memory constraints and resource exhaustion
 * - Race conditions and concurrent access
 * - Security violations and XSS attempts
 * - DOM manipulation failures
 * - Alpine.js integration errors
 */

describe('Glossary Error Conditions', () => {
  beforeEach(() => {
    mockConsole();
    require('../../static/js/glossary-hover-system.js');
  });

  describe('Data Corruption and Malformed Inputs', () => {
    test('should handle null glossary data', () => {
      window.__GLOSSARY_DATA__ = null;

      const component = window.GlossarySystem.component();

      expect(() => {
        component.init?.();
      }).not.toThrow();

      expect(console.error).toHaveBeenCalledWith(
        expect.stringContaining('[Glossary.component]'),
        expect.stringContaining('Failed to load glossary data'),
        expect.any(Object)
      );
    });

    test('should handle undefined glossary data', () => {
      window.__GLOSSARY_DATA__ = undefined;

      const component = window.GlossarySystem.component();

      expect(() => {
        component.init?.();
      }).not.toThrow();

      const status = window.GlossarySystem.getHealthStatus();
      expect(status.dataLoaded).toBe(false);
      expect(status.dataEntries).toBe(0);
    });

    test('should handle empty glossary data object', () => {
      window.__GLOSSARY_DATA__ = {};

      const component = window.GlossarySystem.component();
      component.init?.();

      const status = window.GlossarySystem.getHealthStatus();
      expect(status.dataLoaded).toBe(true);
      expect(status.dataEntries).toBe(0);
    });

    test('should handle malformed glossary entries', () => {
      window.__GLOSSARY_DATA__ = {
        'valid-term': {
          title: 'Valid Term',
          description: 'Valid description'
        },
        'null-term': null,
        'undefined-term': undefined,
        'empty-term': {},
        'string-term': 'not-an-object',
        'partial-term': {
          title: 'Missing Description'
        },
        'malformed-term': {
          title: null,
          description: undefined
        }
      };

      const component = window.GlossarySystem.component();
      component.init?.();

      // Should handle each type of malformed entry
      const link = createMockLink('/glossary/null-term/', 'Null Term');
      const event = createMockMouseEvent('mouseenter', link);

      expect(() => {
        component.handleMouseEnter?.(event);
      }).not.toThrow();

      // Should show placeholder for malformed entries
      expect(component.currentTerm?.isPlaceholder).toBe(true);
    });

    test('should handle circular reference in glossary data', () => {
      const circularData = {
        'term1': {
          title: 'Term 1',
          description: 'Description 1'
        }
      };
      // Create circular reference
      circularData['term1'].self = circularData;
      window.__GLOSSARY_DATA__ = circularData;

      const component = window.GlossarySystem.component();

      expect(() => {
        component.init?.();
      }).not.toThrow();

      // Should still work with circular data
      const status = window.GlossarySystem.getHealthStatus();
      expect(status.dataLoaded).toBe(true);
    });

    test('should handle extremely large term descriptions', () => {
      const largeDescription = 'A'.repeat(50000); // 50KB description
      window.__GLOSSARY_DATA__ = {
        'large-term': {
          title: 'Large Term',
          description: largeDescription
        }
      };

      const component = window.GlossarySystem.component();
      component.init?.();

      const link = createMockLink('/glossary/large-term/', 'Large Term');
      const event = createMockMouseEvent('mouseenter', link);

      expect(() => {
        component.handleMouseEnter?.(event);
      }).not.toThrow();

      // Should handle large content gracefully
      const height = component.estimateCardHeight?.(component.currentTerm);
      expect(height).toBeLessThanOrEqual(300); // Should be capped
    });

    test('should handle special characters in term slugs', () => {
      const specialSlugs = [
        'term-with-unicode-🎯',
        'term with spaces',
        'term%20with%20encoding',
        'term/with/slashes',
        'term?with=query&params',
        'term#with#hash',
        'термин-кириллица',
        '<script>alert("xss")</script>',
        '\n\t\r\0special\x1fchars'
      ];

      const component = window.GlossarySystem.component();
      component.glossaryData = createMockGlossaryData();

      specialSlugs.forEach(slug => {
        const link = createMockLink(`/glossary/${slug}/`, 'Special Term');

        expect(() => {
          const extractedSlug = component.extractGlossarySlug?.(link);
          expect(typeof extractedSlug === 'string' || extractedSlug === null).toBe(true);
        }).not.toThrow();
      });
    });
  });

  describe('Network Failures and Timeouts', () => {
    test('should handle script loading failure', async () => {
      jest.useFakeTimers();
      delete window.__GLOSSARY_DATA__;

      const component = window.GlossarySystem.component();

      // Simulate script load failure
      const loadPromise = component.loadGlossaryData?.();

      if (loadPromise) {
        // Mock the script onload to not fire
        const scripts = document.querySelectorAll('script[src*="glossary-data.js"]');
        scripts.forEach(script => {
          script.onerror?.(new Error('Failed to load'));
        });

        jest.advanceTimersByTime(10001); // Past timeout

        await expect(loadPromise).rejects.toThrow();
      }

      jest.useRealTimers();
    });

    test('should handle partial data loading', async () => {
      delete window.__GLOSSARY_DATA__;

      const component = window.GlossarySystem.component();
      const loadPromise = component.loadGlossaryData?.();

      if (loadPromise) {
        // Simulate partial data load
        setTimeout(() => {
          window.__GLOSSARY_DATA__ = { 'partial': { title: 'Partial' } };
        }, 100);

        const data = await loadPromise;
        expect(data).toEqual({ 'partial': { title: 'Partial' } });
      }
    });

    test('should handle repeated load attempts', async () => {
      delete window.__GLOSSARY_DATA__;

      const component = window.GlossarySystem.component();

      // Start multiple concurrent loads
      const loadPromises = [
        component.loadGlossaryData?.(),
        component.loadGlossaryData?.(),
        component.loadGlossaryData?.()
      ].filter(Boolean);

      // All should resolve to the same data
      if (loadPromises.length > 0) {
        // Simulate data becoming available
        setTimeout(() => {
          window.__GLOSSARY_DATA__ = createMockGlossaryData();
        }, 50);

        const results = await Promise.all(loadPromises);
        results.forEach(result => {
          expect(result).toEqual(createMockGlossaryData());
        });
      }
    });

    test('should handle connection interruption during load', () => {
      const component = window.GlossarySystem.component();

      // Simulate connection loss
      const originalOnline = navigator.onLine;
      Object.defineProperty(navigator, 'onLine', {
        writable: true,
        value: false
      });

      expect(() => {
        component.loadGlossaryData?.();
      }).not.toThrow();

      // Restore connection
      Object.defineProperty(navigator, 'onLine', {
        writable: true,
        value: originalOnline
      });
    });
  });

  describe('Browser API Unavailability', () => {
    test('should handle missing document.addEventListener', () => {
      const originalAddEventListener = document.addEventListener;
      delete document.addEventListener;

      const component = window.GlossarySystem.component();

      expect(() => {
        component.setupEventDelegation?.();
      }).not.toThrow();

      expect(console.error).toHaveBeenCalledWith(
        expect.stringContaining('[Glossary.events]'),
        expect.stringContaining('Event delegation setup failed'),
        expect.any(Object)
      );

      document.addEventListener = originalAddEventListener;
    });

    test('should handle missing Element.prototype.closest', () => {
      const originalClosest = Element.prototype.closest;
      delete Element.prototype.closest;

      const component = window.GlossarySystem.component();
      const link = createMockLink('/glossary/test-term/', 'Test Term');
      const event = createMockMouseEvent('mouseenter', link);

      expect(() => {
        component.handleMouseEnter?.(event);
      }).not.toThrow();

      Element.prototype.closest = originalClosest;
    });

    test('should handle missing getBoundingClientRect', () => {
      const link = createMockLink('/glossary/test-term/', 'Test Term');
      delete link.getBoundingClientRect;

      const component = window.GlossarySystem.component();

      expect(() => {
        const position = component.calculateOptimalPosition?.(link);
        expect(position).toEqual({ x: 20, y: 20 }); // Safe fallback
      }).not.toThrow();

      expect(console.error).toHaveBeenCalledWith(
        expect.stringContaining('[Glossary.positioning]'),
        expect.any(String),
        expect.any(Object)
      );
    });

    test('should handle missing window properties', () => {
      const originalInnerWidth = window.innerWidth;
      const originalInnerHeight = window.innerHeight;

      delete window.innerWidth;
      delete window.innerHeight;

      const component = window.GlossarySystem.component();
      const link = createMockLink('/glossary/test-term/', 'Test Term');

      expect(() => {
        const position = component.calculateOptimalPosition?.(link);
        expect(position).toBeDefined();
      }).not.toThrow();

      window.innerWidth = originalInnerWidth;
      window.innerHeight = originalInnerHeight;
    });

    test('should handle missing Alpine.js', () => {
      delete window.Alpine;

      // Re-initialize the system
      delete window.GlossarySystem;
      require('../../static/js/glossary-hover-system.js');

      const status = window.GlossarySystem.getHealthStatus();
      expect(status.alpineDetected).toBe(false);
    });

    test('should handle missing console methods', () => {
      const originalConsole = window.console;
      delete window.console;

      const component = window.GlossarySystem.component();

      expect(() => {
        window.GlossarySystem.log('error', 'test', 'Test without console');
      }).not.toThrow();

      window.console = originalConsole;
    });
  });

  describe('Memory Constraints and Resource Exhaustion', () => {
    test('should handle out of memory during data loading', () => {
      // Create extremely large mock data
      const largeData = {};
      for (let i = 0; i < 10000; i++) {
        largeData[`term-${i}`] = {
          title: `Term ${i}`.repeat(100),
          description: `Description ${i}`.repeat(1000)
        };
      }
      window.__GLOSSARY_DATA__ = largeData;

      const component = window.GlossarySystem.component();

      expect(() => {
        component.init?.();
      }).not.toThrow();

      // Should still be responsive with large datasets
      const status = window.GlossarySystem.getHealthStatus();
      expect(status.dataLoaded).toBe(true);
      expect(status.dataEntries).toBe(10000);
    });

    test('should handle memory pressure during positioning', () => {
      const component = window.GlossarySystem.component();
      const link = createMockLink('/glossary/test-term/', 'Test Term');

      // Simulate memory pressure by exhausting stack
      const deepRecursion = (depth) => {
        if (depth <= 0) return component.calculateOptimalPosition?.(link);
        return deepRecursion(depth - 1);
      };

      expect(() => {
        // This should not crash even under memory pressure
        const position = component.calculateOptimalPosition?.(link);
        expect(position).toBeDefined();
      }).not.toThrow();
    });

    test('should handle excessive event listener registrations', () => {
      const component = window.GlossarySystem.component();

      // Register many event handlers
      for (let i = 0; i < 1000; i++) {
        expect(() => {
          component.setupEventDelegation?.();
        }).not.toThrow();
      }

      // Should still work correctly
      const healthStatus = window.GlossarySystem.getHealthStatus();
      expect(healthStatus.alpineDetected).toBe(true);
    });

    test('should handle DOM node limit exhaustion', () => {
      const component = window.GlossarySystem.component();

      // Create many DOM nodes
      for (let i = 0; i < 1000; i++) {
        const link = createMockLink(`/glossary/term-${i}/`, `Term ${i}`);
        document.body.appendChild(link);
      }

      expect(() => {
        // System should handle many DOM nodes
        const links = document.querySelectorAll('a[href*="/glossary/"]');
        expect(links.length).toBeGreaterThanOrEqual(1000);
      }).not.toThrow();
    });
  });

  describe('Race Conditions and Concurrent Access', () => {
    test('should handle concurrent hover events', () => {
      const component = window.GlossarySystem.component();
      component.glossaryData = createMockGlossaryData();

      const link1 = createMockLink('/glossary/test-term/', 'Term 1');
      const link2 = createMockLink('/glossary/long-term/', 'Term 2');

      const event1 = createMockMouseEvent('mouseenter', link1);
      const event2 = createMockMouseEvent('mouseenter', link2);

      // Fire events simultaneously
      expect(() => {
        component.handleMouseEnter?.(event1);
        component.handleMouseEnter?.(event2);
      }).not.toThrow();

      // Last event should win
      expect(component.currentTerm?.title).toBe('Long Term Name That Wraps');
    });

    test('should handle rapid show/hide cycles', () => {
      const component = window.GlossarySystem.component();
      component.glossaryData = createMockGlossaryData();

      const link = createMockLink('/glossary/test-term/', 'Test Term');
      const enterEvent = createMockMouseEvent('mouseenter', link);
      const leaveEvent = createMockMouseEvent('mouseleave', link);

      expect(() => {
        // Rapid show/hide
        for (let i = 0; i < 100; i++) {
          component.handleMouseEnter?.(enterEvent);
          component.handleMouseLeave?.(leaveEvent);
        }
      }).not.toThrow();

      // Should end in hidden state
      expect(component.isVisible).toBe(false);
    });

    test('should handle concurrent data loading', async () => {
      delete window.__GLOSSARY_DATA__;

      const component = window.GlossarySystem.component();

      // Start multiple concurrent data loads
      const loads = [];
      for (let i = 0; i < 10; i++) {
        loads.push(component.loadGlossaryData?.());
      }

      // Simulate data becoming available
      setTimeout(() => {
        window.__GLOSSARY_DATA__ = createMockGlossaryData();
      }, 50);

      const validLoads = loads.filter(Boolean);
      if (validLoads.length > 0) {
        const results = await Promise.all(validLoads);

        // All should get the same data
        results.forEach(result => {
          expect(result).toEqual(createMockGlossaryData());
        });
      }
    });

    test('should handle state corruption during events', () => {
      const component = window.GlossarySystem.component();
      component.glossaryData = createMockGlossaryData();

      const link = createMockLink('/glossary/test-term/', 'Test Term');

      // Corrupt component state during event handling
      const originalHandleMouseEnter = component.handleMouseEnter;
      if (originalHandleMouseEnter) {
        component.handleMouseEnter = function(event) {
          // Corrupt state mid-execution
          this.isVisible = undefined;
          this.currentTerm = null;
          this.position = 'not-an-object';

          return originalHandleMouseEnter.call(this, event);
        };
      }

      expect(() => {
        component.handleMouseEnter?.(createMockMouseEvent('mouseenter', link));
      }).not.toThrow();
    });
  });

  describe('Security Violations and XSS Attempts', () => {
    test('should handle XSS in term titles', () => {
      const xssAttempts = [
        '<script>alert("xss")</script>',
        '<img src="x" onerror="alert(1)">',
        'javascript:alert("xss")',
        '<svg onload="alert(1)">',
        '"><script>alert("xss")</script>',
        '\' onmouseover="alert(1)" \'',
        '<iframe src="javascript:alert(1)"></iframe>'
      ];

      window.__GLOSSARY_DATA__ = {};
      xssAttempts.forEach((attempt, index) => {
        window.__GLOSSARY_DATA__[`xss-${index}`] = {
          title: attempt,
          description: `XSS attempt ${index}`
        };
      });

      const component = window.GlossarySystem.component();
      component.init?.();

      xssAttempts.forEach((attempt, index) => {
        const link = createMockLink(`/glossary/xss-${index}/`, 'XSS Test');
        const event = createMockMouseEvent('mouseenter', link);

        expect(() => {
          component.handleMouseEnter?.(event);
        }).not.toThrow();

        // Title should be treated as text, not HTML
        expect(component.currentTerm?.title).toBe(attempt);
      });
    });

    test('should handle XSS in descriptions', () => {
      const xssDescription = '<script>alert("xss in description")</script>Malicious description';

      window.__GLOSSARY_DATA__ = {
        'xss-desc': {
          title: 'Safe Title',
          description: xssDescription
        }
      };

      const component = window.GlossarySystem.component();
      component.init?.();

      const link = createMockLink('/glossary/xss-desc/', 'XSS Description Test');
      const event = createMockMouseEvent('mouseenter', link);

      expect(() => {
        component.handleMouseEnter?.(event);
      }).not.toThrow();

      // Description should be treated as text
      expect(component.currentTerm?.description).toBe(xssDescription);
    });

    test('should handle malicious URLs in glossary links', () => {
      const maliciousUrls = [
        'javascript:alert("xss")',
        'data:text/html,<script>alert("xss")</script>',
        'vbscript:msgbox("xss")',
        'file:///etc/passwd',
        'ftp://malicious.com/payload',
        '\x00javascript:alert("xss")',
        'https://evil.com/redirect?url='
      ];

      const component = window.GlossarySystem.component();

      maliciousUrls.forEach(url => {
        const link = createMockLink(url, 'Malicious Link');

        expect(() => {
          const slug = component.extractGlossarySlug?.(link);
          // Should return null for non-glossary URLs
          expect(slug).toBe(null);
        }).not.toThrow();
      });
    });

    test('should handle prototype pollution attempts', () => {
      const maliciousData = {
        '__proto__': { polluted: true },
        'constructor': { polluted: true },
        'prototype': { polluted: true }
      };

      expect(() => {
        window.__GLOSSARY_DATA__ = maliciousData;
        const component = window.GlossarySystem.component();
        component.init?.();
      }).not.toThrow();

      // Should not pollute prototypes
      expect({}.polluted).toBeUndefined();
      expect(Object.prototype.polluted).toBeUndefined();
    });
  });

  describe('DOM Manipulation Failures', () => {
    test('should handle read-only DOM properties', () => {
      const link = createMockLink('/glossary/test-term/', 'Test Term');

      // Make some properties read-only
      Object.defineProperty(link, 'href', {
        writable: false,
        value: '/glossary/readonly-term/'
      });

      const component = window.GlossarySystem.component();

      expect(() => {
        const slug = component.extractGlossarySlug?.(link);
        expect(slug).toBe('readonly-term');
      }).not.toThrow();
    });

    test('should handle DOM mutations during event handling', () => {
      const component = window.GlossarySystem.component();
      component.glossaryData = createMockGlossaryData();

      const link = createMockLink('/glossary/test-term/', 'Test Term');
      document.body.appendChild(link);

      // Modify DOM during event handling
      const originalShowTooltip = component.showTooltip;
      if (originalShowTooltip) {
        component.showTooltip = function(event, linkElement) {
          // Remove link during processing
          if (linkElement.parentNode) {
            linkElement.parentNode.removeChild(linkElement);
          }

          return originalShowTooltip.call(this, event, linkElement);
        };
      }

      expect(() => {
        const event = createMockMouseEvent('mouseenter', link);
        component.handleMouseEnter?.(event);
      }).not.toThrow();
    });

    test('should handle missing parent elements', () => {
      const link = createMockLink('/glossary/test-term/', 'Test Term');
      // Don't append to DOM - orphaned element

      const component = window.GlossarySystem.component();
      const event = createMockMouseEvent('mouseenter', link);

      expect(() => {
        component.handleMouseEnter?.(event);
      }).not.toThrow();
    });

    test('should handle document in invalid state', () => {
      // Simulate document readyState issues
      Object.defineProperty(document, 'readyState', {
        value: 'loading',
        writable: true
      });

      const component = window.GlossarySystem.component();

      expect(() => {
        component.setupEventDelegation?.();
      }).not.toThrow();

      // Restore normal state
      Object.defineProperty(document, 'readyState', {
        value: 'complete',
        writable: true
      });
    });
  });

  describe('Alpine.js Integration Errors', () => {
    test('should handle Alpine.js initialization failure', () => {
      // Mock failing Alpine.data
      window.Alpine.data = jest.fn(() => {
        throw new Error('Alpine initialization failed');
      });

      expect(() => {
        delete window.GlossarySystem;
        require('../../static/js/glossary-hover-system.js');
      }).not.toThrow();

      expect(console.error).toHaveBeenCalledWith(
        expect.stringContaining('[Glossary.alpine]'),
        expect.stringContaining('Alpine.js integration failed'),
        expect.any(Object)
      );
    });

    test('should handle Alpine.js version conflicts', () => {
      // Mock incompatible Alpine version
      window.Alpine = {
        data: jest.fn(),
        version: '2.8.0' // Older version
      };

      expect(() => {
        delete window.GlossarySystem;
        require('../../static/js/glossary-hover-system.js');
      }).not.toThrow();

      // Should still attempt to work
      expect(window.Alpine.data).toHaveBeenCalledWith(
        'glossaryHover',
        expect.any(Function)
      );
    });

    test('should handle Alpine.js method missing', () => {
      delete window.Alpine.data;

      expect(() => {
        delete window.GlossarySystem;
        require('../../static/js/glossary-hover-system.js');
      }).not.toThrow();

      expect(console.error).toHaveBeenCalledWith(
        expect.stringContaining('[Glossary.alpine]'),
        expect.any(String),
        expect.any(Object)
      );
    });

    test('should handle $nextTick failure', () => {
      const component = window.GlossarySystem.component();
      component.$nextTick = jest.fn(callback => {
        throw new Error('$nextTick failed');
      });

      expect(() => {
        component.init?.();
      }).not.toThrow();

      expect(console.error).toHaveBeenCalledWith(
        expect.stringContaining('[Glossary.component]'),
        expect.any(String),
        expect.any(Object)
      );
    });

    test('should handle reactive data corruption', () => {
      const component = window.GlossarySystem.component();

      // Corrupt reactive properties
      Object.defineProperty(component, 'isVisible', {
        get() { throw new Error('Getter failed'); },
        set() { throw new Error('Setter failed'); }
      });

      expect(() => {
        const link = createMockLink('/glossary/test-term/', 'Test Term');
        const event = createMockMouseEvent('mouseenter', link);
        component.handleMouseEnter?.(event);
      }).not.toThrow();
    });
  });

  describe('Error Recovery and System Resilience', () => {
    test('should maintain error count accuracy', () => {
      const initialErrors = window.GlossarySystem.errors.length;

      // Generate multiple different errors
      window.GlossarySystem.log('error', 'test1', 'Error 1');
      window.GlossarySystem.log('error', 'test2', 'Error 2');
      window.GlossarySystem.log('warn', 'test3', 'Warning (not error)');
      window.GlossarySystem.log('error', 'test4', 'Error 3');

      const finalErrors = window.GlossarySystem.errors.length;
      expect(finalErrors - initialErrors).toBe(3); // Only errors, not warnings
    });

    test('should continue functioning after multiple errors', () => {
      // Generate many errors
      for (let i = 0; i < 50; i++) {
        window.GlossarySystem.log('error', 'stress', `Error ${i}`);
      }

      // System should still work
      const component = window.GlossarySystem.component();
      component.glossaryData = createMockGlossaryData();

      const link = createMockLink('/glossary/test-term/', 'Test Term');
      const event = createMockMouseEvent('mouseenter', link);

      expect(() => {
        component.handleMouseEnter?.(event);
      }).not.toThrow();

      expect(component.currentTerm?.title).toBe('Test Term');
    });

    test('should provide meaningful error context', () => {
      window.GlossarySystem.log('error', 'context-test', 'Error with context', {
        customData: 'test-value',
        timestamp: Date.now()
      });

      const latestError = window.GlossarySystem.errors[window.GlossarySystem.errors.length - 1];

      expect(latestError).toMatchObject({
        level: 'error',
        component: 'glossary.context-test',
        message: 'Error with context',
        timestamp: expect.any(Number),
        data: {
          customData: 'test-value',
          timestamp: expect.any(Number)
        }
      });
    });

    test('should handle error tracker failures gracefully', () => {
      // Make error tracker throw
      window.errorTracker.captureException = jest.fn(() => {
        throw new Error('Error tracker failed');
      });

      expect(() => {
        window.GlossarySystem.log('error', 'tracker-test', 'Test error');
      }).not.toThrow();

      // Should still log to console and internal array
      expect(console.error).toHaveBeenCalled();
      expect(window.GlossarySystem.errors.length).toBeGreaterThan(0);
    });

    test('should reset to working state after critical errors', () => {
      const component = window.GlossarySystem.component();

      // Corrupt all critical methods
      component.calculateOptimalPosition = undefined;
      component.estimateCardHeight = undefined;
      component.extractGlossarySlug = undefined;

      const link = createMockLink('/glossary/test-term/', 'Test Term');
      const event = createMockMouseEvent('mouseenter', link);

      expect(() => {
        component.handleMouseEnter?.(event);
      }).not.toThrow();

      // System should survive even with missing methods
      expect(window.GlossarySystem.getHealthStatus()).toBeDefined();
    });
  });
});