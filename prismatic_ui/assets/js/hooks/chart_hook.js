/**
 * Chart Hook for Phoenix LiveView integration with Chart.js
 *
 * This hook manages Chart.js instances for PrismaticUI chart components,
 * providing real-time updates, responsive behavior, and proper cleanup.
 *
 * Features:
 * - Real-time data streaming from LiveView
 * - Responsive chart resizing
 * - Smooth animations and transitions
 * - Memory leak prevention with proper cleanup
 * - Error handling and fallback states
 *
 * Events handled:
 * - update_chart: Update chart data and labels
 * - refresh_chart: Force chart refresh
 * - export_chart: Export chart as image
 * - toggle_realtime: Toggle real-time updates
 */

import Chart from 'chart.js/auto';

const ChartHook = {
  mounted() {
    this.chart = null;
    this.realtimeEnabled = false;
    this.updateQueue = [];
    this.isUpdating = false;

    try {
      this.initChart();
      this.setupEventHandlers();
      this.setupResizeObserver();
    } catch (error) {
      console.error('Failed to initialize chart:', error);
      this.showErrorState();
    }
  },

  updated() {
    if (!this.chart) {
      this.initChart();
      return;
    }

    try {
      const newConfig = this.getChartConfig();
      if (this.configChanged(newConfig)) {
        this.updateChartConfig(newConfig);
      }
    } catch (error) {
      console.error('Failed to update chart:', error);
    }
  },

  destroyed() {
    this.cleanup();
  },

  // Initialize Chart.js instance
  initChart() {
    const canvas = this.el.querySelector('canvas');
    if (!canvas) {
      throw new Error('Canvas element not found');
    }

    const ctx = canvas.getContext('2d');
    const config = this.getChartConfig();

    // Add default options for better UX
    const enhancedConfig = this.enhanceConfig(config);

    this.chart = new Chart(ctx, enhancedConfig);
    this.originalConfig = JSON.parse(JSON.stringify(enhancedConfig));
  },

  // Get chart configuration from data attribute
  getChartConfig() {
    try {
      const configStr = this.el.dataset.chartConfig;
      return JSON.parse(configStr);
    } catch (error) {
      throw new Error('Invalid chart configuration: ' + error.message);
    }
  },

  // Enhance chart config with PrismaticUI defaults
  enhanceConfig(config) {
    return {
      ...config,
      options: {
        ...config.options,
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          ...config.options?.plugins,
          legend: {
            ...config.options?.plugins?.legend,
            labels: {
              ...config.options?.plugins?.legend?.labels,
              color: '#D1D5DB',
              font: {
                size: 12,
                ...config.options?.plugins?.legend?.labels?.font
              }
            }
          },
          tooltip: {
            backgroundColor: 'rgba(17, 24, 39, 0.95)',
            titleColor: '#F9FAFB',
            bodyColor: '#F9FAFB',
            borderColor: '#4F46E5',
            borderWidth: 1,
            cornerRadius: 8,
            padding: 12,
            ...config.options?.plugins?.tooltip
          }
        },
        scales: this.enhanceScales(config.options?.scales || {}),
        animation: {
          duration: 800,
          easing: 'easeInOutQuart',
          ...config.options?.animation
        }
      }
    };
  },

  // Enhance scales for dark theme
  enhanceScales(scales) {
    const enhancedScales = {};

    for (const [axis, scaleConfig] of Object.entries(scales)) {
      enhancedScales[axis] = {
        ...scaleConfig,
        grid: {
          color: 'rgba(255, 255, 255, 0.1)',
          ...scaleConfig.grid
        },
        ticks: {
          color: '#9CA3AF',
          font: { size: 11 },
          ...scaleConfig.ticks
        }
      };
    }

    return enhancedScales;
  },

  // Setup Phoenix LiveView event handlers
  setupEventHandlers() {
    // Real-time data updates
    this.handleEvent("update_chart", ({data, labels, datasets}) => {
      this.queueUpdate(() => this.updateChart(data, labels, datasets));
    });

    // Manual refresh
    this.handleEvent("refresh_chart", () => {
      this.refreshChart();
    });

    // Export functionality
    this.handleEvent("export_chart", ({format = 'png'}) => {
      this.exportChart(format);
    });

    // Toggle real-time updates
    this.handleEvent("toggle_realtime", ({enabled}) => {
      this.realtimeEnabled = enabled;
      this.updateRealtimeIndicator();
    });

    // Dataset visibility toggle
    this.handleEvent("toggle_dataset", ({datasetIndex}) => {
      this.toggleDatasetVisibility(datasetIndex);
    });
  },

  // Setup resize observer for responsive behavior
  setupResizeObserver() {
    if (typeof ResizeObserver !== 'undefined') {
      this.resizeObserver = new ResizeObserver(() => {
        if (this.chart) {
          this.chart.resize();
        }
      });
      this.resizeObserver.observe(this.el);
    }
  },

  // Queue updates to prevent rapid successive updates
  queueUpdate(updateFn) {
    this.updateQueue.push(updateFn);
    if (!this.isUpdating) {
      this.processUpdateQueue();
    }
  },

  async processUpdateQueue() {
    this.isUpdating = true;

    while (this.updateQueue.length > 0) {
      const update = this.updateQueue.shift();
      try {
        await update();
        // Small delay to ensure smooth animations
        await new Promise(resolve => setTimeout(resolve, 50));
      } catch (error) {
        console.error('Chart update failed:', error);
      }
    }

    this.isUpdating = false;
  },

  // Update chart data
  updateChart(data, labels, datasets) {
    if (!this.chart) return;

    try {
      // Update labels if provided
      if (labels && Array.isArray(labels)) {
        this.chart.data.labels = labels;
      }

      // Update datasets
      if (datasets && Array.isArray(datasets)) {
        this.chart.data.datasets = datasets;
      } else if (data && Array.isArray(data)) {
        // Single dataset update
        if (this.chart.data.datasets[0]) {
          this.chart.data.datasets[0].data = data;
        }
      }

      // Animate update based on real-time status
      const animationMode = this.realtimeEnabled ? 'active' : 'resize';
      this.chart.update(animationMode);

    } catch (error) {
      console.error('Failed to update chart data:', error);
    }
  },

  // Force chart refresh
  refreshChart() {
    if (!this.chart) return;

    try {
      const newConfig = this.getChartConfig();
      this.updateChartConfig(newConfig);
    } catch (error) {
      console.error('Failed to refresh chart:', error);
    }
  },

  // Update entire chart configuration
  updateChartConfig(newConfig) {
    if (!this.chart) return;

    try {
      // Destroy and recreate for major config changes
      this.chart.destroy();
      this.initChart();
    } catch (error) {
      console.error('Failed to update chart config:', error);
    }
  },

  // Check if configuration has changed
  configChanged(newConfig) {
    try {
      return JSON.stringify(newConfig) !== JSON.stringify(this.originalConfig);
    } catch (error) {
      return true; // Assume changed if comparison fails
    }
  },

  // Export chart as image
  exportChart(format = 'png') {
    if (!this.chart) return;

    try {
      const canvas = this.chart.canvas;
      const url = canvas.toDataURL(`image/${format}`);

      // Create download link
      const link = document.createElement('a');
      link.download = `chart.${format}`;
      link.href = url;
      document.body.appendChild(link);
      link.click();
      document.body.removeChild(link);

    } catch (error) {
      console.error('Failed to export chart:', error);
    }
  },

  // Toggle dataset visibility
  toggleDatasetVisibility(datasetIndex) {
    if (!this.chart || !this.chart.data.datasets[datasetIndex]) return;

    try {
      const meta = this.chart.getDatasetMeta(datasetIndex);
      meta.hidden = !meta.hidden;
      this.chart.update();
    } catch (error) {
      console.error('Failed to toggle dataset visibility:', error);
    }
  },

  // Update real-time indicator
  updateRealtimeIndicator() {
    const indicator = this.el.querySelector('.realtime-indicator');
    if (indicator) {
      indicator.classList.toggle('active', this.realtimeEnabled);
    }
  },

  // Show error state using safe DOM methods
  showErrorState() {
    // Clear existing content safely
    this.el.textContent = '';

    // Create error elements safely
    const container = document.createElement('div');
    container.className = 'flex items-center justify-center h-64 bg-gray-900 rounded-lg';

    const content = document.createElement('div');
    content.className = 'text-center';

    const icon = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
    icon.setAttribute('class', 'w-12 h-12 mx-auto text-red-500 mb-4');
    icon.setAttribute('fill', 'none');
    icon.setAttribute('stroke', 'currentColor');
    icon.setAttribute('viewBox', '0 0 24 24');

    const path = document.createElementNS('http://www.w3.org/2000/svg', 'path');
    path.setAttribute('stroke-linecap', 'round');
    path.setAttribute('stroke-linejoin', 'round');
    path.setAttribute('stroke-width', '2');
    path.setAttribute('d', 'M12 8v4m0 4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z');

    icon.appendChild(path);

    const text = document.createElement('p');
    text.className = 'text-gray-400';
    text.textContent = 'Failed to load chart';

    content.appendChild(icon);
    content.appendChild(text);
    container.appendChild(content);
    this.el.appendChild(container);
  },

  // Cleanup resources
  cleanup() {
    if (this.chart) {
      this.chart.destroy();
      this.chart = null;
    }

    if (this.resizeObserver) {
      this.resizeObserver.disconnect();
      this.resizeObserver = null;
    }

    this.updateQueue = [];
    this.isUpdating = false;
  }
};

export default ChartHook;