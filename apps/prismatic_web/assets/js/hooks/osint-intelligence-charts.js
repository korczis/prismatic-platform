/**
 * OSINT Intelligence Dashboard Chart.js Hooks
 *
 * Real-time chart implementations with accessibility support and mobile optimization.
 * All charts support dark mode and follow Flowbite design system guidelines.
 */

import Chart from 'chart.js/auto';

// Chart.js default configuration for dark theme
const DARK_THEME_DEFAULTS = {
  responsive: true,
  maintainAspectRatio: false,
  interaction: {
    intersect: false,
    mode: 'index'
  },
  plugins: {
    legend: {
      labels: {
        color: '#e5e7eb', // gray-200
        font: {
          family: 'Inter, system-ui, sans-serif'
        }
      }
    },
    tooltip: {
      backgroundColor: 'rgba(17, 24, 39, 0.95)', // gray-900
      titleColor: '#f9fafb', // gray-50
      bodyColor: '#e5e7eb', // gray-200
      borderColor: '#374151', // gray-700
      borderWidth: 1
    }
  },
  scales: {
    x: {
      grid: {
        color: '#374151' // gray-700
      },
      ticks: {
        color: '#9ca3af' // gray-400
      }
    },
    y: {
      grid: {
        color: '#374151' // gray-700
      },
      ticks: {
        color: '#9ca3af' // gray-400
      }
    }
  }
};

/**
 * Main Investigation Activity Chart Hook
 * Displays real-time line chart with investigations and discoveries
 */
export const IntelligenceActivityChart = {
  mounted() {
    console.debug('IntelligenceActivityChart: Mounting');

    try {
      // Get initial data from element attribute
      const activityData = JSON.parse(this.el.dataset.activity || '[]');

      // Initialize chart
      this.chart = new Chart(this.el, {
        type: 'line',
        data: {
          labels: this.generateTimeLabels(activityData),
          datasets: [
            {
              label: 'Active Investigations',
              data: activityData.map(d => d.investigations),
              borderColor: '#3b82f6', // blue-500
              backgroundColor: 'rgba(59, 130, 246, 0.1)', // blue-500 with opacity
              borderWidth: 2,
              fill: true,
              tension: 0.4,
              pointRadius: 3,
              pointHoverRadius: 6,
              pointBackgroundColor: '#3b82f6'
            },
            {
              label: 'Entities Discovered',
              data: activityData.map(d => d.discoveries),
              borderColor: '#10b981', // emerald-500
              backgroundColor: 'rgba(16, 185, 129, 0.1)', // emerald-500 with opacity
              borderWidth: 2,
              fill: true,
              tension: 0.4,
              pointRadius: 3,
              pointHoverRadius: 6,
              pointBackgroundColor: '#10b981',
              yAxisID: 'y1'
            }
          ]
        },
        options: {
          ...DARK_THEME_DEFAULTS,
          plugins: {
            ...DARK_THEME_DEFAULTS.plugins,
            title: {
              display: false // Title handled by HTML
            },
            legend: {
              ...DARK_THEME_DEFAULTS.plugins.legend,
              position: 'top',
              align: 'end'
            }
          },
          scales: {
            ...DARK_THEME_DEFAULTS.scales,
            y: {
              ...DARK_THEME_DEFAULTS.scales.y,
              type: 'linear',
              display: true,
              position: 'left',
              title: {
                display: true,
                text: 'Investigations',
                color: '#9ca3af'
              }
            },
            y1: {
              ...DARK_THEME_DEFAULTS.scales.y,
              type: 'linear',
              display: true,
              position: 'right',
              title: {
                display: true,
                text: 'Discoveries',
                color: '#9ca3af'
              },
              grid: {
                drawOnChartArea: false
              }
            }
          },
          animation: {
            duration: 750,
            easing: 'easeInOutQuart'
          }
        }
      });

      // Handle real-time updates
      this.handleEvent('update_chart', (data) => {
        if (data.chart_id === 'investigation_activity') {
          this.updateActivityChart(data);
        }
      });

      console.debug('IntelligenceActivityChart: Successfully mounted');
    } catch (error) {
      console.error('IntelligenceActivityChart: Mount error:', error);
    }
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  },

  /**
   * Update activity chart with new data point
   */
  updateActivityChart(data) {
    try {
      const chart = this.chart;
      const timestamp = new Date(data.timestamp);

      // Add new data point
      chart.data.labels.push(this.formatTime(timestamp));
      chart.data.datasets[0].data.push(data.data.active_investigations || 0);
      chart.data.datasets[1].data.push(data.data.entities_discovered || 0);

      // Limit to last 20 points for performance
      const maxPoints = 20;
      if (chart.data.labels.length > maxPoints) {
        chart.data.labels.shift();
        chart.data.datasets[0].data.shift();
        chart.data.datasets[1].data.shift();
      }

      // Update chart with smooth animation
      chart.update('none'); // No animation for real-time updates
    } catch (error) {
      console.error('IntelligenceActivityChart: Update error:', error);
    }
  },

  /**
   * Generate time labels from activity data
   */
  generateTimeLabels(activityData) {
    return activityData.map(d => this.formatTime(new Date(d.timestamp)));
  },

  /**
   * Format time for chart labels
   */
  formatTime(date) {
    return date.toLocaleTimeString('en-US', {
      hour: '2-digit',
      minute: '2-digit',
      hour12: false
    });
  }
};

/**
 * Entity Distribution Donut Chart Hook
 * Shows distribution of different entity types
 */
export const EntityDistributionChart = {
  mounted() {
    console.debug('EntityDistributionChart: Mounting');

    try {
      // Get initial data
      const distributionData = JSON.parse(this.el.dataset.distribution || '[]');

      this.chart = new Chart(this.el, {
        type: 'doughnut',
        data: {
          labels: distributionData.map(d => d.type),
          datasets: [{
            data: distributionData.map(d => d.count),
            backgroundColor: distributionData.map(d => d.color),
            borderColor: '#1f2937', // gray-800
            borderWidth: 2,
            hoverBorderWidth: 3
          }]
        },
        options: {
          ...DARK_THEME_DEFAULTS,
          plugins: {
            ...DARK_THEME_DEFAULTS.plugins,
            legend: {
              ...DARK_THEME_DEFAULTS.plugins.legend,
              position: 'bottom',
              labels: {
                ...DARK_THEME_DEFAULTS.plugins.legend.labels,
                padding: 20,
                usePointStyle: true,
                pointStyle: 'circle'
              }
            }
          },
          cutout: '60%', // Donut hole size
          animation: {
            animateRotate: true,
            animateScale: false,
            duration: 1000
          }
        }
      });

      console.debug('EntityDistributionChart: Successfully mounted');
    } catch (error) {
      console.error('EntityDistributionChart: Mount error:', error);
    }
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  }
};

/**
 * Mini Trend Chart Hook for KPI Cards
 * Small sparkline charts showing trends
 */
export const MiniTrendChart = {
  mounted() {
    console.debug('MiniTrendChart: Mounting for dataset:', this.el.dataset.dataset);

    try {
      // Generate sample trend data
      const dataset = this.el.dataset.dataset;
      const trendData = this.generateTrendData(dataset);

      this.chart = new Chart(this.el, {
        type: 'line',
        data: {
          labels: Array.from({length: trendData.length}, (_, i) => i),
          datasets: [{
            data: trendData,
            borderColor: this.getTrendColor(dataset),
            backgroundColor: 'transparent',
            borderWidth: 2,
            pointRadius: 0,
            pointHoverRadius: 0,
            tension: 0.4
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          plugins: {
            legend: {
              display: false
            },
            tooltip: {
              enabled: false
            }
          },
          scales: {
            x: {
              display: false
            },
            y: {
              display: false
            }
          },
          elements: {
            point: {
              radius: 0
            }
          },
          animation: {
            duration: 500
          }
        }
      });

      console.debug('MiniTrendChart: Successfully mounted');
    } catch (error) {
      console.error('MiniTrendChart: Mount error:', error);
    }
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  },

  /**
   * Generate sample trend data based on dataset type
   */
  generateTrendData(dataset) {
    const points = 12; // 12 data points for trend
    const data = [];

    for (let i = 0; i < points; i++) {
      let value;
      switch (dataset) {
        case 'investigations':
          value = 40 + Math.sin(i * 0.5) * 5 + Math.random() * 3;
          break;
        case 'discoveries':
          value = 1200 + Math.sin(i * 0.3) * 100 + Math.random() * 50;
          break;
        case 'sources':
          value = 150 + Math.sin(i * 0.4) * 20 + Math.random() * 10;
          break;
        default:
          value = Math.random() * 100;
      }
      data.push(Math.round(value));
    }

    return data;
  },

  /**
   * Get color for trend line based on dataset
   */
  getTrendColor(dataset) {
    const colors = {
      investigations: '#3b82f6', // blue-500
      discoveries: '#10b981',    // emerald-500
      sources: '#f59e0b',        // amber-500
      default: '#6b7280'         // gray-500
    };

    return colors[dataset] || colors.default;
  }
};

/**
 * CSV Download Hook
 * Handles CSV file downloads triggered by the export button
 */
export const CSVDownload = {
  mounted() {
    this.handleEvent('download_csv', ({ filename, data }) => {
      try {
        // Create blob with CSV data
        const blob = new Blob([data], { type: 'text/csv;charset=utf-8;' });

        // Create download link
        const link = document.createElement('a');
        const url = URL.createObjectURL(blob);

        link.setAttribute('href', url);
        link.setAttribute('download', filename);
        link.style.visibility = 'hidden';

        // Trigger download
        document.body.appendChild(link);
        link.click();
        document.body.removeChild(link);

        // Clean up
        URL.revokeObjectURL(url);

        console.debug('CSV download triggered:', filename);
      } catch (error) {
        console.error('CSV download error:', error);
      }
    });
  }
};

/**
 * Chart Theme Toggle Hook
 * Handles switching between light and dark themes for all charts
 */
export const ChartThemeToggle = {
  mounted() {
    this.handleEvent('toggle_dark_mode', ({ enabled }) => {
      try {
        // Update Chart.js defaults for theme
        if (enabled) {
          Chart.defaults.color = '#e5e7eb'; // gray-200
          Chart.defaults.borderColor = '#374151'; // gray-700
        } else {
          Chart.defaults.color = '#374151'; // gray-700
          Chart.defaults.borderColor = '#e5e7eb'; // gray-200
        }

        // Refresh all charts on the page
        Object.values(Chart.instances).forEach(chart => {
          if (chart && typeof chart.update === 'function') {
            chart.update();
          }
        });

        console.debug('Chart theme updated:', enabled ? 'dark' : 'light');
      } catch (error) {
        console.error('Chart theme toggle error:', error);
      }
    });
  }
};

/**
 * Performance Monitor Hook
 * Monitors chart performance and logs warnings
 */
export const ChartPerformanceMonitor = {
  mounted() {
    this.chartUpdateCount = 0;
    this.lastUpdateTime = Date.now();

    // Monitor chart update frequency
    this.originalHandleEvent = this.handleEvent;
    this.handleEvent = (event, data) => {
      if (event === 'update_chart') {
        this.chartUpdateCount++;
        const now = Date.now();
        const timeSinceLastUpdate = now - this.lastUpdateTime;

        // Warn if updates are too frequent (< 1 second apart)
        if (timeSinceLastUpdate < 1000) {
          console.warn('Chart updates too frequent:', timeSinceLastUpdate, 'ms');
        }

        this.lastUpdateTime = now;

        // Log performance metrics every 10 updates
        if (this.chartUpdateCount % 10 === 0) {
          console.debug('Chart performance:', {
            updates: this.chartUpdateCount,
            avgInterval: (now - this.mountTime) / this.chartUpdateCount,
            activeCharts: Object.keys(Chart.instances).length
          });
        }
      }

      return this.originalHandleEvent(event, data);
    };

    this.mountTime = Date.now();
    console.debug('Chart performance monitoring enabled');
  }
};

// Export all hooks for registration
export default {
  IntelligenceActivityChart,
  EntityDistributionChart,
  MiniTrendChart,
  CSVDownload,
  ChartThemeToggle,
  ChartPerformanceMonitor
};