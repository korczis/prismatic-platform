/**
 * Academy Components Test Suite
 *
 * Comprehensive tests for all Alpine.js Academy components:
 * - signalMatrix: Signal visualization with real-time updates
 * - confidenceTracker: Confidence tracking with Chart.js integration
 * - interconnectionNav: API integration and navigation
 * - graceWizard: Multi-step workflow with data validation
 * - topicFilter: Search and filtering with state management
 * - academy store: Global state management
 */

import { createAlpineComponent, waitForAsyncOperations } from './setup.js';

// Load the component definitions
require('../academy_components.js');

describe('Academy Components', () => {

  describe('signalMatrix Component', () => {
    let signalMatrix, element;

    beforeEach(() => {
      ({ instance: signalMatrix, element } = createAlpineComponent('signalMatrix'));
    });

    afterEach(() => {
      // Clear any intervals that might be running
      if (signalMatrix.updateInterval) {
        clearInterval(signalMatrix.updateInterval);
      }
    });

    test('initializes with default signal data', () => {
      expect(signalMatrix.signals).toHaveLength(4);
      expect(signalMatrix.signals[0]).toMatchObject({
        name: 'WHOIS',
        assessment: 'HIGH RISK',
        confidence: 85,
        color: 'red'
      });
      expect(signalMatrix.conflicts).toHaveLength(2);
      expect(signalMatrix.selectedSignal).toBeNull();
    });

    test('selectSignal updates selectedSignal and dispatches event', () => {
      const signal = signalMatrix.signals[0];

      signalMatrix.selectSignal(signal);

      expect(signalMatrix.selectedSignal).toBe(signal);
      expect(signalMatrix).toHaveDispatchedEvent('signal-selected', { signal });
    });

    test('getSignalColor returns correct CSS classes', () => {
      expect(signalMatrix.getSignalColor('HIGH RISK')).toBe('bg-red-500/20 border-red-500 text-red-300');
      expect(signalMatrix.getSignalColor('MEDIUM RISK')).toBe('bg-yellow-500/20 border-yellow-500 text-yellow-300');
      expect(signalMatrix.getSignalColor('LOW RISK')).toBe('bg-green-500/20 border-green-500 text-green-300');
      expect(signalMatrix.getSignalColor('UNKNOWN')).toBe('bg-gray-500/20 border-gray-500 text-gray-300');
    });

    test('getConflictSeverityColor returns correct CSS classes', () => {
      expect(signalMatrix.getConflictSeverityColor('high')).toBe('border-red-400 bg-red-500/10');
      expect(signalMatrix.getConflictSeverityColor('medium')).toBe('border-yellow-400 bg-yellow-500/10');
      expect(signalMatrix.getConflictSeverityColor('low')).toBe('border-green-400 bg-green-500/10');
      expect(signalMatrix.getConflictSeverityColor('unknown')).toBe('border-gray-400 bg-gray-500/10');
    });

    test('startRealTimeUpdates modifies signal confidence values', async () => {
      // Mock setInterval to control timing
      jest.useFakeTimers();
      const originalConfidence = signalMatrix.signals[0].confidence;

      signalMatrix.startRealTimeUpdates();

      // Advance timers to trigger confidence update
      jest.advanceTimersByTime(2000);

      // Confidence should have changed (within ±2.5 range)
      const newConfidence = signalMatrix.signals[0].confidence;
      expect(newConfidence).not.toBe(originalConfidence);
      expect(newConfidence).toBeGreaterThanOrEqual(0);
      expect(newConfidence).toBeLessThanOrEqual(100);

      jest.useRealTimers();
    });

    test('handles animation speed configuration', () => {
      expect(signalMatrix.animationSpeed).toBe('duration-300');

      signalMatrix.animationSpeed = 'duration-500';
      expect(signalMatrix.animationSpeed).toBe('duration-500');
    });

    test('prevents confidence values from going below 0 or above 100', async () => {
      jest.useFakeTimers();

      // Set extreme values to test boundaries
      signalMatrix.signals[0].confidence = 1; // Near bottom
      signalMatrix.signals[1].confidence = 99; // Near top

      signalMatrix.startRealTimeUpdates();

      // Run multiple iterations to test boundary conditions
      for (let i = 0; i < 10; i++) {
        jest.advanceTimersByTime(2000);
      }

      signalMatrix.signals.forEach(signal => {
        expect(signal.confidence).toBeGreaterThanOrEqual(0);
        expect(signal.confidence).toBeLessThanOrEqual(100);
      });

      jest.useRealTimers();
    });
  });

  describe('confidenceTracker Component', () => {
    let confidenceTracker, element;

    beforeEach(() => {
      ({ instance: confidenceTracker, element } = createAlpineComponent('confidenceTracker'));
    });

    test('initializes with default values', () => {
      expect(confidenceTracker.currentConfidence).toBe(50);
      expect(confidenceTracker.target).toBe(75);
      expect(confidenceTracker.maxHistory).toBe(20);
      expect(confidenceTracker.confidenceHistory).toEqual([50]);
    });

    test('updateConfidence updates current confidence and history', () => {
      confidenceTracker.updateConfidence(80);

      expect(confidenceTracker.currentConfidence).toBe(80);
      expect(confidenceTracker.confidenceHistory).toEqual([50, 80]);
      expect(confidenceTracker).toHaveDispatchedEvent('confidence-updated', {
        confidence: 80,
        history: [50, 80]
      });
    });

    test('updateConfidence clamps values between 0 and 100', () => {
      confidenceTracker.updateConfidence(-10);
      expect(confidenceTracker.currentConfidence).toBe(0);

      confidenceTracker.updateConfidence(150);
      expect(confidenceTracker.currentConfidence).toBe(100);
    });

    test('maintains maximum history length', () => {
      // Fill history beyond maxHistory
      for (let i = 0; i < 25; i++) {
        confidenceTracker.updateConfidence(i * 2);
      }

      expect(confidenceTracker.confidenceHistory).toHaveLength(confidenceTracker.maxHistory);
      // Should contain the most recent values
      expect(confidenceTracker.confidenceHistory[0]).toBeGreaterThan(0);
    });

    test('getConfidenceColor returns correct color classes', () => {
      confidenceTracker.currentConfidence = 85;
      expect(confidenceTracker.getConfidenceColor()).toBe('text-green-400');

      confidenceTracker.currentConfidence = 70;
      expect(confidenceTracker.getConfidenceColor()).toBe('text-yellow-400');

      confidenceTracker.currentConfidence = 45;
      expect(confidenceTracker.getConfidenceColor()).toBe('text-red-400');
    });

    test('getProgressWidth returns correct percentage', () => {
      confidenceTracker.currentConfidence = 75;
      expect(confidenceTracker.getProgressWidth()).toBe('75%');

      confidenceTracker.currentConfidence = 0;
      expect(confidenceTracker.getProgressWidth()).toBe('0%');

      confidenceTracker.currentConfidence = 100;
      expect(confidenceTracker.getProgressWidth()).toBe('100%');
    });

    test('getTargetPosition returns target percentage', () => {
      expect(confidenceTracker.getTargetPosition()).toBe('75%');

      confidenceTracker.target = 90;
      expect(confidenceTracker.getTargetPosition()).toBe('90%');
    });

    test('startTracking sets up store watcher', () => {
      confidenceTracker.startTracking();

      expect(confidenceTracker).toHaveWatchedProperty('$store.academy.evidence');
    });
  });

  describe('interconnectionNav Component', () => {
    let interconnectionNav, element;

    beforeEach(() => {
      ({ instance: interconnectionNav, element } = createAlpineComponent('interconnectionNav'));
      element.dataset.topic = 'test-topic';
    });

    test('initializes with default values', () => {
      expect(interconnectionNav.currentTopic).toBeNull();
      expect(interconnectionNav.relatedTopics).toEqual([]);
      expect(interconnectionNav.relatedLabs).toEqual([]);
      expect(interconnectionNav.relatedGlossary).toEqual([]);
      expect(interconnectionNav.showDetails).toBe(false);
      expect(interconnectionNav.hoveredItem).toBeNull();
    });

    test('loadInterconnections fetches data from API', async () => {
      const mockData = [
        { type: 'topic', name: 'Related Topic 1' },
        { type: 'labs', name: 'Related Lab 1' },
        { type: 'glossary', name: 'Related Term 1' }
      ];

      global.fetchMock.mockResponse('/api/v1/academy/get_interconnections?topic_slug=test-topic', {
        data: mockData
      });

      await interconnectionNav.loadInterconnections();

      expect(global.fetch).toHaveBeenCalledWith('/api/v1/academy/get_interconnections?topic_slug=test-topic');
      expect(interconnectionNav.relatedTopics).toEqual([{ type: 'topic', name: 'Related Topic 1' }]);
      expect(interconnectionNav.relatedLabs).toEqual([{ type: 'labs', name: 'Related Lab 1' }]);
      expect(interconnectionNav.relatedGlossary).toEqual([{ type: 'glossary', name: 'Related Term 1' }]);
    });

    test('loadInterconnections handles API errors gracefully', async () => {
      global.fetchMock.mockResponse('/api/v1/academy/get_interconnections?topic_slug=test-topic', {
        ok: false,
        status: 500,
        statusText: 'Internal Server Error'
      });

      const consoleSpy = jest.spyOn(console, 'warn').mockImplementation(() => {});

      await interconnectionNav.loadInterconnections();

      expect(consoleSpy).toHaveBeenCalledWith('Failed to load interconnections:', expect.any(Error));

      consoleSpy.mockRestore();
    });

    test('processInterconnections separates data by type', () => {
      const data = [
        { type: 'topic', name: 'Topic 1' },
        { type: 'topic', name: 'Topic 2' },
        { type: 'labs', name: 'Lab 1' },
        { type: 'glossary', name: 'Term 1' }
      ];

      interconnectionNav.processInterconnections(data);

      expect(interconnectionNav.relatedTopics).toHaveLength(2);
      expect(interconnectionNav.relatedLabs).toHaveLength(1);
      expect(interconnectionNav.relatedGlossary).toHaveLength(1);
    });

    test('hoverItem sets hoveredItem and dispatches preview event', () => {
      const item = { name: 'Test Item' };

      interconnectionNav.hoverItem(item, 'topic');

      expect(interconnectionNav.hoveredItem).toEqual({ item, type: 'topic' });
      expect(interconnectionNav).toHaveDispatchedEvent('show-preview', { item, type: 'topic' });
    });

    test('clearHover resets hoveredItem', () => {
      interconnectionNav.hoveredItem = { item: {}, type: 'topic' };

      interconnectionNav.clearHover();

      expect(interconnectionNav.hoveredItem).toBeNull();
    });

    test('navigateToItem dispatches navigation event with correct route', () => {
      interconnectionNav.navigateToItem('test-item', 'topic');
      expect(interconnectionNav).toHaveDispatchedEvent('navigate', { route: '/academy/cases/test-item' });

      interconnectionNav.navigateToItem('test-lab', 'labs');
      expect(interconnectionNav).toHaveDispatchedEvent('navigate', { route: '/labs/experiments/test-lab' });

      interconnectionNav.navigateToItem('test-term', 'glossary');
      expect(interconnectionNav).toHaveDispatchedEvent('navigate', { route: '/glossary/terms/test-term' });
    });

    test('navigateToItem handles unknown types gracefully', () => {
      const dispatchSpy = jest.spyOn(interconnectionNav, '$dispatch');

      interconnectionNav.navigateToItem('test-item', 'unknown');

      expect(dispatchSpy).not.toHaveBeenCalled();
    });
  });

  describe('graceWizard Component', () => {
    let graceWizard, element;

    beforeEach(() => {
      ({ instance: graceWizard, element } = createAlpineComponent('graceWizard'));
    });

    test('initializes with correct steps and data structure', () => {
      expect(graceWizard.steps).toHaveLength(5);
      expect(graceWizard.currentStep).toBe(0);
      expect(graceWizard.stepData).toMatchObject({
        gather: { signals: [], notes: '' },
        reliability: { assessments: {}, methodology: '' },
        analyze: { conflicts: [], patterns: [] },
        correlate: { correlations: [], weights: {} },
        evaluate: { assessment: '', confidence: 50, rationale: '' }
      });
    });

    test('getCurrentStep returns current step object', () => {
      const currentStep = graceWizard.getCurrentStep();
      expect(currentStep).toMatchObject({
        id: 'gather',
        title: 'Gather',
        description: 'Collect all available signals',
        completed: false
      });
    });

    test('canProceed validates step completion requirements', () => {
      // Initially should not be able to proceed (no signals)
      expect(graceWizard.canProceed()).toBe(false);

      // Add signal to allow proceeding
      graceWizard.stepData.gather.signals.push('test signal');
      expect(graceWizard.canProceed()).toBe(true);

      // Move to reliability step
      graceWizard.currentStep = 1;
      expect(graceWizard.canProceed()).toBe(false);

      // Add assessment
      graceWizard.stepData.reliability.assessments['source1'] = 'high';
      expect(graceWizard.canProceed()).toBe(true);
    });

    test('nextStep advances to next step when allowed', () => {
      graceWizard.stepData.gather.signals.push('test signal');

      graceWizard.nextStep();

      expect(graceWizard.steps[0].completed).toBe(true);
      expect(graceWizard.currentStep).toBe(1);
      expect(graceWizard).toHaveDispatchedEvent('step-changed', {
        step: graceWizard.getCurrentStep(),
        data: graceWizard.stepData
      });
    });

    test('nextStep does not advance when requirements not met', () => {
      const initialStep = graceWizard.currentStep;

      graceWizard.nextStep();

      expect(graceWizard.currentStep).toBe(initialStep);
      expect(graceWizard.steps[0].completed).toBe(false);
    });

    test('previousStep moves back when possible', () => {
      graceWizard.currentStep = 2;

      graceWizard.previousStep();

      expect(graceWizard.currentStep).toBe(1);
      expect(graceWizard).toHaveDispatchedEvent('step-changed', {
        step: graceWizard.getCurrentStep(),
        data: graceWizard.stepData
      });
    });

    test('previousStep does not go below 0', () => {
      graceWizard.currentStep = 0;

      graceWizard.previousStep();

      expect(graceWizard.currentStep).toBe(0);
    });

    test('goToStep navigates to specific step', () => {
      graceWizard.goToStep(3);

      expect(graceWizard.currentStep).toBe(3);
      expect(graceWizard).toHaveDispatchedEvent('step-changed', {
        step: graceWizard.getCurrentStep(),
        data: graceWizard.stepData
      });
    });

    test('goToStep handles invalid step indices', () => {
      const initialStep = graceWizard.currentStep;

      graceWizard.goToStep(-1);
      expect(graceWizard.currentStep).toBe(initialStep);

      graceWizard.goToStep(10);
      expect(graceWizard.currentStep).toBe(initialStep);
    });

    test('getStepClass returns correct CSS classes', () => {
      expect(graceWizard.getStepClass(0)).toBe('bg-blue-600 text-white border-blue-600');

      graceWizard.steps[1].completed = true;
      expect(graceWizard.getStepClass(1)).toBe('bg-green-600 text-white border-green-600');

      expect(graceWizard.getStepClass(2)).toBe('bg-gray-700 text-gray-400 border-gray-600');
    });

    test('exportMethodology creates download and dispatches event', () => {
      // Mock URL.createObjectURL and DOM manipulation
      const mockAnchor = {
        href: '',
        download: '',
        click: jest.fn()
      };
      jest.spyOn(document, 'createElement').mockReturnValue(mockAnchor);

      graceWizard.exportMethodology();

      expect(graceWizard).toHaveDispatchedEvent('methodology-exported', {
        methodology: expect.objectContaining({
          timestamp: expect.any(String),
          steps: graceWizard.steps,
          data: graceWizard.stepData,
          completion: 0
        })
      });

      expect(global.URL.createObjectURL).toHaveBeenCalled();
      expect(mockAnchor.click).toHaveBeenCalled();
      expect(mockAnchor.download).toMatch(/grace-methodology-\d{4}-\d{2}-\d{2}\.json/);
    });

    test('validates step-specific requirements correctly', () => {
      // Test analyze step requirements
      graceWizard.currentStep = 2;
      expect(graceWizard.canProceed()).toBe(false);

      graceWizard.stepData.analyze.conflicts.push('conflict1');
      expect(graceWizard.canProceed()).toBe(true);

      graceWizard.stepData.analyze.conflicts = [];
      graceWizard.stepData.analyze.patterns.push('pattern1');
      expect(graceWizard.canProceed()).toBe(true);

      // Test evaluate step requirements
      graceWizard.currentStep = 4;
      expect(graceWizard.canProceed()).toBe(false);

      graceWizard.stepData.evaluate.assessment = 'Short';
      expect(graceWizard.canProceed()).toBe(false);

      graceWizard.stepData.evaluate.assessment = 'This is a long assessment';
      expect(graceWizard.canProceed()).toBe(true);
    });
  });

  describe('topicFilter Component', () => {
    let topicFilter, element;

    beforeEach(() => {
      ({ instance: topicFilter, element } = createAlpineComponent('topicFilter'));
    });

    test('initializes with default filter values', () => {
      expect(topicFilter.filters).toEqual({
        search: '',
        category: 'all',
        difficulty: 'all',
        duration: 'all'
      });
      expect(topicFilter.isExpanded).toBe(false);
      expect(topicFilter.availableCategories).toContain('osint');
      expect(topicFilter.availableDifficulties).toContain('beginner');
      expect(topicFilter.availableDurations).toHaveLength(3);
    });

    test('applyFilters dispatches filters-changed event', () => {
      topicFilter.applyFilters();

      expect(topicFilter).toHaveDispatchedEvent('filters-changed', {
        filters: topicFilter.filters
      });
    });

    test('clearFilters resets all filters to defaults', () => {
      topicFilter.filters.search = 'test';
      topicFilter.filters.category = 'osint';
      topicFilter.filters.difficulty = 'advanced';

      topicFilter.clearFilters();

      expect(topicFilter.filters).toEqual({
        search: '',
        category: 'all',
        difficulty: 'all',
        duration: 'all'
      });
    });

    test('hasActiveFilters detects when filters are applied', () => {
      expect(topicFilter.hasActiveFilters()).toBe(false);

      topicFilter.filters.search = 'test';
      expect(topicFilter.hasActiveFilters()).toBe(true);

      topicFilter.filters.search = '';
      topicFilter.filters.category = 'osint';
      expect(topicFilter.hasActiveFilters()).toBe(true);

      topicFilter.clearFilters();
      expect(topicFilter.hasActiveFilters()).toBe(false);
    });

    test('toggleExpanded switches expanded state', () => {
      expect(topicFilter.isExpanded).toBe(false);

      topicFilter.toggleExpanded();
      expect(topicFilter.isExpanded).toBe(true);

      topicFilter.toggleExpanded();
      expect(topicFilter.isExpanded).toBe(false);
    });

    test('watches filters for changes and applies them', () => {
      expect(topicFilter).toHaveWatchedProperty('filters');
    });

    test('availableDurations contains proper label-value pairs', () => {
      const durations = topicFilter.availableDurations;

      expect(durations).toEqual([
        { value: 'short', label: 'Short (< 60 min)' },
        { value: 'medium', label: 'Medium (60-120 min)' },
        { value: 'long', label: 'Long (> 120 min)' }
      ]);
    });
  });

  describe('academy Store', () => {
    let store;

    beforeEach(() => {
      // Get the academy store from Alpine
      const storeCall = global.Alpine.store.mock.calls.find(call => call[0] === 'academy');
      store = storeCall ? storeCall[1] : {};
    });

    test('initializes with default values', () => {
      expect(store.evidence).toBeNull();
      expect(store.currentTopic).toBeNull();
      expect(store.confidence).toBe(50);
    });

    test('updateEvidence updates evidence and confidence', () => {
      const evidence = { confidence: 0.8, source: 'test' };

      store.updateEvidence(evidence);

      expect(store.evidence).toBe(evidence);
      expect(store.confidence).toBe(80); // 0.8 * 100
    });

    test('updateEvidence handles evidence without confidence', () => {
      const evidence = { source: 'test' };
      const originalConfidence = store.confidence;

      store.updateEvidence(evidence);

      expect(store.evidence).toBe(evidence);
      expect(store.confidence).toBe(originalConfidence);
    });

    test('setCurrentTopic updates current topic', () => {
      const topic = { slug: 'test-topic', title: 'Test Topic' };

      store.setCurrentTopic(topic);

      expect(store.currentTopic).toBe(topic);
    });
  });
});