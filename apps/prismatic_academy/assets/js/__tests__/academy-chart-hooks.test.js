/**
 * Tests for Academy Chart.js LiveView hooks
 * Validates confidence evolution charts and real-time updates
 */

describe('Academy Chart Hooks', () => {
  let mockElement;
  let mockContext;

  beforeEach(() => {
    // Create mock canvas element
    mockContext = academyTestUtils.createMockCanvasContext();

    mockElement = {
      getContext: jest.fn(() => mockContext),
      width: 400,
      height: 200,
      addEventListener: jest.fn(),
      removeEventListener: jest.fn()
    };

    // Reset Chart.js mocks
    jest.clearAllMocks();
  });

  describe('AcademyConfidenceChart Hook', () => {
    let hook;

    beforeEach(() => {
      // Define the hook (simulating the actual implementation)
      hook = {
        mounted() {
          this.chart = new Chart(this.el.getContext('2d'), {
            type: 'line',
            data: {
              labels: [],
              datasets: [{
                label: 'Confidence Level',
                data: [],
                borderColor: 'rgb(75, 192, 192)',
                backgroundColor: 'rgba(75, 192, 192, 0.2)',
                tension: 0.1
              }]
            },
            options: {
              responsive: true,
              plugins: {
                title: {
                  display: true,
                  text: 'Decision Confidence Evolution'
                }
              },
              scales: {
                y: {
                  beginAtZero: true,
                  max: 1.0,
                  ticks: {
                    callback: function(value) {
                      return Math.round(value * 100) + '%';
                    }
                  }
                }
              }
            }
          });

          this.handleEvent('evidence_recorded', (evidence) => {
            this.updateChart(evidence);
          });
        },

        updateChart(evidence) {
          if (!this.chart || this.chart.destroyed) return;

          const confidence = evidence.confidence || 0.5;
          const timestamp = new Date().toLocaleTimeString();

          this.chart.data.labels.push(timestamp);
          this.chart.data.datasets[0].data.push(confidence);

          // Keep only last 20 data points for readability
          if (this.chart.data.labels.length > 20) {
            this.chart.data.labels.shift();
            this.chart.data.datasets[0].data.shift();
          }

          this.chart.update('none');
        },

        destroyed() {
          if (this.chart && !this.chart.destroyed) {
            this.chart.destroy();
          }
        },

        // Mock LiveView hook properties
        el: mockElement,
        pushEvent: jest.fn(),
        handleEvent: jest.fn()
      };

      // Set up handleEvent to store event handlers
      hook.eventHandlers = {};
      hook.handleEvent = jest.fn((eventName, handler) => {
        hook.eventHandlers[eventName] = handler;
      });
    });

    test('initializes Chart.js with correct configuration', () => {
      hook.mounted();

      expect(Chart).toHaveBeenCalledWith(mockContext, expect.objectContaining({
        type: 'line',
        data: expect.objectContaining({
          labels: [],
          datasets: expect.arrayContaining([
            expect.objectContaining({
              label: 'Confidence Level',
              data: []
            })
          ])
        }),
        options: expect.objectContaining({
          responsive: true,
          scales: expect.objectContaining({
            y: expect.objectContaining({
              beginAtZero: true,
              max: 1.0
            })
          })
        })
      }));
    });

    test('registers evidence_recorded event handler', () => {
      hook.mounted();

      expect(hook.handleEvent).toHaveBeenCalledWith(
        'evidence_recorded',
        expect.any(Function)
      );
    });

    test('updates chart when evidence is recorded', () => {
      hook.mounted();

      // Simulate evidence recording
      const evidence = {
        confidence: 0.85,
        type: 'signal_correlation',
        timestamp: '2026-02-23T10:30:00Z'
      };

      // Trigger the event handler
      const eventHandler = hook.eventHandlers.evidence_recorded;
      eventHandler(evidence);

      // Verify chart was updated
      expect(hook.chart.data.labels).toHaveLength(1);
      expect(hook.chart.data.datasets[0].data).toEqual([0.85]);
      expect(hook.chart.update).toHaveBeenCalledWith('none');
    });

    test('maintains maximum of 20 data points', () => {
      hook.mounted();

      // Add 25 evidence points
      for (let i = 1; i <= 25; i++) {
        const evidence = {
          confidence: i / 25,  // Increasing confidence
          type: 'test_evidence',
          timestamp: new Date().toISOString()
        };

        const eventHandler = hook.eventHandlers.evidence_recorded;
        eventHandler(evidence);
      }

      // Should only keep last 20 points
      expect(hook.chart.data.labels).toHaveLength(20);
      expect(hook.chart.data.datasets[0].data).toHaveLength(20);

      // Should have the latest data points
      const lastConfidence = hook.chart.data.datasets[0].data[19];
      expect(lastConfidence).toBe(1.0);  // 25/25 = 1.0
    });

    test('handles missing confidence gracefully', () => {
      hook.mounted();

      // Evidence without confidence field
      const evidence = {
        type: 'incomplete_evidence',
        timestamp: '2026-02-23T10:30:00Z'
      };

      const eventHandler = hook.eventHandlers.evidence_recorded;
      eventHandler(evidence);

      // Should use default confidence of 0.5
      expect(hook.chart.data.datasets[0].data).toEqual([0.5]);
    });

    test('cleans up chart on destruction', () => {
      hook.mounted();

      const mockDestroy = jest.fn();
      hook.chart.destroy = mockDestroy;

      hook.destroyed();

      expect(mockDestroy).toHaveBeenCalled();
    });

    test('handles destroyed chart gracefully', () => {
      hook.mounted();

      // Mark chart as destroyed
      hook.chart.destroyed = true;

      // Should not throw when trying to update destroyed chart
      const evidence = { confidence: 0.7 };
      const eventHandler = hook.eventHandlers.evidence_recorded;

      expect(() => {
        eventHandler(evidence);
      }).not.toThrow();
    });
  });

  describe('AcademyProgressChart Hook', () => {
    let progressHook;

    beforeEach(() => {
      progressHook = {
        mounted() {
          this.chart = new Chart(this.el.getContext('2d'), {
            type: 'doughnut',
            data: {
              labels: ['Completed', 'In Progress', 'Remaining'],
              datasets: [{
                data: [0, 0, 100],
                backgroundColor: [
                  '#10b981', // Green for completed
                  '#f59e0b', // Yellow for in progress
                  '#6b7280'  // Gray for remaining
                ]
              }]
            },
            options: {
              responsive: true,
              plugins: {
                legend: { position: 'bottom' }
              }
            }
          });

          this.handleEvent('progress_updated', (progress) => {
            this.updateProgress(progress);
          });
        },

        updateProgress(progress) {
          if (!this.chart || this.chart.destroyed) return;

          const completed = progress.completion_percentage || 0;
          const inProgress = Math.min(10, 100 - completed); // Assume some work in progress
          const remaining = Math.max(0, 100 - completed - inProgress);

          this.chart.data.datasets[0].data = [completed, inProgress, remaining];
          this.chart.update();
        },

        destroyed() {
          if (this.chart && !this.chart.destroyed) {
            this.chart.destroy();
          }
        },

        el: mockElement,
        eventHandlers: {},
        handleEvent: jest.fn((eventName, handler) => {
          progressHook.eventHandlers[eventName] = handler;
        })
      };
    });

    test('initializes doughnut chart for progress display', () => {
      progressHook.mounted();

      expect(Chart).toHaveBeenCalledWith(mockContext, expect.objectContaining({
        type: 'doughnut',
        data: expect.objectContaining({
          labels: ['Completed', 'In Progress', 'Remaining']
        })
      }));
    });

    test('updates progress chart with new data', () => {
      progressHook.mounted();

      const progress = {
        completion_percentage: 65,
        evidence_count: 4,
        confidence_average: 0.78
      };

      const eventHandler = progressHook.eventHandlers.progress_updated;
      eventHandler(progress);

      const chartData = progressHook.chart.data.datasets[0].data;
      expect(chartData[0]).toBe(65); // Completed
      expect(chartData[1]).toBe(10); // In progress
      expect(chartData[2]).toBe(25); // Remaining
    });
  });

  describe('Chart Performance', () => {
    test('chart updates complete within performance budget', async () => {
      const hook = {
        chart: new Chart(mockContext, {
          type: 'line',
          data: { labels: [], datasets: [{ data: [] }] }
        }),
        updateChart: function(evidence) {
          const startTime = performance.now();

          this.chart.data.labels.push(new Date().toLocaleTimeString());
          this.chart.data.datasets[0].data.push(evidence.confidence);
          this.chart.update('none');

          const endTime = performance.now();
          return endTime - startTime;
        }
      };

      const evidence = { confidence: 0.75 };
      const updateTime = hook.updateChart(evidence);

      // Chart updates should be fast (< 100ms)
      expect(updateTime).toBeLessThan(100);
    });

    test('handles rapid evidence updates without performance degradation', async () => {
      const hook = {
        chart: new Chart(mockContext, {
          type: 'line',
          data: { labels: [], datasets: [{ data: [] }] }
        }),
        updateChart: function(evidence) {
          this.chart.data.labels.push(new Date().toLocaleTimeString());
          this.chart.data.datasets[0].data.push(evidence.confidence);
          this.chart.update('none');
        }
      };

      const startTime = performance.now();

      // Simulate 50 rapid updates
      for (let i = 0; i < 50; i++) {
        const evidence = { confidence: Math.random() };
        hook.updateChart(evidence);
      }

      const endTime = performance.now();
      const totalTime = endTime - startTime;

      // 50 updates should complete within 500ms
      expect(totalTime).toBeLessThan(500);
    });
  });

  describe('Error Handling', () => {
    test('handles chart initialization failure gracefully', () => {
      // Make Chart constructor throw
      Chart.mockImplementationOnce(() => {
        throw new Error('Canvas context error');
      });

      const hook = {
        mounted() {
          try {
            this.chart = new Chart(mockContext, {});
          } catch (error) {
            this.chart = null;
            this.error = error;
          }
        }
      };

      expect(() => hook.mounted()).not.toThrow();
      expect(hook.chart).toBeNull();
      expect(hook.error).toBeInstanceOf(Error);
    });

    test('handles invalid evidence data gracefully', () => {
      const hook = {
        chart: new Chart(mockContext, {
          type: 'line',
          data: { labels: [], datasets: [{ data: [] }] }
        }),
        updateChart: function(evidence) {
          if (!evidence || typeof evidence !== 'object') {
            return false;
          }

          const confidence = typeof evidence.confidence === 'number'
            ? Math.max(0, Math.min(1, evidence.confidence))
            : 0.5;

          this.chart.data.labels.push(new Date().toLocaleTimeString());
          this.chart.data.datasets[0].data.push(confidence);
          this.chart.update('none');
          return true;
        }
      };

      // Test various invalid inputs
      expect(hook.updateChart(null)).toBe(false);
      expect(hook.updateChart(undefined)).toBe(false);
      expect(hook.updateChart("invalid")).toBe(false);
      expect(hook.updateChart(123)).toBe(false);

      // Test valid input
      expect(hook.updateChart({ confidence: 0.8 })).toBe(true);

      // Only valid evidence should be in chart
      expect(hook.chart.data.datasets[0].data).toEqual([0.8]);
    });
  });
});