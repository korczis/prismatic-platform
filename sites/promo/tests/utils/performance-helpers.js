[38;2;248;248;242m/**[0m
[38;2;248;248;242m * Performance Testing Utilities[0m
[38;2;248;248;242m *[0m
[38;2;248;248;242m * Comprehensive performance measurement and validation utilities for Chart.js testing.[0m
[38;2;248;248;242m * Supports custom metrics and performance thresholds validation.[0m
[38;2;248;248;242m *[0m
[38;2;248;248;242m * Created: 2026-03-09[0m
[38;2;248;248;242m * Version: 1.0.0[0m
[38;2;248;248;242m */[0m

[38;2;248;248;242mexport class PerformanceManager {[0m
[38;2;248;248;242m  constructor() {[0m
[38;2;248;248;242m    this.marks = new Map();[0m
[38;2;248;248;242m    this.measures = new Map();[0m
[38;2;248;248;242m    this.customMetrics = {};[0m
[38;2;248;248;242m  }[0m

[38;2;248;248;242m  start(name = 'default') {[0m
[38;2;248;248;242m    const startTime = performance.now();[0m
[38;2;248;248;242m    this.marks.set(`${name}-start`, startTime);[0m
[38;2;248;248;242m    return startTime;[0m
[38;2;248;248;242m  }[0m

[38;2;248;248;242m  end(name = 'default') {[0m
[38;2;248;248;242m    const endTime = performance.now();[0m
[38;2;248;248;242m    const startTime = this.marks.get(`${name}-start`);[0m

[38;2;248;248;242m    if (!startTime) {[0m
[38;2;248;248;242m      throw new Error(`Performance mark "${name}-start" not found`);[0m
[38;2;248;248;242m    }[0m

[38;2;248;248;242m    const duration = endTime - startTime;[0m
[38;2;248;248;242m    this.measures.set(name, {[0m
[38;2;248;248;242m      start: startTime,[0m
[38;2;248;248;242m      end: endTime,[0m
[38;2;248;248;242m      duration: duration[0m
[38;2;248;248;242m    });[0m

[38;2;248;248;242m    return duration;[0m
[38;2;248;248;242m  }[0m

[38;2;248;248;242m  getMeasure(name = 'default') {[0m
[38;2;248;248;242m    return this.measures.get(name);[0m
[38;2;248;248;242m  }[0m

[38;2;248;248;242m  getAllMeasures() {[0m
[38;2;248;248;242m    return Object.fromEntries(this.measures);[0m
[38;2;248;248;242m  }[0m

[38;2;248;248;242m  clear() {[0m
[38;2;248;248;242m    this.marks.clear();[0m
[38;2;248;248;242m    this.measures.clear();[0m
[38;2;248;248;242m    this.customMetrics = {};[0m
[38;2;248;248;242m  }[0m
[38;2;248;248;242m}[0m

[38;2;248;248;242mconst globalPerformanceManager = new PerformanceManager();[0m

[38;2;248;248;242mexport function measurePerformance(name = 'default') {[0m
[38;2;248;248;242m  const startTime = globalPerformanceManager.start(name);[0m

[38;2;248;248;242m  return {[0m
[38;2;248;248;242m    stop: () => {[0m
[38;2;248;248;242m      const duration = globalPerformanceManager.end(name);[0m
[38;2;248;248;242m      return {[0m
[38;2;248;248;242m        startTime,[0m
[38;2;248;248;242m        endTime: performance.now(),[0m
[38;2;248;248;242m        duration[0m
[38;2;248;248;242m      };[0m
[38;2;248;248;242m    }[0m
[38;2;248;248;242m  };[0m
[38;2;248;248;242m}[0m

[38;2;248;248;242mexport const PERFORMANCE_THRESHOLDS = {[0m
[38;2;248;248;242m  CHART_CREATION: 250,[0m
[38;2;248;248;242m  API_RESPONSE: 100,[0m
[38;2;248;248;242m  LARGE_DATASET_CHART: 500,[0m
[38;2;248;248;242m  MIN_FPS: 30,[0m
[38;2;248;248;242m  MAX_MEMORY_USAGE: 50,[0m
[38;2;248;248;242m  WEBSOCKET_CONNECTION: 1000,[0m
[38;2;248;248;242m  SSE_CONNECTION: 1000,[0m
[38;2;248;248;242m  CHART_UPDATE: 50,[0m
[38;2;248;248;242m  DOM_UPDATE: 16,[0m
[38;2;248;248;242m  DATA_PROCESSING: 100[0m
[38;2;248;248;242m};[0m

[38;2;248;248;242mexport function assertPerformanceThresholds(measurements, customThresholds = {}) {[0m
[38;2;248;248;242m  const thresholds = { ...PERFORMANCE_THRESHOLDS, ...customThresholds };[0m
[38;2;248;248;242m  const results = [];[0m

[38;2;248;248;242m  for (const [name, measurement] of Object.entries(measurements)) {[0m
[38;2;248;248;242m    const threshold = thresholds[name.toUpperCase()];[0m

[38;2;248;248;242m    if (threshold !== undefined) {[0m
[38;2;248;248;242m      const duration = typeof measurement === 'object' ? measurement.duration : measurement;[0m
[38;2;248;248;242m      const passed = duration <= threshold;[0m

[38;2;248;248;242m      results.push({[0m
[38;2;248;248;242m        name,[0m
[38;2;248;248;242m        duration,[0m
[38;2;248;248;242m        threshold,[0m
[38;2;248;248;242m        passed,[0m
[38;2;248;248;242m        message: `${name}: ${duration.toFixed(2)}ms (threshold: ${threshold}ms)`[0m
[38;2;248;248;242m      });[0m
[38;2;248;248;242m    }[0m
[38;2;248;248;242m  }[0m

[38;2;248;248;242m  return results;[0m
[38;2;248;248;242m}[0m

[38;2;248;248;242mexport function measureMemoryUsage() {[0m
[38;2;248;248;242m  let baseline = 0;[0m

[38;2;248;248;242m  if (performance.memory) {[0m
[38;2;248;248;242m    baseline = performance.memory.usedJSHeapSize / 1024 / 1024;[0m
[38;2;248;248;242m  }[0m

[38;2;248;248;242m  return {[0m
[38;2;248;248;242m    start: () => {[0m
[38;2;248;248;242m      if (performance.memory) {[0m
[38;2;248;248;242m        baseline = performance.memory.usedJSHeapSize / 1024 / 1024;[0m
[38;2;248;248;242m      }[0m
[38;2;248;248;242m    },[0m

[38;2;248;248;242m    measure: () => {[0m
[38;2;248;248;242m      if (performance.memory) {[0m
[38;2;248;248;242m        const current = performance.memory.usedJSHeapSize / 1024 / 1024;[0m
[38;2;248;248;242m        return {[0m
[38;2;248;248;242m          baseline: baseline,[0m
[38;2;248;248;242m          current: current,[0m
[38;2;248;248;242m          delta: current - baseline[0m
[38;2;248;248;242m        };[0m
[38;2;248;248;242m      }[0m
[38;2;248;248;242m      return null;[0m
[38;2;248;248;242m    }[0m
[38;2;248;248;242m  };[0m
[38;2;248;248;242m}[0m

[38;2;248;248;242mexport class ChartPerformanceTester {[0m
[38;2;248;248;242m  constructor() {[0m
[38;2;248;248;242m    this.results = {};[0m
[38;2;248;248;242m  }[0m

[38;2;248;248;242m  async testChartCreation(chartConfig, canvasContext) {[0m
[38;2;248;248;242m    const startTime = performance.now();[0m
[38;2;248;248;242m    const chart = new Chart(canvasContext, chartConfig);[0m
[38;2;248;248;242m    const endTime = performance.now();[0m
[38;2;248;248;242m    const duration = endTime - startTime;[0m

[38;2;248;248;242m    this.results.chartCreation = {[0m
[38;2;248;248;242m      duration,[0m
[38;2;248;248;242m      threshold: PERFORMANCE_THRESHOLDS.CHART_CREATION,[0m
[38;2;248;248;242m      passed: duration <= PERFORMANCE_THRESHOLDS.CHART_CREATION[0m
[38;2;248;248;242m    };[0m

[38;2;248;248;242m    return { chart, ...this.results.chartCreation };[0m
[38;2;248;248;242m  }[0m

[38;2;248;248;242m  getResults() {[0m
[38;2;248;248;242m    return { ...this.results };[0m
[38;2;248;248;242m  }[0m
[38;2;248;248;242m}[0m
