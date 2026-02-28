/**
 * HAWKEYE Chart Hooks
 *
 * Chart.js-based visualization hooks for the HAWKEYE Visitor Intelligence Dashboard.
 * Provides real-time data visualization with automatic updates and responsive design.
 *
 * @module hawkeye-charts
 * @version 1.0.0
 * @author Prismatic Platform
 */

/**
 * LineChart Hook
 * Renders a line chart with real-time data updates.
 * Supports multiple datasets, custom colors, and interactive tooltips.
 */
export const LineChart = {
  mounted() {
    console.debug('[HAWKEYE] Mounting LineChart:', this.el.id);
    this.initChart();

    // Listen for data updates from LiveView
    this.handleEvent('update_line_chart', (data) => {
      this.updateChart(data);
    });
  },

  updated() {
    const chartData = this.el.dataset.chartData;
    if (chartData && this.chart) {
      try {
        const data = JSON.parse(chartData);
        this.updateChart(data);
      } catch (e) {
        console.error('[HAWKEYE] Failed to parse chart data:', e);
      }
    }
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
      this.chart = null;
    }
  },

  initChart() {
    const canvas = this.el.querySelector('canvas') || this.el;
    if (!canvas.getContext) {
      console.error('[HAWKEYE] No canvas element found');
      return;
    }

    const ctx = canvas.getContext('2d');
    const chartData = this.el.dataset.chartData;
    let data = { labels: [], datasets: [] };

    if (chartData) {
      try {
        data = JSON.parse(chartData);
      } catch (e) {
        console.error('[HAWKEYE] Failed to parse initial chart data:', e);
      }
    }

    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: data.labels || [],
        datasets: this.formatDatasets(data.datasets || [])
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
              usePointStyle: true,
              padding: 15,
              font: { size: 12 }
            }
          },
          tooltip: {
            backgroundColor: 'rgba(17, 24, 39, 0.9)',
            titleFont: { size: 13, weight: 'bold' },
            bodyFont: { size: 12 },
            padding: 12,
            cornerRadius: 8
          }
        },
        scales: {
          x: {
            grid: { display: false },
            ticks: { maxRotation: 45, minRotation: 0 }
          },
          y: {
            beginAtZero: true,
            grid: { color: 'rgba(156, 163, 175, 0.2)' }
          }
        },
        animation: {
          duration: 300
        }
      }
    });
  },

  formatDatasets(datasets) {
    const colors = [
      { border: '#3B82F6', bg: 'rgba(59, 130, 246, 0.1)' },
      { border: '#10B981', bg: 'rgba(16, 185, 129, 0.1)' },
      { border: '#8B5CF6', bg: 'rgba(139, 92, 246, 0.1)' },
      { border: '#F59E0B', bg: 'rgba(245, 158, 11, 0.1)' },
      { border: '#EF4444', bg: 'rgba(239, 68, 68, 0.1)' }
    ];

    return datasets.map((ds, i) => ({
      label: ds.label || `Dataset ${i + 1}`,
      data: ds.data || [],
      borderColor: ds.borderColor || colors[i % colors.length].border,
      backgroundColor: ds.backgroundColor || colors[i % colors.length].bg,
      borderWidth: ds.borderWidth || 2,
      fill: ds.fill !== undefined ? ds.fill : true,
      tension: ds.tension || 0.4,
      pointRadius: ds.pointRadius || 3,
      pointHoverRadius: ds.pointHoverRadius || 6
    }));
  },

  updateChart(data) {
    if (!this.chart) return;

    this.chart.data.labels = data.labels || [];
    this.chart.data.datasets = this.formatDatasets(data.datasets || []);
    this.chart.update('none');
  }
};

/**
 * PieChart Hook
 * Renders a pie chart with interactive segments and legend.
 */
export const PieChart = {
  mounted() {
    console.debug('[HAWKEYE] Mounting PieChart:', this.el.id);
    this.initChart();

    this.handleEvent('update_pie_chart', (data) => {
      this.updateChart(data);
    });
  },

  updated() {
    const chartData = this.el.dataset.chartData;
    if (chartData && this.chart) {
      try {
        const data = JSON.parse(chartData);
        this.updateChart(data);
      } catch (e) {
        console.error('[HAWKEYE] Failed to parse pie chart data:', e);
      }
    }
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
      this.chart = null;
    }
  },

  initChart() {
    const canvas = this.el.querySelector('canvas') || this.el;
    if (!canvas.getContext) return;

    const ctx = canvas.getContext('2d');
    const chartData = this.el.dataset.chartData;
    let data = { labels: [], values: [] };

    if (chartData) {
      try {
        data = JSON.parse(chartData);
      } catch (e) {
        console.error('[HAWKEYE] Failed to parse initial pie chart data:', e);
      }
    }

    this.chart = new Chart(ctx, {
      type: 'pie',
      data: {
        labels: data.labels || [],
        datasets: [{
          data: data.values || [],
          backgroundColor: this.getDefaultColors(),
          borderWidth: 2,
          borderColor: '#ffffff'
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          legend: {
            position: 'right',
            labels: {
              padding: 15,
              usePointStyle: true,
              font: { size: 12 }
            }
          },
          tooltip: {
            backgroundColor: 'rgba(17, 24, 39, 0.9)',
            padding: 12,
            cornerRadius: 8,
            callbacks: {
              label: function(context) {
                const total = context.dataset.data.reduce((a, b) => a + b, 0);
                const percentage = ((context.raw / total) * 100).toFixed(1);
                return `${context.label}: ${context.raw} (${percentage}%)`;
              }
            }
          }
        },
        animation: {
          animateRotate: true,
          animateScale: true
        }
      }
    });
  },

  getDefaultColors() {
    return [
      '#3B82F6', '#10B981', '#8B5CF6', '#F59E0B', '#EF4444',
      '#06B6D4', '#EC4899', '#84CC16', '#F97316', '#6366F1'
    ];
  },

  updateChart(data) {
    if (!this.chart) return;

    this.chart.data.labels = data.labels || [];
    this.chart.data.datasets[0].data = data.values || [];
    this.chart.update('none');
  }
};

/**
 * DoughnutChart Hook
 * Renders a doughnut chart with center text option.
 */
export const DoughnutChart = {
  mounted() {
    console.debug('[HAWKEYE] Mounting DoughnutChart:', this.el.id);
    this.initChart();

    this.handleEvent('update_doughnut_chart', (data) => {
      this.updateChart(data);
    });
  },

  updated() {
    const chartData = this.el.dataset.chartData;
    if (chartData && this.chart) {
      try {
        const data = JSON.parse(chartData);
        this.updateChart(data);
      } catch (e) {
        console.error('[HAWKEYE] Failed to parse doughnut chart data:', e);
      }
    }
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
      this.chart = null;
    }
  },

  initChart() {
    const canvas = this.el.querySelector('canvas') || this.el;
    if (!canvas.getContext) return;

    const ctx = canvas.getContext('2d');
    const chartData = this.el.dataset.chartData;
    let data = { labels: [], values: [], centerText: '' };

    if (chartData) {
      try {
        data = JSON.parse(chartData);
      } catch (e) {
        console.error('[HAWKEYE] Failed to parse initial doughnut chart data:', e);
      }
    }

    const centerText = data.centerText || '';

    this.chart = new Chart(ctx, {
      type: 'doughnut',
      data: {
        labels: data.labels || [],
        datasets: [{
          data: data.values || [],
          backgroundColor: this.getDefaultColors(),
          borderWidth: 2,
          borderColor: '#ffffff'
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        cutout: '65%',
        plugins: {
          legend: {
            position: 'bottom',
            labels: {
              padding: 15,
              usePointStyle: true,
              font: { size: 11 }
            }
          },
          tooltip: {
            backgroundColor: 'rgba(17, 24, 39, 0.9)',
            padding: 12,
            cornerRadius: 8
          }
        },
        animation: {
          animateRotate: true,
          animateScale: true
        }
      },
      plugins: centerText ? [this.getCenterTextPlugin(centerText)] : []
    });
  },

  getCenterTextPlugin(text) {
    return {
      id: 'centerText',
      afterDraw: (chart) => {
        const { ctx, chartArea: { left, top, width, height } } = chart;
        ctx.save();
        ctx.font = 'bold 16px Inter, system-ui, sans-serif';
        ctx.fillStyle = '#374151';
        ctx.textAlign = 'center';
        ctx.textBaseline = 'middle';
        ctx.fillText(text, left + width / 2, top + height / 2);
        ctx.restore();
      }
    };
  },

  getDefaultColors() {
    return [
      '#3B82F6', '#10B981', '#8B5CF6', '#F59E0B', '#EF4444',
      '#06B6D4', '#EC4899', '#84CC16', '#F97316', '#6366F1'
    ];
  },

  updateChart(data) {
    if (!this.chart) return;

    this.chart.data.labels = data.labels || [];
    this.chart.data.datasets[0].data = data.values || [];
    this.chart.update('none');
  }
};

/**
 * IntentGauge Hook
 * Renders a gauge chart for intent score visualization.
 */
export const IntentGauge = {
  mounted() {
    console.debug('[HAWKEYE] Mounting IntentGauge:', this.el.id);
    this.initChart();

    this.handleEvent('update_intent_gauge', (data) => {
      this.updateChart(data);
    });
  },

  updated() {
    const score = parseFloat(this.el.dataset.score || 0);
    if (this.chart) {
      this.updateChart({ score });
    }
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
      this.chart = null;
    }
  },

  initChart() {
    const canvas = this.el.querySelector('canvas') || this.el;
    if (!canvas.getContext) return;

    const ctx = canvas.getContext('2d');
    const score = parseFloat(this.el.dataset.score || 0);

    this.chart = new Chart(ctx, {
      type: 'doughnut',
      data: {
        datasets: [{
          data: [score, 100 - score],
          backgroundColor: [this.getScoreColor(score), '#E5E7EB'],
          borderWidth: 0
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        cutout: '75%',
        rotation: -90,
        circumference: 180,
        plugins: {
          legend: { display: false },
          tooltip: { enabled: false }
        }
      },
      plugins: [this.getCenterTextPlugin(score)]
    });
  },

  getScoreColor(score) {
    if (score >= 75) return '#10B981';
    if (score >= 50) return '#3B82F6';
    if (score >= 25) return '#F59E0B';
    return '#EF4444';
  },

  getCenterTextPlugin(score) {
    const color = this.getScoreColor(score);
    return {
      id: 'centerText',
      afterDraw: (chart) => {
        const { ctx, chartArea: { left, top, width, height } } = chart;
        ctx.save();
        ctx.font = 'bold 24px Inter, system-ui, sans-serif';
        ctx.fillStyle = color;
        ctx.textAlign = 'center';
        ctx.textBaseline = 'middle';
        ctx.fillText(`${Math.round(score)}%`, left + width / 2, top + height * 0.65);
        ctx.font = '12px Inter, system-ui, sans-serif';
        ctx.fillStyle = '#6B7280';
        ctx.fillText('Intent Score', left + width / 2, top + height * 0.85);
        ctx.restore();
      }
    };
  },

  updateChart(data) {
    if (!this.chart) return;

    const score = data.score || 0;
    this.chart.data.datasets[0].data = [score, 100 - score];
    this.chart.data.datasets[0].backgroundColor = [this.getScoreColor(score), '#E5E7EB'];
    this.chart.options.plugins = [this.getCenterTextPlugin(score)];
    this.chart.update('none');
  }
};

/**
 * SessionTimelineChart Hook
 * Renders a timeline of visitor sessions with engagement data.
 */
export const SessionTimelineChart = {
  mounted() {
    console.debug('[HAWKEYE] Mounting SessionTimelineChart:', this.el.id);
    this.initChart();

    this.handleEvent('update_session_timeline', (data) => {
      this.updateChart(data);
    });
  },

  updated() {
    const timelineData = this.el.dataset.timeline;
    if (timelineData && this.chart) {
      try {
        const data = JSON.parse(timelineData);
        this.updateChart(data);
      } catch (e) {
        console.error('[HAWKEYE] Failed to parse timeline data:', e);
      }
    }
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
      this.chart = null;
    }
  },

  initChart() {
    const canvas = this.el.querySelector('canvas') || this.el;
    if (!canvas.getContext) return;

    const ctx = canvas.getContext('2d');
    const timelineData = this.el.dataset.timeline;
    let data = [];

    if (timelineData) {
      try {
        data = JSON.parse(timelineData);
      } catch (e) {
        console.error('[HAWKEYE] Failed to parse initial timeline data:', e);
      }
    }

    const labels = data.map(d => this.formatTime(d.timestamp || d.bucket_time));
    const pageviews = data.map(d => d.pageviews || d.visitor_count || 0);
    const engagement = data.map(d => (d.engagement || d.avg_engagement || 0) * 100);

    this.chart = new Chart(ctx, {
      type: 'bar',
      data: {
        labels: labels,
        datasets: [
          {
            label: 'Page Views',
            data: pageviews,
            backgroundColor: 'rgba(59, 130, 246, 0.8)',
            borderRadius: 4,
            yAxisID: 'y'
          },
          {
            type: 'line',
            label: 'Engagement %',
            data: engagement,
            borderColor: '#10B981',
            backgroundColor: 'rgba(16, 185, 129, 0.1)',
            borderWidth: 2,
            fill: false,
            tension: 0.4,
            pointRadius: 3,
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
            labels: { usePointStyle: true }
          },
          tooltip: {
            backgroundColor: 'rgba(17, 24, 39, 0.9)',
            padding: 12,
            cornerRadius: 8
          }
        },
        scales: {
          x: {
            grid: { display: false }
          },
          y: {
            type: 'linear',
            position: 'left',
            title: { display: true, text: 'Page Views' },
            beginAtZero: true
          },
          y2: {
            type: 'linear',
            position: 'right',
            title: { display: true, text: 'Engagement %' },
            min: 0,
            max: 100,
            grid: { drawOnChartArea: false }
          }
        }
      }
    });
  },

  formatTime(timestamp) {
    if (!timestamp) return '';
    const date = new Date(timestamp);
    return date.toLocaleTimeString('en-US', { hour: 'numeric', minute: '2-digit', hour12: true });
  },

  updateChart(data) {
    if (!this.chart) return;

    const labels = data.map(d => this.formatTime(d.timestamp || d.bucket_time));
    const pageviews = data.map(d => d.pageviews || d.visitor_count || 0);
    const engagement = data.map(d => (d.engagement || d.avg_engagement || 0) * 100);

    this.chart.data.labels = labels;
    this.chart.data.datasets[0].data = pageviews;
    this.chart.data.datasets[1].data = engagement;
    this.chart.update('none');
  }
};

// Export all hooks as default
export default {
  LineChart,
  PieChart,
  DoughnutChart,
  IntentGauge,
  SessionTimelineChart
};
