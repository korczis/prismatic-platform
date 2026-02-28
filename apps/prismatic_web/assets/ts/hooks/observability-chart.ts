import { LiveViewHook } from '../types';
import Chart from 'chart.js/auto';

export interface ObservabilityChartHook extends LiveViewHook {
  chart: Chart | null;
  chartType: string;
  metricType: string;
  createChart(): void;
  updateChart(data: any): void;
  getChartConfig(): any;
  getInitialData(): any;
  getScalesConfig(): any;
  getMetricLabel(): string;
  getMetricColor(alpha?: number): string;
  updateTimeSeriesChart(metricData: any): void;
  updateErrorBreakdownChart(errorData: any): void;
  formatTooltipValue(value: number): string;
}

export const ObservabilityChartHook: ObservabilityChartHook = {
  chart: null,
  chartType: '',
  metricType: '',
  el: null as unknown as HTMLElement,
  pushEvent: null as any,
  pushEventTo: null as any,
  handleEvent: null as any,
  upload: null as any,
  uploadTo: null as any,

  mounted() {
    this.chartType = this.el.dataset.chartType || 'line';
    this.metricType = this.el.dataset.metricType || '';
    
    this.createChart();
    
    // Handle real-time updates from LiveView
    this.handleEvent('update_observability_charts', (data: any) => {
      this.updateChart(data);
    });
  },

  updated() {
    // Chart updates are handled via events, not DOM updates
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
      this.chart = null;
    }
  },

  createChart() {
    const ctx = (this.el as HTMLCanvasElement).getContext('2d');
    if (!ctx) return;

    const config = this.getChartConfig();
    this.chart = new Chart(ctx, config);
  },

  getChartConfig() {
    const isDark = document.documentElement.classList.contains('dark');
    
    return {
      type: this.chartType,
      data: this.getInitialData(),
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          legend: {
            display: this.chartType === 'doughnut',
            position: 'bottom' as const,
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
            borderWidth: 1,
            callbacks: {
              label: (context: any) => {
                const value = context.parsed.y || context.parsed;
                return `${context.dataset.label}: ${this.formatTooltipValue(value)}`;
              }
            }
          }
        },
        scales: this.getScalesConfig()
      }
    };
  },

  getInitialData() {
    switch (this.chartType) {
      case 'line':
        return {
          labels: [],
          datasets: [{
            label: this.getMetricLabel(),
            data: [],
            borderColor: this.getMetricColor(),
            backgroundColor: this.getMetricColor(0.1),
            borderWidth: 2,
            fill: true,
            tension: 0.4
          }]
        };
      
      case 'bar':
        return {
          labels: [],
          datasets: [{
            label: this.getMetricLabel(),
            data: [],
            backgroundColor: this.getMetricColor(0.8),
            borderColor: this.getMetricColor(),
            borderWidth: 1
          }]
        };
      
      case 'doughnut':
        return {
          labels: ['Success', 'Client Errors', 'Server Errors'],
          datasets: [{
            data: [100, 0, 0],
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

  getScalesConfig() {
    if (this.chartType === 'doughnut') {
      return {};
    }

    const isDark = document.documentElement.classList.contains('dark');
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

  getMetricLabel() {
    switch (this.metricType) {
      case 'latency': return 'Response Time (ms)';
      case 'throughput': return 'Requests/sec';
      case 'errors': return 'Error Rate (%)';
      default: return 'Metric';
    }
  },

  getMetricColor(alpha: number = 1) {
    const colors: Record<string, string> = {
      latency: `rgba(59, 130, 246, ${alpha})`,    // blue
      throughput: `rgba(16, 185, 129, ${alpha})`, // green
      errors: `rgba(239, 68, 68, ${alpha})`,      // red
      circuit_breakers: `rgba(147, 51, 234, ${alpha})` // purple
    };
    
    return colors[this.metricType] || `rgba(107, 114, 128, ${alpha})`;
  },

  updateChart(data: any) {
    if (!this.chart) return;

    switch (this.metricType) {
      case 'latency':
        this.updateTimeSeriesChart(data.latency);
        break;
      
      case 'throughput':
        this.updateTimeSeriesChart(data.throughput);
        break;
      
      case 'errors':
        if (this.chartType === 'doughnut') {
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

  updateTimeSeriesChart(metricData: any) {
    if (!metricData.history || metricData.history.length === 0) return;

    const labels = metricData.history.map((point: any) => 
      new Date(point.timestamp).toLocaleTimeString([], { 
        hour: '2-digit', 
        minute: '2-digit',
        second: '2-digit'
      })
    );
    
    const values = metricData.history.map((point: any) => point.value);

    if (this.chart) {
      this.chart.data.labels = labels;
      this.chart.data.datasets[0].data = values;
      this.chart.update('none'); // No animation for real-time updates
    }
  },

  updateErrorBreakdownChart(errorData: any) {
    if (!this.chart) return;

    if (!errorData.breakdown || errorData.breakdown.length === 0) {
      this.chart.data.datasets[0].data = [100, 0, 0]; // All success if no errors
    } else {
      const breakdown = errorData.breakdown;
      const successRate = Math.max(0, 100 - errorData.rate);
      
      // Group errors by type
      const clientErrors = breakdown
        .filter((b: any) => b.type.startsWith('http_4'))
        .reduce((sum: number, b: any) => sum + b.count, 0);
      
      const serverErrors = breakdown
        .filter((b: any) => b.type.startsWith('http_5'))
        .reduce((sum: number, b: any) => sum + b.count, 0);

      this.chart.data.datasets[0].data = [
        successRate,
        clientErrors,
        serverErrors
      ];
    }
    
    this.chart.update('none');
  },

  formatTooltipValue(value: number): string {
    switch (this.metricType) {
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