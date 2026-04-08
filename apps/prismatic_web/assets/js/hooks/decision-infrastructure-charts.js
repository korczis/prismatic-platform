// Decision Infrastructure Dashboard Chart Hooks
// Provides Chart.js hooks for the Decision Infrastructure LiveView:
// - InfraPipelineChart: Horizontal bar chart for pipeline stage throughput
// - InfraScoreRadar: Radar chart for multi-dimension scoring
// - InfraConfidenceGauge: Doughnut chart used as confidence gauge
// - InfraTimelineChart: Line chart for time series data

import {
  Chart,
  BarController,
  BarElement,
  RadarController,
  RadialLinearScale,
  DoughnutController,
  ArcElement,
  LineController,
  LineElement,
  PointElement,
  LinearScale,
  CategoryScale,
  TimeScale,
  Filler,
  Legend,
  Tooltip
} from 'chart.js';
import 'chartjs-adapter-date-fns';

Chart.register(
  BarController,
  BarElement,
  RadarController,
  RadialLinearScale,
  DoughnutController,
  ArcElement,
  LineController,
  LineElement,
  PointElement,
  LinearScale,
  CategoryScale,
  TimeScale,
  Filler,
  Legend,
  Tooltip
);

// Shared dark theme constants
const DARK = {
  gridColor: 'rgba(255, 255, 255, 0.05)',
  textColor: 'rgba(255, 255, 255, 0.7)',
  tooltipBg: 'rgba(17, 24, 39, 0.9)',
  tooltipTitle: '#f3f4f6',
  tooltipBody: '#d1d5db',
  tooltipBorder: 'rgba(255, 255, 255, 0.1)',
  fontFamily: 'Inter, system-ui, sans-serif'
};

/**
 * Returns shared tooltip configuration for dark theme.
 * @returns {Object} Chart.js tooltip plugin config
 */
function darkTooltip() {
  return {
    backgroundColor: DARK.tooltipBg,
    titleColor: DARK.tooltipTitle,
    bodyColor: DARK.tooltipBody,
    borderColor: DARK.tooltipBorder,
    borderWidth: 1,
    padding: 10,
    cornerRadius: 8,
    displayColors: true,
    titleFont: { family: DARK.fontFamily },
    bodyFont: { family: DARK.fontFamily }
  };
}

/**
 * Returns a confidence color based on value thresholds.
 * Red < 0.5 < Amber < 0.7 < Green
 * @param {number} value - Confidence value between 0 and 1
 * @returns {string} CSS color string
 */
function confidenceColor(value) {
  if (value < 0.5) {
    return 'rgb(239, 68, 68)';
  }
  if (value < 0.7) {
    return 'rgb(245, 158, 11)';
  }
  return 'rgb(34, 197, 94)';
}

// Default series colors for timeline chart
const SERIES_COLORS = [
  'rgb(59, 130, 246)',
  'rgb(168, 85, 247)',
  'rgb(34, 197, 94)',
  'rgb(245, 158, 11)',
  'rgb(239, 68, 68)',
  'rgb(6, 182, 212)',
  'rgb(236, 72, 153)',
  'rgb(132, 204, 22)'
];

// ============================================================================
// Pipeline Stage Throughput - Horizontal Bar Chart
// ============================================================================

export const InfraPipelineChart = {
  mounted() {
    this.chart = null;
    this.initChart();

    this.handleEvent('pipeline:update', (data) => {
      this.updateChart(data);
    });
  },

  updated() {
    const raw = this.el.dataset.chartData;
    if (raw && this.chart) {
      try {
        const parsed = JSON.parse(raw);
        this.updateChart(parsed);
      } catch (_e) {
        // Ignore malformed data attribute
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
    const ctx = this.el.getContext('2d');
    const initial = this.parseInitialData();

    this.chart = new Chart(ctx, {
      type: 'bar',
      data: {
        labels: initial.labels,
        datasets: [{
          label: 'Throughput',
          data: initial.values,
          backgroundColor: initial.colors,
          borderColor: initial.colors.map((c) => c.replace('0.8', '1')),
          borderWidth: 1,
          borderRadius: 4,
          barPercentage: 0.7
        }]
      },
      options: {
        indexAxis: 'y',
        responsive: true,
        maintainAspectRatio: false,
        animation: {
          duration: 600,
          easing: 'easeInOutQuart'
        },
        plugins: {
          legend: { display: false },
          tooltip: darkTooltip()
        },
        scales: {
          x: {
            beginAtZero: true,
            grid: { color: DARK.gridColor },
            ticks: {
              color: DARK.textColor,
              font: { family: DARK.fontFamily }
            }
          },
          y: {
            grid: { display: false },
            ticks: {
              color: DARK.textColor,
              font: { family: DARK.fontFamily, weight: '500' }
            }
          }
        }
      }
    });
  },

  parseInitialData() {
    const raw = this.el.dataset.chartData;
    if (raw) {
      try {
        const parsed = JSON.parse(raw);
        if (parsed.stages) {
          return this.extractStageData(parsed.stages);
        }
      } catch (_e) {
        // Fall through to defaults
      }
    }
    return { labels: [], values: [], colors: [] };
  },

  extractStageData(stages) {
    const labels = stages.map((s) => s.name);
    const values = stages.map((s) => s.value);
    const colors = stages.map((s) => s.color || 'rgba(59, 130, 246, 0.8)');
    return { labels, values, colors };
  },

  updateChart(data) {
    if (!this.chart || !data.stages) {
      return;
    }

    const { labels, values, colors } = this.extractStageData(data.stages);

    this.chart.data.labels = labels;
    this.chart.data.datasets[0].data = values;
    this.chart.data.datasets[0].backgroundColor = colors;
    this.chart.data.datasets[0].borderColor = colors.map(
      (c) => c.replace('0.8', '1')
    );
    this.chart.update('active');
  }
};

// ============================================================================
// Multi-Dimension Scoring - Radar Chart
// ============================================================================

export const InfraScoreRadar = {
  mounted() {
    this.chart = null;
    this.initChart();

    this.handleEvent('scoring:update', (data) => {
      this.updateChart(data);
    });
  },

  updated() {
    const raw = this.el.dataset.chartData;
    if (raw && this.chart) {
      try {
        const parsed = JSON.parse(raw);
        this.updateChart(parsed);
      } catch (_e) {
        // Ignore malformed data attribute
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
    const ctx = this.el.getContext('2d');
    const initial = this.parseInitialData();

    this.chart = new Chart(ctx, {
      type: 'radar',
      data: {
        labels: initial.labels,
        datasets: [{
          label: 'Score',
          data: initial.values,
          backgroundColor: 'rgba(59, 130, 246, 0.15)',
          borderColor: 'rgba(255, 255, 255, 0.9)',
          borderWidth: 2,
          pointBackgroundColor: 'rgb(59, 130, 246)',
          pointBorderColor: 'rgba(255, 255, 255, 0.9)',
          pointBorderWidth: 1,
          pointRadius: 4,
          pointHoverRadius: 6,
          fill: true
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        animation: {
          duration: 600,
          easing: 'easeInOutQuart'
        },
        plugins: {
          legend: { display: false },
          tooltip: darkTooltip()
        },
        scales: {
          r: {
            min: 0,
            max: 100,
            beginAtZero: true,
            grid: { color: DARK.gridColor },
            angleLines: { color: DARK.gridColor },
            pointLabels: {
              color: DARK.textColor,
              font: {
                family: DARK.fontFamily,
                size: 11,
                weight: '500'
              }
            },
            ticks: {
              color: 'rgba(255, 255, 255, 0.4)',
              backdropColor: 'transparent',
              stepSize: 25,
              font: { family: DARK.fontFamily, size: 10 }
            }
          }
        }
      }
    });
  },

  parseInitialData() {
    const raw = this.el.dataset.chartData;
    if (raw) {
      try {
        const parsed = JSON.parse(raw);
        if (parsed.dimensions) {
          return this.extractDimensionData(parsed.dimensions);
        }
      } catch (_e) {
        // Fall through to defaults
      }
    }
    return { labels: [], values: [] };
  },

  extractDimensionData(dimensions) {
    const labels = dimensions.map((d) => d.label);
    const values = dimensions.map((d) => d.value);
    return { labels, values };
  },

  updateChart(data) {
    if (!this.chart || !data.dimensions) {
      return;
    }

    const { labels, values } = this.extractDimensionData(data.dimensions);

    this.chart.data.labels = labels;
    this.chart.data.datasets[0].data = values;
    this.chart.update('active');
  }
};

// ============================================================================
// Confidence Gauge - Doughnut Chart
// ============================================================================

export const InfraConfidenceGauge = {
  mounted() {
    this.chart = null;
    this.currentValue = 0;
    this.currentLabel = 'Overall';
    this.initChart();

    this.handleEvent('confidence:update', (data) => {
      this.updateChart(data);
    });
  },

  updated() {
    const raw = this.el.dataset.chartData;
    if (raw && this.chart) {
      try {
        const parsed = JSON.parse(raw);
        this.updateChart(parsed);
      } catch (_e) {
        // Ignore malformed data attribute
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
    const ctx = this.el.getContext('2d');
    const initial = this.parseInitialData();
    this.currentValue = initial.value;
    this.currentLabel = initial.label;

    const color = confidenceColor(initial.value);

    // Store reference for center text plugin
    const self = this;

    this.chart = new Chart(ctx, {
      type: 'doughnut',
      data: {
        datasets: [{
          data: [initial.value, 1 - initial.value],
          backgroundColor: [color, 'rgba(255, 255, 255, 0.05)'],
          borderWidth: 0,
          circumference: 270,
          rotation: 225
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        cutout: '78%',
        animation: {
          duration: 800,
          easing: 'easeInOutQuart'
        },
        plugins: {
          legend: { display: false },
          tooltip: { enabled: false }
        }
      },
      plugins: [{
        id: 'confidenceCenterText',
        afterDraw(chart) {
          const { ctx: drawCtx, chartArea } = chart;
          const centerX = (chartArea.left + chartArea.right) / 2;
          const centerY = (chartArea.top + chartArea.bottom) / 2;
          const percentage = Math.round(self.currentValue * 100);
          const activeColor = confidenceColor(self.currentValue);

          drawCtx.save();

          // Percentage value
          drawCtx.font = `bold 28px ${DARK.fontFamily}`;
          drawCtx.fillStyle = activeColor;
          drawCtx.textAlign = 'center';
          drawCtx.textBaseline = 'middle';
          drawCtx.fillText(`${percentage}%`, centerX, centerY - 6);

          // Label below
          drawCtx.font = `12px ${DARK.fontFamily}`;
          drawCtx.fillStyle = DARK.textColor;
          drawCtx.fillText(self.currentLabel, centerX, centerY + 18);

          drawCtx.restore();
        }
      }]
    });
  },

  parseInitialData() {
    const raw = this.el.dataset.chartData;
    if (raw) {
      try {
        const parsed = JSON.parse(raw);
        return {
          value: typeof parsed.value === 'number' ? parsed.value : 0,
          label: parsed.label || 'Overall'
        };
      } catch (_e) {
        // Fall through to defaults
      }
    }
    return { value: 0, label: 'Overall' };
  },

  updateChart(data) {
    if (!this.chart) {
      return;
    }

    const value = typeof data.value === 'number' ? data.value : this.currentValue;
    const label = data.label || this.currentLabel;

    this.currentValue = value;
    this.currentLabel = label;

    const color = confidenceColor(value);
    this.chart.data.datasets[0].data = [value, 1 - value];
    this.chart.data.datasets[0].backgroundColor = [
      color,
      'rgba(255, 255, 255, 0.05)'
    ];
    this.chart.update('active');
  }
};

// ============================================================================
// Time Series - Line Chart
// ============================================================================

export const InfraTimelineChart = {
  mounted() {
    this.chart = null;
    this.initChart();

    this.handleEvent('timeline:update', (data) => {
      this.updateChart(data);
    });
  },

  updated() {
    const raw = this.el.dataset.chartData;
    if (raw && this.chart) {
      try {
        const parsed = JSON.parse(raw);
        this.updateChart(parsed);
      } catch (_e) {
        // Ignore malformed data attribute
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
    const ctx = this.el.getContext('2d');
    const initial = this.parseInitialData();

    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        datasets: initial
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        animation: {
          duration: 600,
          easing: 'easeInOutQuart'
        },
        interaction: {
          mode: 'index',
          intersect: false
        },
        plugins: {
          legend: {
            display: true,
            labels: {
              color: DARK.textColor,
              font: { family: DARK.fontFamily, size: 11 },
              usePointStyle: true,
              pointStyle: 'circle',
              padding: 16
            }
          },
          tooltip: darkTooltip()
        },
        scales: {
          x: {
            type: 'time',
            time: {
              tooltipFormat: 'PPp',
              displayFormats: {
                minute: 'HH:mm',
                hour: 'HH:mm',
                day: 'MMM d',
                week: 'MMM d',
                month: 'MMM yyyy'
              }
            },
            grid: { color: DARK.gridColor },
            ticks: {
              color: DARK.textColor,
              font: { family: DARK.fontFamily },
              maxRotation: 0
            }
          },
          y: {
            beginAtZero: true,
            grid: { color: DARK.gridColor },
            ticks: {
              color: DARK.textColor,
              font: { family: DARK.fontFamily }
            }
          }
        }
      }
    });
  },

  parseInitialData() {
    const raw = this.el.dataset.chartData;
    if (raw) {
      try {
        const parsed = JSON.parse(raw);
        if (parsed.series) {
          return this.buildDatasets(parsed.series);
        }
      } catch (_e) {
        // Fall through to defaults
      }
    }
    return [];
  },

  buildDatasets(series) {
    return series.map((s, idx) => {
      const color = SERIES_COLORS[idx % SERIES_COLORS.length];
      return {
        label: s.label,
        data: (s.data || []).map((pt) => ({
          x: typeof pt.x === 'string' ? new Date(pt.x) : pt.x,
          y: pt.y
        })),
        borderColor: color,
        backgroundColor: color.replace('rgb', 'rgba').replace(')', ', 0.1)'),
        fill: false,
        tension: 0.35,
        pointRadius: 3,
        pointHoverRadius: 5,
        pointBackgroundColor: color,
        borderWidth: 2
      };
    });
  },

  updateChart(data) {
    if (!this.chart || !data.series) {
      return;
    }

    this.chart.data.datasets = this.buildDatasets(data.series);
    this.chart.update('active');
  }
};
