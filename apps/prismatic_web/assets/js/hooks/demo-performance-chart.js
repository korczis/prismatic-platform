/**
 * Demo Performance Chart Hook - Chart.js integration for One-Click Demo Run
 *
 * Handles real-time visualization of demo execution performance metrics:
 * - Task Success (green bars) - 0-100 scale
 * - Response Coherence (blue bars) - 0-100 scale
 * - Latency P95 (amber line) - milliseconds scale with dual Y-axis
 *
 * Features:
 * - Responsive design with mobile-first layout
 * - Real-time data updates via LiveView events
 * - Dual Y-axis for different metric scales
 * - Professional color scheme matching Flowbite design system
 * - Smooth animations and transitions
 */

import Chart from 'chart.js/auto';

export const DemoPerformanceChart = {
  mounted() {
    this.initChart();

    // Handle initial data load
    const initialData = this.el.dataset.heatmap;
    if (initialData) {
      try {
        const data = JSON.parse(initialData);
        this.updateChart(data);
      } catch (error) {
        console.warn('Failed to parse initial heatmap data:', error);
      }
    }

    // Handle real-time chart updates from LiveView
    this.handleEvent('update_chart', (payload) => {
      this.updateChart(payload.data);
    });
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  },

  initChart() {
    const ctx = this.el.getContext('2d');

    this.chart = new Chart(ctx, {
      type: 'bar',
      data: {
        labels: [],
        datasets: [
          {
            label: 'Task Success',
            data: [],
            backgroundColor: 'rgba(16, 185, 129, 0.8)',
            borderColor: 'rgb(16, 185, 129)',
            borderWidth: 1,
            type: 'bar',
            yAxisID: 'y'
          },
          {
            label: 'Response Coherence',
            data: [],
            backgroundColor: 'rgba(59, 130, 246, 0.8)',
            borderColor: 'rgb(59, 130, 246)',
            borderWidth: 1,
            type: 'bar',
            yAxisID: 'y'
          },
          {
            label: 'Latency (P95 ms)',
            data: [],
            backgroundColor: 'rgba(245, 158, 11, 0.8)',
            borderColor: 'rgb(245, 158, 11)',
            borderWidth: 2,
            type: 'line',
            fill: false,
            tension: 0.4,
            yAxisID: 'y1'
          }
        ]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        interaction: {
          mode: 'index',
          intersect: false,
        },
        plugins: {
          title: {
            display: true,
            text: 'Demo Performance Metrics',
            font: {
              size: 16,
              weight: 'bold'
            },
            color: '#1f2937'
          },
          legend: {
            position: 'top',
            labels: {
              usePointStyle: true,
              padding: 20,
              font: {
                size: 12
              }
            }
          },
          tooltip: {
            callbacks: {
              label: function(context) {
                const label = context.dataset.label || '';
                const value = context.parsed.y;

                if (label.includes('Latency')) {
                  return `${label}: ${value}ms`;
                } else {
                  return `${label}: ${value}/100`;
                }
              }
            }
          }
        },
        scales: {
          x: {
            display: true,
            title: {
              display: true,
              text: 'Execution Run',
              font: {
                weight: 'bold'
              }
            },
            grid: {
              display: false
            }
          },
          y: {
            type: 'linear',
            display: true,
            position: 'left',
            min: 0,
            max: 100,
            title: {
              display: true,
              text: 'Score (0-100)',
              font: {
                weight: 'bold'
              },
              color: '#1f2937'
            },
            grid: {
              color: '#e5e7eb'
            },
            ticks: {
              callback: function(value) {
                return value + '/100';
              }
            }
          },
          y1: {
            type: 'linear',
            display: true,
            position: 'right',
            title: {
              display: true,
              text: 'Latency (ms)',
              font: {
                weight: 'bold'
              },
              color: '#f59e0b'
            },
            grid: {
              drawOnChartArea: false, // Only want grid lines for one axis
            },
            ticks: {
              callback: function(value) {
                return value + 'ms';
              }
            }
          }
        },
        animation: {
          duration: 750,
          easing: 'easeInOutQuart'
        }
      }
    });
  },

  updateChart(chartData) {
    if (!this.chart || !chartData) return;

    try {
      // Update chart data
      this.chart.data.labels = chartData.labels || [];

      if (chartData.datasets) {
        chartData.datasets.forEach((newDataset, index) => {
          if (this.chart.data.datasets[index]) {
            this.chart.data.datasets[index].data = newDataset.data || [];
          }
        });
      }

      // Apply any updated options
      if (chartData.options) {
        Object.assign(this.chart.options, chartData.options);
      }

      // Update chart with smooth animation
      this.chart.update('active');

    } catch (error) {
      console.error('Failed to update demo performance chart:', error);
    }
  }
};