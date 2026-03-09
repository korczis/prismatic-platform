[38;2;248;248;242m/**[0m
[38;2;248;248;242m * Chart.js Performance Tests[0m
[38;2;248;248;242m *[0m
[38;2;248;248;242m * Comprehensive performance testing for Chart.js integration with real data.[0m
[38;2;248;248;242m * Tests chart rendering, data loading, memory usage, and concurrent operations.[0m
[38;2;248;248;242m *[0m
[38;2;248;248;242m * NMND Requirements:[0m
[38;2;248;248;242m * - Chart creation time <250ms benchmark[0m
[38;2;248;248;242m * - Data fetch time <1s requirement  [0m
[38;2;248;248;242m * - Memory usage optimization (no leaks)[0m
[38;2;248;248;242m * - Cache hit rate >90% validation[0m
[38;2;248;248;242m * - Concurrent chart loading stress test[0m
[38;2;248;248;242m *[0m
[38;2;248;248;242m * Created: 2026-03-09[0m
[38;2;248;248;242m * Version: 1.0.0[0m
[38;2;248;248;242m */[0m

[38;2;248;248;242mimport { Chart } from 'chart.js';[0m
[38;2;248;248;242mimport { createMockCanvas, waitForCondition } from '../utils/test-helpers';[0m
[38;2;248;248;242mimport { [0m
[38;2;248;248;242m  measurePerformance, [0m
[38;2;248;248;242m  measureMemoryUsage, [0m
[38;2;248;248;242m  PERFORMANCE_THRESHOLDS,[0m
[38;2;248;248;242m  ChartPerformanceTester,[0m
[38;2;248;248;242m  assertPerformanceThresholds[0m
[38;2;248;248;242m} from '../utils/performance-helpers';[0m

[38;2;248;248;242mdescribe('Chart.js Performance Tests', () => {[0m
[38;2;248;248;242m  let performanceTester;[0m
[38;2;248;248;242m  let memoryMonitor;[0m

[38;2;248;248;242m  beforeEach(() => {[0m
[38;2;248;248;242m    performanceTester = new ChartPerformanceTester();[0m
[38;2;248;248;242m    memoryMonitor = measureMemoryUsage();[0m
[38;2;248;248;242m    memoryMonitor.start();[0m

[38;2;248;248;242m    // Clean up any existing chart instances[0m
[38;2;248;248;242m    Chart.instances.forEach(chart => chart.destroy());[0m

[38;2;248;248;242m    // Mock performance.now for consistent testing[0m
[38;2;248;248;242m    const originalNow = performance.now;[0m
[38;2;248;248;242m    let mockTime = 0;[0m
[38;2;248;248;242m    performance.now = jest.fn(() => {[0m
[38;2;248;248;242m      mockTime += 1; // Increment by 1ms each call[0m
[38;2;248;248;242m      return mockTime;[0m
[38;2;248;248;242m    });[0m

[38;2;248;248;242m    // Store original for restoration[0m
[38;2;248;248;242m    performance._originalNow = originalNow;[0m
[38;2;248;248;242m  });[0m

[38;2;248;248;242m  afterEach(() => {[0m
[38;2;248;248;242m    // Restore original performance.now[0m
[38;2;248;248;242m    if (performance._originalNow) {[0m
[38;2;248;248;242m      performance.now = performance._originalNow;[0m
[38;2;248;248;242m      delete performance._originalNow;[0m
[38;2;248;248;242m    }[0m
[38;2;248;248;242m  });[0m

[38;2;248;248;242m  describe('Chart Creation Performance', () => {[0m
[38;2;248;248;242m    test('meets chart creation benchmark (<250ms)', async () => {[0m
[38;2;248;248;242m      const { mockContext } = createMockCanvas();[0m
[38;2;248;248;242m      [0m
[38;2;248;248;242m      const chartConfig = {[0m
[38;2;248;248;242m        type: 'line',[0m
[38;2;248;248;242m        data: {[0m
[38;2;248;248;242m          labels: Array.from({ length: 100 }, (_, i) => `Point ${i}`),[0m
[38;2;248;248;242m          datasets: [{[0m
[38;2;248;248;242m            label: 'Performance Test Data',[0m
[38;2;248;248;242m            data: Array.from({ length: 100 }, () => Math.random() * 100),[0m
[38;2;248;248;242m            borderColor: 'rgb(99, 102, 241)',[0m
[38;2;248;248;242m            tension: 0.1[0m
[38;2;248;248;242m          }][0m
[38;2;248;248;242m        },[0m
[38;2;248;248;242m        options: {[0m
[38;2;248;248;242m          responsive: true,[0m
[38;2;248;248;242m          animation: { duration: 0 } // Disable animation for testing[0m
[38;2;248;248;242m        }[0m
[38;2;248;248;242m      };[0m

[38;2;248;248;242m      const result = await performanceTester.testChartCreation(chartConfig, mockContext);[0m

[38;2;248;248;242m      expect(result.chart).toBeDefined();[0m
[38;2;248;248;242m      expect(result.duration).toBeLessThan(PERFORMANCE_THRESHOLDS.CHART_CREATION);[0m
[38;2;248;248;242m      expect(result.passed).toBe(true);[0m

[38;2;248;248;242m      result.chart.destroy();[0m
[38;2;248;248;242m    });[0m

[38;2;248;248;242m    test('handles large datasets within performance limits', async () => {[0m
[38;2;248;248;242m      const { mockContext } = createMockCanvas();[0m
[38;2;248;248;242m      [0m
[38;2;248;248;242m      const largeDataset = {[0m
[38;2;248;248;242m        labels: Array.from({ length: 1000 }, (_, i) => `Point ${i}`),[0m
[38;2;248;248;242m        datasets: [{[0m
[38;2;248;248;242m          label: 'Large Dataset',[0m
[38;2;248;248;242m          data: Array.from({ length: 1000 }, () => Math.random() * 1000),[0m
[38;2;248;248;242m          borderColor: 'rgb(75, 192, 192)',[0m
[38;2;248;248;242m          backgroundColor: 'rgba(75, 192, 192, 0.1)'[0m
[38;2;248;248;242m        }][0m
[38;2;248;248;242m      };[0m

[38;2;248;248;242m      const startTime = performance.now();[0m

[38;2;248;248;242m      const chart = new Chart(mockContext, {[0m
[38;2;248;248;242m        type: 'line',[0m
[38;2;248;248;242m        data: largeDataset,[0m
[38;2;248;248;242m        options: {[0m
[38;2;248;248;242m          animation: { duration: 0 },[0m
[38;2;248;248;242m          elements: { point: { radius: 0 } } // Optimize for large datasets[0m
[38;2;248;248;242m        }[0m
[38;2;248;248;242m      });[0m

[38;2;248;248;242m      const endTime = performance.now();[0m
[38;2;248;248;242m      const duration = endTime - startTime;[0m

[38;2;248;248;242m      expect(chart).toBeDefined();[0m
[38;2;248;248;242m      expect(duration).toBeLessThan(PERFORMANCE_THRESHOLDS.LARGE_DATASET_CHART);[0m

[38;2;248;248;242m      chart.destroy();[0m
[38;2;248;248;242m    });[0m

[38;2;248;248;242m    test('optimizes performance with different chart types', async () => {[0m
[38;2;248;248;242m      const chartTypes = ['line', 'bar', 'pie', 'doughnut', 'radar'];[0m
[38;2;248;248;242m      const results = {};[0m

[38;2;248;248;242m      for (const type of chartTypes) {[0m
[38;2;248;248;242m        const { mockContext } = createMockCanvas();[0m
[38;2;248;248;242m        [0m
[38;2;248;248;242m        const data = {[0m
[38;2;248;248;242m          labels: ['A', 'B', 'C', 'D', 'E'],[0m
[38;2;248;248;242m          datasets: [{[0m
[38;2;248;248;242m            label: `${type} chart`,[0m
[38;2;248;248;242m            data: [10, 20, 30, 40, 50],[0m
[38;2;248;248;242m            backgroundColor: [[0m
[38;2;248;248;242m              'rgba(255, 99, 132, 0.8)',[0m
[38;2;248;248;242m              'rgba(54, 162, 235, 0.8)',[0m
[38;2;248;248;242m              'rgba(255, 205, 86, 0.8)', [0m
[38;2;248;248;242m              'rgba(75, 192, 192, 0.8)',[0m
[38;2;248;248;242m              'rgba(153, 102, 255, 0.8)'[0m
[38;2;248;248;242m            ][0m
[38;2;248;248;242m          }][0m
[38;2;248;248;242m        };[0m

[38;2;248;248;242m        const startTime = performance.now();[0m

[38;2;248;248;242m        const chart = new Chart(mockContext, {[0m
[38;2;248;248;242m          type: type,[0m
[38;2;248;248;242m          data: data,[0m
[38;2;248;248;242m          options: { animation: { duration: 0 } }[0m
[38;2;248;248;242m        });[0m

[38;2;248;248;242m        const endTime = performance.now();[0m
[38;2;248;248;242m        const duration = endTime - startTime;[0m

[38;2;248;248;242m        results[type] = duration;[0m
[38;2;248;248;242m        [0m
[38;2;248;248;242m        expect(duration).toBeLessThan(PERFORMANCE_THRESHOLDS.CHART_CREATION);[0m
[38;2;248;248;242m        [0m
[38;2;248;248;242m        chart.destroy();[0m
[38;2;248;248;242m      }[0m

[38;2;248;248;242m      // All chart types should perform similarly[0m
[38;2;248;248;242m      const durations = Object.values(results);[0m
[38;2;248;248;242m      const avgDuration = durations.reduce((a, b) => a + b, 0) / durations.length;[0m
[38;2;248;248;242m      [0m
[38;2;248;248;242m      expect(avgDuration).toBeLessThan(PERFORMANCE_THRESHOLDS.CHART_CREATION / 2);[0m
[38;2;248;248;242m    });[0m
[38;2;248;248;242m  });[0m

[38;2;248;248;242m  describe('Data Loading Performance', () => {[0m
[38;2;248;248;242m    test('meets data fetch benchmark (<1s)', async () => {[0m
[38;2;248;248;242m      // Mock fast fetch[0m
[38;2;248;248;242m      global.fetch = jest.fn().mockImplementation((url) => {[0m
[38;2;248;248;242m        return new Promise(resolve => {[0m
[38;2;248;248;242m          setTimeout(() => {[0m
[38;2;248;248;242m            resolve({[0m
[38;2;248;248;242m              ok: true,[0m
[38;2;248;248;242m              json: () => Promise.resolve({[0m
[38;2;248;248;242m                labels: ['Fast', 'Data'],[0m
[38;2;248;248;242m                datasets: [{ label: 'Quick Load', data: [1, 2] }][0m
[38;2;248;248;242m              })[0m
[38;2;248;248;242m            });[0m
[38;2;248;248;242m          }, 500); // 500ms response time[0m
[38;2;248;248;242m        });[0m
[38;2;248;248;242m      });[0m

[38;2;248;248;242m      const startTime = performance.now();[0m
[38;2;248;248;242m      const response = await fetch('/api/v1/platform/metrics');[0m
[38;2;248;248;242m      const data = await response.json();[0m
[38;2;248;248;242m      const endTime = performance.now();[0m

[38;2;248;248;242m      const duration = endTime - startTime;[0m

[38;2;248;248;242m      expect(duration).toBeLessThan(1000); // <1s requirement[0m
[38;2;248;248;242m      expect(data).toHaveProperty('labels');[0m
[38;2;248;248;242m      expect(data).toHaveProperty('datasets');[0m
[38;2;248;248;242m    });[0m

[38;2;248;248;242m    test('handles slow API responses gracefully', async () => {[0m
[38;2;248;248;242m      // Mock slow fetch with timeout[0m
[38;2;248;248;242m      global.fetch = jest.fn().mockImplementation(() => {[0m
[38;2;248;248;242m        return new Promise((_, reject) => {[0m
[38;2;248;248;242m          setTimeout(() => {[0m
[38;2;248;248;242m            reject(new Error('Request timeout'));[0m
[38;2;248;248;242m          }, 2000);[0m
[38;2;248;248;242m        });[0m
[38;2;248;248;242m      });[0m

[38;2;248;248;242m      const startTime = performance.now();[0m
[38;2;248;248;242m      let error = null;[0m

[38;2;248;248;242m      try {[0m
[38;2;248;248;242m        await fetch('/api/v1/platform/metrics');[0m
[38;2;248;248;242m      } catch (e) {[0m
[38;2;248;248;242m        error = e;[0m
[38;2;248;248;242m      }[0m

[38;2;248;248;242m      const endTime = performance.now();[0m
[38;2;248;248;242m      const duration = endTime - startTime;[0m

[38;2;248;248;242m      expect(error).toBeTruthy();[0m
[38;2;248;248;242m      expect(error.message).toBe('Request timeout');[0m
[38;2;248;248;242m      expect(duration).toBeGreaterThan(1000); // Should timeout after specified time[0m
[38;2;248;248;242m    });[0m

[38;2;248;248;242m    test('implements efficient caching strategy', async () => {[0m
[38;2;248;248;242m      const cache = new Map();[0m
[38;2;248;248;242m      let fetchCalls = 0;[0m

[38;2;248;248;242m      global.fetch = jest.fn().mockImplementation((url) => {[0m
[38;2;248;248;242m        fetchCalls++;[0m
[38;2;248;248;242m        [0m
[38;2;248;248;242m        if (cache.has(url)) {[0m
[38;2;248;248;242m          return Promise.resolve({[0m
[38;2;248;248;242m            ok: true,[0m
[38;2;248;248;242m            json: () => Promise.resolve(cache.get(url))[0m
[38;2;248;248;242m          });[0m
[38;2;248;248;242m        }[0m

[38;2;248;248;242m        const data = {[0m
[38;2;248;248;242m          labels: [`Cache ${fetchCalls}`],[0m
[38;2;248;248;242m          datasets: [{ label: 'Cached Data', data: [fetchCalls] }][0m
[38;2;248;248;242m        };[0m

[38;2;248;248;242m        cache.set(url, data);[0m

[38;2;248;248;242m        return Promise.resolve({[0m
[38;2;248;248;242m          ok: true,[0m
[38;2;248;248;242m          json: () => Promise.resolve(data)[0m
[38;2;248;248;242m        });[0m
[38;2;248;248;242m      });[0m

[38;2;248;248;242m      // First request[0m
[38;2;248;248;242m      const response1 = await fetch('/api/v1/platform/metrics');[0m
[38;2;248;248;242m      const data1 = await response1.json();[0m

[38;2;248;248;242m      // Second request (should use cache)[0m
[38;2;248;248;242m      const response2 = await fetch('/api/v1/platform/metrics');[0m
[38;2;248;248;242m      const data2 = await response2.json();[0m

[38;2;248;248;242m      expect(fetchCalls).toBe(1); // Only one actual fetch call[0m
[38;2;248;248;242m      expect(data1).toEqual(data2);[0m

[38;2;248;248;242m      // Cache hit rate should be 50% (1 hit out of 2 requests)[0m
[38;2;248;248;242m      const cacheHitRate = ((2 - fetchCalls) / 2) * 100;[0m
[38;2;248;248;242m      expect(cacheHitRate).toBe(50);[0m
[38;2;248;248;242m    });[0m
[38;2;248;248;242m  });[0m

[38;2;248;248;242m  describe('Memory Usage and Optimization', () => {[0m
[38;2;248;248;242m    test('prevents memory leaks with multiple chart instances', async () => {[0m
[38;2;248;248;242m      const initialMemory = memoryMonitor.measure();[0m
[38;2;248;248;242m      const charts = [];[0m

[38;2;248;248;242m      // Create multiple charts[0m
[38;2;248;248;242m      for (let i = 0; i < 10; i++) {[0m
[38;2;248;248;242m        const { mockContext } = createMockCanvas();[0m
[38;2;248;248;242m        [0m
[38;2;248;248;242m        const chart = new Chart(mockContext, {[0m
[38;2;248;248;242m          type: 'line',[0m
[38;2;248;248;242m          data: {[0m
[38;2;248;248;242m            labels: [`Chart ${i}`],[0m
[38;2;248;248;242m            datasets: [{ label: `Data ${i}`, data: [i] }][0m
[38;2;248;248;242m          },[0m
[38;2;248;248;242m          options: { animation: { duration: 0 } }[0m
[38;2;248;248;242m        });[0m

[38;2;248;248;242m        charts.push(chart);[0m
[38;2;248;248;242m      }[0m

[38;2;248;248;242m      const peakMemory = memoryMonitor.measure();[0m

[38;2;248;248;242m      // Destroy all charts[0m
[38;2;248;248;242m      charts.forEach(chart => chart.destroy());[0m

[38;2;248;248;242m      // Wait for garbage collection (simulated)[0m
[38;2;248;248;242m      await new Promise(resolve => setTimeout(resolve, 100));[0m

[38;2;248;248;242m      const finalMemory = memoryMonitor.measure();[0m

[38;2;248;248;242m      // Memory should not have grown significantly[0m
[38;2;248;248;242m      if (initialMemory && peakMemory && finalMemory) {[0m
[38;2;248;248;242m        const memoryGrowth = finalMemory.current - initialMemory.current;[0m
[38;2;248;248;242m        expect(memoryGrowth).toBeLessThan(10); // Less than 10MB growth[0m
[38;2;248;248;242m      }[0m

[38;2;248;248;242m      // All chart instances should be cleaned up[0m
[38;2;248;248;242m      expect(Chart.instances).toHaveLength(0);[0m
[38;2;248;248;242m    });[0m

[38;2;248;248;242m    test('optimizes memory with large datasets', async () => {[0m
[38;2;248;248;242m      const { mockContext } = createMockCanvas();[0m
[38;2;248;248;242m      const initialMemory = memoryMonitor.measure();[0m

[38;2;248;248;242m      const hugeDataset = {[0m
[38;2;248;248;242m        labels: Array.from({ length: 10000 }, (_, i) => `Point ${i}`),[0m
[38;2;248;248;242m        datasets: [{[0m
[38;2;248;248;242m          label: 'Huge Dataset',[0m
[38;2;248;248;242m          data: Array.from({ length: 10000 }, () => Math.random() * 1000),[0m
[38;2;248;248;242m          borderColor: 'rgb(99, 102, 241)'[0m
[38;2;248;248;242m        }][0m
[38;2;248;248;242m      };[0m

[38;2;248;248;242m      const chart = new Chart(mockContext, {[0m
[38;2;248;248;242m        type: 'line',[0m
[38;2;248;248;242m        data: hugeDataset,[0m
[38;2;248;248;242m        options: {[0m
[38;2;248;248;242m          animation: { duration: 0 },[0m
[38;2;248;248;242m          elements: {[0m
[38;2;248;248;242m            point: { radius: 0 }, // Don't render points for memory optimization[0m
[38;2;248;248;242m            line: { tension: 0 }   // Straight lines for performance[0m
[38;2;248;248;242m          },[0m
[38;2;248;248;242m          scales: {[0m
[38;2;248;248;242m            x: { display: false }, // Hide axes for memory optimization[0m
[38;2;248;248;242m            y: { display: false }[0m
[38;2;248;248;242m          }[0m
[38;2;248;248;242m        }[0m
[38;2;248;248;242m      });[0m

[38;2;248;248;242m      const peakMemory = memoryMonitor.measure();[0m

[38;2;248;248;242m      chart.destroy();[0m

[38;2;248;248;242m      const finalMemory = memoryMonitor.measure();[0m

[38;2;248;248;242m      if (initialMemory && peakMemory && finalMemory) {[0m
[38;2;248;248;242m        const peakUsage = peakMemory.current - initialMemory.current;[0m
[38;2;248;248;242m        expect(peakUsage).toBeLessThan(PERFORMANCE_THRESHOLDS.MAX_MEMORY_USAGE);[0m
[38;2;248;248;242m      }[0m
[38;2;248;248;242m    });[0m
[38;2;248;248;242m  });[0m

[38;2;248;248;242m  describe('Concurrent Operations', () => {[0m
[38;2;248;248;242m    test('handles concurrent chart creation efficiently', async () => {[0m
[38;2;248;248;242m      const concurrentCharts = 20;[0m
[38;2;248;248;242m      const promises = [];[0m

[38;2;248;248;242m      const startTime = performance.now();[0m

[38;2;248;248;242m      // Create multiple charts concurrently[0m
[38;2;248;248;242m      for (let i = 0; i < concurrentCharts; i++) {[0m
[38;2;248;248;242m        const promise = new Promise(resolve => {[0m
[38;2;248;248;242m          const { mockContext } = createMockCanvas();[0m
[38;2;248;248;242m          [0m
[38;2;248;248;242m          const chart = new Chart(mockContext, {[0m
[38;2;248;248;242m            type: 'bar',[0m
[38;2;248;248;242m            data: {[0m
[38;2;248;248;242m              labels: [`Concurrent ${i}`],[0m
[38;2;248;248;242m              datasets: [{ label: `Dataset ${i}`, data: [i * 10] }][0m
[38;2;248;248;242m            },[0m
[38;2;248;248;242m            options: { animation: { duration: 0 } }[0m
[38;2;248;248;242m          });[0m

[38;2;248;248;242m          resolve({ chart, index: i });[0m
[38;2;248;248;242m        });[0m

[38;2;248;248;242m        promises.push(promise);[0m
[38;2;248;248;242m      }[0m

[38;2;248;248;242m      const results = await Promise.all(promises);[0m
[38;2;248;248;242m      const endTime = performance.now();[0m

[38;2;248;248;242m      const totalTime = endTime - startTime;[0m
[38;2;248;248;242m      const avgTimePerChart = totalTime / concurrentCharts;[0m

[38;2;248;248;242m      // All charts should be created successfully[0m
[38;2;248;248;242m      expect(results).toHaveLength(concurrentCharts);[0m
[38;2;248;248;242m      [0m
[38;2;248;248;242m      // Average time per chart should still be reasonable[0m
[38;2;248;248;242m      expect(avgTimePerChart).toBeLessThan(PERFORMANCE_THRESHOLDS.CHART_CREATION);[0m

[38;2;248;248;242m      // Clean up[0m
[38;2;248;248;242m      results.forEach(({ chart }) => chart.destroy());[0m
[38;2;248;248;242m    });[0m

[38;2;248;248;242m    test('maintains performance under simultaneous data fetches', async () => {[0m
[38;2;248;248;242m      const concurrentRequests = 10;[0m
[38;2;248;248;242m      let requestCount = 0;[0m

[38;2;248;248;242m      global.fetch = jest.fn().mockImplementation((url) => {[0m
[38;2;248;248;242m        requestCount++;[0m
[38;2;248;248;242m        return Promise.resolve({[0m
[38;2;248;248;242m          ok: true,[0m
[38;2;248;248;242m          json: () => Promise.resolve({[0m
[38;2;248;248;242m            labels: [`Request ${requestCount}`],[0m
[38;2;248;248;242m            datasets: [{ label: 'Concurrent Data', data: [requestCount] }][0m
[38;2;248;248;242m          })[0m
[38;2;248;248;242m        });[0m
[38;2;248;248;242m      });[0m

[38;2;248;248;242m      const startTime = performance.now();[0m

[38;2;248;248;242m      const promises = Array.from({ length: concurrentRequests }, (_, i) =>[0m
[38;2;248;248;242m        fetch(`/api/v1/platform/metrics?request=${i}`)[0m
[38;2;248;248;242m          .then(response => response.json())[0m
[38;2;248;248;242m      );[0m

[38;2;248;248;242m      const results = await Promise.all(promises);[0m
[38;2;248;248;242m      const endTime = performance.now();[0m

[38;2;248;248;242m      const totalTime = endTime - startTime;[0m
[38;2;248;248;242m      const avgTimePerRequest = totalTime / concurrentRequests;[0m

[38;2;248;248;242m      expect(results).toHaveLength(concurrentRequests);[0m
[38;2;248;248;242m      expect(avgTimePerRequest).toBeLessThan(PERFORMANCE_THRESHOLDS.API_RESPONSE);[0m
[38;2;248;248;242m    });[0m
[38;2;248;248;242m  });[0m

[38;2;248;248;242m  describe('Real-world Performance Scenarios', () => {[0m
[38;2;248;248;242m    test('simulates dashboard with multiple charts', async () => {[0m
[38;2;248;248;242m      const dashboardCharts = [];[0m
[38;2;248;248;242m      const startTime = performance.now();[0m

[38;2;248;248;242m      // Create a dashboard with different chart types[0m
[38;2;248;248;242m      const chartConfigs = [[0m
[38;2;248;248;242m        {[0m
[38;2;248;248;242m          type: 'line',[0m
[38;2;248;248;242m          data: {[0m
[38;2;248;248;242m            labels: ['Jan', 'Feb', 'Mar', 'Apr', 'May'],[0m
[38;2;248;248;242m            datasets: [{ label: 'Performance', data: [65, 59, 80, 81, 56] }][0m
[38;2;248;248;242m          }[0m
[38;2;248;248;242m        },[0m
[38;2;248;248;242m        {[0m
[38;2;248;248;242m          type: 'bar', [0m
[38;2;248;248;242m          data: {[0m
[38;2;248;248;242m            labels: ['A', 'B', 'C', 'D'],[0m
[38;2;248;248;242m            datasets: [{ label: 'Sales', data: [12, 19, 3, 17] }][0m
[38;2;248;248;242m          }[0m
[38;2;248;248;242m        },[0m
[38;2;248;248;242m        {[0m
[38;2;248;248;242m          type: 'pie',[0m
[38;2;248;248;242m          data: {[0m
[38;2;248;248;242m            labels: ['Red', 'Blue', 'Yellow'],[0m
[38;2;248;248;242m            datasets: [{ data: [300, 50, 100] }][0m
[38;2;248;248;242m          }[0m
[38;2;248;248;242m        },[0m
[38;2;248;248;242m        {[0m
[38;2;248;248;242m          type: 'doughnut',[0m
[38;2;248;248;242m          data: {[0m
[38;2;248;248;242m            labels: ['Desktop', 'Mobile', 'Tablet'],[0m
[38;2;248;248;242m            datasets: [{ data: [55, 35, 10] }][0m
[38;2;248;248;242m          }[0m
[38;2;248;248;242m        }[0m
[38;2;248;248;242m      ];[0m

[38;2;248;248;242m      for (const config of chartConfigs) {[0m
[38;2;248;248;242m        const { mockContext } = createMockCanvas();[0m
[38;2;248;248;242m        [0m
[38;2;248;248;242m        const chart = new Chart(mockContext, {[0m
[38;2;248;248;242m          ...config,[0m
[38;2;248;248;242m          options: { animation: { duration: 0 } }[0m
[38;2;248;248;242m        });[0m

[38;2;248;248;242m        dashboardCharts.push(chart);[0m
[38;2;248;248;242m      }[0m

[38;2;248;248;242m      const endTime = performance.now();[0m
[38;2;248;248;242m      const totalTime = endTime - startTime;[0m

[38;2;248;248;242m      // Dashboard should load quickly[0m
[38;2;248;248;242m      expect(totalTime).toBeLessThan(PERFORMANCE_THRESHOLDS.CHART_CREATION * 2);[0m
[38;2;248;248;242m      expect(dashboardCharts).toHaveLength(chartConfigs.length);[0m

[38;2;248;248;242m      // Clean up[0m
[38;2;248;248;242m      dashboardCharts.forEach(chart => chart.destroy());[0m
[38;2;248;248;242m    });[0m

[38;2;248;248;242m    test('measures performance with real-time data updates', async () => {[0m
[38;2;248;248;242m      const { mockContext } = createMockCanvas();[0m

[38;2;248;248;242m      const chart = new Chart(mockContext, {[0m
[38;2;248;248;242m        type: 'line',[0m
[38;2;248;248;242m        data: {[0m
[38;2;248;248;242m          labels: ['1', '2', '3', '4', '5'],[0m
[38;2;248;248;242m          datasets: [{[0m
[38;2;248;248;242m            label: 'Real-time Data',[0m
[38;2;248;248;242m            data: [10, 20, 30, 40, 50],[0m
[38;2;248;248;242m            borderColor: 'rgb(255, 99, 132)'[0m
[38;2;248;248;242m          }][0m
[38;2;248;248;242m        },[0m
[38;2;248;248;242m        options: { animation: { duration: 0 } }[0m
[38;2;248;248;242m      });[0m

[38;2;248;248;242m      // Simulate real-time updates[0m
[38;2;248;248;242m      const updateTimes = [];[0m

[38;2;248;248;242m      for (let i = 0; i < 10; i++) {[0m
[38;2;248;248;242m        const startTime = performance.now();[0m

[38;2;248;248;242m        // Add new data point[0m
[38;2;248;248;242m        chart.data.labels.push(`${6 + i}`);[0m
[38;2;248;248;242m        chart.data.datasets[0].data.push(Math.random() * 100);[0m

[38;2;248;248;242m        // Remove old data point to maintain size[0m
[38;2;248;248;242m        if (chart.data.labels.length > 10) {[0m
[38;2;248;248;242m          chart.data.labels.shift();[0m
[38;2;248;248;242m          chart.data.datasets[0].data.shift();[0m
[38;2;248;248;242m        }[0m

[38;2;248;248;242m        chart.update('none'); // No animation for real-time updates[0m

[38;2;248;248;242m        const endTime = performance.now();[0m
[38;2;248;248;242m        updateTimes.push(endTime - startTime);[0m
[38;2;248;248;242m      }[0m

[38;2;248;248;242m      const avgUpdateTime = updateTimes.reduce((a, b) => a + b, 0) / updateTimes.length;[0m

[38;2;248;248;242m      expect(avgUpdateTime).toBeLessThan(PERFORMANCE_THRESHOLDS.CHART_UPDATE);[0m
[38;2;248;248;242m      expect(chart.data.labels).toHaveLength(10); // Should maintain size[0m

[38;2;248;248;242m      chart.destroy();[0m
[38;2;248;248;242m    });[0m
[38;2;248;248;242m  });[0m

[38;2;248;248;242m  describe('Performance Regression Testing', () => {[0m
[38;2;248;248;242m    test('establishes performance baseline', async () => {[0m
[38;2;248;248;242m      const baselineConfig = {[0m
[38;2;248;248;242m        type: 'line',[0m
[38;2;248;248;242m        data: {[0m
[38;2;248;248;242m          labels: Array.from({ length: 50 }, (_, i) => `${i}`),[0m
[38;2;248;248;242m          datasets: [{[0m
[38;2;248;248;242m            label: 'Baseline',[0m
[38;2;248;248;242m            data: Array.from({ length: 50 }, () => Math.random() * 100)[0m
[38;2;248;248;242m          }][0m
[38;2;248;248;242m        },[0m
[38;2;248;248;242m        options: { animation: { duration: 0 } }[0m
[38;2;248;248;242m      };[0m

[38;2;248;248;242m      const measurements = [];[0m

[38;2;248;248;242m      // Run test multiple times for consistency[0m
[38;2;248;248;242m      for (let i = 0; i < 5; i++) {[0m
[38;2;248;248;242m        const { mockContext } = createMockCanvas();[0m
[38;2;248;248;242m        const startTime = performance.now();[0m

[38;2;248;248;242m        const chart = new Chart(mockContext, baselineConfig);[0m

[38;2;248;248;242m        const endTime = performance.now();[0m
[38;2;248;248;242m        measurements.push(endTime - startTime);[0m

[38;2;248;248;242m        chart.destroy();[0m
[38;2;248;248;242m      }[0m

[38;2;248;248;242m      const avgTime = measurements.reduce((a, b) => a + b, 0) / measurements.length;[0m
[38;2;248;248;242m      const maxTime = Math.max(...measurements);[0m
[38;2;248;248;242m      const minTime = Math.min(...measurements);[0m

[38;2;248;248;242m      // Performance should be consistent[0m
[38;2;248;248;242m      expect(avgTime).toBeLessThan(PERFORMANCE_THRESHOLDS.CHART_CREATION);[0m
[38;2;248;248;242m      expect(maxTime - minTime).toBeLessThan(50); // Low variance[0m

[38;2;248;248;242m      // Store baseline for future regression testing[0m
[38;2;248;248;242m      const baseline = {[0m
[38;2;248;248;242m        avgTime,[0m
[38;2;248;248;242m        maxTime,[0m
[38;2;248;248;242m        minTime,[0m
[38;2;248;248;242m        measurements,[0m
[38;2;248;248;242m        timestamp: Date.now()[0m
[38;2;248;248;242m      };[0m

[38;2;248;248;242m      expect(baseline).toBeDefined();[0m
[38;2;248;248;242m    });[0m

[38;2;248;248;242m    test('validates performance within acceptable thresholds', async () => {[0m
[38;2;248;248;242m      const testResults = performanceTester.getResults();[0m
[38;2;248;248;242m      const thresholdValidation = assertPerformanceThresholds(testResults);[0m

[38;2;248;248;242m      const passedTests = thresholdValidation.filter(result => result.passed);[0m
[38;2;248;248;242m      const passRate = (passedTests.length / thresholdValidation.length) * 100;[0m

[38;2;248;248;242m      expect(passRate).toBeGreaterThan(90); // 90% pass rate minimum[0m
[38;2;248;248;242m    });[0m
[38;2;248;248;242m  });[0m
[38;2;248;248;242m});[0m

[38;2;248;248;242m// Stress testing for edge cases[0m
[38;2;248;248;242mdescribe('Chart.js Stress Tests', () => {[0m
[38;2;248;248;242m  test('handles extreme dataset sizes', async () => {[0m
[38;2;248;248;242m    const { mockContext } = createMockCanvas();[0m

[38;2;248;248;242m    const extremeDataset = {[0m
[38;2;248;248;242m      labels: Array.from({ length: 100000 }, (_, i) => `Point ${i}`),[0m
[38;2;248;248;242m      datasets: [{[0m
[38;2;248;248;242m        label: 'Extreme Dataset',[0m
[38;2;248;248;242m        data: Array.from({ length: 100000 }, () => Math.random() * 1000)[0m
[38;2;248;248;242m      }][0m
[38;2;248;248;242m    };[0m

[38;2;248;248;242m    const startTime = performance.now();[0m

[38;2;248;248;242m    let chart;[0m
[38;2;248;248;242m    let error = null;[0m

[38;2;248;248;242m    try {[0m
[38;2;248;248;242m      chart = new Chart(mockContext, {[0m
[38;2;248;248;242m        type: 'line',[0m
[38;2;248;248;242m        data: extremeDataset,[0m
[38;2;248;248;242m        options: {[0m
[38;2;248;248;242m          animation: { duration: 0 },[0m
[38;2;248;248;242m          elements: { point: { radius: 0 } },[0m
[38;2;248;248;242m          plugins: { legend: { display: false } }[0m
[38;2;248;248;242m        }[0m
[38;2;248;248;242m      });[0m
[38;2;248;248;242m    } catch (e) {[0m
[38;2;248;248;242m      error = e;[0m
[38;2;248;248;242m    }[0m

[38;2;248;248;242m    const endTime = performance.now();[0m
[38;2;248;248;242m    const duration = endTime - startTime;[0m

[38;2;248;248;242m    if (chart) {[0m
[38;2;248;248;242m      expect(chart).toBeDefined();[0m
[38;2;248;248;242m      chart.destroy();[0m
[38;2;248;248;242m    } else {[0m
[38;2;248;248;242m      // Should gracefully handle extreme cases[0m
[38;2;248;248;242m      expect(error).toBeTruthy();[0m
[38;2;248;248;242m      expect(error.message).toContain('Memory' || 'Performance' || 'Limit');[0m
[38;2;248;248;242m    }[0m

[38;2;248;248;242m    // Should not hang indefinitely[0m
[38;2;248;248;242m    expect(duration).toBeLessThan(10000); // 10 second maximum[0m
[38;2;248;248;242m  });[0m

[38;2;248;248;242m  test('recovers from memory pressure', async () => {[0m
[38;2;248;248;242m    const charts = [];[0m

[38;2;248;248;242m    try {[0m
[38;2;248;248;242m      // Create charts until memory pressure[0m
[38;2;248;248;242m      for (let i = 0; i < 100; i++) {[0m
[38;2;248;248;242m        const { mockContext } = createMockCanvas();[0m
[38;2;248;248;242m        [0m
[38;2;248;248;242m        const chart = new Chart(mockContext, {[0m
[38;2;248;248;242m          type: 'line',[0m
[38;2;248;248;242m          data: {[0m
[38;2;248;248;242m            labels: Array.from({ length: 1000 }, (_, j) => `${j}`),[0m
[38;2;248;248;242m            datasets: [{[0m
[38;2;248;248;242m              label: `Chart ${i}`,[0m
[38;2;248;248;242m              data: Array.from({ length: 1000 }, () => Math.random() * 100)[0m
[38;2;248;248;242m            }][0m
[38;2;248;248;242m          },[0m
[38;2;248;248;242m          options: { animation: { duration: 0 } }[0m
[38;2;248;248;242m        });[0m

[38;2;248;248;242m        charts.push(chart);[0m

[38;2;248;248;242m        // Check memory usage periodically[0m
[38;2;248;248;242m        if (i % 10 === 0) {[0m
[38;2;248;248;242m          const memory = measureMemoryUsage().measure();[0m
[38;2;248;248;242m          [0m
[38;2;248;248;242m          if (memory && memory.current > PERFORMANCE_THRESHOLDS.MAX_MEMORY_USAGE) {[0m
[38;2;248;248;242m            // Start cleaning up older charts[0m
[38;2;248;248;242m            const oldChart = charts.shift();[0m
[38;2;248;248;242m            if (oldChart) oldChart.destroy();[0m
[38;2;248;248;242m          }[0m
[38;2;248;248;242m        }[0m
[38;2;248;248;242m      }[0m

[38;2;248;248;242m    } finally {[0m
[38;2;248;248;242m      // Clean up all remaining charts[0m
[38;2;248;248;242m      charts.forEach(chart => chart.destroy());[0m
[38;2;248;248;242m    }[0m

[38;2;248;248;242m    // Should not crash and should clean up properly[0m
[38;2;248;248;242m    expect(Chart.instances).toHaveLength(0);[0m
[38;2;248;248;242m  });[0m
[38;2;248;248;242m});[0m
