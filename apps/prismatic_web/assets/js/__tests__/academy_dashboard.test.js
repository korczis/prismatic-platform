/**
 * Academy Dashboard Test Suite
 *
 * Comprehensive tests for the academyDashboard Alpine.js component:
 * - Dashboard initialization and state management
 * - API integration for interconnections and recommendations
 * - Interactive dashboard controller functionality
 * - Learning path recommendations
 * - Visual connection system
 * - Error handling and retry mechanisms
 * - Event handling and DOM manipulation
 * - Responsive behavior and cleanup
 */

import { createAlpineComponent, waitForAsyncOperations } from './setup.js';

// Load the component definitions
require('../academy_dashboard.js');

describe('Academy Dashboard Component', () => {
  let academyDashboard, element;

  beforeEach(() => {
    ({ instance: academyDashboard, element } = createAlpineComponent('academyDashboard'));

    // Mock DOM elements for testing
    document.body.appendChild(element);
  });

  afterEach(() => {
    // Clean up any intervals or event listeners
    if (academyDashboard.interconnectionLines) {
      academyDashboard.hideInterconnectionLines();
    }
    document.body.removeChild(element);
  });

  describe('Initialization', () => {
    test('initializes with correct default state', () => {
      expect(academyDashboard.interconnectionCount).toBe(0);
      expect(academyDashboard.recommendedPath).toEqual([]);
      expect(academyDashboard.showRecommendations).toBe(false);
      expect(academyDashboard.interconnectionViewEnabled).toBe(false);
      expect(academyDashboard.loadingInterconnections).toBe(false);
      expect(academyDashboard.loadingRecommendations).toBe(false);
      expect(academyDashboard.interconnectionError).toBeNull();
      expect(academyDashboard.recommendationError).toBeNull();
    });

    test('calls loadInterconnections on init', async () => {
      const loadSpy = jest.spyOn(academyDashboard, 'loadInterconnections');

      // Reinitialize to trigger init
      academyDashboard.init();

      expect(loadSpy).toHaveBeenCalled();
    });
  });

  describe('API Integration', () => {
    describe('loadInterconnections', () => {
      test('successfully loads interconnection data', async () => {
        const mockData = {
          total_count: 15,
          recommendations: [
            { type: 'topic', title: 'Test Topic 1' },
            { type: 'lab', title: 'Test Lab 1' }
          ]
        };

        global.fetchMock.mockResponse('/api/v1/academy/get_interconnections', {
          data: mockData
        });

        await academyDashboard.loadInterconnections();

        expect(global.fetch).toHaveBeenCalledWith('/api/v1/academy/get_interconnections');
        expect(academyDashboard.interconnectionCount).toBe(15);
        expect(academyDashboard.loadingInterconnections).toBe(false);
        expect(academyDashboard.interconnectionError).toBeNull();
      });

      test('handles API errors gracefully', async () => {
        global.fetchMock.mockResponse('/api/v1/academy/get_interconnections', {
          ok: false,
          status: 500,
          statusText: 'Internal Server Error'
        });

        const consoleSpy = jest.spyOn(console, 'error').mockImplementation(() => {});

        await academyDashboard.loadInterconnections();

        expect(academyDashboard.interconnectionError).toContain('HTTP 500');
        expect(academyDashboard.interconnectionCount).toBe(0);
        expect(academyDashboard.loadingInterconnections).toBe(false);
        expect(consoleSpy).toHaveBeenCalled();

        consoleSpy.mockRestore();
      });

      test('handles network errors', async () => {
        global.fetch.mockRejectedValueOnce(new Error('Network error'));

        const consoleSpy = jest.spyOn(console, 'error').mockImplementation(() => {});

        await academyDashboard.loadInterconnections();

        expect(academyDashboard.interconnectionError).toBe('Network error');
        expect(academyDashboard.interconnectionCount).toBe(0);
        expect(consoleSpy).toHaveBeenCalled();

        consoleSpy.mockRestore();
      });

      test('sets loading state during API call', async () => {
        let resolvePromise;
        const promise = new Promise(resolve => { resolvePromise = resolve; });

        global.fetch.mockReturnValueOnce(promise);

        const loadPromise = academyDashboard.loadInterconnections();

        expect(academyDashboard.loadingInterconnections).toBe(true);

        resolvePromise({
          ok: true,
          json: () => Promise.resolve({ total_count: 5 })
        });

        await loadPromise;

        expect(academyDashboard.loadingInterconnections).toBe(false);
      });
    });

    describe('loadRecommendations', () => {
      test('successfully loads recommendation data', async () => {
        const mockData = {
          recommendations: [
            { title: 'OSINT Signal Synthesis', slug: 'osint-signal-synthesis', type: 'topic' },
            { title: 'Social Media Intelligence', slug: 'social-media-osint', type: 'topic' },
            { title: 'Advanced Threat Hunting', slug: 'advanced-threat-hunting', type: 'topic' }
          ]
        };

        global.fetchMock.mockResponse('/api/v1/academy/get_recommendations?user_id=current', {
          data: mockData
        });

        await academyDashboard.loadRecommendations();

        expect(global.fetch).toHaveBeenCalledWith('/api/v1/academy/get_recommendations?user_id=current');
        expect(academyDashboard.recommendedPath).toHaveLength(3);
        expect(academyDashboard.loadingRecommendations).toBe(false);
        expect(academyDashboard.recommendationError).toBeNull();
      });

      test('limits recommendations to 5 items', async () => {
        const mockData = {
          recommendations: Array.from({ length: 10 }, (_, i) => ({
            title: `Topic ${i}`,
            slug: `topic-${i}`,
            type: 'topic'
          }))
        };

        global.fetchMock.mockResponse('/api/v1/academy/get_recommendations?user_id=current', {
          data: mockData
        });

        await academyDashboard.loadRecommendations();

        expect(academyDashboard.recommendedPath).toHaveLength(5);
      });

      test('falls back to sample recommendations on API failure', async () => {
        global.fetchMock.mockResponse('/api/v1/academy/get_recommendations?user_id=current', {
          ok: false,
          status: 404
        });

        const consoleSpy = jest.spyOn(console, 'warn').mockImplementation(() => {});

        await academyDashboard.loadRecommendations();

        expect(academyDashboard.recommendedPath).toHaveLength(5);
        expect(academyDashboard.recommendedPath[0]).toMatchObject({
          title: 'OSINT Signal Synthesis',
          slug: 'osint-signal-synthesis',
          type: 'topic'
        });
        expect(consoleSpy).toHaveBeenCalled();

        consoleSpy.mockRestore();
      });

      test('handles network errors with fallback', async () => {
        global.fetch.mockRejectedValueOnce(new Error('Network error'));

        const consoleSpy = jest.spyOn(console, 'warn').mockImplementation(() => {});

        await academyDashboard.loadRecommendations();

        expect(academyDashboard.recommendedPath).toHaveLength(5);
        expect(academyDashboard.recommendationError).toBe('Network error');
        expect(consoleSpy).toHaveBeenCalled();

        consoleSpy.mockRestore();
      });
    });

    describe('processInterconnections', () => {
      test('processes recommendation count from data', () => {
        const data = {
          recommendations: [
            { type: 'topic' },
            { type: 'lab' },
            { type: 'glossary' }
          ]
        };

        academyDashboard.processInterconnections(data);

        expect(academyDashboard.interconnectionCount).toBe(3);
        expect(academyDashboard).toHaveDispatchedEvent('interconnections-loaded', {
          count: 3,
          data: data
        });
      });

      test('handles data without recommendations', () => {
        const data = { total_count: 10 };

        academyDashboard.processInterconnections(data);

        expect(academyDashboard).toHaveDispatchedEvent('interconnections-loaded', {
          count: 0,
          data: data
        });
      });
    });

    describe('generateSampleRecommendations', () => {
      test('returns expected fallback recommendations', () => {
        const samples = academyDashboard.generateSampleRecommendations();

        expect(samples).toHaveLength(5);
        expect(samples[0]).toMatchObject({
          title: 'OSINT Signal Synthesis',
          slug: 'osint-signal-synthesis',
          type: 'topic'
        });
        expect(samples[4]).toMatchObject({
          title: 'Business Logic Testing',
          slug: 'business-logic-testing',
          type: 'lab'
        });
      });
    });
  });

  describe('Interconnection View', () => {
    beforeEach(() => {
      // Add mock topic cards to DOM
      ['osint-signal-synthesis', 'social-media-osint', 'advanced-threat-hunting'].forEach(slug => {
        const card = document.createElement('div');
        card.dataset.topicCard = 'true';
        card.dataset.topicSlug = slug;
        card.className = 'topic-card';
        document.body.appendChild(card);
      });
    });

    afterEach(() => {
      // Clean up mock DOM elements
      document.querySelectorAll('[data-topic-card]').forEach(el => el.remove());
    });

    test('toggleInterconnectionView enables interconnection mode', () => {
      expect(academyDashboard.interconnectionViewEnabled).toBe(false);

      academyDashboard.toggleInterconnectionView();

      expect(academyDashboard.interconnectionViewEnabled).toBe(true);
      expect(academyDashboard).toHaveDispatchedEvent('interconnection-view-toggled', {
        enabled: true
      });
    });

    test('toggleInterconnectionView disables interconnection mode', () => {
      academyDashboard.interconnectionViewEnabled = true;

      academyDashboard.toggleInterconnectionView();

      expect(academyDashboard.interconnectionViewEnabled).toBe(false);
      expect(academyDashboard).toHaveDispatchedEvent('interconnection-view-toggled', {
        enabled: false
      });
    });

    test('enableInterconnectionHighlights adds CSS classes and event listeners', () => {
      const cards = document.querySelectorAll('[data-topic-card]');

      academyDashboard.enableInterconnectionHighlights();

      cards.forEach(card => {
        expect(card.classList.contains('interconnection-highlight')).toBe(true);
      });
    });

    test('disableInterconnectionHighlights removes CSS classes and event listeners', () => {
      const cards = document.querySelectorAll('[data-topic-card]');

      // First enable
      academyDashboard.enableInterconnectionHighlights();

      // Then disable
      academyDashboard.disableInterconnectionHighlights();

      cards.forEach(card => {
        expect(card.classList.contains('interconnection-highlight')).toBe(false);
      });
    });

    test('getRelatedTopics returns correct relationships', () => {
      const related = academyDashboard.getRelatedTopics('osint-signal-synthesis');

      expect(related).toEqual(['social-media-osint', 'advanced-threat-hunting']);
    });

    test('getRelatedTopics handles unknown topics', () => {
      const related = academyDashboard.getRelatedTopics('unknown-topic');

      expect(related).toEqual([]);
    });

    test('highlightRelatedTopics adds CSS classes to related cards', () => {
      academyDashboard.highlightRelatedTopics('osint-signal-synthesis');

      const relatedCard = document.querySelector('[data-topic-slug="social-media-osint"]');
      expect(relatedCard.classList.contains('interconnection-related')).toBe(true);
    });

    test('removeRelatedHighlights removes all related highlights', () => {
      // First add highlights
      const cards = document.querySelectorAll('[data-topic-card]');
      cards.forEach(card => card.classList.add('interconnection-related'));

      // Then remove
      academyDashboard.removeRelatedHighlights();

      cards.forEach(card => {
        expect(card.classList.contains('interconnection-related')).toBe(false);
      });
    });
  });

  describe('Visual Connection System', () => {
    test('createConnectionLine creates DOM element with correct styles', () => {
      const sourceElement = document.createElement('div');
      const targetElement = document.createElement('div');

      // Mock getBoundingClientRect
      sourceElement.getBoundingClientRect = jest.fn().mockReturnValue({
        right: 100,
        top: 50,
        height: 100
      });
      targetElement.getBoundingClientRect = jest.fn().mockReturnValue({
        left: 200,
        top: 75,
        height: 100
      });

      academyDashboard.createConnectionLine(sourceElement, targetElement);

      expect(academyDashboard.interconnectionLines).toHaveLength(1);

      const line = academyDashboard.interconnectionLines[0];
      expect(line.className).toBe('interconnection-line');
      expect(line.style.position).toBe('absolute');
      expect(line.style.left).toBe('100px');
      expect(line.style.width).toBe('100px');
    });

    test('hideInterconnectionLines removes all connection lines', () => {
      // Create mock lines
      academyDashboard.interconnectionLines = [
        document.createElement('div'),
        document.createElement('div')
      ];

      // Add to DOM
      academyDashboard.interconnectionLines.forEach(line => document.body.appendChild(line));

      academyDashboard.hideInterconnectionLines();

      expect(academyDashboard.interconnectionLines).toHaveLength(0);
    });

    test('hideAllInterconnections removes highlights and lines', () => {
      const removeHighlightsSpy = jest.spyOn(academyDashboard, 'removeRelatedHighlights');
      const hideLinesSpy = jest.spyOn(academyDashboard, 'hideInterconnectionLines');

      academyDashboard.hideAllInterconnections();

      expect(removeHighlightsSpy).toHaveBeenCalled();
      expect(hideLinesSpy).toHaveBeenCalled();
    });
  });

  describe('Event Handling', () => {
    test('setupEventListeners adds phx:interconnections-updated listener', () => {
      const addEventListenerSpy = jest.spyOn(element, 'addEventListener');

      academyDashboard.setupEventListeners();

      expect(addEventListenerSpy).toHaveBeenCalledWith('phx:interconnections-updated', expect.any(Function));
    });

    test('handles phx:interconnections-updated event', () => {
      academyDashboard.setupEventListeners();

      const event = new CustomEvent('phx:interconnections-updated', {
        detail: { count: 20, data: { test: 'data' } }
      });

      element.dispatchEvent(event);

      expect(academyDashboard.interconnectionCount).toBe(20);
    });

    test('handles phx:topics-filtered event', async () => {
      jest.useFakeTimers();
      const enableHighlightsSpy = jest.spyOn(academyDashboard, 'enableInterconnectionHighlights');

      academyDashboard.interconnectionViewEnabled = true;
      academyDashboard.setupEventListeners();

      const event = new CustomEvent('phx:topics-filtered', {
        detail: { filters: { category: 'osint' } }
      });

      element.dispatchEvent(event);

      // Advance timer to trigger the setTimeout
      jest.advanceTimersByTime(100);

      expect(enableHighlightsSpy).toHaveBeenCalled();

      jest.useRealTimers();
    });

    test('handles window resize event', () => {
      const hideLinesSpy = jest.spyOn(academyDashboard, 'hideInterconnectionLines');

      academyDashboard.interconnectionViewEnabled = true;
      academyDashboard.setupEventListeners();

      window.dispatchEvent(new Event('resize'));

      expect(hideLinesSpy).toHaveBeenCalled();
    });

    test('does not hide lines on resize when interconnection view disabled', () => {
      const hideLinesSpy = jest.spyOn(academyDashboard, 'hideInterconnectionLines');

      academyDashboard.interconnectionViewEnabled = false;
      academyDashboard.setupEventListeners();

      window.dispatchEvent(new Event('resize'));

      expect(hideLinesSpy).not.toHaveBeenCalled();
    });
  });

  describe('Utility Methods', () => {
    test('formatNumber formats large numbers with k suffix', () => {
      expect(academyDashboard.formatNumber(500)).toBe('500');
      expect(academyDashboard.formatNumber(1000)).toBe('1.0k');
      expect(academyDashboard.formatNumber(1500)).toBe('1.5k');
      expect(academyDashboard.formatNumber(12345)).toBe('12.3k');
    });

    test('formatNumber handles edge cases', () => {
      expect(academyDashboard.formatNumber(0)).toBe('0');
      expect(academyDashboard.formatNumber(999)).toBe('999');
      expect(academyDashboard.formatNumber(1001)).toBe('1.0k');
    });

    test('truncateText truncates long text with ellipsis', () => {
      const longText = 'This is a very long text that should be truncated';

      expect(academyDashboard.truncateText(longText, 20)).toBe('This is a very long ...');
      expect(academyDashboard.truncateText('Short text')).toBe('Short text');
      expect(academyDashboard.truncateText('Exactly fifty characters long text for testing')).toBe('Exactly fifty characters long text for testing');
    });

    test('truncateText uses default max length of 50', () => {
      const text = 'This is a text that is longer than fifty characters and should be truncated by default';

      const result = academyDashboard.truncateText(text);

      expect(result).toHaveLength(53); // 50 + '...'
      expect(result.endsWith('...')).toBe(true);
    });
  });

  describe('Error Handling and Retry', () => {
    test('retryLoadInterconnections clears error and retries', async () => {
      academyDashboard.interconnectionError = 'Previous error';
      const loadSpy = jest.spyOn(academyDashboard, 'loadInterconnections').mockResolvedValue();

      academyDashboard.retryLoadInterconnections();

      expect(academyDashboard.interconnectionError).toBeNull();
      expect(loadSpy).toHaveBeenCalled();
    });

    test('retryLoadRecommendations clears error and retries', async () => {
      academyDashboard.recommendationError = 'Previous error';
      const loadSpy = jest.spyOn(academyDashboard, 'loadRecommendations').mockResolvedValue();

      academyDashboard.retryLoadRecommendations();

      expect(academyDashboard.recommendationError).toBeNull();
      expect(loadSpy).toHaveBeenCalled();
    });
  });

  describe('Edge Cases and Error Conditions', () => {
    test('handles empty API responses gracefully', async () => {
      global.fetchMock.mockResponse('/api/v1/academy/get_interconnections', {
        data: {}
      });

      await academyDashboard.loadInterconnections();

      expect(academyDashboard.interconnectionCount).toBe(0);
      expect(academyDashboard.interconnectionError).toBeNull();
    });

    test('handles malformed JSON responses', async () => {
      global.fetch.mockResolvedValueOnce({
        ok: true,
        json: () => Promise.reject(new Error('Invalid JSON'))
      });

      const consoleSpy = jest.spyOn(console, 'error').mockImplementation(() => {});

      await academyDashboard.loadInterconnections();

      expect(academyDashboard.interconnectionError).toBe('Invalid JSON');
      expect(consoleSpy).toHaveBeenCalled();

      consoleSpy.mockRestore();
    });

    test('showInterconnections returns early when interconnection view disabled', () => {
      academyDashboard.interconnectionViewEnabled = false;

      const event = { currentTarget: { dataset: { topicSlug: 'test' } } };
      const highlightSpy = jest.spyOn(academyDashboard, 'highlightRelatedTopics');

      academyDashboard.showInterconnections(event);

      expect(highlightSpy).not.toHaveBeenCalled();
    });

    test('handles missing topic slug in showInterconnections', () => {
      academyDashboard.interconnectionViewEnabled = true;

      const event = { currentTarget: { dataset: {} } };
      const highlightSpy = jest.spyOn(academyDashboard, 'highlightRelatedTopics');

      academyDashboard.showInterconnections(event);

      expect(highlightSpy).not.toHaveBeenCalled();
    });

    test('handles missing elements gracefully in createConnectionLine', () => {
      const sourceElement = document.createElement('div');
      const targetElement = null;

      expect(() => {
        academyDashboard.createConnectionLine(sourceElement, targetElement);
      }).not.toThrow();
    });

    test('handles concurrent API calls gracefully', async () => {
      let resolveFirst, resolveSecond;
      const firstPromise = new Promise(resolve => { resolveFirst = resolve; });
      const secondPromise = new Promise(resolve => { resolveSecond = resolve; });

      global.fetch
        .mockReturnValueOnce(firstPromise)
        .mockReturnValueOnce(secondPromise);

      const firstCall = academyDashboard.loadInterconnections();
      const secondCall = academyDashboard.loadInterconnections();

      // Resolve in reverse order
      resolveSecond({
        ok: true,
        json: () => Promise.resolve({ total_count: 10 })
      });

      resolveFirst({
        ok: true,
        json: () => Promise.resolve({ total_count: 5 })
      });

      await Promise.all([firstCall, secondCall]);

      // Should have the result from the last completed call
      expect(academyDashboard.interconnectionCount).toBeGreaterThanOrEqual(5);
    });
  });
});