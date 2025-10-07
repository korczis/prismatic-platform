/**
 * Observability Charts Hook for Real-time Metrics Visualization
 * 
 * Handles Chart.js integration for the observability dashboard with:
 * - Real-time data updates
 * - Multiple chart types (line, bar, doughnut)
 * - Responsive design
 * - Dark mode support
 * - Interactive tooltips and legends
 */

import Chart from 'chart.js/auto';

export const ObservabilityChart = {
  mounted() {
    const chartType = this.el.dataset.chartType || 'line';
    const metricType = this.el.dataset.metricType;
    
    this.chart = this.createChart(chartType, metricType);
    
    // Handle real-time updates from LiveView
    this.handleEvent('update_observability_charts', (data) => {
      this.updateChart(data);
    });
  },

  updated() {
    // Chart updates are handled via events, not DOM updates
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  },

  createChart(chartType, metricType) {
    const ctx = this.el.getContext('2d');
    const isDark = document.documentElement.classList.contains('dark');
    
    const config = this.getChartConfig(chartType, metricType, isDark);
    
    return new Chart(ctx, config);
  },

  getChartConfig(chartType, metricType, isDark) {
    const baseConfig = {
      type: chartType,
      data: this.getInitialData(chartType, metricType),
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          legend: {
            display: chartType === 'doughnut',
            position: 'bottom',
            labels: {
              color: isDark ? '#e5e7eb' : '#374151',
              font: {
                size: 12
              }
            }
          },
          tooltip: {
            backgroundColor: isDark ? '#1f2937' : '#ffffff',
            titleColor: isDark ? '#f9fafb' : '#111827',
            bodyColor: isDark ? '#e5e7eb' : '#374151',
            borderColor: isDark ? '#374151' : '#e5e7eb',
            borderWidth: 1
          }
        },
        scales: this.getScalesConfig(chartType, isDark)
      }
    };

    return baseConfig;
  },

  getInitialData(chartType, metricType) {
    switch (chartType) {
      case 'line':
        return {
          labels: [],
          datasets: [{
            label: this.getMetricLabel(metricType),
            data: [],
            borderColor: this.getMetricColor(metricType),
            backgroundColor: this.getMetricColor(metricType, 0.1),
            borderWidth: 2,
            fill: true,
            tension: 0.4
          }]
        };
      
      case 'bar':
        return {
          labels: [],
          datasets: [{
            label: this.getMetricLabel(metricType),
            data: [],
            backgroundColor: this.getMetricColor(metricType, 0.8),
            borderColor: this.getMetricColor(metricType),
            borderWidth: 1
          }]
        };
      
      case 'doughnut':
        return {
          labels: ['Success', 'Client Errors', 'Server Errors'],
          datasets: [{
            data: [0, 0, 0],
            backgroundColor: [
              '#10b981', // green
              '#f59e0b', // yellow
              '#ef4444'  // red
            ],
            borderWidth: 0
          }]
        };
      
      default:
        return { labels: [], datasets: [] };
    }
  },

  getScalesConfig(chartType, isDark) {
    if (chartType === 'doughnut') {
      return {};
    }

    const textColor = isDark ? '#e5e7eb' : '#374151';
    const gridColor = isDark ? '#374151' : '#e5e7eb';

    return {
      x: {
        display: true,
        grid: {
          color: gridColor,
          borderColor: gridColor
        },
        ticks: {
          color: textColor,
          font: {
            size: 11
          }
        }
      },
      y: {
        display: true,
        beginAtZero: true,
        grid: {
          color: gridColor,
          borderColor: gridColor
        },
        ticks: {
          color: textColor,
          font: {
            size: 11
          }
        }
      }
    };
  },

  getMetricLabel(metricType) {
    switch (metricType) {
      case 'latency': return 'Response Time (ms)';
      case 'throughput': return 'Requests/sec';
      case 'errors': return 'Error Rate (%)';
      default: return 'Metric';
    }
  },

  getMetricColor(metricType, alpha = 1) {
    const colors = {
      latency: `rgba(59, 130, 246, ${alpha})`,    // blue
      throughput: `rgba(16, 185, 129, ${alpha})`, // green
      errors: `rgba(239, 68, 68, ${alpha})`,      // red
      circuit_breakers: `rgba(147, 51, 234, ${alpha})` // purple
    };
    
    return colors[metricType] || `rgba(107, 114, 128, ${alpha})`;
  },

  updateChart(data) {
    if (!this.chart) return;

    const metricType = this.el.dataset.metricType;
    const chartType = this.el.dataset.chartType;
    
    switch (metricType) {
      case 'latency':
        this.updateTimeSeriesChart(data.latency);
        break;
      
      case 'throughput':
        this.updateTimeSeriesChart(data.throughput);
        break;
      
      case 'errors':
        if (chartType === 'doughnut') {
          this.updateErrorBreakdownChart(data.errors);
        } else {
          this.updateTimeSeriesChart(data.errors);
        }
        break;
      
      case 'circuit_breakers':
        // Circuit breaker charts are updated via status display, not time series
        break;
    }
  },

  updateTimeSeriesChart(metricData) {
    if (!metricData.history || metricData.history.length === 0) return;

    const labels = metricData.history.map(point => 
      new Date(point.timestamp).toLocaleTimeString([], { 
        hour: '2-digit', 
        minute: '2-digit',
        second: '2-digit'
      })
    );
    
    const values = metricData.history.map(point => point.value);

    this.chart.data.labels = labels;
    this.chart.data.datasets[0].data = values;
    
    this.chart.update('none'); // No animation for real-time updates
  },

  updateErrorBreakdownChart(errorData) {
    if (!errorData.breakdown || errorData.breakdown.length === 0) {
      this.chart.data.datasets[0].data = [100, 0, 0]; // All success if no errors
    } else {
      const breakdown = errorData.breakdown;
      const successRate = Math.max(0, 100 - errorData.rate);
      
      // Group errors by type
      const clientErrors = breakdown
        .filter(b => b.type.startsWith('http_4'))
        .reduce((sum, b) => sum + b.count, 0);
      
      const serverErrors = breakdown
        .filter(b => b.type.startsWith('http_5'))
        .reduce((sum, b) => sum + b.count, 0);

      this.chart.data.datasets[0].data = [
        successRate,
        clientErrors,
        serverErrors
      ];
    }
    
    this.chart.update('none');
  },

  formatTooltipValue(value, metricType) {
    switch (metricType) {
      case 'latency':
        return `${value.toFixed(1)}ms`;
      case 'throughput':
        return `${value.toFixed(1)} req/s`;
      case 'errors':
        return `${value.toFixed(1)}%`;
      default:
        return value.toString();
    }
  }
};

// Export for use in app.js
window.ObservabilityChart = ObservabilityChart;