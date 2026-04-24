// Landing page Chart.js renderer.
// Reads `data-chart-spec` attribute containing a full Chart.js config
// (type, data, options) as JSON. Applies dark-theme defaults consistent
// with DDChart, then merges caller-provided options on top.
import Chart from 'chart.js/auto';

const DARK_DEFAULTS = {
  responsive: true,
  maintainAspectRatio: false,
  plugins: {
    legend: {
      labels: { color: '#9ca3af', font: { family: 'Inter' } },
    },
    tooltip: {
      backgroundColor: 'rgba(10, 10, 10, 0.95)',
      titleColor: '#ffffff',
      bodyColor: '#d1d5db',
      borderColor: 'rgba(220, 38, 38, 0.4)',
      borderWidth: 1,
      padding: 10,
      cornerRadius: 2,
      displayColors: true,
    },
  },
};

function mergeOpts(base, override) {
  if (!override) return base;
  const out = Array.isArray(base) ? [...base] : { ...base };
  for (const k of Object.keys(override)) {
    if (
      override[k] &&
      typeof override[k] === 'object' &&
      !Array.isArray(override[k]) &&
      typeof base[k] === 'object' &&
      base[k] !== null
    ) {
      out[k] = mergeOpts(base[k], override[k]);
    } else {
      out[k] = override[k];
    }
  }
  return out;
}

export const LandingChart = {
  mounted() {
    this.render();
    this.handleEvent('landing_chart:update', ({ id, data }) => {
      if (this.el.id !== id || !this.chart) return;
      this.chart.data = data;
      this.chart.update();
    });
  },

  updated() {
    if (!this.chart) return this.render();
    const spec = this.readSpec();
    if (!spec) return;
    this.chart.data = spec.data;
    this.chart.options = mergeOpts(DARK_DEFAULTS, spec.options || {});
    this.chart.update();
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
      this.chart = null;
    }
  },

  readSpec() {
    const raw = this.el.dataset.chartSpec;
    if (!raw) return null;
    try {
      return JSON.parse(raw);
    } catch {
      return null;
    }
  },

  render() {
    const spec = this.readSpec();
    if (!spec) return;
    const ctx = this.el.getContext('2d');
    if (!ctx) return;
    this.chart = new Chart(ctx, {
      type: spec.type || 'bar',
      data: spec.data,
      options: mergeOpts(DARK_DEFAULTS, spec.options || {}),
    });
  },
};

export default LandingChart;
