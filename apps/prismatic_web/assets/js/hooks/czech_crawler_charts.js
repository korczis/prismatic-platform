/**
 * Czech Crawler Chart.js Hooks
 *
 * Provides real-time data visualization for Czech Crawler dashboard:
 * - Entity extraction timeline
 * - Source activity heatmap
 * - Rate limiting token gauge
 * - Processing performance trends
 */

import Chart from 'chart.js/auto';

/**
 * Entity Extraction Timeline Chart
 * Shows entities extracted per hour/day as a line chart
 *
 * Features:
 * - Incremental updates (append-only for better performance)
 * - Smooth animations with reduced motion for high-frequency updates
 * - Click-for-details interactivity (server-side drill-down)
 * - Legend toggling for dataset visibility
 * - Automatic rolling window (keeps last 24 data points)
 */
export const EntityTimelineChart = {
  mounted() {
    const ctx = this.el.getContext('2d');
    const initialData = JSON.parse(this.el.dataset.chartData || '{"labels":[],"datasets":[]}');

    // Track last known data for incremental updates
    this.lastDataHash = this._hashData(initialData);
    this.updateCount = 0;

    this.chart = new Chart(ctx, {
      type: 'line',
      data: initialData,
      options: {
        responsive: true,
        maintainAspectRatio: false,
        animation: {
          duration: 750, // Smooth animation for real-time updates
          easing: 'easeInOutQuart'
        },
        plugins: {
          title: {
            display: true,
            text: 'Entity Extraction Timeline (Live)',
            font: { size: 16, weight: 'bold' }
          },
          legend: {
            display: true,
            position: 'bottom',
            onClick: (e, legendItem, legend) => {
              // Toggle dataset visibility
              const index = legendItem.datasetIndex;
              const ci = legend.chart;
              if (ci.isDatasetVisible(index)) {
                ci.hide(index);
                legendItem.hidden = true;
              } else {
                ci.show(index);
                legendItem.hidden = false;
              }
            }
          },
          tooltip: {
            mode: 'index',
            intersect: false,
            callbacks: {
              footer: (tooltipItems) => {
                // Show total across all datasets
                const total = tooltipItems.reduce((sum, item) => sum + item.parsed.y, 0);
                return `Total: ${total}`;
              }
            }
          }
        },
        scales: {
          x: {
            display: true,
            title: {
              display: true,
              text: 'Time'
            }
          },
          y: {
            display: true,
            title: {
              display: true,
              text: 'Entities Extracted'
            },
            beginAtZero: true
          }
        },
        interaction: {
          mode: 'nearest',
          axis: 'x',
          intersect: false
        },
        onClick: (event, activeElements) => {
          if (activeElements.length > 0) {
            const element = activeElements[0];
            const datasetIndex = element.datasetIndex;
            const index = element.index;
            const label = this.chart.data.labels[index];
            const value = this.chart.data.datasets[datasetIndex].data[index];
            const datasetLabel = this.chart.data.datasets[datasetIndex].label;

            // Emit custom event for detail view
            this.pushEvent('chart_point_clicked', {
              time: label,
              type: datasetLabel,
              count: value
            });
          }
        }
      }
    });

    // Listen for incremental updates (append new data points only)
    this.handleEvent('append_timeline_data', ({ newPoints }) => {
      this._appendDataPoints(newPoints);
    });

    // Listen for full updates (replace all data)
    this.handleEvent('update_chart', ({ data }) => {
      this._fullUpdate(data);
    });

    // Listen for update_timeline_chart event specifically
    this.handleEvent('update_timeline_chart', ({ data, incremental }) => {
      if (incremental) {
        this._incrementalUpdate(data);
      } else {
        this._fullUpdate(data);
      }
    });
  },

  /**
   * Append new data points to existing chart (incremental update)
   * Only adds new points, doesn't redraw existing data
   */
  _appendDataPoints(newPoints) {
    const { labels, datasets } = newPoints;

    // Append new labels
    if (labels && labels.length > 0) {
      this.chart.data.labels.push(...labels);

      // Keep only last 24 hours of data (24 points)
      const maxPoints = 24;
      if (this.chart.data.labels.length > maxPoints) {
        const excess = this.chart.data.labels.length - maxPoints;
        this.chart.data.labels.splice(0, excess);

        // Remove corresponding data points from all datasets
        this.chart.data.datasets.forEach(dataset => {
          dataset.data.splice(0, excess);
        });
      }
    }

    // Append new data to each dataset
    if (datasets && Array.isArray(datasets)) {
      datasets.forEach((newDataset, idx) => {
        if (this.chart.data.datasets[idx] && newDataset.data) {
          this.chart.data.datasets[idx].data.push(...newDataset.data);
        }
      });
    }

    // Use faster animation for incremental updates
    this.chart.update('none'); // No animation for smoother performance
    this.updateCount++;
  },

  /**
   * Perform intelligent incremental update
   * Detects new vs existing data and only updates what changed
   */
  _incrementalUpdate(newData) {
    const currentHash = this._hashData(this.chart.data);
    const newHash = this._hashData(newData);

    // If data hasn't changed, skip update
    if (currentHash === newHash) {
      return;
    }

    // Detect if we have new labels (time points)
    const currentLabels = this.chart.data.labels;
    const newLabels = newData.labels || [];

    if (newLabels.length > currentLabels.length) {
      // We have new time points - append them
      const addedLabels = newLabels.slice(currentLabels.length);
      this.chart.data.labels.push(...addedLabels);

      // Append corresponding data points
      newData.datasets.forEach((dataset, idx) => {
        if (this.chart.data.datasets[idx]) {
          const addedData = dataset.data.slice(currentLabels.length);
          this.chart.data.datasets[idx].data.push(...addedData);
        }
      });

      this.chart.update('active');
    } else {
      // Same number of points, but values changed - full update
      this._fullUpdate(newData);
    }

    this.lastDataHash = newHash;
  },

  /**
   * Full chart data replacement (fallback)
   */
  _fullUpdate(data) {
    this.chart.data = data;
    this.chart.update('active');
    this.lastDataHash = this._hashData(data);
  },

  /**
   * Simple hash function for change detection
   */
  _hashData(data) {
    if (!data || !data.labels) return '';
    return `${data.labels.length}-${JSON.stringify(data.datasets && data.datasets.map(d => d.data && d.data.slice(-3)))}`;
  },

  updated() {
    if (this.el.dataset.chartData) {
      const newData = JSON.parse(this.el.dataset.chartData);
      this._incrementalUpdate(newData);
    }
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  }
};

/**
 * Source Activity Heatmap
 * Visual representation of crawl frequency per source
 */
export const SourceActivityChart = {
  mounted() {
    const ctx = this.el.getContext('2d');
    const initialData = JSON.parse(this.el.dataset.chartData || '{"labels":[],"datasets":[]}');

    this.chart = new Chart(ctx, {
      type: 'bar',
      data: initialData,
      options: {
        responsive: true,
        maintainAspectRatio: false,
        animation: {
          duration: 750
        },
        plugins: {
          title: {
            display: true,
            text: 'Source Activity (Live)',
            font: { size: 16, weight: 'bold' }
          },
          legend: {
            display: false
          }
        },
        scales: {
          x: {
            display: true,
            title: {
              display: true,
              text: 'Data Source'
            }
          },
          y: {
            display: true,
            title: {
              display: true,
              text: 'Evidence Count'
            },
            beginAtZero: true
          }
        }
      }
    });

    this.handleEvent('update_chart', ({ data }) => {
      this.chart.data = data;
      this.chart.update('active');
    });

    // Listen for update_activity_chart event specifically
    this.handleEvent('update_activity_chart', ({ data }) => {
      this.chart.data = data;
      this.chart.update('active');
    });
  },

  updated() {
    if (this.el.dataset.chartData) {
      const newData = JSON.parse(this.el.dataset.chartData);
      this.chart.data = newData;
      this.chart.update();
    }
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  }
};

/**
 * Rate Limiting Token Gauge
 * Real-time visualization of token availability
 */
export const RateLimitGaugeChart = {
  mounted() {
    const ctx = this.el.getContext('2d');
    const initialData = JSON.parse(this.el.dataset.chartData || '{"datasets":[{"data":[0,100]}]}');

    this.chart = new Chart(ctx, {
      type: 'doughnut',
      data: initialData,
      options: {
        responsive: true,
        maintainAspectRatio: false,
        circumference: 180,
        rotation: 270,
        cutout: '75%',
        plugins: {
          title: {
            display: true,
            text: 'Rate Limiting Status',
            font: { size: 16, weight: 'bold' }
          },
          legend: {
            display: true,
            position: 'bottom'
          },
          tooltip: {
            callbacks: {
              label: function(context) {
                const label = context.label || '';
                const value = context.parsed;
                return `${label}: ${value}%`;
              }
            }
          }
        }
      }
    });

    this.handleEvent('update_chart', ({ data }) => {
      this.chart.data = data;
      this.chart.update();
    });
  },

  updated() {
    if (this.el.dataset.chartData) {
      const newData = JSON.parse(this.el.dataset.chartData);
      this.chart.data = newData;
      this.chart.update();
    }
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  }
};

/**
 * Processing Performance Trends
 * Average processing time per data type
 */
export const ProcessingPerformanceChart = {
  mounted() {
    const ctx = this.el.getContext('2d');
    const initialData = JSON.parse(this.el.dataset.chartData || '{"labels":[],"datasets":[]}');

    this.chart = new Chart(ctx, {
      type: 'bar',
      data: initialData,
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          title: {
            display: true,
            text: 'Processing Performance by Type',
            font: { size: 16, weight: 'bold' }
          },
          legend: {
            display: false
          }
        },
        scales: {
          x: {
            display: true,
            title: {
              display: true,
              text: 'Data Type'
            }
          },
          y: {
            display: true,
            title: {
              display: true,
              text: 'Avg Processing Time (ms)'
            },
            beginAtZero: true
          }
        }
      }
    });

    this.handleEvent('update_chart', ({ data }) => {
      this.chart.data = data;
      this.chart.update('active');
    });
  },

  updated() {
    if (this.el.dataset.chartData) {
      const newData = JSON.parse(this.el.dataset.chartData);
      this.chart.data = newData;
      this.chart.update();
    }
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  }
};

/**
 * Helper function to generate color palette
 */
function generateColors(count) {
  const colors = [
    'rgb(59, 130, 246)',  // Blue
    'rgb(16, 185, 129)',  // Green
    'rgb(245, 158, 11)',  // Yellow
    'rgb(239, 68, 68)',   // Red
    'rgb(139, 92, 246)',  // Purple
    'rgb(236, 72, 153)',  // Pink
    'rgb(20, 184, 166)',  // Teal
    'rgb(251, 146, 60)'   // Orange
  ];

  return colors.slice(0, count);
}

/**
 * Helper function to format chart data from server
 */
export function formatChartData(serverData, chartType) {
  switch (chartType) {
    case 'timeline':
      return formatTimelineData(serverData);
    case 'activity':
      return formatActivityData(serverData);
    case 'gauge':
      return formatGaugeData(serverData);
    case 'performance':
      return formatPerformanceData(serverData);
    default:
      return serverData;
  }
}

function formatTimelineData(data) {
  return {
    labels: data.timestamps || [],
    datasets: [
      {
        label: 'Legal Entities',
        data: data.legal || [],
        borderColor: 'rgb(59, 130, 246)',
        backgroundColor: 'rgba(59, 130, 246, 0.1)',
        tension: 0.4
      },
      {
        label: 'Corporate Entities',
        data: data.corporate || [],
        borderColor: 'rgb(16, 185, 129)',
        backgroundColor: 'rgba(16, 185, 129, 0.1)',
        tension: 0.4
      },
      {
        label: 'Financial Entities',
        data: data.financial || [],
        borderColor: 'rgb(245, 158, 11)',
        backgroundColor: 'rgba(245, 158, 11, 0.1)',
        tension: 0.4
      },
      {
        label: 'Real Estate Entities',
        data: data.real_estate || [],
        borderColor: 'rgb(239, 68, 68)',
        backgroundColor: 'rgba(239, 68, 68, 0.1)',
        tension: 0.4
      }
    ]
  };
}

function formatActivityData(data) {
  const sources = Object.keys(data);
  const counts = sources.map(source => data[source] || 0);

  return {
    labels: sources.map(s => s.charAt(0).toUpperCase() + s.slice(1)),
    datasets: [{
      label: 'Evidence Count',
      data: counts,
      backgroundColor: generateColors(sources.length)
    }]
  };
}

function formatGaugeData(data) {
  const available = data.available_tokens || 0;
  const max = data.max_tokens || 100;
  const used = max - available;
  const availablePercent = (available / max * 100).toFixed(1);
  const usedPercent = (used / max * 100).toFixed(1);

  return {
    labels: [`Available (${availablePercent}%)`, `Used (${usedPercent}%)`],
    datasets: [{
      data: [available, used],
      backgroundColor: [
        'rgb(16, 185, 129)',  // Green
        'rgb(239, 68, 68)'    // Red
      ]
    }]
  };
}

function formatPerformanceData(data) {
  const types = Object.keys(data);
  const times = types.map(type => data[type] || 0);

  return {
    labels: types.map(t => t.replace('_', ' ').charAt(0).toUpperCase() + t.slice(1)),
    datasets: [{
      label: 'Avg Processing Time (ms)',
      data: times,
      backgroundColor: generateColors(types.length)
    }]
  };
}

export default {
  EntityTimelineChart,
  SourceActivityChart,
  RateLimitGaugeChart,
  ProcessingPerformanceChart,
  formatChartData
};