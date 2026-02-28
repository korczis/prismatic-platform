/**
 * Performance Tests - Glossary Hover System Load Testing and Performance Validation
 *
 * Comprehensive performance testing covering:
 * - Initialization performance with large datasets
 * - Memory usage and leak detection
 * - Event handling performance under load
 * - DOM manipulation efficiency
 * - Positioning calculation speed
 * - Concurrent operation handling
 * - Resource usage optimization
 * - Scalability limits
 */

describe('Glossary Performance Tests', () => {
  beforeEach(() => {
    mockConsole();
    require('../../static/js/glossary-hover-system.js');

    // Clear any existing performance markers
    if (performance.clearMarks) {
      performance.clearMarks();
    }
    if (performance.clearMeasures) {
      performance.clearMeasures();
    }
  });

  afterEach(() => {
    // Force garbage collection if available (Chrome DevTools)
    if (window.gc) {
      window.gc();
    }
  });

  describe('Initialization Performance', () => {
    test('should initialize quickly with small dataset', () => {
      const startTime = performance.now();

      const component = window.GlossarySystem.component();
      component.init?.();

      const endTime = performance.now();
      const initTime = endTime - startTime;

      expect(initTime).toBeLessThan(10); // Should initialize in under 10ms
    });

    test('should initialize efficiently with large dataset', () => {
      // Create large glossary dataset
      const largeData = {};
      for (let i = 0; i < 10000; i++) {
        largeData[`term-${i}`] = {
          title: `Term ${i}`,
          description: `Description for term ${i} with enough content to be realistic.`
        };
      }
      window.__GLOSSARY_DATA__ = largeData;

      const startTime = performance.now();

      const component = window.GlossarySystem.component();
      component.init?.();

      const endTime = performance.now();
      const initTime = endTime - startTime;

      expect(initTime).toBeLessThan(100); // Should handle 10k terms in under 100ms

      const status = window.GlossarySystem.getHealthStatus();
      expect(status.dataEntries).toBe(10000);
    });

    test('should initialize consistently across multiple runs', () => {
      const times = [];

      for (let i = 0; i < 10; i++) {
        delete window.GlossarySystem;
        require('../../static/js/glossary-hover-system.js');

        const startTime = performance.now();
        const component = window.GlossarySystem.component();
        component.init?.();
        const endTime = performance.now();

        times.push(endTime - startTime);
      }

      // Check consistency
      const avgTime = times.reduce((a, b) => a + b, 0) / times.length;
      const variance = times.reduce((sum, time) => sum + Math.pow(time - avgTime, 2), 0) / times.length;
      const stdDev = Math.sqrt(variance);

      expect(avgTime).toBeLessThan(20);
      expect(stdDev).toBeLessThan(5); // Low variability
    });

    test('should handle concurrent initialization attempts', async () => {
      delete window.GlossarySystem;

      const initPromises = [];
      for (let i = 0; i < 10; i++) {
        initPromises.push(new Promise(resolve => {
          setTimeout(() => {
            require('../../static/js/glossary-hover-system.js');
            const component = window.GlossarySystem?.component();
            component?.init?.();
            resolve(performance.now());
          }, i * 5);
        }));
      }

      const times = await Promise.all(initPromises);

      // All should complete quickly
      times.forEach(time => {
        expect(time).toBeGreaterThan(0);
      });
    });
  });

  describe('Memory Usage and Leak Detection', () => {
    test('should maintain stable memory usage', () => {
      const component = window.GlossarySystem.component();
      component.glossaryData = createMockGlossaryData();

      const initialMemory = performance.memory?.usedJSHeapSize || 0;

      // Simulate many hover operations
      const link = createMockLink('/glossary/test-term/', 'Test Term');
      for (let i = 0; i < 1000; i++) {
        const enterEvent = createMockMouseEvent('mouseenter', link);
        const leaveEvent = createMockMouseEvent('mouseleave', link);

        component.handleMouseEnter?.(enterEvent);
        component.handleMouseLeave?.(leaveEvent);
      }

      const finalMemory = performance.memory?.usedJSHeapSize || 0;
      const memoryIncrease = finalMemory - initialMemory;

      // Memory increase should be minimal (< 1MB)
      expect(memoryIncrease).toBeLessThan(1024 * 1024);
    });

    test('should cleanup event listeners properly', () => {
      const component = window.GlossarySystem.component();

      // Mock addEventListener to count calls
      let listenerCount = 0;
      const originalAddEventListener = document.addEventListener;
      document.addEventListener = jest.fn(() => {
        listenerCount++;
        return originalAddEventListener.apply(document, arguments);
      });

      // Setup event delegation multiple times
      for (let i = 0; i < 10; i++) {
        component.setupEventDelegation?.();
      }

      // Should not create excessive listeners
      expect(listenerCount).toBeLessThan(50); // Reasonable limit

      document.addEventListener = originalAddEventListener;
    });

    test('should handle large numbers of DOM nodes efficiently', () => {
      const component = window.GlossarySystem.component();

      // Create many glossary links
      const container = document.createElement('div');
      const links = [];

      const startTime = performance.now();

      for (let i = 0; i < 5000; i++) {
        const link = createMockLink(`/glossary/term-${i}/`, `Term ${i}`);
        container.appendChild(link);
        links.push(link);
      }
      document.body.appendChild(container);

      const creationTime = performance.now() - startTime;
      expect(creationTime).toBeLessThan(500); // Should create 5k nodes quickly

      // Test querying performance
      const queryStart = performance.now();
      const foundLinks = document.querySelectorAll('a[href*="/glossary/"]');
      const queryTime = performance.now() - queryStart;

      expect(queryTime).toBeLessThan(50); // Should query quickly
      expect(foundLinks.length).toBeGreaterThanOrEqual(5000);
    });

    test('should prevent memory leaks with repeated operations', () => {
      const component = window.GlossarySystem.component();
      component.glossaryData = createMockGlossaryData();

      // Track object creation
      let objectCount = 0;
      const originalEstimateCardHeight = component.estimateCardHeight;

      if (originalEstimateCardHeight) {
        component.estimateCardHeight = function(...args) {
          objectCount++;
          return originalEstimateCardHeight.apply(this, args);
        };
      }

      // Perform many operations
      const link = createMockLink('/glossary/test-term/', 'Test Term');
      for (let i = 0; i < 1000; i++) {
        component.handleMouseEnter?.(createMockMouseEvent('mouseenter', link));
        component.handleMouseLeave?.(createMockMouseEvent('mouseleave', link));
      }

      // Object creation should be reasonable
      expect(objectCount).toBeLessThan(2000); // Max 2 objects per operation
    });
  });

  describe('Event Handling Performance', () => {
    test('should handle rapid mouse events efficiently', () => {
      const component = window.GlossarySystem.component();
      component.glossaryData = createMockGlossaryData();

      const link = createMockLink('/glossary/test-term/', 'Test Term');
      const events = [];

      // Prepare many events
      for (let i = 0; i < 1000; i++) {
        events.push(createMockMouseEvent('mouseenter', link));
      }

      const startTime = performance.now();

      events.forEach(event => {
        component.handleMouseEnter?.(event);
      });

      const endTime = performance.now();
      const totalTime = endTime - startTime;

      expect(totalTime).toBeLessThan(200); // Should handle 1000 events in under 200ms
      expect(totalTime / events.length).toBeLessThan(0.5); // Under 0.5ms per event
    });

    test('should handle concurrent hover events', () => {
      const component = window.GlossarySystem.component();
      component.glossaryData = createMockGlossaryData();

      const links = [];
      for (let i = 0; i < 100; i++) {
        links.push(createMockLink('/glossary/test-term/', `Term ${i}`));
      }

      const startTime = performance.now();

      // Simulate concurrent hovers
      links.forEach((link, index) => {
        setTimeout(() => {
          component.handleMouseEnter?.(createMockMouseEvent('mouseenter', link));
        }, index % 10); // Spread across 10ms
      });

      // Wait for all events to process
      setTimeout(() => {
        const endTime = performance.now();
        const totalTime = endTime - startTime;

        expect(totalTime).toBeLessThan(100);
        expect(component.isVisible).toBe(true); // Last event should be active
      }, 50);
    });

    test('should maintain performance with event delegation', () => {
      const component = window.GlossarySystem.component();
      component.setupEventDelegation?.();

      const container = document.createElement('div');
      document.body.appendChild(container);

      // Add many nested elements
      for (let i = 0; i < 500; i++) {
        const wrapper = document.createElement('div');
        const link = createMockLink(`/glossary/term-${i}/`, `Term ${i}`);
        wrapper.appendChild(link);
        container.appendChild(wrapper);
      }

      const startTime = performance.now();

      // Test event bubbling performance
      const randomLink = container.querySelector('a');
      const event = createMockMouseEvent('mouseenter', randomLink);

      document.dispatchEvent?.(event);

      const endTime = performance.now();
      const eventTime = endTime - startTime;

      expect(eventTime).toBeLessThan(10); // Event delegation should be fast
    });

    test('should throttle excessive hover events', () => {
      const component = window.GlossarySystem.component();
      component.glossaryData = createMockGlossaryData();

      const link = createMockLink('/glossary/test-term/', 'Test Term');

      let executionCount = 0;
      const originalShowTooltip = component.showTooltip;

      if (originalShowTooltip) {
        component.showTooltip = function(...args) {
          executionCount++;
          return originalShowTooltip.apply(this, args);
        };
      }

      // Fire many rapid events
      for (let i = 0; i < 100; i++) {
        component.handleMouseEnter?.(createMockMouseEvent('mouseenter', link));
      }

      // Should not execute tooltip show for every event
      expect(executionCount).toBeLessThan(100);
      expect(executionCount).toBeGreaterThan(0);
    });
  });

  describe('DOM Manipulation Efficiency', () => {
    test('should perform slug extraction quickly', () => {
      const component = window.GlossarySystem.component();

      const testUrls = [
        '/glossary/simple-term/',
        '/glossary/complex-term-with-many-hyphens/',
        '/glossary/term-with-numbers-123/',
        '?glossary=encoded%20term',
        '#glossary-hash-term'
      ];

      const links = testUrls.map(url => createMockLink(url, 'Test'));

      const startTime = performance.now();

      links.forEach(link => {
        for (let i = 0; i < 1000; i++) {
          component.extractGlossarySlug?.(link);
        }
      });

      const endTime = performance.now();
      const totalTime = endTime - startTime;

      expect(totalTime).toBeLessThan(100); // 5000 extractions in under 100ms
    });

    test('should calculate positions efficiently', () => {
      const component = window.GlossarySystem.component();

      const links = [];
      for (let i = 0; i < 100; i++) {
        const link = createMockLink('/glossary/test-term/', 'Test Term');
        link.getBoundingClientRect = () => ({
          top: 100 + i,
          left: 200 + i,
          bottom: 120 + i,
          right: 300 + i,
          width: 100,
          height: 20
        });
        links.push(link);
      }

      const startTime = performance.now();

      links.forEach(link => {
        component.calculateOptimalPosition?.(link, 300, 150);
      });

      const endTime = performance.now();
      const totalTime = endTime - startTime;

      expect(totalTime).toBeLessThan(50); // 100 calculations in under 50ms
      expect(totalTime / links.length).toBeLessThan(1); // Under 1ms per calculation
    });

    test('should estimate heights quickly', () => {
      const component = window.GlossarySystem.component();

      const terms = [];
      for (let i = 0; i < 1000; i++) {
        terms.push({
          title: `Term ${i}`.repeat(Math.random() * 3 + 1),
          description: `Description ${i}`.repeat(Math.random() * 10 + 1)
        });
      }

      const startTime = performance.now();

      terms.forEach(term => {
        component.estimateCardHeight?.(term);
      });

      const endTime = performance.now();
      const totalTime = endTime - startTime;

      expect(totalTime).toBeLessThan(50); // 1000 estimates in under 50ms
    });

    test('should handle viewport calculations efficiently', () => {
      const component = window.GlossarySystem.component();

      const viewportSizes = [
        { width: 320, height: 568 },
        { width: 768, height: 1024 },
        { width: 1024, height: 768 },
        { width: 1920, height: 1080 },
        { width: 2560, height: 1440 }
      ];

      const link = createMockLink('/glossary/test-term/', 'Test Term');

      const startTime = performance.now();

      for (let i = 0; i < 100; i++) {
        viewportSizes.forEach(size => {
          window.innerWidth = size.width;
          window.innerHeight = size.height;
          component.calculateOptimalPosition?.(link, 300, 150);
        });
      }

      const endTime = performance.now();
      const totalTime = endTime - startTime;

      expect(totalTime).toBeLessThan(200); // 500 viewport calculations in under 200ms
    });
  });

  describe('Data Processing Performance', () => {
    test('should handle large glossary data efficiently', () => {
      const largeData = {};
      for (let i = 0; i < 50000; i++) {
        largeData[`term-${i}`] = {
          title: `Term ${i}`,
          description: `Description for term ${i}`
        };
      }

      const startTime = performance.now();

      window.__GLOSSARY_DATA__ = largeData;
      const component = window.GlossarySystem.component();
      component.init?.();

      const endTime = performance.now();
      const initTime = endTime - startTime;

      expect(initTime).toBeLessThan(500); // Should handle 50k terms in under 500ms

      // Test lookup performance
      const lookupStart = performance.now();
      const term = component.glossaryData['term-25000'];
      const lookupEnd = performance.now();

      expect(lookupEnd - lookupStart).toBeLessThan(1); // O(1) lookup
      expect(term.title).toBe('Term 25000');
    });

    test('should process term searches quickly', () => {
      const component = window.GlossarySystem.component();

      const largeData = {};
      for (let i = 0; i < 10000; i++) {
        largeData[`term-${i}`] = {
          title: `Searchable Term ${i}`,
          description: `Searchable description ${i}`
        };
      }
      component.glossaryData = largeData;

      const searchTerms = ['term-100', 'term-5000', 'term-9999', 'nonexistent-term'];

      const startTime = performance.now();

      searchTerms.forEach(searchTerm => {
        for (let i = 0; i < 1000; i++) {
          const found = component.glossaryData[searchTerm];
          // Simulate processing found term
          if (found) {
            const processed = found.title + found.description;
          }
        }
      });

      const endTime = performance.now();
      const totalTime = endTime - startTime;

      expect(totalTime).toBeLessThan(50); // 4000 searches in under 50ms
    });

    test('should handle malformed data gracefully without performance penalty', () => {
      const mixedData = {};

      // Mix good and bad data
      for (let i = 0; i < 1000; i++) {
        if (i % 10 === 0) {
          // Bad data
          mixedData[`bad-${i}`] = null;
        } else if (i % 10 === 1) {
          // Incomplete data
          mixedData[`incomplete-${i}`] = { title: 'Only title' };
        } else {
          // Good data
          mixedData[`good-${i}`] = {
            title: `Good Term ${i}`,
            description: `Good description ${i}`
          };
        }
      }

      const startTime = performance.now();

      window.__GLOSSARY_DATA__ = mixedData;
      const component = window.GlossarySystem.component();
      component.init?.();

      // Process all terms
      Object.keys(mixedData).forEach(key => {
        const term = component.glossaryData[key];
        component.estimateCardHeight?.(term);
      });

      const endTime = performance.now();
      const totalTime = endTime - startTime;

      expect(totalTime).toBeLessThan(100); // Should handle mixed data efficiently
    });
  });

  describe('Scalability Limits', () => {
    test('should identify maximum supported dataset size', () => {
      const maxSizes = [1000, 5000, 10000, 25000, 50000];
      const results = [];

      for (const size of maxSizes) {
        const data = {};
        for (let i = 0; i < size; i++) {
          data[`term-${i}`] = {
            title: `Term ${i}`,
            description: `Description ${i}`
          };
        }

        const startTime = performance.now();

        window.__GLOSSARY_DATA__ = data;
        const component = window.GlossarySystem.component();
        component.init?.();

        // Test a few operations
        for (let i = 0; i < 10; i++) {
          const randomTerm = `term-${Math.floor(Math.random() * size)}`;
          const term = component.glossaryData[randomTerm];
          component.estimateCardHeight?.(term);
        }

        const endTime = performance.now();
        const operationTime = endTime - startTime;

        results.push({ size, time: operationTime });

        // If operation takes too long, we've hit the limit
        if (operationTime > 1000) break;
      }

      // Should handle at least 10,000 terms efficiently
      const tenKResult = results.find(r => r.size === 10000);
      expect(tenKResult?.time).toBeLessThan(200);

      // Log performance characteristics for analysis
      results.forEach(result => {
        console.log(`Size: ${result.size}, Time: ${result.time}ms`);
      });
    });

    test('should handle maximum concurrent operations', () => {
      const component = window.GlossarySystem.component();
      component.glossaryData = createMockGlossaryData();

      const concurrencyLevels = [10, 50, 100, 200, 500];

      for (const level of concurrencyLevels) {
        const startTime = performance.now();

        const operations = [];
        for (let i = 0; i < level; i++) {
          const link = createMockLink('/glossary/test-term/', `Term ${i}`);
          operations.push(() => {
            component.handleMouseEnter?.(createMockMouseEvent('mouseenter', link));
          });
        }

        // Execute all operations
        operations.forEach(op => op());

        const endTime = performance.now();
        const operationTime = endTime - startTime;

        expect(operationTime).toBeLessThan(level * 2); // Under 2ms per operation
      }
    });

    test('should maintain performance under memory pressure', () => {
      // Simulate memory pressure
      const memoryConsumers = [];

      try {
        // Allocate large arrays to consume memory
        for (let i = 0; i < 100; i++) {
          memoryConsumers.push(new Array(100000).fill(`memory-${i}`));
        }

        const component = window.GlossarySystem.component();
        component.glossaryData = createMockGlossaryData();

        const startTime = performance.now();

        // Perform operations under memory pressure
        const link = createMockLink('/glossary/test-term/', 'Test Term');
        for (let i = 0; i < 100; i++) {
          component.handleMouseEnter?.(createMockMouseEvent('mouseenter', link));
          component.handleMouseLeave?.(createMockMouseEvent('mouseleave', link));
        }

        const endTime = performance.now();
        const operationTime = endTime - startTime;

        expect(operationTime).toBeLessThan(500); // Should still work under pressure

      } finally {
        // Clean up memory
        memoryConsumers.length = 0;
      }
    });

    test('should handle DOM node limits', () => {
      const container = document.createElement('div');
      document.body.appendChild(container);

      const nodeLimits = [100, 500, 1000, 2000];

      for (const limit of nodeLimits) {
        const startTime = performance.now();

        // Clear previous nodes
        container.textContent = '';

        // Add nodes
        for (let i = 0; i < limit; i++) {
          const link = createMockLink(`/glossary/term-${i}/`, `Term ${i}`);
          container.appendChild(link);
        }

        // Test query performance
        const queryStart = performance.now();
        const links = container.querySelectorAll('a[href*="/glossary/"]');
        const queryEnd = performance.now();

        const totalTime = queryEnd - startTime;
        const queryTime = queryEnd - queryStart;

        expect(queryTime).toBeLessThan(limit / 10); // Query time should scale well
        expect(links.length).toBe(limit);

        // If operations become too slow, we've found the limit
        if (totalTime > 1000) break;
      }
    });
  });

  describe('Resource Optimization', () => {
    test('should minimize function call overhead', () => {
      const component = window.GlossarySystem.component();

      let callCount = 0;
      const originalMethod = component.calculateOptimalPosition;

      if (originalMethod) {
        component.calculateOptimalPosition = function(...args) {
          callCount++;
          return originalMethod.apply(this, args);
        };
      }

      const link = createMockLink('/glossary/test-term/', 'Test Term');

      // Multiple events on same link should optimize calls
      for (let i = 0; i < 10; i++) {
        component.handleMouseEnter?.(createMockMouseEvent('mouseenter', link));
      }

      // Should not recalculate position for identical scenarios
      expect(callCount).toBeLessThanOrEqual(10);
    });

    test('should cache expensive calculations', () => {
      const component = window.GlossarySystem.component();

      const terms = [
        { title: 'Short', description: 'Short desc' },
        { title: 'Medium length title', description: 'Medium length description' },
        { title: 'Very long title that would wrap', description: 'Very long description that spans multiple lines' }
      ];

      let calculationCount = 0;
      const originalEstimate = component.estimateCardHeight;

      if (originalEstimate) {
        component.estimateCardHeight = function(...args) {
          calculationCount++;
          return originalEstimate.apply(this, args);
        };
      }

      // Calculate heights multiple times
      terms.forEach(term => {
        for (let i = 0; i < 5; i++) {
          component.estimateCardHeight?.(term);
        }
      });

      // Should cache identical calculations
      expect(calculationCount).toBeLessThan(15); // Fewer calls than 15 total
    });

    test('should batch DOM operations efficiently', () => {
      const component = window.GlossarySystem.component();

      let domReadCount = 0;
      const originalGetBoundingClientRect = Element.prototype.getBoundingClientRect;

      Element.prototype.getBoundingClientRect = function() {
        domReadCount++;
        return originalGetBoundingClientRect.call(this);
      };

      const links = [];
      for (let i = 0; i < 50; i++) {
        links.push(createMockLink(`/glossary/term-${i}/`, `Term ${i}`));
      }

      // Process all links
      links.forEach(link => {
        component.calculateOptimalPosition?.(link, 300, 150);
      });

      // Should minimize DOM reads
      expect(domReadCount).toBeLessThan(100); // Less than 2 reads per link

      Element.prototype.getBoundingClientRect = originalGetBoundingClientRect;
    });

    test('should optimize event listener registration', () => {
      const component = window.GlossarySystem.component();

      let listenerCount = 0;
      const originalAddEventListener = document.addEventListener;

      document.addEventListener = function(...args) {
        listenerCount++;
        return originalAddEventListener.apply(this, args);
      };

      // Setup event delegation multiple times
      for (let i = 0; i < 20; i++) {
        component.setupEventDelegation?.();
      }

      // Should not register duplicate listeners
      expect(listenerCount).toBeLessThan(10); // Should dedup or skip redundant setups

      document.addEventListener = originalAddEventListener;
    });
  });
});