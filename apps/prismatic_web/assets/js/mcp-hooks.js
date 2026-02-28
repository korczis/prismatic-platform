/**
 * MCP Dashboard Chart.js Hooks
 *
 * Provides real-time Chart.js visualizations for the MCP Coordination Dashboard:
 * - Agent deployment timeline (line chart)
 * - Task completion rate (bar chart)
 * - Instance CPU/Memory usage (gauge charts)
 * - System health metrics (multi-line chart)
 *
 * Features:
 * - Real-time updates via LiveView push events
 * - Smooth animations and transitions
 * - Responsive design for mobile
 * - Dark mode support
 * - Accessibility compliance
 */

import Chart from 'chart.js/auto';

export const MCPHooks = {
  /**
   * Agent Timeline Chart
   * Shows agent deployments over time with progress tracking
   */
  AgentTimeline: {
    mounted() {
      const ctx = this.el.getContext('2d');

      this.chart = new Chart(ctx, {
        type: 'line',
        data: {
          labels: [],
          datasets: [{
            label: 'Active Agents',
            data: [],
            borderColor: 'rgb(79, 70, 229)', // Indigo-600
            backgroundColor: 'rgba(79, 70, 229, 0.1)',
            tension: 0.4,
            fill: true
          }, {
            label: 'Completed Tasks',
            data: [],
            borderColor: 'rgb(16, 185, 129)', // Emerald-600
            backgroundColor: 'rgba(16, 185, 129, 0.1)',
            tension: 0.4,
            fill: true
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          animation: {
            duration: 750,
            easing: 'easeInOutQuart'
          },
          scales: {
            y: {
              beginAtZero: true,
              ticks: {
                precision: 0
              }
            },
            x: {
              display: true
            }
          },
          plugins: {
            legend: {
              display: true,
              position: 'top'
            },
            tooltip: {
              mode: 'index',
              intersect: false
            }
          }
        }
      });

      // Listen for data updates from LiveView
      this.handleEvent('update-agent-timeline', (data) => {
        this.chart.data.labels = data.labels;
        this.chart.data.datasets[0].data = data.activeAgents;
        this.chart.data.datasets[1].data = data.completedTasks;
        this.chart.update();
      });
    },

    updated() {
      // Chart updates handled via push events for smoother performance
    },

    destroyed() {
      if (this.chart) {
        this.chart.destroy();
      }
    }
  },

  /**
   * Task Completion Chart
   * Bar chart showing task completion rates by priority
   */
  TaskCompletionChart: {
    mounted() {
      const ctx = this.el.getContext('2d');

      this.chart = new Chart(ctx, {
        type: 'bar',
        data: {
          labels: ['High Priority', 'Medium Priority', 'Low Priority'],
          datasets: [{
            label: 'Completed',
            data: [0, 0, 0],
            backgroundColor: 'rgba(16, 185, 129, 0.8)', // Emerald-600
            borderRadius: 6
          }, {
            label: 'In Progress',
            data: [0, 0, 0],
            backgroundColor: 'rgba(245, 158, 11, 0.8)', // Amber-600
            borderRadius: 6
          }, {
            label: 'Queued',
            data: [0, 0, 0],
            backgroundColor: 'rgba(107, 114, 128, 0.6)', // Gray-500
            borderRadius: 6
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          animation: {
            duration: 500
          },
          scales: {
            x: {
              stacked: false
            },
            y: {
              stacked: false,
              beginAtZero: true,
              ticks: {
                precision: 0
              }
            }
          },
          plugins: {
            legend: {
              display: true,
              position: 'top'
            }
          }
        }
      });

      this.handleEvent('update-task-completion', (data) => {
        this.chart.data.datasets[0].data = data.completed;
        this.chart.data.datasets[1].data = data.inProgress;
        this.chart.data.datasets[2].data = data.queued;
        this.chart.update();
      });
    },

    destroyed() {
      if (this.chart) {
        this.chart.destroy();
      }
    }
  },

  /**
   * Instance Metrics Chart
   * Real-time CPU and memory usage for active instances
   */
  InstanceMetricsChart: {
    mounted() {
      const ctx = this.el.getContext('2d');

      this.chart = new Chart(ctx, {
        type: 'doughnut',
        data: {
          labels: ['Used', 'Available'],
          datasets: [{
            label: 'CPU Usage',
            data: [0, 100],
            backgroundColor: [
              'rgba(79, 70, 229, 0.8)', // Indigo-600
              'rgba(229, 231, 235, 0.5)' // Gray-200
            ],
            borderWidth: 0
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          cutout: '70%',
          plugins: {
            legend: {
              display: false
            },
            tooltip: {
              callbacks: {
                label: function(context) {
                  return context.label + ': ' + context.parsed + '%';
                }
              }
            }
          }
        }
      });

      this.handleEvent('update-instance-metrics', (data) => {
        const metric = this.el.dataset.metric;
        const value = data[metric] || 0;
        this.chart.data.datasets[0].data = [value, 100 - value];
        this.chart.update();
      });
    },

    destroyed() {
      if (this.chart) {
        this.chart.destroy();
      }
    }
  },

  /**
   * System Health Chart
   * Multi-line chart showing system health over time
   */
  SystemHealthChart: {
    mounted() {
      const ctx = this.el.getContext('2d');

      this.chart = new Chart(ctx, {
        type: 'line',
        data: {
          labels: [],
          datasets: [{
            label: 'CPU %',
            data: [],
            borderColor: 'rgb(239, 68, 68)', // Red-500
            backgroundColor: 'rgba(239, 68, 68, 0.1)',
            tension: 0.4,
            yAxisID: 'y'
          }, {
            label: 'Memory MB',
            data: [],
            borderColor: 'rgb(59, 130, 246)', // Blue-500
            backgroundColor: 'rgba(59, 130, 246, 0.1)',
            tension: 0.4,
            yAxisID: 'y1'
          }, {
            label: 'Ops/sec',
            data: [],
            borderColor: 'rgb(16, 185, 129)', // Emerald-500
            backgroundColor: 'rgba(16, 185, 129, 0.1)',
            tension: 0.4,
            yAxisID: 'y2'
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          interaction: {
            mode: 'index',
            intersect: false
          },
          animation: {
            duration: 300
          },
          scales: {
            y: {
              type: 'linear',
              display: true,
              position: 'left',
              title: {
                display: true,
                text: 'CPU %'
              },
              max: 100
            },
            y1: {
              type: 'linear',
              display: true,
              position: 'right',
              title: {
                display: true,
                text: 'Memory MB'
              },
              grid: {
                drawOnChartArea: false
              }
            },
            y2: {
              type: 'linear',
              display: false,
              position: 'right'
            }
          },
          plugins: {
            legend: {
              display: true,
              position: 'top'
            },
            tooltip: {
              mode: 'index',
              intersect: false
            }
          }
        }
      });

      this.handleEvent('update-system-health', (data) => {
        // Keep last 20 data points
        if (this.chart.data.labels.length > 20) {
          this.chart.data.labels.shift();
          this.chart.data.datasets.forEach(dataset => dataset.data.shift());
        }

        this.chart.data.labels.push(data.timestamp);
        this.chart.data.datasets[0].data.push(data.cpu);
        this.chart.data.datasets[1].data.push(data.memory);
        this.chart.data.datasets[2].data.push(data.operations);
        this.chart.update('none'); // No animation for real-time updates
      });
    },

    destroyed() {
      if (this.chart) {
        this.chart.destroy();
      }
    }
  },

  /**
   * MCP System Chart
   * Real-time CPU and Memory usage for MCP coordination system
   */
  MCPSystemChart: {
    mounted() {
      const ctx = this.el.getContext('2d');

      this.chart = new Chart(ctx, {
        type: 'line',
        data: {
          labels: [],
          datasets: [{
            label: 'CPU %',
            data: [],
            borderColor: 'rgb(99, 102, 241)', // Indigo-500
            backgroundColor: 'rgba(99, 102, 241, 0.1)',
            tension: 0.4,
            fill: true,
            yAxisID: 'y'
          }, {
            label: 'Memory MB',
            data: [],
            borderColor: 'rgb(236, 72, 153)', // Pink-500
            backgroundColor: 'rgba(236, 72, 153, 0.1)',
            tension: 0.4,
            fill: true,
            yAxisID: 'y1'
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          interaction: {
            mode: 'index',
            intersect: false
          },
          scales: {
            y: {
              type: 'linear',
              display: true,
              position: 'left',
              beginAtZero: true,
              max: 100,
              title: {
                display: true,
                text: 'CPU %'
              }
            },
            y1: {
              type: 'linear',
              display: true,
              position: 'right',
              beginAtZero: true,
              title: {
                display: true,
                text: 'Memory MB'
              },
              grid: {
                drawOnChartArea: false
              }
            }
          },
          plugins: {
            legend: {
              display: true,
              position: 'top'
            },
            tooltip: {
              mode: 'index',
              intersect: false
            }
          }
        }
      });

      // Handle real-time updates from LiveView
      this.handleEvent('update-charts', (data) => {
        const chartData = data.data;

        // Format timestamps
        const labels = chartData.timestamps.map(ts => {
          const date = new Date(ts);
          return date.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit', second: '2-digit' });
        });

        this.chart.data.labels = labels;
        this.chart.data.datasets[0].data = chartData.cpu;
        this.chart.data.datasets[1].data = chartData.memory;
        this.chart.update('none'); // No animation for smoother real-time updates
      });
    },

    destroyed() {
      if (this.chart) {
        this.chart.destroy();
      }
    }
  },

  /**
   * MCP Activity Chart
   * Real-time agent and task activity tracking
   */
  MCPActivityChart: {
    mounted() {
      const ctx = this.el.getContext('2d');

      this.chart = new Chart(ctx, {
        type: 'line',
        data: {
          labels: [],
          datasets: [{
            label: 'Active Agents',
            data: [],
            borderColor: 'rgb(34, 197, 94)', // Green-500
            backgroundColor: 'rgba(34, 197, 94, 0.1)',
            tension: 0.4,
            fill: true
          }, {
            label: 'Queued Tasks',
            data: [],
            borderColor: 'rgb(251, 146, 60)', // Orange-500
            backgroundColor: 'rgba(251, 146, 60, 0.1)',
            tension: 0.4,
            fill: true
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          interaction: {
            mode: 'index',
            intersect: false
          },
          scales: {
            y: {
              beginAtZero: true,
              ticks: {
                precision: 0
              },
              title: {
                display: true,
                text: 'Count'
              }
            }
          },
          plugins: {
            legend: {
              display: true,
              position: 'top'
            },
            tooltip: {
              mode: 'index',
              intersect: false
            }
          }
        }
      });

      // Handle real-time updates from LiveView
      this.handleEvent('update-charts', (data) => {
        const chartData = data.data;

        // Format timestamps
        const labels = chartData.timestamps.map(ts => {
          const date = new Date(ts);
          return date.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit', second: '2-digit' });
        });

        this.chart.data.labels = labels;
        this.chart.data.datasets[0].data = chartData.agents;
        this.chart.data.datasets[1].data = chartData.tasks;
        this.chart.update('none'); // No animation for smoother real-time updates
      });
    },

    destroyed() {
      if (this.chart) {
        this.chart.destroy();
      }
    }
  },

  /**
   * Executions Chart
   * Real-time tool executions per minute tracking
   */
  ExecutionsChart: {
    mounted() {
      const ctx = this.el.getContext('2d');

      // Initialize data buffer for last 20 points
      this.dataBuffer = {
        labels: [],
        data: []
      };

      this.chart = new Chart(ctx, {
        type: 'line',
        data: {
          labels: [],
          datasets: [{
            label: 'Executions/min',
            data: [],
            borderColor: 'rgb(147, 51, 234)', // Purple-600
            backgroundColor: 'rgba(147, 51, 234, 0.1)',
            tension: 0.4,
            fill: true,
            borderWidth: 2
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          interaction: {
            mode: 'index',
            intersect: false
          },
          animation: {
            duration: 300
          },
          scales: {
            y: {
              beginAtZero: true,
              ticks: {
                precision: 0
              },
              title: {
                display: true,
                text: 'Executions/min'
              }
            },
            x: {
              display: true,
              title: {
                display: true,
                text: 'Time'
              }
            }
          },
          plugins: {
            legend: {
              display: true,
              position: 'top'
            },
            tooltip: {
              mode: 'index',
              intersect: false
            }
          }
        }
      });

      // Handle real-time updates from LiveView
      this.handleEvent('update_executions', (data) => {
        const now = new Date();
        const timeLabel = now.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit', second: '2-digit' });

        // Keep last 20 data points
        if (this.dataBuffer.labels.length >= 20) {
          this.dataBuffer.labels.shift();
          this.dataBuffer.data.shift();
        }

        this.dataBuffer.labels.push(timeLabel);
        this.dataBuffer.data.push(data.executions);

        this.chart.data.labels = this.dataBuffer.labels;
        this.chart.data.datasets[0].data = this.dataBuffer.data;
        this.chart.update('none'); // No animation for smoother real-time updates
      });
    },

    destroyed() {
      if (this.chart) {
        this.chart.destroy();
      }
    }
  },

  /**
   * Events Chart
   * Real-time PubSub event stream activity tracking
   */
  EventsChart: {
    mounted() {
      const ctx = this.el.getContext('2d');

      // Initialize data buffer for last 20 points
      this.dataBuffer = {
        labels: [],
        data: []
      };

      this.chart = new Chart(ctx, {
        type: 'line',
        data: {
          labels: [],
          datasets: [{
            label: 'Events/sec',
            data: [],
            borderColor: 'rgb(245, 158, 11)', // Amber-600
            backgroundColor: 'rgba(245, 158, 11, 0.1)',
            tension: 0.4,
            fill: true,
            borderWidth: 2
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          interaction: {
            mode: 'index',
            intersect: false
          },
          animation: {
            duration: 300
          },
          scales: {
            y: {
              beginAtZero: true,
              ticks: {
                precision: 0
              },
              title: {
                display: true,
                text: 'Events/sec'
              }
            },
            x: {
              display: true,
              title: {
                display: true,
                text: 'Time'
              }
            }
          },
          plugins: {
            legend: {
              display: true,
              position: 'top'
            },
            tooltip: {
              mode: 'index',
              intersect: false
            }
          }
        }
      });

      // Handle real-time updates from LiveView
      this.handleEvent('update_events', (data) => {
        const now = new Date();
        const timeLabel = now.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit', second: '2-digit' });

        // Keep last 20 data points
        if (this.dataBuffer.labels.length >= 20) {
          this.dataBuffer.labels.shift();
          this.dataBuffer.data.shift();
        }

        this.dataBuffer.labels.push(timeLabel);
        this.dataBuffer.data.push(data.events);

        this.chart.data.labels = this.dataBuffer.labels;
        this.chart.data.datasets[0].data = this.dataBuffer.data;
        this.chart.update('none'); // No animation for smoother real-time updates
      });
    },

    destroyed() {
      if (this.chart) {
        this.chart.destroy();
      }
    }
  }
};

export default MCPHooks;
