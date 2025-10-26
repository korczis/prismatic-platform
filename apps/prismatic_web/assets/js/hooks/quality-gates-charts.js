/**
 * Quality Gates Chart.js Hooks
 *
 * Real-time quality metrics visualization with:
 * - Hygiene scanner metrics
 * - Rollout campaign progress
 * - Chaos testing results
 * - Observability dashboards
 */

import Chart from 'chart.js/auto';

// Dark theme configuration
const DARK_THEME = {
  responsive: true,
  maintainAspectRatio: false,
  animation: {
    duration: 750,
    easing: 'easeInOutQuart'
  },
  interaction: {
    intersect: false,
    mode: 'index'
  },
  plugins: {
    legend: {
      labels: {
        color: '#e5e7eb',
        font: { family: 'Inter, system-ui, sans-serif', size: 12 }
      }
    },
    tooltip: {
      backgroundColor: 'rgba(17, 24, 39, 0.95)',
      titleColor: '#f9fafb',
      bodyColor: '#e5e7eb',
      borderColor: '#374151',
      borderWidth: 1,
      padding: 12,
      displayColors: true
    }
  },
  scales: {
    x: {
      grid: { color: '#374151', borderColor: '#4b5563' },
      ticks: { color: '#9ca3af', font: { size: 11 } }
    },
    y: {
      grid: { color: '#374151', borderColor: '#4b5563' },
      ticks: { color: '#9ca3af', font: { size: 11 } }
    }
  }
};

/**
 * Quality Score Gauge Chart Hook
 * Large gauge displaying overall quality score (0-100)
 */
export const QualityScoreGauge = {
  mounted() {
    const ctx = this.el.getContext('2d');
    const initialData = JSON.parse(this.el.dataset.chartData || '{"score": 0}');

    this.chart = new Chart(ctx, {
      type: 'doughnut',
      data: {
        labels: ['Score', 'Remaining'],
        datasets: [{
          data: [initialData.score, 100 - initialData.score],
          backgroundColor: [
            this.getScoreColor(initialData.score),
            '#374151'
          ],
          borderWidth: 0
        }]
      },
      options: {
        ...DARK_THEME,
        circumference: 180,
        rotation: 270,
        cutout: '75%',
        plugins: {
          ...DARK_THEME.plugins,
          legend: { display: false },
          tooltip: { enabled: false }
        }
      }
    });

    this.handleEvent('update-quality-score', (data) => {
      this.chart.data.datasets[0].data = [data.score, 100 - data.score];
      this.chart.data.datasets[0].backgroundColor[0] = this.getScoreColor(data.score);
      this.chart.update();
    });
  },

  getScoreColor(score) {
    if (score >= 95) return '#10b981'; // green
    if (score >= 80) return '#3b82f6'; // blue
    if (score >= 60) return '#f59e0b'; // yellow
    return '#ef4444'; // red
  },

  destroyed() {
    if (this.chart) this.chart.destroy();
  }
};

/**
 * Violations By Category Pie Chart
 */
export const ViolationsPieChart = {
  mounted() {
    const ctx = this.el.getContext('2d');
    const initialData = JSON.parse(this.el.dataset.chartData || '{}');

    this.chart = new Chart(ctx, {
      type: 'pie',
      data: {
        labels: initialData.labels || [],
        datasets: [{
          data: initialData.data || [],
          backgroundColor: [
            '#ef4444', // red - critical
            '#f59e0b', // yellow - high
            '#3b82f6', // blue - medium
            '#10b981'  // green - low
          ],
          borderColor: '#1f2937',
          borderWidth: 2
        }]
      },
      options: {
        ...DARK_THEME,
        plugins: {
          ...DARK_THEME.plugins,
          legend: {
            position: 'bottom',
            labels: {
              color: '#e5e7eb',
              font: { size: 11 },
              padding: 15
            }
          }
        }
      }
    });

    this.handleEvent('update-violations-pie', (data) => {
      this.chart.data.labels = data.labels;
      this.chart.data.datasets[0].data = data.data;
      this.chart.update();
    });
  },

  destroyed() {
    if (this.chart) this.chart.destroy();
  }
};

/**
 * Violations By File Bar Chart
 */
export const ViolationsBarChart = {
  mounted() {
    const ctx = this.el.getContext('2d');
    const initialData = JSON.parse(this.el.dataset.chartData || '{}');

    this.chart = new Chart(ctx, {
      type: 'bar',
      data: {
        labels: initialData.labels || [],
        datasets: [{
          label: 'Violations',
          data: initialData.data || [],
          backgroundColor: '#3b82f6',
          borderColor: '#2563eb',
          borderWidth: 1
        }]
      },
      options: {
        ...DARK_THEME,
        indexAxis: 'y',
        plugins: {
          ...DARK_THEME.plugins,
          legend: { display: false }
        },
        scales: {
          x: {
            ...DARK_THEME.scales.x,
            beginAtZero: true
          },
          y: DARK_THEME.scales.y
        }
      }
    });

    this.handleEvent('update-violations-bar', (data) => {
      this.chart.data.labels = data.labels;
      this.chart.data.datasets[0].data = data.data;
      this.chart.update();
    });
  },

  destroyed() {
    if (this.chart) this.chart.destroy();
  }
};

/**
 * Rollout Progress Chart
 */
export const RolloutProgressChart = {
  mounted() {
    const ctx = this.el.getContext('2d');
    const initialData = JSON.parse(this.el.dataset.chartData || '{}');

    this.chart = new Chart(ctx, {
      type: 'bar',
      data: {
        labels: initialData.labels || [],
        datasets: [
          {
            label: 'Before',
            data: initialData.before || [],
            backgroundColor: '#ef4444',
            borderColor: '#dc2626',
            borderWidth: 1
          },
          {
            label: 'After',
            data: initialData.after || [],
            backgroundColor: '#10b981',
            borderColor: '#059669',
            borderWidth: 1
          }
        ]
      },
      options: {
        ...DARK_THEME,
        plugins: {
          ...DARK_THEME.plugins,
          legend: {
            position: 'top',
            labels: {
              color: '#e5e7eb',
              font: { size: 12 }
            }
          }
        }
      }
    });

    this.handleEvent('update-rollout-progress', (data) => {
      this.chart.data.labels = data.labels;
      this.chart.data.datasets[0].data = data.before;
      this.chart.data.datasets[1].data = data.after;
      this.chart.update();
    });
  },

  destroyed() {
    if (this.chart) this.chart.destroy();
  }
};

/**
 * Quality Trend Line Chart
 */
export const QualityTrendChart = {
  mounted() {
    const ctx = this.el.getContext('2d');
    const initialData = JSON.parse(this.el.dataset.chartData || '{}');

    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: initialData.labels || [],
        datasets: [{
          label: 'Quality Score',
          data: initialData.data || [],
          borderColor: '#3b82f6',
          backgroundColor: 'rgba(59, 130, 246, 0.1)',
          tension: 0.4,
          fill: true,
          pointRadius: 4,
          pointHoverRadius: 6
        }]
      },
      options: {
        ...DARK_THEME,
        plugins: {
          ...DARK_THEME.plugins,
          legend: { display: false }
        },
        scales: {
          ...DARK_THEME.scales,
          y: {
            ...DARK_THEME.scales.y,
            min: 0,
            max: 100
          }
        }
      }
    });

    this.handleEvent('update-quality-trend', (data) => {
      this.chart.data.labels = data.labels;
      this.chart.data.datasets[0].data = data.data;
      this.chart.update();
    });
  },

  destroyed() {
    if (this.chart) this.chart.destroy();
  }
};

/**
 * Chaos Testing Results Chart
 */
export const ChaosTestingChart = {
  mounted() {
    const ctx = this.el.getContext('2d');
    const initialData = JSON.parse(this.el.dataset.chartData || '{}');

    this.chart = new Chart(ctx, {
      type: 'bar',
      data: {
        labels: initialData.labels || [],
        datasets: [
          {
            label: 'Passed',
            data: initialData.passed || [],
            backgroundColor: '#10b981',
            borderColor: '#059669',
            borderWidth: 1
          },
          {
            label: 'Failed',
            data: initialData.failed || [],
            backgroundColor: '#ef4444',
            borderColor: '#dc2626',
            borderWidth: 1
          }
        ]
      },
      options: {
        ...DARK_THEME,
        plugins: {
          ...DARK_THEME.plugins,
          legend: {
            position: 'top',
            labels: {
              color: '#e5e7eb',
              font: { size: 12 }
            }
          }
        }
      }
    });

    this.handleEvent('update-chaos-testing', (data) => {
      this.chart.data.labels = data.labels;
      this.chart.data.datasets[0].data = data.passed;
      this.chart.data.datasets[1].data = data.failed;
      this.chart.update();
    });
  },

  destroyed() {
    if (this.chart) this.chart.destroy();
  }
};

/**
 * Event Rate Timeline Chart
 */
export const EventRateChart = {
  mounted() {
    const ctx = this.el.getContext('2d');
    const initialData = JSON.parse(this.el.dataset.chartData || '{}');

    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: initialData.labels || [],
        datasets: [{
          label: 'Events/sec',
          data: initialData.data || [],
          borderColor: '#8b5cf6',
          backgroundColor: 'rgba(139, 92, 246, 0.1)',
          tension: 0.4,
          fill: true
        }]
      },
      options: {
        ...DARK_THEME,
        plugins: {
          ...DARK_THEME.plugins,
          legend: { display: false }
        }
      }
    });

    this.handleEvent('update-event-rate', (data) => {
      this.chart.data.labels = data.labels;
      this.chart.data.datasets[0].data = data.data;
      this.chart.update();
    });
  },

  destroyed() {
    if (this.chart) this.chart.destroy();
  }
};
