/**
 * PlatformHealthChart - Chart.js hook for unified observability dashboard.
 *
 * Renders the overall platform health trend with domain breakdown lines.
 * Handles real-time updates via the `update_platform_health_chart` server event.
 *
 * Performance target: <16ms render time (60fps budget).
 */

import Chart from 'chart.js/auto';

const DOMAIN_COLORS = {
  overall: { line: '#6366f1', fill: 'rgba(99, 102, 241, 0.08)' },
  quality: { line: '#8b5cf6', fill: 'transparent' },
  performance: { line: '#10b981', fill: 'transparent' },
  infra: { line: '#f59e0b', fill: 'transparent' },
  security: { line: '#a855f7', fill: 'transparent' },
  business: { line: '#3b82f6', fill: 'transparent' },
};

function buildDataset(label, data, colorKey) {
  const color = DOMAIN_COLORS[colorKey] || DOMAIN_COLORS.overall;
  return {
    label,
    data,
    borderColor: color.line,
    backgroundColor: color.fill,
    borderWidth: colorKey === 'overall' ? 2.5 : 1.5,
    fill: colorKey === 'overall',
    tension: 0.35,
    pointRadius: 0,
    pointHoverRadius: 4,
    borderDash: colorKey === 'overall' ? [] : [4, 4],
  };
}

export const PlatformHealthChart = {
  mounted() {
    this.chart = null;
    this._initChart();

    // Listen for server-pushed updates
    this.handleEvent('update_platform_health_chart', (data) => {
      this._updateChart(data);
    });
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
      this.chart = null;
    }
  },

  _initChart() {
    const canvas = this.el;
    const ctx = canvas.getContext('2d');

    // Parse initial history from data attribute
    let initialOverall = [];
    try {
      const raw = canvas.dataset.history;
      if (raw && raw !== '[]') {
        initialOverall = JSON.parse(raw);
      }
    } catch (_) {
      // ignore parse errors - chart will populate on first push
    }

    const datasets = [
      buildDataset('Overall Health', initialOverall, 'overall'),
      buildDataset('Quality', [], 'quality'),
      buildDataset('Performance', [], 'performance'),
      buildDataset('Infrastructure', [], 'infra'),
      buildDataset('Security', [], 'security'),
      buildDataset('Business', [], 'business'),
    ];

    this.chart = new Chart(ctx, {
      type: 'line',
      data: { datasets },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        animation: { duration: 400 },
        interaction: {
          mode: 'index',
          intersect: false,
        },
        plugins: {
          legend: {
            display: true,
            position: 'bottom',
            labels: {
              color: '#9ca3af',
              font: { size: 10 },
              boxWidth: 10,
              padding: 12,
              usePointStyle: true,
              pointStyleWidth: 8,
            },
          },
          tooltip: {
            backgroundColor: '#1f2937',
            borderColor: '#374151',
            borderWidth: 1,
            titleColor: '#f9fafb',
            bodyColor: '#d1d5db',
            callbacks: {
              title(items) {
                if (!items.length) return '';
                const ts = items[0].raw.x;
                return new Date(ts).toLocaleTimeString();
              },
              label(item) {
                return ` ${item.dataset.label}: ${item.raw.y.toFixed(1)}%`;
              },
            },
          },
        },
        scales: {
          x: {
            type: 'time',
            time: { unit: 'minute', displayFormats: { minute: 'HH:mm' } },
            ticks: { color: '#4b5563', font: { size: 10 }, maxTicksLimit: 8 },
            grid: { color: '#1f2937', borderColor: '#374151' },
          },
          y: {
            min: 0,
            max: 100,
            ticks: {
              color: '#4b5563',
              font: { size: 10 },
              callback: (v) => `${v}%`,
            },
            grid: { color: '#1f2937', borderColor: '#374151' },
          },
        },
      },
    });
  },

  _updateChart(data) {
    if (!this.chart) return;

    const domainMap = {
      overall: 0,
      quality: 1,
      performance: 2,
      infra: 3,
      security: 4,
      business: 5,
    };

    Object.entries(domainMap).forEach(([key, idx]) => {
      if (data[key] && Array.isArray(data[key])) {
        this.chart.data.datasets[idx].data = data[key];
      }
    });

    // Use 'none' animation mode for real-time updates (performance)
    this.chart.update('none');
  },
};

export default PlatformHealthChart;
