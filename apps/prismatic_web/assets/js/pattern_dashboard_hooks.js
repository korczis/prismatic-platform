/**
 * Phoenix LiveView Hooks for Pattern Dashboard Charts
 *
 * Integrates Chart.js with LiveView for real-time pattern propagation visualization.
 * Provides hooks for throughput charts, domain distribution, success rates, and more.
 */

import Chart from 'chart.js/auto';

/**
 * Common chart configuration and utilities
 */
const ChartUtils = {
  // Default colors for consistency
  colors: {
    primary: 'rgb(59, 130, 246)',     // blue-500
    secondary: 'rgb(139, 69, 19)',    // amber-500
    success: 'rgb(34, 197, 94)',      // green-500
    warning: 'rgb(245, 158, 11)',     // yellow-500
    danger: 'rgb(239, 68, 68)',       // red-500
    osint: 'rgb(59, 130, 246)',       // blue-500
    nabla: 'rgb(139, 69, 19)',        // amber-500
    catch: 'rgb(34, 197, 94)',        // green-500
    societies: 'rgb(168, 85, 247)'    // purple-500
  },

  // Get responsive configuration
  getResponsiveConfig() {
    return {
      responsive: true,
      maintainAspectRatio: false,
      plugins: {
        legend: {
          position: 'top',
          labels: {
            usePointStyle: true,
            font: {
              size: 12
            }
          }
        },
        tooltip: {
          backgroundColor: 'rgba(0, 0, 0, 0.8)',
          titleColor: 'white',
          bodyColor: 'white',
          borderColor: 'rgba(255, 255, 255, 0.1)',
          borderWidth: 1,
          cornerRadius: 6,
          displayColors: true
        }
      },
      interaction: {
        intersect: false,
        mode: 'index'
      }
    };
  },

  // Format numbers for display
  formatNumber(num) {
    if (num >= 1000000) {
      return (num / 1000000).toFixed(1) + 'M';
    } else if (num >= 1000) {
      return (num / 1000).toFixed(1) + 'K';
    }
    return num.toString();
  },

  // Format time for axis labels
  formatTime(timestamp) {
    const date = new Date(timestamp);
    return date.toLocaleTimeString('en-US', {
      hour: '2-digit',
      minute: '2-digit',
      hour12: false
    });
  }
};

/**
 * Throughput Chart Hook
 *
 * Displays real-time pattern propagation throughput as a line chart
 */
export const ThroughputChart = {
  chart: null,

  mounted() {
    const ctx = this.el;
    const throughputData = JSON.parse(this.el.dataset.throughput || '[]');

    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: throughputData.map(point => ChartUtils.formatTime(point.timestamp)),
        datasets: [{
          label: 'Patterns/sec',
          data: throughputData.map(point => point.value),
          borderColor: ChartUtils.colors.primary,
          backgroundColor: ChartUtils.colors.primary + '20',
          fill: true,
          tension: 0.4,
          pointRadius: 4,
          pointHoverRadius: 6,
          borderWidth: 2
        }]
      },
      options: {
        ...ChartUtils.getResponsiveConfig(),
        scales: {
          x: {
            display: true,
            title: {
              display: true,
              text: 'Time'
            },
            grid: {
              color: 'rgba(0, 0, 0, 0.1)'
            }
          },
          y: {
            display: true,
            title: {
              display: true,
              text: 'Patterns/sec'
            },
            beginAtZero: true,
            grid: {
              color: 'rgba(0, 0, 0, 0.1)'
            },
            ticks: {
              callback: function(value) {
                return ChartUtils.formatNumber(value);
              }
            }
          }
        },
        plugins: {
          ...ChartUtils.getResponsiveConfig().plugins,
          title: {
            display: false
          }
        },
        elements: {
          point: {
            hoverBackgroundColor: ChartUtils.colors.primary
          }
        }
      }
    });
  },

  updated() {
    if (this.chart) {
      const throughputData = JSON.parse(this.el.dataset.throughput || '[]');

      this.chart.data.labels = throughputData.map(point => ChartUtils.formatTime(point.timestamp));
      this.chart.data.datasets[0].data = throughputData.map(point => point.value);

      this.chart.update('none'); // Fast update without animation
    }
  },

  beforeDestroy() {
    if (this.chart) {
      this.chart.destroy();
      this.chart = null;
    }
  }
};

/**
 * Domain Distribution Chart Hook
 *
 * Displays pattern distribution across domains as a pie chart
 */
export const DomainChart = {
  chart: null,

  mounted() {
    const ctx = this.el;
    const distributionData = JSON.parse(this.el.dataset.distribution || '{}');

    const domains = Object.keys(distributionData);
    const values = Object.values(distributionData);
    const colors = domains.map(domain => ChartUtils.colors[domain] || ChartUtils.colors.primary);

    this.chart = new Chart(ctx, {
      type: 'doughnut',
      data: {
        labels: domains.map(domain => domain.toUpperCase()),
        datasets: [{
          data: values,
          backgroundColor: colors,
          borderColor: colors.map(color => color.replace(')', ', 0.8)').replace('rgb', 'rgba')),
          borderWidth: 2,
          hoverBorderWidth: 3
        }]
      },
      options: {
        ...ChartUtils.getResponsiveConfig(),
        cutout: '60%',
        plugins: {
          ...ChartUtils.getResponsiveConfig().plugins,
          tooltip: {
            ...ChartUtils.getResponsiveConfig().plugins.tooltip,
            callbacks: {
              label: function(context) {
                const total = context.dataset.data.reduce((a, b) => a + b, 0);
                const percentage = ((context.parsed * 100) / total).toFixed(1);
                return `${context.label}: ${ChartUtils.formatNumber(context.parsed)} (${percentage}%)`;
              }
            }
          },
          legend: {
            position: 'right',
            labels: {
              usePointStyle: true,
              padding: 15,
              font: {
                size: 12
              }
            }
          }
        }
      }
    });
  },

  updated() {
    if (this.chart) {
      const distributionData = JSON.parse(this.el.dataset.distribution || '{}');

      const domains = Object.keys(distributionData);
      const values = Object.values(distributionData);

      this.chart.data.labels = domains.map(domain => domain.toUpperCase());
      this.chart.data.datasets[0].data = values;

      this.chart.update('none');
    }
  },

  beforeDestroy() {
    if (this.chart) {
      this.chart.destroy();
      this.chart = null;
    }
  }
};

/**
 * Success Rates Chart Hook
 *
 * Displays success rates by domain as a horizontal bar chart
 */
export const SuccessChart = {
  chart: null,

  mounted() {
    const ctx = this.el;
    const successRates = JSON.parse(this.el.dataset.successRates || '{}');

    const domains = Object.keys(successRates);
    const rates = Object.values(successRates).map(rate => rate * 100); // Convert to percentages
    const colors = domains.map(domain => ChartUtils.colors[domain] || ChartUtils.colors.primary);

    this.chart = new Chart(ctx, {
      type: 'bar',
      data: {
        labels: domains.map(domain => domain.toUpperCase()),
        datasets: [{
          label: 'Success Rate (%)',
          data: rates,
          backgroundColor: colors.map(color => color + '80'), // Add transparency
          borderColor: colors,
          borderWidth: 1,
          borderRadius: 4,
          borderSkipped: false,
        }]
      },
      options: {
        ...ChartUtils.getResponsiveConfig(),
        indexAxis: 'y',
        scales: {
          x: {
            display: true,
            title: {
              display: true,
              text: 'Success Rate (%)'
            },
            beginAtZero: true,
            max: 100,
            grid: {
              color: 'rgba(0, 0, 0, 0.1)'
            },
            ticks: {
              callback: function(value) {
                return value + '%';
              }
            }
          },
          y: {
            display: true,
            grid: {
              display: false
            }
          }
        },
        plugins: {
          ...ChartUtils.getResponsiveConfig().plugins,
          tooltip: {
            ...ChartUtils.getResponsiveConfig().plugins.tooltip,
            callbacks: {
              label: function(context) {
                return `${context.dataset.label}: ${context.parsed.x.toFixed(1)}%`;
              }
            }
          },
          legend: {
            display: false
          }
        }
      }
    });
  },

  updated() {
    if (this.chart) {
      const successRates = JSON.parse(this.el.dataset.successRates || '{}');

      const domains = Object.keys(successRates);
      const rates = Object.values(successRates).map(rate => rate * 100);

      this.chart.data.labels = domains.map(domain => domain.toUpperCase());
      this.chart.data.datasets[0].data = rates;

      this.chart.update('none');
    }
  },

  beforeDestroy() {
    if (this.chart) {
      this.chart.destroy();
      this.chart = null;
    }
  }
};

/**
 * Pattern Weight Scatter Chart Hook
 *
 * Displays pattern weights vs performance as a scatter plot
 */
export const PatternWeightChart = {
  chart: null,

  mounted() {
    const ctx = this.el;
    const patternData = JSON.parse(this.el.dataset.patterns || '[]');

    // Transform data for scatter plot
    const scatterData = patternData.map(pattern => ({
      x: pattern.weight,
      y: pattern.success_rate * 100,
      domain: pattern.domain,
      fingerprint: pattern.fingerprint
    }));

    // Group by domain for different colors
    const domainGroups = {};
    scatterData.forEach(point => {
      if (!domainGroups[point.domain]) {
        domainGroups[point.domain] = [];
      }
      domainGroups[point.domain].push({x: point.x, y: point.y});
    });

    const datasets = Object.keys(domainGroups).map(domain => ({
      label: domain.toUpperCase(),
      data: domainGroups[domain],
      backgroundColor: ChartUtils.colors[domain] || ChartUtils.colors.primary,
      borderColor: ChartUtils.colors[domain] || ChartUtils.colors.primary,
      pointRadius: 5,
      pointHoverRadius: 7,
      showLine: false
    }));

    this.chart = new Chart(ctx, {
      type: 'scatter',
      data: {
        datasets: datasets
      },
      options: {
        ...ChartUtils.getResponsiveConfig(),
        scales: {
          x: {
            display: true,
            title: {
              display: true,
              text: 'Pattern Weight'
            },
            min: 0,
            max: 1,
            grid: {
              color: 'rgba(0, 0, 0, 0.1)'
            }
          },
          y: {
            display: true,
            title: {
              display: true,
              text: 'Success Rate (%)'
            },
            min: 0,
            max: 100,
            grid: {
              color: 'rgba(0, 0, 0, 0.1)'
            },
            ticks: {
              callback: function(value) {
                return value + '%';
              }
            }
          }
        },
        plugins: {
          ...ChartUtils.getResponsiveConfig().plugins,
          tooltip: {
            ...ChartUtils.getResponsiveConfig().plugins.tooltip,
            callbacks: {
              title: function() {
                return 'Pattern Performance';
              },
              label: function(context) {
                return [
                  `Domain: ${context.dataset.label}`,
                  `Weight: ${context.parsed.x.toFixed(3)}`,
                  `Success Rate: ${context.parsed.y.toFixed(1)}%`
                ];
              }
            }
          }
        }
      }
    });
  },

  updated() {
    if (this.chart) {
      const patternData = JSON.parse(this.el.dataset.patterns || '[]');

      // Rebuild datasets with new data
      const scatterData = patternData.map(pattern => ({
        x: pattern.weight,
        y: pattern.success_rate * 100,
        domain: pattern.domain
      }));

      const domainGroups = {};
      scatterData.forEach(point => {
        if (!domainGroups[point.domain]) {
          domainGroups[point.domain] = [];
        }
        domainGroups[point.domain].push({x: point.x, y: point.y});
      });

      this.chart.data.datasets = Object.keys(domainGroups).map(domain => ({
        label: domain.toUpperCase(),
        data: domainGroups[domain],
        backgroundColor: ChartUtils.colors[domain] || ChartUtils.colors.primary,
        borderColor: ChartUtils.colors[domain] || ChartUtils.colors.primary,
        pointRadius: 5,
        pointHoverRadius: 7,
        showLine: false
      }));

      this.chart.update('none');
    }
  },

  beforeDestroy() {
    if (this.chart) {
      this.chart.destroy();
      this.chart = null;
    }
  }
};

/**
 * Learning Progress Chart Hook
 *
 * Displays learning algorithm progress over time
 */
export const LearningProgressChart = {
  chart: null,

  mounted() {
    const ctx = this.el;
    const progressData = JSON.parse(this.el.dataset.progress || '[]');

    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: progressData.map((_, index) => `Cycle ${index + 1}`),
        datasets: [
          {
            label: 'Overall Success Rate',
            data: progressData.map(cycle => cycle.success_rate * 100),
            borderColor: ChartUtils.colors.success,
            backgroundColor: ChartUtils.colors.success + '20',
            fill: false,
            tension: 0.4,
            pointRadius: 3,
            borderWidth: 2
          },
          {
            label: 'Learning Rate',
            data: progressData.map(cycle => cycle.learning_rate * 100),
            borderColor: ChartUtils.colors.primary,
            backgroundColor: ChartUtils.colors.primary + '20',
            fill: false,
            tension: 0.4,
            pointRadius: 3,
            borderWidth: 2,
            yAxisID: 'y1'
          }
        ]
      },
      options: {
        ...ChartUtils.getResponsiveConfig(),
        scales: {
          x: {
            display: true,
            title: {
              display: true,
              text: 'Learning Cycles'
            },
            grid: {
              color: 'rgba(0, 0, 0, 0.1)'
            }
          },
          y: {
            type: 'linear',
            display: true,
            position: 'left',
            title: {
              display: true,
              text: 'Success Rate (%)'
            },
            min: 0,
            max: 100,
            grid: {
              color: 'rgba(0, 0, 0, 0.1)'
            },
            ticks: {
              callback: function(value) {
                return value + '%';
              }
            }
          },
          y1: {
            type: 'linear',
            display: true,
            position: 'right',
            title: {
              display: true,
              text: 'Learning Rate (%)'
            },
            min: 0,
            max: 20,
            grid: {
              drawOnChartArea: false,
            },
            ticks: {
              callback: function(value) {
                return value + '%';
              }
            }
          }
        }
      }
    });
  },

  updated() {
    if (this.chart) {
      const progressData = JSON.parse(this.el.dataset.progress || '[]');

      this.chart.data.labels = progressData.map((_, index) => `Cycle ${index + 1}`);
      this.chart.data.datasets[0].data = progressData.map(cycle => cycle.success_rate * 100);
      this.chart.data.datasets[1].data = progressData.map(cycle => cycle.learning_rate * 100);

      this.chart.update('none');
    }
  },

  beforeDestroy() {
    if (this.chart) {
      this.chart.destroy();
      this.chart = null;
    }
  }
};

// Export all hooks for use in app.js
export const PatternDashboardHooks = {
  ThroughputChart,
  DomainChart,
  SuccessChart,
  PatternWeightChart,
  LearningProgressChart
};