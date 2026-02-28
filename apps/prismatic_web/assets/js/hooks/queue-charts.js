/**
 * Chart.js hooks for Prompt Queue Dashboard (A3: Export + Visualization)
 *
 * Provides real-time visualization of:
 * - Queue activity over time (queued, running, succeeded, failed)
 * - Score trending (quality metrics visualization)
 * - Performance metrics integration
 *
 * @module hooks/queue-charts
 */

import Chart from 'chart.js/auto';

/**
 * Queue Activity Chart Hook
 *
 * Real-time visualization of queue status counts over time.
 * Displays 4 metrics: queued, running, succeeded, failed.
 *
 * Updates every 2 seconds via LiveView push_event.
 */
export const QueueActivityChart = {
  mounted() {
    console.debug('🚀 Mounting QueueActivityChart');
    this.initializeChart();

    // Listen for real-time updates from LiveView
    this.handleEvent('update_queue_charts', (data) => {
      this.updateChart(data);
    });
  },

  initializeChart() {
    const ctx = this.el.getContext('2d');

    // Initialize with empty data
    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: [], // Time labels
        datasets: [
          {
            label: 'Queued',
            data: [],
            borderColor: '#3B82F6', // Blue
            backgroundColor: 'rgba(59, 130, 246, 0.1)',
            borderWidth: 2,
            tension: 0.3,
            fill: true
          },
          {
            label: 'Running',
            data: [],
            borderColor: '#EAB308', // Yellow
            backgroundColor: 'rgba(234, 179, 8, 0.1)',
            borderWidth: 2,
            tension: 0.3,
            fill: true
          },
          {
            label: 'Succeeded',
            data: [],
            borderColor: '#10B981', // Green
            backgroundColor: 'rgba(16, 185, 129, 0.1)',
            borderWidth: 2,
            tension: 0.3,
            fill: true
          },
          {
            label: 'Failed',
            data: [],
            borderColor: '#EF4444', // Red
            backgroundColor: 'rgba(239, 68, 68, 0.1)',
            borderWidth: 2,
            tension: 0.3,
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
            display: true,
            position: 'top'
          },
          title: {
            display: false
          },
          tooltip: {
            callbacks: {
              label: function(context) {
                return `${context.dataset.label}: ${context.parsed.y}`;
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
            },
            ticks: {
              maxRotation: 45,
              minRotation: 45
            }
          },
          y: {
            display: true,
            title: {
              display: true,
              text: 'Count'
            },
            beginAtZero: true,
            ticks: {
              precision: 0 // Integer values only
            }
          }
        }
      }
    });

    console.debug('✅ QueueActivityChart initialized');
  },

  updateChart(data) {
    if (!this.chart) {
      console.warn('⚠️  QueueActivityChart not initialized');
      return;
    }

    const timestamp = new Date(data.timestamp).toLocaleTimeString('en-US', {
      hour: '2-digit',
      minute: '2-digit',
      second: '2-digit'
    });

    // Add new data point
    this.chart.data.labels.push(timestamp);
    this.chart.data.datasets[0].data.push(data.stats.queued || 0);
    this.chart.data.datasets[1].data.push(data.stats.running || 0);
    this.chart.data.datasets[2].data.push(data.stats.succeeded || 0);
    this.chart.data.datasets[3].data.push(data.stats.failed || 0);

    // Keep only last 20 data points for performance
    if (this.chart.data.labels.length > 20) {
      this.chart.data.labels.shift();
      this.chart.data.datasets.forEach(dataset => dataset.data.shift());
    }

    // Update without animation for smooth real-time updates
    this.chart.update('none');

    console.debug(`📊 Queue activity updated: ${data.stats.queued}Q ${data.stats.running}R ${data.stats.succeeded}S ${data.stats.failed}F`);
  },

  destroyed() {
    if (this.chart) {
      console.debug('🗑️  Destroying QueueActivityChart');
      this.chart.destroy();
    }
  }
};

/**
 * Queue Score Trending Chart Hook
 *
 * Visualizes quality score trends over recent executions.
 * Shows score distribution, average score, and score evolution.
 *
 * Updates when new executions complete with scores.
 */
export const QueueScoreTrendingChart = {
  mounted() {
    console.debug('📈 Mounting QueueScoreTrendingChart');
    this.initializeChart();

    // Listen for score updates from LiveView
    this.handleEvent('update_score_trending', (data) => {
      this.updateChart(data);
    });
  },

  initializeChart() {
    const ctx = this.el.getContext('2d');

    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: [], // Execution IDs or timestamps
        datasets: [
          {
            label: 'Quality Score',
            data: [],
            borderColor: '#8B5CF6', // Purple
            backgroundColor: 'rgba(139, 92, 246, 0.1)',
            borderWidth: 3,
            tension: 0.4,
            fill: true,
            pointBackgroundColor: [],
            pointBorderColor: [],
            pointRadius: 6,
            pointHoverRadius: 8
          }
        ]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        interaction: {
          mode: 'nearest',
          axis: 'x',
          intersect: false
        },
        plugins: {
          legend: {
            display: true,
            position: 'top'
          },
          title: {
            display: false
          },
          tooltip: {
            callbacks: {
              label: function(context) {
                const score = context.parsed.y;
                const emoji = getScoreEmoji(score);
                return `Score: ${score.toFixed(1)} ${emoji}`;
              },
              afterLabel: function(context) {
                // Add score classification
                const score = context.parsed.y;
                if (score >= 90) return 'Excellent 🏆';
                if (score >= 75) return 'Good ✨';
                if (score >= 60) return 'Acceptable 👍';
                if (score >= 40) return 'Poor ⚠️';
                return 'Very Poor ❌';
              }
            }
          }
        },
        scales: {
          x: {
            display: true,
            title: {
              display: true,
              text: 'Execution'
            },
            ticks: {
              maxRotation: 45,
              minRotation: 45,
              callback: function(value, index, ticks) {
                // Show shorter labels for better readability
                const label = this.getLabelForValue(value);
                return label.length > 8 ? label.substring(0, 8) + '...' : label;
              }
            }
          },
          y: {
            display: true,
            title: {
              display: true,
              text: 'Score'
            },
            min: 0,
            max: 100,
            ticks: {
              stepSize: 10
            }
          }
        },
        // Add horizontal reference lines for score thresholds
        annotation: {
          annotations: {
            excellentLine: {
              type: 'line',
              yMin: 90,
              yMax: 90,
              borderColor: '#10B981',
              borderWidth: 1,
              borderDash: [5, 5],
              label: {
                display: true,
                content: 'Excellent',
                position: 'end'
              }
            },
            goodLine: {
              type: 'line',
              yMin: 75,
              yMax: 75,
              borderColor: '#3B82F6',
              borderWidth: 1,
              borderDash: [5, 5],
              label: {
                display: true,
                content: 'Good',
                position: 'end'
              }
            },
            acceptableLine: {
              type: 'line',
              yMin: 60,
              yMax: 60,
              borderColor: '#EAB308',
              borderWidth: 1,
              borderDash: [5, 5],
              label: {
                display: true,
                content: 'Acceptable',
                position: 'end'
              }
            }
          }
        }
      }
    });

    console.debug('✅ QueueScoreTrendingChart initialized');
  },

  updateChart(data) {
    if (!this.chart) {
      console.warn('⚠️  QueueScoreTrendingChart not initialized');
      return;
    }

    // data.scores should be array of {uuid, score, timestamp} objects
    const scores = data.scores || [];

    // Update chart data
    this.chart.data.labels = scores.map(s => s.uuid.substring(0, 8));
    this.chart.data.datasets[0].data = scores.map(s => s.score);

    // Color code points based on score
    this.chart.data.datasets[0].pointBackgroundColor = scores.map(s => getScoreColor(s.score));
    this.chart.data.datasets[0].pointBorderColor = scores.map(s => getScoreColor(s.score));

    // Update without animation
    this.chart.update('none');

    // Calculate and log statistics
    const avgScore = scores.reduce((sum, s) => sum + s.score, 0) / scores.length;
    console.debug(`📈 Score trending updated: ${scores.length} executions, avg: ${avgScore.toFixed(1)}`);
  },

  destroyed() {
    if (this.chart) {
      console.debug('🗑️  Destroying QueueScoreTrendingChart');
      this.chart.destroy();
    }
  }
};

/**
 * Helper Functions
 */

function getScoreColor(score) {
  if (score >= 90) return '#10B981'; // Green
  if (score >= 75) return '#3B82F6'; // Blue
  if (score >= 60) return '#EAB308'; // Yellow
  if (score >= 40) return '#F97316'; // Orange
  return '#EF4444'; // Red
}

function getScoreEmoji(score) {
  if (score >= 90) return '🏆';
  if (score >= 75) return '✨';
  if (score >= 60) return '👍';
  if (score >= 40) return '⚠️';
  return '❌';
}

// Export all hooks as an object for easy importing
export default {
  QueueActivityChart,
  QueueScoreTrendingChart
};
