// Intelligence Dashboard Chart Hooks
// Provides Chart.js hooks for the four intelligence LiveView dashboards:
// - QualityPredictionChart: Quality score trend with ML prediction overlay
// - DebtVelocityChart: Architecture debt accumulation vs payoff rate
// - IntegrationMapChart: Application integration dependency visualization
// - LatencyHeatmapChart: Cross-app communication latency matrix
// - HealingTimelineChart: Self-healing operations timeline

import Chart from 'chart.js/auto';

// ============================================================================
// Quality Prediction Engine Chart
// ============================================================================

export const QualityPredictionChart = {
  mounted() {
    this.initChart();
    this.handleEvent('update-quality-prediction', (data) => {
      this.updateChart(data);
    });
  },

  initChart() {
    const data = JSON.parse(this.el.dataset.chartData || '{}');
    const ctx = this.el.getContext('2d');

    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: data.labels || [],
        datasets: [
          {
            label: 'Actual Score',
            data: data.actual || [],
            borderColor: 'rgb(59, 130, 246)',
            backgroundColor: 'rgba(59, 130, 246, 0.1)',
            fill: false,
            tension: 0.3,
            pointRadius: 2,
            borderWidth: 2
          },
          {
            label: 'Predicted',
            data: data.predicted || [],
            borderColor: 'rgb(168, 85, 247)',
            borderDash: [5, 5],
            fill: false,
            tension: 0.3,
            pointRadius: 0,
            borderWidth: 2
          },
          {
            label: 'Confidence Upper',
            data: data.confidence_upper || [],
            borderColor: 'rgba(59, 130, 246, 0.2)',
            backgroundColor: 'rgba(59, 130, 246, 0.05)',
            fill: '+1',
            tension: 0.3,
            pointRadius: 0,
            borderWidth: 1
          },
          {
            label: 'Confidence Lower',
            data: data.confidence_lower || [],
            borderColor: 'rgba(59, 130, 246, 0.2)',
            fill: false,
            tension: 0.3,
            pointRadius: 0,
            borderWidth: 1
          }
        ]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        interaction: { intersect: false, mode: 'index' },
        plugins: {
          legend: {
            position: 'top',
            labels: { usePointStyle: true, padding: 15 }
          },
          tooltip: {
            callbacks: {
              label: (ctx) => `${ctx.dataset.label}: ${ctx.parsed.y}/100`
            }
          }
        },
        scales: {
          y: {
            min: 0,
            max: 100,
            title: { display: true, text: 'Quality Score' },
            grid: { color: 'rgba(0, 0, 0, 0.05)' }
          },
          x: { grid: { display: false } }
        }
      }
    });
  },

  updateChart(data) {
    if (!this.chart) return;
    if (data.score !== undefined) {
      const dataset = this.chart.data.datasets[0];
      dataset.data.push(data.score);
      if (dataset.data.length > 24) dataset.data.shift();
    }
    if (data.predicted !== undefined) {
      const dataset = this.chart.data.datasets[1];
      dataset.data.push(data.predicted);
      if (dataset.data.length > 24) dataset.data.shift();
    }
    this.chart.update('none');
  },

  destroyed() {
    if (this.chart) this.chart.destroy();
  }
};

// ============================================================================
// Architecture Debt Velocity Chart
// ============================================================================

export const DebtVelocityChart = {
  mounted() {
    this.initChart();
  },

  initChart() {
    const data = JSON.parse(this.el.dataset.chartData || '{}');
    const ctx = this.el.getContext('2d');

    this.chart = new Chart(ctx, {
      type: 'bar',
      data: {
        labels: data.labels || [],
        datasets: [
          {
            label: 'Accumulated',
            data: data.accumulated || [],
            backgroundColor: 'rgba(239, 68, 68, 0.7)',
            borderColor: 'rgb(239, 68, 68)',
            borderWidth: 1
          },
          {
            label: 'Resolved',
            data: data.resolved || [],
            backgroundColor: 'rgba(34, 197, 94, 0.7)',
            borderColor: 'rgb(34, 197, 94)',
            borderWidth: 1
          },
          {
            label: 'Net Change',
            data: data.net || [],
            type: 'line',
            borderColor: 'rgb(59, 130, 246)',
            backgroundColor: 'rgba(59, 130, 246, 0.1)',
            fill: true,
            tension: 0.4,
            pointRadius: 3,
            borderWidth: 2,
            yAxisID: 'y1'
          }
        ]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        interaction: { intersect: false, mode: 'index' },
        plugins: {
          legend: {
            position: 'top',
            labels: { usePointStyle: true, padding: 15 }
          }
        },
        scales: {
          y: {
            position: 'left',
            title: { display: true, text: 'Items' },
            grid: { color: 'rgba(0, 0, 0, 0.05)' }
          },
          y1: {
            position: 'right',
            title: { display: true, text: 'Net Change' },
            grid: { drawOnChartArea: false }
          },
          x: { grid: { display: false } }
        }
      }
    });
  },

  destroyed() {
    if (this.chart) this.chart.destroy();
  }
};

// ============================================================================
// Integration Map Chart (Bubble/Network visualization)
// ============================================================================

export const IntegrationMapChart = {
  mounted() {
    this.initChart();
  },

  initChart() {
    const data = JSON.parse(this.el.dataset.chartData || '{}');
    const ctx = this.el.getContext('2d');

    const nodes = data.nodes || [];
    const edges = data.edges || [];

    const groupColors = {
      frontend: 'rgba(59, 130, 246, 0.8)',
      gateway: 'rgba(168, 85, 247, 0.8)',
      core: 'rgba(34, 197, 94, 0.8)',
      data: 'rgba(245, 158, 11, 0.8)',
      ai: 'rgba(236, 72, 153, 0.8)',
      security: 'rgba(239, 68, 68, 0.8)'
    };

    // Position nodes in a circle
    const centerX = 200;
    const centerY = 150;
    const radius = 120;
    const nodePositions = {};

    nodes.forEach((node, i) => {
      const angle = (2 * Math.PI * i) / nodes.length - Math.PI / 2;
      nodePositions[node.id] = {
        x: centerX + radius * Math.cos(angle),
        y: centerY + radius * Math.sin(angle)
      };
    });

    // Convert to bubble chart data
    const bubbleData = nodes.map(node => ({
      x: nodePositions[node.id].x,
      y: nodePositions[node.id].y,
      r: 15,
      label: node.label,
      group: node.group
    }));

    // Group by color for datasets
    const groups = {};
    bubbleData.forEach(b => {
      if (!groups[b.group]) groups[b.group] = [];
      groups[b.group].push(b);
    });

    const datasets = Object.entries(groups).map(([group, points]) => ({
      label: group,
      data: points,
      backgroundColor: groupColors[group] || 'rgba(107, 114, 128, 0.8)',
      borderColor: 'white',
      borderWidth: 2
    }));

    this.chart = new Chart(ctx, {
      type: 'bubble',
      data: { datasets },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          legend: { position: 'top', labels: { usePointStyle: true } },
          tooltip: {
            callbacks: {
              label: (ctx) => {
                const point = ctx.raw;
                return point.label || ctx.dataset.label;
              }
            }
          }
        },
        scales: {
          x: { display: false, min: 0, max: 400 },
          y: { display: false, min: 0, max: 300 }
        }
      },
      plugins: [{
        id: 'connectionLines',
        beforeDatasetsDraw: (chart) => {
          const chartCtx = chart.ctx;
          chartCtx.save();
          edges.forEach(edge => {
            const sourcePos = nodePositions[edge.source];
            const targetPos = nodePositions[edge.target];
            if (sourcePos && targetPos) {
              const sx = chart.scales.x.getPixelForValue(sourcePos.x);
              const sy = chart.scales.y.getPixelForValue(sourcePos.y);
              const tx = chart.scales.x.getPixelForValue(targetPos.x);
              const ty = chart.scales.y.getPixelForValue(targetPos.y);

              chartCtx.beginPath();
              chartCtx.moveTo(sx, sy);
              chartCtx.lineTo(tx, ty);
              chartCtx.strokeStyle = `rgba(107, 114, 128, ${0.1 + (edge.weight || 1) * 0.05})`;
              chartCtx.lineWidth = (edge.weight || 1) * 0.5;
              chartCtx.stroke();
            }
          });
          chartCtx.restore();
        }
      }]
    });
  },

  destroyed() {
    if (this.chart) this.chart.destroy();
  }
};

// ============================================================================
// Latency Heatmap Chart
// ============================================================================

export const LatencyHeatmapChart = {
  mounted() {
    this.initChart();
  },

  initChart() {
    const data = JSON.parse(this.el.dataset.chartData || '{}');
    const ctx = this.el.getContext('2d');
    const apps = data.apps || [];
    const matrix = data.matrix || [];

    // Flatten matrix into bar chart data
    const labels = [];
    const values = [];
    const colors = [];

    apps.forEach((source, i) => {
      apps.forEach((target, j) => {
        if (i !== j) {
          labels.push(`${source} -> ${target}`);
          const latency = (matrix[i] && matrix[i][j]) || 0;
          values.push(latency);
          colors.push(
            latency <= 5 ? 'rgba(34, 197, 94, 0.7)' :
            latency <= 10 ? 'rgba(59, 130, 246, 0.7)' :
            latency <= 20 ? 'rgba(245, 158, 11, 0.7)' :
            'rgba(239, 68, 68, 0.7)'
          );
        }
      });
    });

    this.chart = new Chart(ctx, {
      type: 'bar',
      data: {
        labels: labels.slice(0, 15),
        datasets: [{
          label: 'Latency (ms)',
          data: values.slice(0, 15),
          backgroundColor: colors.slice(0, 15),
          borderWidth: 0
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        indexAxis: 'y',
        plugins: {
          legend: { display: false },
          tooltip: {
            callbacks: {
              label: (ctx) => `${ctx.parsed.x}ms`
            }
          }
        },
        scales: {
          x: {
            title: { display: true, text: 'Latency (ms)' },
            grid: { color: 'rgba(0, 0, 0, 0.05)' }
          },
          y: {
            grid: { display: false },
            ticks: { font: { size: 10 } }
          }
        }
      }
    });
  },

  destroyed() {
    if (this.chart) this.chart.destroy();
  }
};

// ============================================================================
// Healing Timeline Chart
// ============================================================================

export const HealingTimelineChart = {
  mounted() {
    this.initChart();
  },

  initChart() {
    const data = JSON.parse(this.el.dataset.chartData || '{}');
    const ctx = this.el.getContext('2d');

    this.chart = new Chart(ctx, {
      type: 'bar',
      data: {
        labels: data.labels || [],
        datasets: [
          {
            label: 'Successful',
            data: data.successful || [],
            backgroundColor: 'rgba(34, 197, 94, 0.7)',
            borderColor: 'rgb(34, 197, 94)',
            borderWidth: 1,
            stack: 'operations'
          },
          {
            label: 'Failed',
            data: data.failed || [],
            backgroundColor: 'rgba(239, 68, 68, 0.7)',
            borderColor: 'rgb(239, 68, 68)',
            borderWidth: 1,
            stack: 'operations'
          },
          {
            label: 'Queued',
            data: data.queued || [],
            type: 'line',
            borderColor: 'rgb(245, 158, 11)',
            backgroundColor: 'rgba(245, 158, 11, 0.1)',
            fill: true,
            tension: 0.4,
            pointRadius: 3,
            borderWidth: 2
          }
        ]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        interaction: { intersect: false, mode: 'index' },
        plugins: {
          legend: {
            position: 'top',
            labels: { usePointStyle: true, padding: 15 }
          }
        },
        scales: {
          y: {
            stacked: false,
            title: { display: true, text: 'Operations' },
            grid: { color: 'rgba(0, 0, 0, 0.05)' }
          },
          x: { grid: { display: false } }
        }
      }
    });
  },

  destroyed() {
    if (this.chart) this.chart.destroy();
  }
};

// ============================================================================
// Debt Accumulation Trend Chart
// ============================================================================

export const DebtTrendChart = {
  mounted() {
    this.initChart();
  },

  initChart() {
    const data = JSON.parse(this.el.dataset.chartData || '{}');
    const ctx = this.el.getContext('2d');

    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: data.labels || [],
        datasets: [
          {
            label: 'Total Debt',
            data: data.total_debt || [],
            borderColor: 'rgb(239, 68, 68)',
            backgroundColor: 'rgba(239, 68, 68, 0.1)',
            fill: true,
            tension: 0.4,
            pointRadius: 3,
            borderWidth: 2
          },
          {
            label: 'Resolved',
            data: data.resolved || [],
            borderColor: 'rgb(34, 197, 94)',
            backgroundColor: 'rgba(34, 197, 94, 0.1)',
            fill: true,
            tension: 0.4,
            pointRadius: 3,
            borderWidth: 2,
            yAxisID: 'y1'
          }
        ]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        interaction: { intersect: false, mode: 'index' },
        plugins: {
          legend: {
            position: 'top',
            labels: { usePointStyle: true, padding: 15 }
          },
          tooltip: {
            callbacks: {
              label: (ctx) => `${ctx.dataset.label}: ${ctx.parsed.y} items`
            }
          }
        },
        scales: {
          y: {
            position: 'left',
            title: { display: true, text: 'Total Debt Items' },
            grid: { color: 'rgba(0, 0, 0, 0.05)' },
            beginAtZero: true
          },
          y1: {
            position: 'right',
            title: { display: true, text: 'Resolved per Period' },
            grid: { drawOnChartArea: false },
            beginAtZero: true
          },
          x: { grid: { display: false } }
        }
      }
    });
  },

  destroyed() {
    if (this.chart) this.chart.destroy();
  }
};
