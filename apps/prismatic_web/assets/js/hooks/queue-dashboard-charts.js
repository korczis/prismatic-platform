/**
 * Queue Dashboard Chart Hooks
 *
 * Provides real-time Chart.js visualizations for the Prompt Queue Dashboard.
 * Part of A3: Export + Visualization (Mycelial Unlock Plan).
 *
 * Features:
 * - Real-time score trending over time
 * - Queue activity visualization (queued, running, succeeded, failed)
 * - Automatic data retention (last 50 data points)
 * - Dark mode support
 * - Responsive design
 */

import Chart from 'chart.js/auto';

/**
 * Queue Activity Chart Hook
 *
 * Displays real-time queue activity with multiple datasets:
 * - Queued items (blue)
 * - Running items (yellow)
 * - Succeeded items (green)
 * - Failed items (red)
 *
 * Updates every 2 seconds via LiveView push_event.
 */
export const QueueActivityChart = {
  mounted() {
    console.debug('🚀 QueueActivityChart: Initializing...');

    const ctx = this.el;
    const isDarkMode = document.documentElement.classList.contains('dark');

    // Initialize chart with empty data
    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: [],
        datasets: [
          {
            label: 'Queued',
            data: [],
            borderColor: 'rgb(59, 130, 246)', // blue-500
            backgroundColor: 'rgba(59, 130, 246, 0.1)',
            tension: 0.4,
            fill: true
          },
          {
            label: 'Running',
            data: [],
            borderColor: 'rgb(234, 179, 8)', // yellow-500
            backgroundColor: 'rgba(234, 179, 8, 0.1)',
            tension: 0.4,
            fill: true
          },
          {
            label: 'Succeeded',
            data: [],
            borderColor: 'rgb(34, 197, 94)', // green-500
            backgroundColor: 'rgba(34, 197, 94, 0.1)',
            tension: 0.4,
            fill: true
          },
          {
            label: 'Failed',
            data: [],
            borderColor: 'rgb(239, 68, 68)', // red-500
            backgroundColor: 'rgba(239, 68, 68, 0.1)',
            tension: 0.4,
            fill: true
          }
        ]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        interaction: {
          mode: 'index',
          intersect: false
        },
        plugins: {
          legend: {
            position: 'top',
            labels: {
              color: isDarkMode ? 'rgb(156, 163, 175)' : 'rgb(75, 85, 99)',
              usePointStyle: true,
              padding: 15
            }
          },
          tooltip: {
            backgroundColor: isDarkMode ? 'rgb(31, 41, 55)' : 'rgb(255, 255, 255)',
            titleColor: isDarkMode ? 'rgb(243, 244, 246)' : 'rgb(17, 24, 39)',
            bodyColor: isDarkMode ? 'rgb(209, 213, 219)' : 'rgb(55, 65, 81)',
            borderColor: isDarkMode ? 'rgb(55, 65, 81)' : 'rgb(229, 231, 235)',
            borderWidth: 1
          }
        },
        scales: {
          x: {
            display: true,
            title: {
              display: true,
              text: 'Time',
              color: isDarkMode ? 'rgb(156, 163, 175)' : 'rgb(107, 114, 128)'
            },
            grid: {
              color: isDarkMode ? 'rgba(75, 85, 99, 0.3)' : 'rgba(229, 231, 235, 0.3)'
            },
            ticks: {
              color: isDarkMode ? 'rgb(156, 163, 175)' : 'rgb(107, 114, 128)'
            }
          },
          y: {
            display: true,
            title: {
              display: true,
              text: 'Count',
              color: isDarkMode ? 'rgb(156, 163, 175)' : 'rgb(107, 114, 128)'
            },
            grid: {
              color: isDarkMode ? 'rgba(75, 85, 99, 0.3)' : 'rgba(229, 231, 235, 0.3)'
            },
            ticks: {
              color: isDarkMode ? 'rgb(156, 163, 175)' : 'rgb(107, 114, 128)',
              precision: 0
            },
            beginAtZero: true
          }
        }
      }
    });

    // Listen for updates from LiveView
    this.handleEvent('update_queue_charts', (payload) => {
      this.updateChart(payload);
    });

    console.debug('✅ QueueActivityChart: Initialized successfully');
  },

  /**
   * Update chart with new data from LiveView
   */
  updateChart({ stats, timestamp }) {
    const chart = this.chart;
    const maxDataPoints = 50; // Keep last 50 data points

    // Format timestamp as HH:MM:SS
    const date = new Date(timestamp);
    const timeLabel = date.toLocaleTimeString('en-US', {
      hour: '2-digit',
      minute: '2-digit',
      second: '2-digit',
      hour12: false
    });

    // Add new label
    chart.data.labels.push(timeLabel);

    // Add new data points
    chart.data.datasets[0].data.push(stats.queued || 0);
    chart.data.datasets[1].data.push(stats.running || 0);
    chart.data.datasets[2].data.push(stats.succeeded || 0);
    chart.data.datasets[3].data.push(stats.failed || 0);

    // Remove old data points if exceeding max
    if (chart.data.labels.length > maxDataPoints) {
      chart.data.labels.shift();
      chart.data.datasets.forEach(dataset => {
        dataset.data.shift();
      });
    }

    // Update chart
    chart.update('none'); // 'none' animation mode for smooth updates
  },

  /**
   * Cleanup chart instance on unmount
   */
  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
    console.debug('🧹 QueueActivityChart: Destroyed');
  }
};

/**
 * Score Trending Chart Hook
 *
 * Displays real-time score trending for prompt executions.
 * Shows average scores over time with min/max range visualization.
 *
 * Note: This can be extended in future iterations to show
 * detailed score breakdowns (latency, reliability, token, cost).
 */
export const ScoreTrendingChart = {
  mounted() {
    console.debug('📊 ScoreTrendingChart: Initializing...');

    const ctx = this.el;
    const isDarkMode = document.documentElement.classList.contains('dark');

    // Initialize chart
    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: [],
        datasets: [
          {
            label: 'Average Score',
            data: [],
            borderColor: 'rgb(99, 102, 241)', // indigo-500
            backgroundColor: 'rgba(99, 102, 241, 0.1)',
            tension: 0.4,
            fill: true
          }
        ]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        interaction: {
          mode: 'index',
          intersect: false
        },
        plugins: {
          legend: {
            position: 'top',
            labels: {
              color: isDarkMode ? 'rgb(156, 163, 175)' : 'rgb(75, 85, 99)',
              usePointStyle: true,
              padding: 15
            }
          },
          tooltip: {
            backgroundColor: isDarkMode ? 'rgb(31, 41, 55)' : 'rgb(255, 255, 255)',
            titleColor: isDarkMode ? 'rgb(243, 244, 246)' : 'rgb(17, 24, 39)',
            bodyColor: isDarkMode ? 'rgb(209, 213, 219)' : 'rgb(55, 65, 81)',
            borderColor: isDarkMode ? 'rgb(55, 65, 81)' : 'rgb(229, 231, 235)',
            borderWidth: 1,
            callbacks: {
              label: function (context) {
                return `Score: ${context.parsed.y.toFixed(1)}`;
              }
            }
          }
        },
        scales: {
          x: {
            display: true,
            title: {
              display: true,
              text: 'Time',
              color: isDarkMode ? 'rgb(156, 163, 175)' : 'rgb(107, 114, 128)'
            },
            grid: {
              color: isDarkMode ? 'rgba(75, 85, 99, 0.3)' : 'rgba(229, 231, 235, 0.3)'
            },
            ticks: {
              color: isDarkMode ? 'rgb(156, 163, 175)' : 'rgb(107, 114, 128)'
            }
          },
          y: {
            display: true,
            title: {
              display: true,
              text: 'Score (0-100)',
              color: isDarkMode ? 'rgb(156, 163, 175)' : 'rgb(107, 114, 128)'
            },
            grid: {
              color: isDarkMode ? 'rgba(75, 85, 99, 0.3)' : 'rgba(229, 231, 235, 0.3)'
            },
            ticks: {
              color: isDarkMode ? 'rgb(156, 163, 175)' : 'rgb(107, 114, 128)'
            },
            min: 0,
            max: 100
          }
        }
      }
    });

    // Listen for updates from LiveView
    this.handleEvent('update_score_trending', (payload) => {
      this.updateChart(payload);
    });

    console.debug('✅ ScoreTrendingChart: Initialized successfully');
  },

  updateChart({ scores, timestamp }) {
    const chart = this.chart;
    const maxDataPoints = 50;

    // Format timestamp
    const date = new Date(timestamp);
    const timeLabel = date.toLocaleTimeString('en-US', {
      hour: '2-digit',
      minute: '2-digit',
      second: '2-digit',
      hour12: false
    });

    // Calculate average score
    const avgScore = scores.length > 0
      ? scores.reduce((sum, score) => sum + score, 0) / scores.length
      : 0;

    // Add new data
    chart.data.labels.push(timeLabel);
    chart.data.datasets[0].data.push(avgScore);

    // Remove old data points
    if (chart.data.labels.length > maxDataPoints) {
      chart.data.labels.shift();
      chart.data.datasets[0].data.shift();
    }

    // Update chart
    chart.update('none');
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
    console.debug('🧹 ScoreTrendingChart: Destroyed');
  }
};
