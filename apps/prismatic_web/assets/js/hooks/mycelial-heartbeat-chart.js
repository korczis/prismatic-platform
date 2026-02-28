/**
 * Mycelial Heartbeat Chart Hook
 *
 * Real-time visualization of Runtime.Coordinator heartbeat data for the Mycelial Dashboard.
 * Displays 1Hz heartbeat history with comprehensive metrics:
 * - Total events processed
 * - Active agents count
 * - Average latency
 * - Event throughput (events/second)
 *
 * Features:
 * - Real-time updates (1Hz matching Runtime.Coordinator heartbeat)
 * - Automatic data retention (last 60 data points = 1 minute)
 * - Dark mode support
 * - Responsive design
 * - Multiple synchronized datasets
 */

import Chart from 'chart.js/auto';

/**
 * Mycelial Heartbeat Chart Hook
 *
 * Visualizes Runtime.Coordinator heartbeat metrics over time.
 * Updates every second to match the 1Hz heartbeat frequency.
 */
export const MycelialHeartbeatChart = {
  mounted() {
    console.debug('🎉 MycelialHeartbeatChart: Initializing...');

    const ctx = this.el;
    const isDarkMode = document.documentElement.classList.contains('dark');

    // Initialize chart with empty data
    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: [],
        datasets: [
          {
            label: 'Events Processed',
            data: [],
            borderColor: 'rgb(59, 130, 246)', // blue-500
            backgroundColor: 'rgba(59, 130, 246, 0.1)',
            tension: 0.4,
            fill: true,
            yAxisID: 'y'
          },
          {
            label: 'Active Agents',
            data: [],
            borderColor: 'rgb(34, 197, 94)', // green-500
            backgroundColor: 'rgba(34, 197, 94, 0.1)',
            tension: 0.4,
            fill: true,
            yAxisID: 'y1'
          },
          {
            label: 'Avg Latency (ms)',
            data: [],
            borderColor: 'rgb(234, 179, 8)', // yellow-500
            backgroundColor: 'rgba(234, 179, 8, 0.1)',
            tension: 0.4,
            fill: true,
            yAxisID: 'y2'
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
                let label = context.dataset.label || '';
                if (label) {
                  label += ': ';
                }
                if (context.parsed.y !== null) {
                  label += context.parsed.y.toFixed(label.includes('Latency') ? 2 : 0);
                }
                return label;
              }
            }
          }
        },
        scales: {
          x: {
            display: true,
            title: {
              display: true,
              text: 'Time (Last 60 seconds)',
              color: isDarkMode ? 'rgb(156, 163, 175)' : 'rgb(107, 114, 128)'
            },
            grid: {
              color: isDarkMode ? 'rgba(75, 85, 99, 0.3)' : 'rgba(229, 231, 235, 0.3)'
            },
            ticks: {
              color: isDarkMode ? 'rgb(156, 163, 175)' : 'rgb(107, 114, 128)',
              maxTicksLimit: 10
            }
          },
          y: {
            type: 'linear',
            display: true,
            position: 'left',
            title: {
              display: true,
              text: 'Events',
              color: 'rgb(59, 130, 246)'
            },
            grid: {
              color: isDarkMode ? 'rgba(75, 85, 99, 0.3)' : 'rgba(229, 231, 235, 0.3)'
            },
            ticks: {
              color: 'rgb(59, 130, 246)',
              precision: 0
            },
            beginAtZero: true
          },
          y1: {
            type: 'linear',
            display: true,
            position: 'right',
            title: {
              display: true,
              text: 'Agents',
              color: 'rgb(34, 197, 94)'
            },
            grid: {
              drawOnChartArea: false
            },
            ticks: {
              color: 'rgb(34, 197, 94)',
              precision: 0
            },
            beginAtZero: true
          },
          y2: {
            type: 'linear',
            display: false, // Hide third axis to reduce clutter
            position: 'right',
            ticks: {
              precision: 2
            },
            beginAtZero: true
          }
        }
      }
    });

    // Listen for updates from LiveView
    this.handleEvent('update_heartbeat_chart', (payload) => {
      this.updateChart(payload);
    });

    console.debug('✅ MycelialHeartbeatChart: Initialized successfully');
  },

  /**
   * Update chart with new heartbeat data from Runtime.Coordinator
   */
  updateChart({ metrics, timestamp }) {
    const chart = this.chart;
    const maxDataPoints = 60; // Last 60 seconds (1 minute at 1Hz)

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

    // Extract metrics
    const eventsProcessed = (metrics.metrics?.ok || 0) + (metrics.metrics?.failed || 0);
    const activeAgents = Object.keys(metrics.agents || {}).length;
    const avgLatency = metrics.metrics?.avg_latency_ms || 0;

    // Add new data points
    chart.data.datasets[0].data.push(eventsProcessed);
    chart.data.datasets[1].data.push(activeAgents);
    chart.data.datasets[2].data.push(avgLatency);

    // Remove old data points if exceeding max
    if (chart.data.labels.length > maxDataPoints) {
      chart.data.labels.shift();
      chart.data.datasets.forEach(dataset => {
        dataset.data.shift();
      });
    }

    // Update chart with smooth animation
    chart.update('none'); // 'none' animation mode for 1Hz updates
  },

  /**
   * Cleanup chart instance on unmount
   */
  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
    console.debug('🧹 MycelialHeartbeatChart: Destroyed');
  }
};
