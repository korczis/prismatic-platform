+++
title = "Chart.js Real-time Patterns"
description = "Reusable fragment from .claude/fragments"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "elixir"]
source = ".claude/fragments"
source_file = ".claude/fragments/chart-real-time-patterns.md"
provider = "any"
variables = ["company_name", "customization_notes", "integration_target", "ip_address", "person_name", "time_range"]
complexity = "intermediate"
stability = "stable"
token_estimate = 9098
use_cases = ["Code snippet integration", "Reusable component", "Data visualization", "Elixir module generation"]
related_prompts = ["chart-patterns", "development-coordination-patterns", "tactical-communication-protocols", "typography-ux-patterns", "cross-pollination-matrix"]
output_type = "object"
output_properties = {"code_snippet": "string", "integration_guide": "string"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

Advanced Chart.js patterns for sophisticated real-time data visualization with Phoenix LiveView
integration, performance optimization, and memory management.

## Real-time Chart Architecture

### Professional Chart.js Hook Foundation

```javascript
// assets/js/hooks/professional_chart.js
export const ProfessionalChart = {
  mounted() {
    this.initializeChart();
    this.setupEventHandlers();
    this.startPerformanceMonitoring();
  },

  initializeChart() {
    const ctx = this.el.getContext('2d');
    const chartType = this.el.dataset.chartType || 'line';
    const config = JSON.parse(this.el.dataset.chartConfig || '{}');

    // Professional default configuration
    const defaultConfig = {
      type: chartType,
      data: {
        labels: [],
        datasets: [{
          label: config.label || 'Real-time Data',
          data: [],
          borderColor: 'rgb(59, 130, 246)',
          backgroundColor: 'rgba(59, 130, 246, 0.1)',
          tension: 0.4,
          fill: true,
          pointRadius: 2,
          pointHoverRadius: 4,
          borderWidth: 2
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        animation: {
          duration: 750,
          easing: 'easeInOutQuart'
        },
        interaction: {
          mode: 'index',
          intersect: false
        },
        scales: {
          x: {
            type: 'time',
            time: {
              unit: 'second',
              displayFormats: {
                second: 'HH:mm:ss'
              }
            },
            grid: {
              color: 'rgba(156, 163, 175, 0.1)'
            },
            ticks: {
              color: 'rgba(107, 114, 128, 0.8)',
              font: {
                size: 11
              }
            }
          },
          y: {
            beginAtZero: true,
            grid: {
              color: 'rgba(156, 163, 175, 0.1)'
            },
            ticks: {
              color: 'rgba(107, 114, 128, 0.8)',
              font: {
                size: 11
              },
              callback: function(value) {
                return this.formatValue(value);
              }.bind(this)
            }
          }
        },
        plugins: {
          legend: {
            display: true,
            position: 'top',
            labels: {
              color: 'rgba(107, 114, 128, 0.9)',
              font: {
                size: 12,
                weight: '500'
              },
              usePointStyle: true,
              pointStyle: 'circle'
            }
          },
          tooltip: {
            backgroundColor: 'rgba(17, 24, 39, 0.95)',
            titleColor: 'white',
            bodyColor: 'rgba(243, 244, 246, 0.9)',
            borderColor: 'rgba(59, 130, 246, 0.8)',
            borderWidth: 1,
            cornerRadius: 8,
            padding: 12,
            displayColors: true,
            callbacks: {
              title: (tooltipItems) => {
                return new Date(tooltipItems[0].parsed.x).toLocaleTimeString();
              },
              label: (context) => {
                return `${context.dataset.label}: ${this.formatValue(context.parsed.y)}`;
              }
            }
          }
        },
        // Real-time specific options
        elements: {
          point: {
            hoverBackgroundColor: 'rgba(59, 130, 246, 0.8)',
            hoverBorderColor: 'white',
            hoverBorderWidth: 2
          }
        }
      }
    };

    // Merge with custom configuration
    this.chartConfig = this.deepMerge(defaultConfig, config);
    this.chart = new Chart(ctx, this.chartConfig);

    // Initialize data management
    this.dataBuffer = [];
    this.maxDataPoints = config.maxDataPoints || 100;
    this.updateInterval = config.updateInterval || 1000;
    this.isStreaming = false;
    this.lastUpdateTime = Date.now();

    // Performance tracking
    this.performanceMetrics = {
      updateCount: 0,
      totalUpdateTime: 0,
      memoryUsage: 0,
      frameDrops: 0
    };
  },

  setupEventHandlers() {
    // Handle real-time data updates
    this.handleEvent('stream-data', (data) => {
      this.addDataPoint(data);
    });

    // Handle chart configuration updates
    this.handleEvent('update-chart-config', (config) => {
      this.updateConfiguration(config);
    });

    // Handle streaming control
    this.handleEvent('start-streaming', (config) => {
      this.startStreaming(config);
    });

    this.handleEvent('stop-streaming', () => {
      this.stopStreaming();
    });

    // Handle data export
    this.handleEvent('export-chart', (format) => {
      this.exportChart(format);
    });

    // Handle memory optimization
    this.handleEvent('optimize-memory', () => {
      this.optimizeMemory();
    });

    // Handle visibility changes for performance
    document.addEventListener('visibilitychange', () => {
      if (document.hidden) {
        this.pauseUpdates();
      } else {
        this.resumeUpdates();
      }
    });
  },

  addDataPoint(data) {
    const startTime = performance.now();

    if (!this.chart || !data) return;

    const timestamp = data.timestamp || Date.now();
    const value = data.value;

    // Add to data buffer for batch processing
    this.dataBuffer.push({ x: timestamp, y: value });

    // Process buffer if it's time or buffer is full
    if (this.shouldProcessBuffer()) {
      this.processBatchUpdate();
    }

    // Track performance
    const endTime = performance.now();
    this.updatePerformanceMetrics(endTime - startTime);
  },

  shouldProcessBuffer() {
    const timeSinceLastUpdate = Date.now() - this.lastUpdateTime;
    return this.dataBuffer.length >= 10 || timeSinceLastUpdate >= this.updateInterval;
  },

  processBatchUpdate() {
    if (this.dataBuffer.length === 0) return;

    const dataset = this.chart.data.datasets[0];

    // Add all buffered points
    this.dataBuffer.forEach(point => {
      dataset.data.push(point);
    });

    // Manage data window to prevent memory issues
    this.maintainDataWindow(dataset);

    // Update chart with optimized animation
    this.chart.update('none'); // No animation for real-time updates

    // Clear buffer and update timestamp
    this.dataBuffer = [];
    this.lastUpdateTime = Date.now();
  },

  maintainDataWindow(dataset) {
    const currentTime = Date.now();
    const timeWindow = this.maxDataPoints * this.updateInterval;

    // Remove old data points
    dataset.data = dataset.data.filter(point => {
      return (currentTime - point.x) <= timeWindow;
    });

    // Ensure we don't exceed max points
    if (dataset.data.length > this.maxDataPoints) {
      dataset.data = dataset.data.slice(-this.maxDataPoints);
    }
  },

  startStreaming(config = {}) {
    this.isStreaming = true;
    this.streamingConfig = {
      interval: config.interval || 1000,
      batchSize: config.batchSize || 5,
      maxPoints: config.maxPoints || this.maxDataPoints
    };

    // Notify server to start sending data
    this.pushEvent('streaming-started', this.streamingConfig);
  },

  stopStreaming() {
    this.isStreaming = false;
    this.pushEvent('streaming-stopped', {});
  },

  pauseUpdates() {
    this.updatesPaused = true;
  },

  resumeUpdates() {
    this.updatesPaused = false;

    // Process any buffered data
    if (this.dataBuffer.length > 0) {
      this.processBatchUpdate();
    }
  },

  updateConfiguration(newConfig) {
    // Deep merge new configuration
    this.chartConfig = this.deepMerge(this.chartConfig, newConfig);

    // Apply configuration changes
    Object.assign(this.chart.options, this.chartConfig.options);

    // Update chart with animation
    this.chart.update('resize');
  },

  exportChart(format) {
    let exportData;

    switch (format.type) {
      case 'png':
        exportData = {
          type: 'image',
          data: this.chart.toBase64Image('image/png', 1.0),
          filename: `chart_${Date.now()}.png`
        };
        break;

      case 'svg':
        // Note: Requires chart.js-svg plugin
        exportData = {
          type: 'svg',
          data: this.chart.toSVG(),
          filename: `chart_${Date.now()}.svg`
        };
        break;

      case 'csv':
        exportData = {
          type: 'csv',
          data: this.generateCSV(),
          filename: `chart_data_${Date.now()}.csv`
        };
        break;

      case 'json':
        exportData = {
          type: 'json',
          data: JSON.stringify(this.chart.data, null, 2),
          filename: `chart_data_${Date.now()}.json`
        };
        break;
    }

    this.pushEvent('export-ready', exportData);
  },

  generateCSV() {
    const dataset = this.chart.data.datasets[0];
    const headers = ['Timestamp', 'Value'];
    const rows = dataset.data.map(point => [
      new Date(point.x).toISOString(),
      point.y
    ]);

    return [headers, ...rows]
      .map(row => row.join(','))
      .join('\n');
  },

  optimizeMemory() {
    // Force garbage collection of old data
    const dataset = this.chart.data.datasets[0];
    const dataLength = dataset.data.length;

    if (dataLength > this.maxDataPoints * 0.8) {
      // Keep only the most recent 60% of data
      const keepCount = Math.floor(this.maxDataPoints * 0.6);
      dataset.data = dataset.data.slice(-keepCount);

      this.chart.update('none');

      console.log(`Memory optimized: reduced from ${dataLength} to ${dataset.data.length} points`);
    }

    // Update memory usage metric
    this.performanceMetrics.memoryUsage = this.estimateMemoryUsage();
  },

  estimateMemoryUsage() {
    const dataset = this.chart.data.datasets[0];
    const pointSize = 24; // Approximate bytes per data point
    return dataset.data.length * pointSize;
  },

  updatePerformanceMetrics(updateTime) {
    this.performanceMetrics.updateCount++;
    this.performanceMetrics.totalUpdateTime += updateTime;

    // Track frame drops (updates taking longer than 16ms for 60fps)
    if (updateTime > 16) {
      this.performanceMetrics.frameDrops++;
    }

    // Report performance every 100 updates
    if (this.performanceMetrics.updateCount % 100 === 0) {
      this.reportPerformance();
    }
  },

  reportPerformance() {
    const metrics = this.performanceMetrics;
    const avgUpdateTime = metrics.totalUpdateTime / metrics.updateCount;
    const frameDropRate = (metrics.frameDrops / metrics.updateCount) * 100;

    this.pushEvent('performance-metrics', {
      averageUpdateTime: avgUpdateTime.toFixed(2),
      frameDropRate: frameDropRate.toFixed(1),
      memoryUsage: metrics.memoryUsage,
      totalUpdates: metrics.updateCount
    });
  },

  startPerformanceMonitoring() {
    // Monitor performance every 30 seconds
    this.performanceInterval = setInterval(() => {
      this.optimizeMemory();
      this.reportPerformance();
    }, 30000);
  },

  formatValue(value) {
    if (typeof value === 'number') {
      if (value >= 1000000) {
        return (value / 1000000).toFixed(1) + 'M';
      } else if (value >= 1000) {
        return (value / 1000).toFixed(1) + 'K';
      }
      return value.toFixed(2);
    }
    return value;
  },

  deepMerge(target, source) {
    const output = Object.assign({}, target);
    if (this.isObject(target) && this.isObject(source)) {
      Object.keys(source).forEach(key => {
        if (this.isObject(source[key])) {
          if (!(key in target))
            Object.assign(output, { [key]: source[key] });
          else
            output[key] = this.deepMerge(target[key], source[key]);
        } else {
          Object.assign(output, { [key]: source[key] });
        }
      });
    }
    return output;
  },

  isObject(item) {
    return item && typeof item === "object" && !Array.isArray(item);
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }

    if (this.performanceInterval) {
      clearInterval(this.performanceInterval);
    }

    // Clean up event listeners
    document.removeEventListener('visibilitychange', this.visibilityHandler);
  }
};
```

## Multi-Series Real-time Charts

### Advanced Multi-Dataset Chart Hook

```javascript
// assets/js/hooks/multi_series_chart.js
export const MultiSeriesChart = {
  mounted() {
    this.initializeChart();
    this.setupDataManagement();
    this.setupEventHandlers();
  },

  initializeChart() {
    const ctx = this.el.getContext('2d');
    const config = JSON.parse(this.el.dataset.chartConfig || '{}');

    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: [],
        datasets: [
          {
            label: 'CPU Usage',
            data: [],
            borderColor: 'rgb(239, 68, 68)',
            backgroundColor: 'rgba(239, 68, 68, 0.1)',
            tension: 0.4,
            fill: true
          },
          {
            label: 'Memory Usage',
            data: [],
            borderColor: 'rgb(34, 197, 94)',
            backgroundColor: 'rgba(34, 197, 94, 0.1)',
            tension: 0.4,
            fill: true
          },
          {
            label: 'Network I/O',
            data: [],
            borderColor: 'rgb(168, 85, 247)',
            backgroundColor: 'rgba(168, 85, 247, 0.1)',
            tension: 0.4,
            fill: true
          }
        ]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        animation: {
          duration: 0 // Disable animation for real-time
        },
        scales: {
          x: {
            type: 'time',
            time: {
              unit: 'second',
              displayFormats: {
                second: 'HH:mm:ss'
              }
            }
          },
          y: {
            beginAtZero: true,
            max: 100,
            ticks: {
              callback: function(value) {
                return value + '%';
              }
            }
          }
        },
        plugins: {
          legend: {
            display: true,
            position: 'top'
          },
          tooltip: {
            mode: 'index',
            intersect: false,
            callbacks: {
              label: function(context) {
                return `${context.dataset.label}: ${context.parsed.y.toFixed(1)}%`;
              }
            }
          }
        },
        interaction: {
          mode: 'index',
          intersect: false
        }
      }
    });

    // Initialize data buffers for each dataset
    this.dataBuffers = [[], [], []];
    this.maxPoints = config.maxPoints || 60;
  },

  setupDataManagement() {
    this.batchUpdateInterval = setInterval(() => {
      this.processBatchUpdates();
    }, 1000); // Update every second
  },

  setupEventHandlers() {
    this.handleEvent('multi-metric-update', (data) => {
      this.addMultiMetricData(data);
    });

    this.handleEvent('update-dataset-visibility', (config) => {
      this.toggleDatasetVisibility(config);
    });

    this.handleEvent('update-time-range', (range) => {
      this.updateTimeRange(range);
    });
  },

  addMultiMetricData(data) {
    const timestamp = data.timestamp || Date.now();

    // Add data to respective buffers
    if (data.cpu !== undefined) {
      this.dataBuffers[0].push({ x: timestamp, y: data.cpu });
    }

    if (data.memory !== undefined) {
      this.dataBuffers[1].push({ x: timestamp, y: data.memory });
    }

    if (data.network !== undefined) {
      this.dataBuffers[2].push({ x: timestamp, y: data.network });
    }
  },

  processBatchUpdates() {
    let hasUpdates = false;

    this.dataBuffers.forEach((buffer, index) => {
      if (buffer.length > 0) {
        const dataset = this.chart.data.datasets[index];

        // Add all buffered points
        buffer.forEach(point => {
          dataset.data.push(point);
        });

        // Maintain data window
        this.maintainDataWindow(dataset);

        // Clear buffer
        this.dataBuffers[index] = [];
        hasUpdates = true;
      }
    });

    if (hasUpdates) {
      this.chart.update('none');
    }
  },

  maintainDataWindow(dataset) {
    if (dataset.data.length > this.maxPoints) {
      dataset.data = dataset.data.slice(-this.maxPoints);
    }
  },

  toggleDatasetVisibility(config) {
    const dataset = this.chart.data.datasets[config.datasetIndex];
    const meta = this.chart.getDatasetMeta(config.datasetIndex);

    meta.hidden = config.hidden;
    this.chart.update();
  },

  updateTimeRange(range) {
    this.maxPoints = this.calculateMaxPointsForRange(range);

    // Trim existing data to new range
    this.chart.data.datasets.forEach(dataset => {
      this.maintainDataWindow(dataset);
    });

    this.chart.update();
  },

  calculateMaxPointsForRange(range) {
    const ranges = {
      '1m': 60,
      '5m': 300,
      '15m': 900,
      '1h': 3600,
      '6h': 21600,
      '24h': 86400
    };

    return ranges[range] || 60;
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }

    if (this.batchUpdateInterval) {
      clearInterval(this.batchUpdateInterval);
    }
  }
};
```

## Specialized Chart Types

### Real-time Doughnut Chart for System Resources

```javascript
// assets/js/hooks/realtime_doughnut.js
export const RealtimeDoughnut = {
  mounted() {
    this.initializeChart();
    this.setupEventHandlers();
  },

  initializeChart() {
    const ctx = this.el.getContext('2d');

    this.chart = new Chart(ctx, {
      type: 'doughnut',
      data: {
        labels: ['Used', 'Available'],
        datasets: [{
          data: [0, 100],
          backgroundColor: [
            'rgba(59, 130, 246, 0.8)',
            'rgba(229, 231, 235, 0.8)'
          ],
          borderColor: [
            'rgba(59, 130, 246, 1)',
            'rgba(156, 163, 175, 1)'
          ],
          borderWidth: 2,
          cutout: '70%'
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        animation: {
          animateRotate: true,
          animateScale: false,
          duration: 750
        },
        plugins: {
          legend: {
            display: false
          },
          tooltip: {
            callbacks: {
              label: function(context) {
                const label = context.label || '';
                const value = context.parsed;
                return `${label}: ${value.toFixed(1)}%`;
              }
            }
          }
        }
      },
      plugins: [{
        id: 'centerText',
        beforeDraw: (chart) => {
          this.drawCenterText(chart);
        }
      }]
    });
  },

  setupEventHandlers() {
    this.handleEvent('update-resource-usage', (data) => {
      this.updateResourceUsage(data);
    });

    this.handleEvent('update-resource-config', (config) => {
      this.updateConfiguration(config);
    });
  },

  updateResourceUsage(data) {
    if (!this.chart || data.percentage === undefined) return;

    const percentage = Math.min(Math.max(data.percentage, 0), 100);
    const available = 100 - percentage;

    this.chart.data.datasets[0].data = [percentage, available];

    // Update colors based on usage level
    this.updateColorsBasedOnUsage(percentage);

    // Store current values for center text
    this.currentUsage = {
      percentage: percentage,
      value: data.value,
      unit: data.unit || '%',
      label: data.label || 'Usage'
    };

    this.chart.update('active');
  },

  updateColorsBasedOnUsage(percentage) {
    let usedColor, availableColor;

    if (percentage < 50) {
      // Green for low usage
      usedColor = 'rgba(34, 197, 94, 0.8)';
    } else if (percentage < 80) {
      // Yellow for medium usage
      usedColor = 'rgba(251, 191, 36, 0.8)';
    } else {
      // Red for high usage
      usedColor = 'rgba(239, 68, 68, 0.8)';
    }

    availableColor = 'rgba(229, 231, 235, 0.8)';

    this.chart.data.datasets[0].backgroundColor = [usedColor, availableColor];
  },

  drawCenterText(chart) {
    if (!this.currentUsage) return;

    const ctx = chart.ctx;
    const centerX = chart.chartArea.left + (chart.chartArea.right - chart.chartArea.left) / 2;
    const centerY = chart.chartArea.top + (chart.chartArea.bottom - chart.chartArea.top) / 2;

    ctx.save();
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';

    // Draw percentage
    ctx.font = 'bold 24px Inter, sans-serif';
    ctx.fillStyle = '#1f2937';
    ctx.fillText(`${this.currentUsage.percentage.toFixed(1)}%`, centerX, centerY - 8);

    // Draw label
    ctx.font = '12px Inter, sans-serif';
    ctx.fillStyle = '#6b7280';
    ctx.fillText(this.currentUsage.label, centerX, centerY + 12);

    ctx.restore();
  },

  updateConfiguration(config) {
    if (config.colors) {
      this.chart.data.datasets[0].backgroundColor = config.colors;
    }

    if (config.cutout !== undefined) {
      this.chart.options.cutout = config.cutout;
    }

    this.chart.update();
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  }
};
```

## Bar Chart for Adapter Performance

### Real-time Bar Chart Hook

```javascript
// assets/js/hooks/realtime_bar_chart.js
export const RealtimeBarChart = {
  mounted() {
    this.initializeChart();
    this.setupEventHandlers();
  },

  initializeChart() {
    const ctx = this.el.getContext('2d');

    this.chart = new Chart(ctx, {
      type: 'bar',
      data: {
        labels: [],
        datasets: [{
          label: 'Operations/sec',
          data: [],
          backgroundColor: 'rgba(59, 130, 246, 0.7)',
          borderColor: 'rgba(59, 130, 246, 1)',
          borderWidth: 1,
          borderRadius: 4,
          borderSkipped: false
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        animation: {
          duration: 500,
          easing: 'easeInOutCubic'
        },
        scales: {
          x: {
            grid: {
              display: false
            }
          },
          y: {
            beginAtZero: true,
            ticks: {
              callback: function(value) {
                return value.toLocaleString();
              }
            }
          }
        },
        plugins: {
          legend: {
            display: false
          },
          tooltip: {
            callbacks: {
              title: function(tooltipItems) {
                return `Adapter: ${tooltipItems[0].label}`;
              },
              label: function(context) {
                return `Operations/sec: ${context.parsed.y.toLocaleString()}`;
              }
            }
          }
        }
      }
    });
  },

  setupEventHandlers() {
    this.handleEvent('update-adapter-performance', (data) => {
      this.updateAdapterPerformance(data);
    });

    this.handleEvent('add-adapter', (adapter) => {
      this.addAdapter(adapter);
    });

    this.handleEvent('remove-adapter', (adapterId) => {
      this.removeAdapter(adapterId);
    });
  },

  updateAdapterPerformance(data) {
    if (!this.chart || !data.adapters) return;

    const labels = data.adapters.map(adapter => adapter.name);
    const values = data.adapters.map(adapter => adapter.operations_per_second);
    const colors = this.generateColors(values);

    this.chart.data.labels = labels;
    this.chart.data.datasets[0].data = values;
    this.chart.data.datasets[0].backgroundColor = colors.background;
    this.chart.data.datasets[0].borderColor = colors.border;

    this.chart.update('active');
  },

  generateColors(values) {
    const maxValue = Math.max(...values);

    return {
      background: values.map(value => {
        const intensity = value / maxValue;
        const alpha = 0.3 + (intensity * 0.4); // 0.3 to 0.7 alpha
        return `rgba(59, 130, 246, ${alpha})`;
      }),
      border: values.map(value => {
        const intensity = value / maxValue;
        const alpha = 0.5 + (intensity * 0.5); // 0.5 to 1.0 alpha
        return `rgba(59, 130, 246, ${alpha})`;
      })
    };
  },

  addAdapter(adapter) {
    this.chart.data.labels.push(adapter.name);
    this.chart.data.datasets[0].data.push(0);

    // Update colors
    const colors = this.generateColors(this.chart.data.datasets[0].data);
    this.chart.data.datasets[0].backgroundColor = colors.background;
    this.chart.data.datasets[0].borderColor = colors.border;

    this.chart.update();
  },

  removeAdapter(adapterId) {
    const index = this.chart.data.labels.findIndex(label =>
      label.toLowerCase().includes(adapterId.toLowerCase())
    );

    if (index !== -1) {
      this.chart.data.labels.splice(index, 1);
      this.chart.data.datasets[0].data.splice(index, 1);

      // Update colors
      const colors = this.generateColors(this.chart.data.datasets[0].data);
      this.chart.data.datasets[0].backgroundColor = colors.background;
      this.chart.data.datasets[0].borderColor = colors.border;

      this.chart.update();
    }
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  }
};
```

## Chart Manager for Complex Dashboards

### Dashboard Chart Coordinator

```javascript
// assets/js/chart_manager.js
export class ChartManager {
  constructor() {
    this.charts = new Map();
    this.globalConfig = {
      theme: 'light',
      updateInterval: 1000,
      maxDataPoints: 100,
      animationDuration: 750
    };
    this.isPerformanceMode = false;
  }

  registerChart(id, chart, type = 'line') {
    this.charts.set(id, {
      chart: chart,
      type: type,
      lastUpdate: Date.now(),
      dataPoints: 0,
      performanceMetrics: {
        updateTime: [],
        memoryUsage: 0
      }
    });
  }

  updateAllCharts(data) {
    const updatePromises = [];

    for (const [id, chartInfo] of this.charts) {
      if (data[id]) {
        updatePromises.push(this.updateChart(id, data[id]));
      }
    }

    return Promise.all(updatePromises);
  }

  async updateChart(id, data) {
    const chartInfo = this.charts.get(id);
    if (!chartInfo) return;

    const startTime = performance.now();

    try {
      // Apply performance optimizations if needed
      if (this.isPerformanceMode) {
        this.applyPerformanceOptimizations(chartInfo.chart);
      }

      // Update chart based on type
      switch (chartInfo.type) {
        case 'line':
          this.updateLineChart(chartInfo.chart, data);
          break;
        case 'bar':
          this.updateBarChart(chartInfo.chart, data);
          break;
        case 'doughnut':
          this.updateDoughnutChart(chartInfo.chart, data);
          break;
        default:
          console.warn(`Unknown chart type: ${chartInfo.type}`);
      }

      chartInfo.lastUpdate = Date.now();
      chartInfo.dataPoints++;

    } catch (error) {
      console.error(`Error updating chart ${id}:`, error);
    } finally {
      const endTime = performance.now();
      this.trackPerformance(id, endTime - startTime);
    }
  }

  updateLineChart(chart, data) {
    const dataset = chart.data.datasets[0];

    if (Array.isArray(data)) {
      // Batch update
      data.forEach(point => {
        dataset.data.push({
          x: point.timestamp || Date.now(),
          y: point.value
        });
      });
    } else {
      // Single point update
      dataset.data.push({
        x: data.timestamp || Date.now(),
        y: data.value
      });
    }

    // Maintain data window
    if (dataset.data.length > this.globalConfig.maxDataPoints) {
      dataset.data = dataset.data.slice(-this.globalConfig.maxDataPoints);
    }

    chart.update('none');
  }

  updateBarChart(chart, data) {
    if (data.labels && data.values) {
      chart.data.labels = data.labels;
      chart.data.datasets[0].data = data.values;
      chart.update('active');
    }
  }

  updateDoughnutChart(chart, data) {
    if (data.values) {
      chart.data.datasets[0].data = data.values;
      chart.update('active');
    }
  }

  applyPerformanceOptimizations(chart) {
    // Disable animations for performance
    chart.options.animation.duration = 0;

    // Reduce point radius for line charts
    if (chart.config.type === 'line') {
      chart.data.datasets.forEach(dataset => {
        dataset.pointRadius = 1;
        dataset.pointHoverRadius = 2;
      });
    }
  }

  enablePerformanceMode() {
    this.isPerformanceMode = true;

    // Apply optimizations to all existing charts
    for (const [id, chartInfo] of this.charts) {
      this.applyPerformanceOptimizations(chartInfo.chart);
      chartInfo.chart.update('none');
    }
  }

  disablePerformanceMode() {
    this.isPerformanceMode = false;

    // Restore normal settings
    for (const [id, chartInfo] of this.charts) {
      chartInfo.chart.options.animation.duration = this.globalConfig.animationDuration;

      if (chartInfo.chart.config.type === 'line') {
        chartInfo.chart.data.datasets.forEach(dataset => {
          dataset.pointRadius = 2;
          dataset.pointHoverRadius = 4;
        });
      }

      chartInfo.chart.update('resize');
    }
  }

  trackPerformance(id, updateTime) {
    const chartInfo = this.charts.get(id);
    if (!chartInfo) return;

    chartInfo.performanceMetrics.updateTime.push(updateTime);

    // Keep only last 100 measurements
    if (chartInfo.performanceMetrics.updateTime.length > 100) {
      chartInfo.performanceMetrics.updateTime =
        chartInfo.performanceMetrics.updateTime.slice(-100);
    }

    // Auto-enable performance mode if updates are slow
    const avgUpdateTime = this.getAverageUpdateTime(id);
    if (avgUpdateTime > 16 && !this.isPerformanceMode) {
      console.warn(`Chart ${id} is slow (${avgUpdateTime.toFixed(2)}ms), enabling performance mode`);
      this.enablePerformanceMode();
    }
  }

  getAverageUpdateTime(id) {
    const chartInfo = this.charts.get(id);
    if (!chartInfo || chartInfo.performanceMetrics.updateTime.length === 0) {
      return 0;
    }

    const times = chartInfo.performanceMetrics.updateTime;
    return times.reduce((sum, time) => sum + time, 0) / times.length;
  }

  getPerformanceReport() {
    const report = {
      totalCharts: this.charts.size,
      performanceMode: this.isPerformanceMode,
      charts: {}
    };

    for (const [id, chartInfo] of this.charts) {
      report.charts[id] = {
        type: chartInfo.type,
        dataPoints: chartInfo.dataPoints,
        averageUpdateTime: this.getAverageUpdateTime(id),
        lastUpdate: chartInfo.lastUpdate
      };
    }

    return report;
  }

  updateGlobalConfig(config) {
    this.globalConfig = { ...this.globalConfig, ...config };

    // Apply config changes to all charts
    for (const [id, chartInfo] of this.charts) {
      if (config.animationDuration !== undefined) {
        chartInfo.chart.options.animation.duration = config.animationDuration;
      }

      chartInfo.chart.update('resize');
    }
  }

  destroyChart(id) {
    const chartInfo = this.charts.get(id);
    if (chartInfo) {
      chartInfo.chart.destroy();
      this.charts.delete(id);
    }
  }

  destroyAll() {
    for (const [id, chartInfo] of this.charts) {
      chartInfo.chart.destroy();
    }
    this.charts.clear();
  }
}

// Global chart manager instance
window.ChartManager = new ChartManager();
```

## Phoenix LiveView Integration

### Server-side Chart Data Management

```elixir
# Chart data coordination in LiveView
defmodule MyAppWeb.ChartDataLive do
  use MyAppWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to real-time data streams
      Phoenix.PubSub.subscribe(MyApp.PubSub, "chart_data")

      # Start chart data generation
      schedule_chart_updates()
    end

    {:ok,
     socket
     |> assign(:charts_initialized, false)
     |> assign(:performance_mode, false)
     |> assign(:chart_configs, %{})
     |> assign(:streaming_active, false)}
  end

  @impl true
  def handle_info(:update_charts, socket) do
    # Generate real-time data for all charts
    chart_updates = %{
      "cpu-chart" => generate_cpu_data(),
      "memory-chart" => generate_memory_data(),
      "ops-chart" => generate_operations_data(),
      "adapter-performance" => generate_adapter_performance_data()
    }

    # Push updates to client
    push_event(socket, "batch-chart-updates", chart_updates)

    # Schedule next update
    schedule_chart_updates()

    {:noreply, socket}
  end

  @impl true
  def handle_event("chart-initialized", %{"chart_id" => chart_id}, socket) do
    # Track chart initialization
    chart_configs = Map.put(socket.assigns.chart_configs, chart_id, %{
      initialized: true,
      created_at: DateTime.utc_now()
    })

    {:noreply, assign(socket, :chart_configs, chart_configs)}
  end

  @impl true
  def handle_event("performance-report", performance_data, socket) do
    # Log performance metrics
    Logger.info("Chart performance report: #{inspect(performance_data)}")

    # Auto-adjust update frequency based on performance
    socket = maybe_adjust_update_frequency(socket, performance_data)

    {:noreply, socket}
  end

  @impl true
  def handle_event("enable-performance-mode", _params, socket) do
    push_event(socket, "enable-performance-mode", %{})
    {:noreply, assign(socket, :performance_mode, true)}
  end

  @impl true
  def handle_event("streaming-started", config, socket) do
    Logger.info("Chart streaming started with config: #{inspect(config)}")
    {:noreply, assign(socket, :streaming_active, true)}
  end

  @impl true
  def handle_event("streaming-stopped", _params, socket) do
    Logger.info("Chart streaming stopped")
    {:noreply, assign(socket, :streaming_active, false)}
  end

  defp schedule_chart_updates do
    update_interval = if Application.get_env(:my_app, :performance_mode, false) do
      2000  # Slower updates in performance mode
    else
      1000  # Normal update rate
    end

    Process.send_after(self(), :update_charts, update_interval)
  end

  defp maybe_adjust_update_frequency(socket, performance_data) do
    # If average update time is high, suggest performance mode
    avg_update_time = performance_data["averageUpdateTime"] || 0

    if avg_update_time > 20 and not socket.assigns.performance_mode do
      push_event(socket, "suggest-performance-mode", %{
        reason: "High update times detected",
        avg_time: avg_update_time
      })
    end

    socket
  end

  # Data generation functions
  defp generate_cpu_data do
    %{
      timestamp: System.system_time(:millisecond),
      value: :rand.uniform() * 100
    }
  end

  defp generate_memory_data do
    %{
      timestamp: System.system_time(:millisecond),
      value: 30 + :rand.uniform() * 40
    }
  end

  defp generate_operations_data do
    %{
      timestamp: System.system_time(:millisecond),
      value: 1000 + :rand.uniform() * 5000
    }
  end

  defp generate_adapter_performance_data do
    %{
      adapters: [
        %{name: "ETS", operations_per_second: 8000 + :rand.uniform(2000)},
        %{name: "PostgreSQL", operations_per_second: 1500 + :rand.uniform(500)},
        %{name: "Redis", operations_per_second: 5000 + :rand.uniform(1000)}
      ]
    }
  end
end
```

This comprehensive Chart.js real-time patterns fragment provides:

1. **Professional Chart.js hooks** with performance monitoring and memory management
1. **Multi-series real-time charts** with intelligent data buffering
1. **Specialized chart types** for different metrics (doughnut for resources, bars for performance)
1. **Dashboard chart coordination** with global performance management
1. **Phoenix LiveView integration** with server-side data coordination
1. **Memory optimization** and automatic performance mode switching
1. **Comprehensive error handling** and performance tracking

These patterns demonstrate enterprise-grade Chart.js implementations suitable for sophisticated
real-time dashboards with optimal performance and scalability.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
