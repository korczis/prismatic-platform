// Enhanced Chart Integration for Prismatic Storage Real-time Analytics
// This module provides real-time chart updates with actual storage operational data

class ChartIntegration {
  constructor() {
    this.charts = new Map();
    this.updateInterval = 2000; // 2 seconds
    this.apiBase = '/api/chart-data';
    this.isPolling = false;
    this.subscriptions = new Set();
  }

  // Initialize real-time chart updates
  startRealTimeUpdates() {
    if (this.isPolling) {
      return;
    }

    this.isPolling = true;
    this.pollRealTimeData();
  }

  stopRealTimeUpdates() {
    this.isPolling = false;
  }

  // Subscribe to specific chart updates
  subscribe(chartType, callback) {
    const subscription = { chartType, callback };
    this.subscriptions.add(subscription);
    return () => this.subscriptions.delete(subscription);
  }

  // Main polling function for real-time data
  async pollRealTimeData() {
    if (!this.isPolling) {
      return;
    }

    try {
      const response = await fetch(`${this.apiBase}/realtime`);
      const result = await response.json();

      if (result.status === 'ok') {
        this.broadcastUpdate('realtime', result.data);
        this.updateSpecificCharts(result.data);
      } else {
        console.error('Failed to fetch real-time data:', result.error);
      }
    } catch (error) {
      console.error('Error fetching real-time data:', error);
    }

    // Schedule next update
    setTimeout(() => this.pollRealTimeData(), this.updateInterval);
  }

  // Update specific chart types with real data
  updateSpecificCharts(data) {
    // Update operations charts
    this.broadcastUpdate('operations', {
      current_value: data.operations_analytics.current_ops_per_second,
      peak_value: data.operations_analytics.peak_ops_today,
      average_value: data.operations_analytics.successful_ops_per_second,
      total_today: data.operations_analytics.total_operations_today,
      success_rate: data.operations_analytics.success_rate,
      adapter_breakdown: data.operations_analytics.adapter_breakdown,
    });

    // Update latency charts
    this.broadcastUpdate('latency', {
      current_value: data.latency_analytics.average_latency,
      best_value: data.latency_analytics.best_latency_today,
      p95_latency: data.latency_analytics.p95_latency,
      p99_latency: data.latency_analytics.p99_latency,
      adapter_breakdown: data.latency_analytics.adapter_breakdown,
    });

    // Update system health charts
    this.broadcastUpdate('system_health', {
      cpu_usage: data.system_health.cpu.utilization,
      memory_usage: data.system_health.memory.utilization,
      disk_usage: data.capacity_planning.storage.current_utilization,
      health_status: data.system_health.health_status,
    });

    // Update adapter performance charts
    this.broadcastUpdate('adapter_performance', {
      adapters: data.adapter_performance.adapters,
      summary: data.adapter_performance.summary,
    });

    // Update error rate charts
    this.broadcastUpdate('error_rate', {
      current_error_rate: data.error_tracking.total_error_rate,
      critical_adapters: data.error_tracking.critical_adapters,
      error_types: data.error_tracking.error_types,
    });
  }

  // Broadcast updates to subscribed charts
  broadcastUpdate(chartType, data) {
    this.subscriptions.forEach(({ chartType: subType, callback }) => {
      if (subType === chartType || subType === 'all') {
        try {
          callback(chartType, data);
        } catch (error) {
          console.error(`Error in chart callback for ${chartType}:`, error);
        }
      }
    });
  }

  // Fetch historical data for trends
  async getHistoricalData(metric, timeRange = 'last_hour') {
    try {
      const response = await fetch(
        `${this.apiBase}/historical?metric=${metric}&range=${timeRange}`
      );
      const result = await response.json();
      return result.status === 'ok' ? result.data : [];
    } catch (error) {
      console.error('Error fetching historical data:', error);
      return [];
    }
  }

  // Fetch adapter-specific data
  async getAdapterData(adapterName) {
    try {
      const response = await fetch(`${this.apiBase}/adapter/${adapterName}`);
      const result = await response.json();
      return result.status === 'ok' ? result.data : null;
    } catch (error) {
      console.error('Error fetching adapter data:', error);
      return null;
    }
  }

  // Fetch capacity planning data
  async getCapacityData() {
    try {
      const response = await fetch(`${this.apiBase}/capacity-planning`);
      const result = await response.json();
      return result.status === 'ok' ? result.data : null;
    } catch (error) {
      console.error('Error fetching capacity data:', error);
      return null;
    }
  }

  // Get health summary for status displays
  async getHealthSummary() {
    try {
      const response = await fetch(`${this.apiBase}/health-summary`);
      const result = await response.json();
      return result.status === 'ok' ? result.data : null;
    } catch (error) {
      console.error('Error fetching health summary:', error);
      return null;
    }
  }

  // Register a chart instance for management
  registerChart(id, chart, type) {
    this.charts.set(id, { chart, type, lastUpdate: Date.now() });
  }

  // Unregister a chart
  unregisterChart(id) {
    const chartInfo = this.charts.get(id);
    if (chartInfo && chartInfo.chart) {
      chartInfo.chart.destroy();
    }
    this.charts.delete(id);
  }

  // Batch update multiple charts
  batchUpdateCharts(updates) {
    Object.entries(updates).forEach(([chartId, data]) => {
      const chartInfo = this.charts.get(chartId);
      if (chartInfo) {
        this.updateChartData(chartInfo.chart, data);
        chartInfo.lastUpdate = Date.now();
      }
    });
  }

  // Generic chart data update
  updateChartData(chart, data) {
    if (!chart || !data) {
      return;
    }

    try {
      // Handle different chart types
      if (chart.config.type === 'line') {
        this.updateLineChart(chart, data);
      } else if (chart.config.type === 'bar') {
        this.updateBarChart(chart, data);
      } else if (chart.config.type === 'doughnut' || chart.config.type === 'pie') {
        this.updateDoughnutChart(chart, data);
      }

      chart.update('none'); // No animation for real-time updates
    } catch (error) {
      console.error('Error updating chart data:', error);
    }
  }

  // Update line chart with time-series data
  updateLineChart(chart, data) {
    if (data.timeseries) {
      chart.data.datasets[0].data = data.timeseries.map((point) => ({
        x: new Date(point.timestamp),
        y: point.value,
      }));
    } else if (data.current_value !== undefined) {
      // Add new point to existing data
      const dataset = chart.data.datasets[0];
      const newPoint = {
        x: new Date(),
        y: data.current_value,
      };

      dataset.data.push(newPoint);

      // Keep only last N points
      if (dataset.data.length > 30) {
        dataset.data.shift();
      }
    }
  }

  // Update bar chart with categorical data
  updateBarChart(chart, data) {
    if (data.adapters) {
      chart.data.labels = data.adapters.map((a) => a.name);
      chart.data.datasets[0].data = data.adapters.map((a) => a.operations || a.latency || a.value);
    }
  }

  // Update doughnut/pie chart with percentage data
  updateDoughnutChart(chart, data) {
    if (data.distribution) {
      chart.data.datasets[0].data = data.distribution;
    } else if (data.usage !== undefined) {
      chart.data.datasets[0].data = [data.usage, 100 - data.usage];
    }
  }

  // Performance monitoring for charts
  getChartPerformance() {
    const performance = {};

    this.charts.forEach((info, id) => {
      performance[id] = {
        type: info.type,
        lastUpdate: info.lastUpdate,
        timeSinceUpdate: Date.now() - info.lastUpdate,
      };
    });

    return performance;
  }

  // Cleanup all charts and subscriptions
  cleanup() {
    this.stopRealTimeUpdates();
    this.charts.forEach((info, id) => {
      if (info.chart) {
        info.chart.destroy();
      }
    });
    this.charts.clear();
    this.subscriptions.clear();
  }
}

// Global chart integration instance
window.ChartIntegration = new ChartIntegration();

// Enhanced Hooks with real data integration
const EnhancedHooks = {
  // Real-time Operations Chart with API integration
  RealTimeOperationsChart: {
    mounted() {
      this.chartId = `operations-chart-${Math.random()}`;
      this.initChart();
      this.subscribeToUpdates();
    },

    initChart() {
      const canvas = document.createElement('canvas');
      canvas.width = this.el.clientWidth;
      canvas.height = this.el.clientHeight;
      this.el.innerHTML = '';
      this.el.appendChild(canvas);

      const ctx = canvas.getContext('2d');

      this.chart = new Chart(ctx, {
        type: 'line',
        data: {
          datasets: [
            {
              label: 'Operations/sec',
              data: [],
              borderColor: 'rgb(99, 102, 241)',
              backgroundColor: 'rgba(99, 102, 241, 0.1)',
              borderWidth: 2,
              fill: true,
              tension: 0.4,
            },
          ],
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          scales: {
            x: {
              type: 'time',
              time: {
                displayFormats: {
                  second: 'HH:mm:ss',
                },
              },
            },
            y: {
              beginAtZero: true,
              title: {
                display: true,
                text: 'Operations per Second',
              },
            },
          },
          plugins: {
            legend: { display: true },
            tooltip: {
              mode: 'index',
              intersect: false,
            },
          },
        },
      });

      window.ChartIntegration.registerChart(this.chartId, this.chart, 'operations');
    },

    subscribeToUpdates() {
      this.unsubscribe = window.ChartIntegration.subscribe('operations', (type, data) => {
        if (this.chart) {
          window.ChartIntegration.updateChartData(this.chart, data);
        }
      });

      // Start real-time updates if not already running
      window.ChartIntegration.startRealTimeUpdates();
    },

    destroyed() {
      if (this.unsubscribe) {
        this.unsubscribe();
      }
      window.ChartIntegration.unregisterChart(this.chartId);
    },
  },

  // System Health Multi-metric Chart
  SystemHealthChart: {
    mounted() {
      this.chartId = `system-health-${Math.random()}`;
      this.initChart();
      this.subscribeToUpdates();
    },

    initChart() {
      const canvas = document.createElement('canvas');
      canvas.width = this.el.clientWidth;
      canvas.height = this.el.clientHeight;
      this.el.innerHTML = '';
      this.el.appendChild(canvas);

      const ctx = canvas.getContext('2d');

      this.chart = new Chart(ctx, {
        type: 'line',
        data: {
          datasets: [
            {
              label: 'CPU Usage',
              data: [],
              borderColor: 'rgb(239, 68, 68)',
              backgroundColor: 'rgba(239, 68, 68, 0.1)',
              borderWidth: 2,
            },
            {
              label: 'Memory Usage',
              data: [],
              borderColor: 'rgb(245, 158, 11)',
              backgroundColor: 'rgba(245, 158, 11, 0.1)',
              borderWidth: 2,
            },
            {
              label: 'Storage Usage',
              data: [],
              borderColor: 'rgb(34, 197, 94)',
              backgroundColor: 'rgba(34, 197, 94, 0.1)',
              borderWidth: 2,
            },
          ],
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          scales: {
            x: {
              type: 'time',
              time: {
                displayFormats: {
                  second: 'HH:mm:ss',
                },
              },
            },
            y: {
              beginAtZero: true,
              max: 100,
              title: {
                display: true,
                text: 'Usage (%)',
              },
            },
          },
          plugins: {
            legend: { display: true },
            tooltip: {
              mode: 'index',
              intersect: false,
            },
          },
        },
      });

      window.ChartIntegration.registerChart(this.chartId, this.chart, 'system_health');
    },

    subscribeToUpdates() {
      this.unsubscribe = window.ChartIntegration.subscribe('system_health', (type, data) => {
        if (this.chart && data) {
          const timestamp = new Date();

          // Update CPU data
          if (data.cpu_usage !== undefined) {
            this.chart.data.datasets[0].data.push({
              x: timestamp,
              y: data.cpu_usage,
            });
          }

          // Update Memory data
          if (data.memory_usage !== undefined) {
            this.chart.data.datasets[1].data.push({
              x: timestamp,
              y: data.memory_usage,
            });
          }

          // Update Storage data
          if (data.disk_usage !== undefined) {
            this.chart.data.datasets[2].data.push({
              x: timestamp,
              y: data.disk_usage,
            });
          }

          // Keep only last 20 data points for each dataset
          this.chart.data.datasets.forEach((dataset) => {
            if (dataset.data.length > 20) {
              dataset.data.shift();
            }
          });

          this.chart.update('none');
        }
      });

      window.ChartIntegration.startRealTimeUpdates();
    },

    destroyed() {
      if (this.unsubscribe) {
        this.unsubscribe();
      }
      window.ChartIntegration.unregisterChart(this.chartId);
    },
  },

  // Adapter Performance Comparison Chart
  AdapterPerformanceChart: {
    mounted() {
      this.chartId = `adapter-performance-${Math.random()}`;
      this.initChart();
      this.subscribeToUpdates();
    },

    initChart() {
      const canvas = document.createElement('canvas');
      canvas.width = this.el.clientWidth;
      canvas.height = this.el.clientHeight;
      this.el.innerHTML = '';
      this.el.appendChild(canvas);

      const ctx = canvas.getContext('2d');

      this.chart = new Chart(ctx, {
        type: 'bar',
        data: {
          labels: [],
          datasets: [
            {
              label: 'Operations/sec',
              data: [],
              backgroundColor: [
                'rgba(59, 130, 246, 0.8)',
                'rgba(139, 69, 19, 0.8)',
                'rgba(245, 158, 11, 0.8)',
                'rgba(239, 68, 68, 0.8)',
                'rgba(16, 185, 129, 0.8)',
              ],
            },
          ],
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          plugins: {
            legend: { display: false },
            tooltip: {
              callbacks: {
                label: function (context) {
                  return `${context.dataset.label}: ${context.parsed.y} ops/sec`;
                },
              },
            },
          },
          scales: {
            y: {
              beginAtZero: true,
              title: {
                display: true,
                text: 'Operations per Second',
              },
            },
          },
        },
      });

      window.ChartIntegration.registerChart(this.chartId, this.chart, 'adapter_performance');
    },

    subscribeToUpdates() {
      this.unsubscribe = window.ChartIntegration.subscribe('adapter_performance', (type, data) => {
        if (this.chart && data.adapters) {
          this.chart.data.labels = data.adapters.map((a) => a.name);
          this.chart.data.datasets[0].data = data.adapters.map((a) => a.operations_per_second);
          this.chart.update('none');
        }
      });

      window.ChartIntegration.startRealTimeUpdates();
    },

    destroyed() {
      if (this.unsubscribe) {
        this.unsubscribe();
      }
      window.ChartIntegration.unregisterChart(this.chartId);
    },
  },

  // Enhanced Analytics Chart with Real Data
  EnhancedAnalyticsChart: {
    mounted() {
      this.chartId = `analytics-${Math.random()}`;
      this.initChart();
      this.subscribeToUpdates();
      this.loadHistoricalData();
    },

    async loadHistoricalData() {
      // Determine metric type from URL
      const isLatency = window.location.pathname.includes('latency');
      const metric = isLatency ? 'latency' : 'operations';

      const historicalData = await window.ChartIntegration.getHistoricalData(metric);

      if (historicalData.length > 0 && this.chart) {
        this.chart.data.datasets[0].data = historicalData.map((point) => ({
          x: new Date(point.timestamp),
          y: point.value,
        }));
        this.chart.update();
      }
    },

    initChart() {
      const canvas = document.createElement('canvas');
      canvas.width = this.el.clientWidth;
      canvas.height = this.el.clientHeight;
      this.el.innerHTML = '';
      this.el.appendChild(canvas);

      const ctx = canvas.getContext('2d');
      const isLatency = window.location.pathname.includes('latency');

      this.chart = new Chart(ctx, {
        type: 'line',
        data: {
          datasets: [
            {
              label: isLatency ? 'Latency (ms)' : 'Operations/sec',
              data: [],
              borderColor: isLatency ? 'rgb(34, 197, 94)' : 'rgb(79, 70, 229)',
              backgroundColor: isLatency ? 'rgba(34, 197, 94, 0.1)' : 'rgba(79, 70, 229, 0.1)',
              borderWidth: 3,
              fill: true,
              tension: 0.3,
            },
          ],
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          scales: {
            x: {
              type: 'time',
              time: {
                displayFormats: {
                  second: 'HH:mm:ss',
                },
              },
              title: {
                display: true,
                text: 'Time',
              },
            },
            y: {
              beginAtZero: true,
              title: {
                display: true,
                text: isLatency ? 'Latency (ms)' : 'Operations per Second',
              },
            },
          },
          plugins: {
            legend: { display: true },
            tooltip: {
              backgroundColor: 'rgba(0, 0, 0, 0.8)',
              titleColor: '#fff',
              bodyColor: '#fff',
            },
          },
        },
      });

      window.ChartIntegration.registerChart(this.chartId, this.chart, 'analytics');
    },

    subscribeToUpdates() {
      const updateType = window.location.pathname.includes('latency') ? 'latency' : 'operations';

      this.unsubscribe = window.ChartIntegration.subscribe(updateType, (type, data) => {
        if (this.chart && data.current_value !== undefined) {
          window.ChartIntegration.updateChartData(this.chart, data);
        }
      });

      window.ChartIntegration.startRealTimeUpdates();
    },

    destroyed() {
      if (this.unsubscribe) {
        this.unsubscribe();
      }
      window.ChartIntegration.unregisterChart(this.chartId);
    },
  },
};

// Merge enhanced hooks with existing hooks
if (typeof Hooks !== 'undefined') {
  Object.assign(Hooks, EnhancedHooks);
} else {
  window.Hooks = EnhancedHooks;
}

// Auto-cleanup on page unload
window.addEventListener('beforeunload', () => {
  window.ChartIntegration.cleanup();
});

export { ChartIntegration, EnhancedHooks };
