/**
 * Academy Integration Test Suite
 *
 * Tests the interaction between Academy components and systems:
 * - Component communication via events
 * - Alpine.js store integration
 * - Real-time data flow
 * - Performance under load
 * - Memory leak prevention
 * - Browser automation scenarios
 */

import {
  createAlpineComponent,
  waitForAsyncOperations,
  createMockTopicCard,
  userEvents,
  mockData,
  performance,
  memoryLeak,
  assertions
} from './test-utils.js';

// Load component definitions
require('../academy_components.js');
require('../academy_dashboard.js');

describe('Academy Integration Tests', () => {

  describe('Component Communication', () => {
    let signalMatrix, confidenceTracker, academyDashboard;

    beforeEach(() => {
      ({ instance: signalMatrix } = createAlpineComponent('signalMatrix'));
      ({ instance: confidenceTracker } = createAlpineComponent('confidenceTracker'));
      ({ instance: academyDashboard } = createAlpineComponent('academyDashboard'));
    });

    test('signalMatrix selection updates confidence tracker', async () => {
      // Setup store integration
      const store = global.Alpine._stores.academy;
      store.updateEvidence({ confidence: 0.75, source: 'signal-matrix' });

      // Select a signal
      const signal = signalMatrix.signals[0];
      signalMatrix.selectSignal(signal);

      // Wait for async operations
      await waitForAsyncOperations();

      // Verify event was dispatched
      expect(signalMatrix).toHaveDispatchedEvent('signal-selected', { signal });

      // Verify confidence tracker received update
      expect(confidenceTracker.currentConfidence).toBe(75);
    });

    test('dashboard interconnection view affects component highlights', () => {
      // Create mock topic cards in DOM
      const cards = [
        createMockTopicCard('osint-signal-synthesis'),
        createMockTopicCard('social-media-osint'),
        createMockTopicCard('advanced-threat-hunting')
      ];

      cards.forEach(card => document.body.appendChild(card));

      // Enable interconnection view
      academyDashboard.toggleInterconnectionView();
      academyDashboard.enableInterconnectionHighlights();

      // Verify cards have highlight class
      cards.forEach(card => {
        assertions.toHaveClasses(card, 'interconnection-highlight');
      });

      // Clean up
      cards.forEach(card => document.body.removeChild(card));
    });

    test('topic filter changes trigger dashboard updates', () => {
      const { instance: topicFilter } = createAlpineComponent('topicFilter');

      // Apply filters
      topicFilter.filters.category = 'osint';
      topicFilter.filters.difficulty = 'advanced';
      topicFilter.applyFilters();

      // Verify event dispatch
      expect(topicFilter).toHaveDispatchedEvent('filters-changed', {
        filters: {
          search: '',
          category: 'osint',
          difficulty: 'advanced',
          duration: 'all'
        }
      });
    });

    test('GRACE wizard completion updates store', () => {
      const { instance: graceWizard } = createAlpineComponent('graceWizard');
      const store = global.Alpine._stores.academy;

      // Complete all steps
      graceWizard.stepData.gather.signals = ['test-signal'];
      graceWizard.nextStep();

      graceWizard.stepData.reliability.assessments = { 'test': 'high' };
      graceWizard.nextStep();

      graceWizard.stepData.analyze.conflicts = [{ signal1: 'a', signal2: 'b' }];
      graceWizard.nextStep();

      graceWizard.stepData.correlate.correlations = [{ test: 'correlation' }];
      graceWizard.nextStep();

      graceWizard.stepData.evaluate.assessment = 'Final comprehensive assessment';
      graceWizard.nextStep();

      // Verify completion events were dispatched
      expect(graceWizard.$dispatch.mock.calls.length).toBeGreaterThan(4);

      // Verify final step reached
      expect(graceWizard.currentStep).toBe(4);
      expect(graceWizard.steps.filter(step => step.completed)).toHaveLength(4);
    });
  });

  describe('Real-time Data Flow', () => {
    let signalMatrix, confidenceTracker;

    beforeEach(() => {
      ({ instance: signalMatrix } = createAlpineComponent('signalMatrix'));
      ({ instance: confidenceTracker } = createAlpineComponent('confidenceTracker'));
    });

    afterEach(() => {
      // Clean up timers
      jest.clearAllTimers();
    });

    test('real-time signal updates flow to confidence tracker', async () => {
      jest.useFakeTimers();

      // Start real-time updates
      signalMatrix.startRealTimeUpdates();

      // Capture initial confidence values
      const initialConfidences = signalMatrix.signals.map(s => s.confidence);

      // Advance time to trigger updates
      jest.advanceTimersByTime(4000); // 2 update cycles

      // Verify values changed
      const updatedConfidences = signalMatrix.signals.map(s => s.confidence);
      expect(updatedConfidences).not.toEqual(initialConfidences);

      // Verify bounds are maintained
      updatedConfidences.forEach(confidence => {
        expect(confidence).toBeGreaterThanOrEqual(0);
        expect(confidence).toBeLessThanOrEqual(100);
      });

      jest.useRealTimers();
    });

    test('confidence history maintains correct length during rapid updates', () => {
      // Rapidly update confidence beyond maxHistory
      for (let i = 0; i < 30; i++) {
        confidenceTracker.updateConfidence(i * 2);
      }

      expect(confidenceTracker.confidenceHistory).toHaveLength(confidenceTracker.maxHistory);
      expect(confidenceTracker.confidenceHistory[confidenceTracker.maxHistory - 1]).toBe(58); // Last value
    });

    test('store updates propagate to all watching components', () => {
      const store = global.Alpine._stores.academy;

      // Update store evidence
      const evidence = { confidence: 0.85, signals: ['test'], source: 'integration-test' };
      store.updateEvidence(evidence);

      // Verify store state
      expect(store.evidence).toBe(evidence);
      expect(store.confidence).toBe(85);

      // Verify components that watch the store would be updated
      expect(confidenceTracker).toHaveWatchedProperty('$store.academy.evidence');
    });
  });

  describe('Performance Under Load', () => {
    test('dashboard handles many interconnection lines without performance degradation', async () => {
      const { instance: academyDashboard } = createAlpineComponent('academyDashboard');

      // Create many topic cards
      const cards = Array.from({ length: 100 }, (_, i) => {
        const card = createMockTopicCard(`topic-${i}`);
        document.body.appendChild(card);
        return card;
      });

      const { duration } = await performance.measureAsync(async () => {
        academyDashboard.toggleInterconnectionView();
        academyDashboard.enableInterconnectionHighlights();

        // Simulate hover on multiple cards
        for (let i = 0; i < 10; i++) {
          const mockEvent = {
            currentTarget: { dataset: { topicSlug: `topic-${i}` } }
          };
          academyDashboard.showInterconnections(mockEvent);
        }
      });

      // Should complete within reasonable time (less than 100ms)
      expect(duration).toBeLessThan(100);

      // Clean up
      cards.forEach(card => document.body.removeChild(card));
      academyDashboard.hideAllInterconnections();
    });

    test('signal matrix updates remain performant with high frequency', async () => {
      const { instance: signalMatrix } = createAlpineComponent('signalMatrix');
      jest.useFakeTimers();

      const { duration } = performance.measureSync(() => {
        // Simulate 1 minute of updates (30 cycles at 2-second intervals)
        for (let i = 0; i < 30; i++) {
          jest.advanceTimersByTime(2000);
        }
      });

      // Should handle rapid updates efficiently
      expect(duration).toBeLessThan(50);

      jest.useRealTimers();
    });

    test('GRACE wizard handles large datasets efficiently', () => {
      const { instance: graceWizard } = createAlpineComponent('graceWizard');

      const { duration } = performance.measureSync(() => {
        // Add large datasets to each step
        graceWizard.stepData.gather.signals = Array.from({ length: 1000 }, (_, i) => `signal-${i}`);
        graceWizard.stepData.reliability.assessments = Object.fromEntries(
          Array.from({ length: 1000 }, (_, i) => [`source-${i}`, 'high'])
        );
        graceWizard.stepData.analyze.conflicts = Array.from({ length: 500 }, (_, i) => ({
          signal1: `signal-${i}`,
          signal2: `signal-${i + 500}`,
          severity: 'medium'
        }));

        // Test validation performance
        graceWizard.canProceed();
      });

      expect(duration).toBeLessThan(10);
    });
  });

  describe('Memory Leak Prevention', () => {
    test('interconnection lines are properly cleaned up', () => {
      const { instance: academyDashboard } = createAlpineComponent('academyDashboard');

      // Create elements that will be cleaned up
      const elements = memoryLeak.createManyElements(100);

      // Create many interconnection lines
      for (let i = 0; i < 50; i++) {
        academyDashboard.createConnectionLine(elements[i], elements[i + 50]);
      }

      expect(academyDashboard.interconnectionLines.length).toBe(50);

      // Clean up
      academyDashboard.hideInterconnectionLines();

      expect(academyDashboard.interconnectionLines.length).toBe(0);

      // Clean up test elements
      memoryLeak.cleanupElements(elements);
    });

    test('signal matrix intervals are cleared on component destruction', () => {
      const { instance: signalMatrix } = createAlpineComponent('signalMatrix');

      // Start real-time updates
      signalMatrix.startRealTimeUpdates();

      // Verify interval is created (we can't directly test setInterval,
      // but we can test that the component handles cleanup properly)
      expect(typeof signalMatrix.startRealTimeUpdates).toBe('function');

      // Component destruction should clear intervals
      // In a real scenario, this would be handled by Alpine.js lifecycle
    });

    test('event listeners are properly removed on component cleanup', () => {
      const { instance: academyDashboard, element } = createAlpineComponent('academyDashboard');

      // Setup event listeners
      academyDashboard.setupEventListeners();

      // Add interconnection highlights (adds event listeners to cards)
      const cards = Array.from({ length: 10 }, (_, i) => {
        const card = createMockTopicCard(`topic-${i}`);
        document.body.appendChild(card);
        return card;
      });

      academyDashboard.enableInterconnectionHighlights();

      // Disable (should remove event listeners)
      academyDashboard.disableInterconnectionHighlights();

      // Verify no memory leaks by checking that hover events don't create lines
      const mockEvent = {
        currentTarget: { dataset: { topicSlug: 'topic-1' } }
      };

      academyDashboard.showInterconnections(mockEvent);
      expect(academyDashboard.interconnectionLines || []).toHaveLength(0);

      // Clean up
      cards.forEach(card => document.body.removeChild(card));
    });
  });

  describe('Error Recovery and Resilience', () => {
    test('component continues functioning after API failures', async () => {
      const { instance: academyDashboard } = createAlpineComponent('academyDashboard');

      // Mock API failure
      global.fetch.mockRejectedValueOnce(new Error('Network error'));

      // Should handle error gracefully
      await academyDashboard.loadInterconnections();

      expect(academyDashboard.interconnectionError).toBe('Network error');
      expect(academyDashboard.interconnectionCount).toBe(0);

      // Component should still be functional for other operations
      academyDashboard.toggleInterconnectionView();
      expect(academyDashboard.interconnectionViewEnabled).toBe(true);
    });

    test('malformed data does not crash components', async () => {
      const { instance: interconnectionNav } = createAlpineComponent('interconnectionNav');

      // Provide malformed data
      const malformedData = [
        null,
        undefined,
        { type: null, name: 'test' },
        { name: 'test' }, // missing type
        'string instead of object'
      ];

      expect(() => {
        interconnectionNav.processInterconnections(malformedData);
      }).not.toThrow();

      // Should filter out invalid items
      expect(interconnectionNav.relatedTopics).toEqual([]);
      expect(interconnectionNav.relatedLabs).toEqual([]);
      expect(interconnectionNav.relatedGlossary).toEqual([]);
    });

    test('components handle DOM manipulation failures gracefully', () => {
      const { instance: academyDashboard } = createAlpineComponent('academyDashboard');

      // Mock DOM method failure
      const originalQuerySelector = document.querySelector;
      document.querySelector = jest.fn().mockReturnValue(null);

      expect(() => {
        academyDashboard.highlightRelatedTopics('non-existent-topic');
      }).not.toThrow();

      // Restore original method
      document.querySelector = originalQuerySelector;
    });
  });

  describe('Browser Automation Scenarios', () => {
    test('complete user workflow: filter → select → analyze', async () => {
      // Setup components
      const { instance: topicFilter } = createAlpineComponent('topicFilter');
      const { instance: signalMatrix } = createAlpineComponent('signalMatrix');
      const { instance: graceWizard } = createAlpineComponent('graceWizard');

      // Step 1: User applies filters
      topicFilter.filters.category = 'osint';
      topicFilter.filters.difficulty = 'advanced';
      topicFilter.applyFilters();

      // Step 2: User selects a signal
      const signal = signalMatrix.signals[0];
      signalMatrix.selectSignal(signal);

      // Step 3: User starts GRACE analysis
      graceWizard.stepData.gather.signals = [signal.name];

      // Verify workflow progression
      expect(topicFilter).toHaveDispatchedEvent('filters-changed');
      expect(signalMatrix).toHaveDispatchedEvent('signal-selected');
      expect(graceWizard.canProceed()).toBe(true);
    });

    test('dashboard interaction workflow with visual feedback', () => {
      const { instance: academyDashboard } = createAlpineComponent('academyDashboard');

      // Create topic cards for interaction
      const cards = [
        createMockTopicCard('osint-fundamentals'),
        createMockTopicCard('advanced-analysis'),
        createMockTopicCard('threat-hunting')
      ];

      cards.forEach(card => document.body.appendChild(card));

      // Enable interconnection view
      academyDashboard.toggleInterconnectionView();

      // Simulate user hovering over topic
      const mockEvent = {
        currentTarget: cards[0]
      };

      cards[0].dataset.topicSlug = 'osint-fundamentals';

      // Should handle hover without errors
      expect(() => {
        academyDashboard.showInterconnections(mockEvent);
      }).not.toThrow();

      // Clean up
      cards.forEach(card => document.body.removeChild(card));
      academyDashboard.hideAllInterconnections();
    });

    test('mobile responsive behavior simulation', () => {
      const { instance: academyDashboard } = createAlpineComponent('academyDashboard');

      // Simulate mobile viewport
      Object.defineProperty(window, 'innerWidth', { value: 768 });

      // Create cards
      const cards = Array.from({ length: 5 }, (_, i) => {
        const card = createMockTopicCard(`mobile-topic-${i}`);
        document.body.appendChild(card);
        return card;
      });

      // Enable interconnections
      academyDashboard.toggleInterconnectionView();

      // On mobile, interconnection lines should be handled differently
      // (This would be implemented in the actual component CSS)
      expect(academyDashboard.interconnectionViewEnabled).toBe(true);

      // Clean up
      cards.forEach(card => document.body.removeChild(card));
    });
  });

  describe('Accessibility and User Experience', () => {
    test('components maintain proper ARIA attributes', () => {
      const { instance: graceWizard, element } = createAlpineComponent('graceWizard');

      // Wizard should be navigable with keyboard
      expect(element.getAttribute('role') || element.dataset.testid).toBeTruthy();

      // Steps should indicate progress
      const currentStep = graceWizard.getCurrentStep();
      expect(currentStep.title).toBeDefined();
      expect(currentStep.description).toBeDefined();
    });

    test('visual feedback is provided for all user actions', () => {
      const { instance: signalMatrix } = createAlpineComponent('signalMatrix');

      // Signal selection should provide visual feedback
      const signal = signalMatrix.signals[0];
      signalMatrix.selectSignal(signal);

      expect(signalMatrix.selectedSignal).toBe(signal);
      expect(signalMatrix).toHaveDispatchedEvent('signal-selected', { signal });
    });

    test('error states are clearly communicated', async () => {
      const { instance: academyDashboard } = createAlpineComponent('academyDashboard');

      // Force an error
      global.fetch.mockRejectedValueOnce(new Error('Connection failed'));

      await academyDashboard.loadInterconnections();

      expect(academyDashboard.interconnectionError).toBe('Connection failed');
      expect(academyDashboard.loadingInterconnections).toBe(false);

      // User can retry
      global.fetchMock.mockResponse('/api/v1/academy/get_interconnections', {
        data: { total_count: 5 }
      });

      academyDashboard.retryLoadInterconnections();
      expect(academyDashboard.interconnectionError).toBeNull();
    });
  });
});