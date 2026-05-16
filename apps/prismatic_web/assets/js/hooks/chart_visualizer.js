/**
 * ChartVisualizer — Generic Chart.js LiveView hook (Dashboard POC).
 *
 * Establishes the base hook architecture for Chart.js components.
 * When this hook integrates correctly, the pattern scales to 7 remaining hooks.
 *
 * HEEx server contract:
 *   <canvas id="my-chart"
 *           phx-hook="VisualizationChartJs"
 *           data-config={Jason.encode!(%{
 *             type: "line",
 *             data: %{labels: [...], datasets: [...]},
 *             options: %{}
 *           })}
 *   />
 */
import Chart from 'chart.js/auto';

function _readCssVar(varName) {
  if (typeof getComputedStyle !== 'function') return '';
  const value = getComputedStyle(document.documentElement)
    .getPropertyValue(`--${varName}`);
  return value ? value.trim() : '';
}

function _tokenMapFromCss() {
  return {
    palette: [
      _readCssVar('chart-series-1') || '#00D4FF',
      _readCssVar('chart-series-2') || '#A855F7',
      _readCssVar('chart-series-3') || '#22C55E',
      _readCssVar('chart-series-4') || '#FB923C',
    ],
    grid: _readCssVar('chart-grid') || 'rgba(255, 255, 255, 0.06)',
    text: _readCssVar('chart-text') || 'rgba(255, 255, 255, 0.6)',
    tooltipBg: _readCssVar('chart-tooltip-bg') || 'rgba(17, 24, 39, 0.95)',
    tooltipBorder: _readCssVar('chart-tooltip-border') || 'rgba(255, 255, 255, 0.1)',
  };
}

const ChartVisualizer = {
  mounted() {
    this._chart = null;
    this._onThemeChange = null;

    const config = this._readConfig();
    if (!config) return;

    const ctx = this.el.getContext('2d');
    if (!ctx) return;

    try {
      this._chart = new Chart(ctx, this.buildChartOptions(config));
    } catch (_constructError) {
      this.pushEvent('chart_visualizer:error', {
        id: this.el.id,
        phase: 'mount',
        reason: 'chart_constructor_failed',
      });
      return;
    }

    this.subscribeToThemeChanges();
    this.pushEvent('chart_visualizer:mounted', { id: this.el.id });
  },

  updated() {
    if (!this._chart) return;

    const config = this._readConfig();
    if (!config) return;

    const built = this.buildChartOptions(config);
    this._chart.data = built.data;
    this._chart.options = built.options;
    this._chart.update('none');
  },

  destroyed() {
    this.unsubscribeFromThemeChanges();
    if (this._chart) {
      this._chart.destroy();
      this._chart = null;
    }
  },

  buildChartOptions(config) {
    const theme = this._resolveTheme();

    const baseOptions = {
      responsive: true,
      maintainAspectRatio: false,
      animation: { duration: 400 },
      interaction: { mode: 'index', intersect: false },
      plugins: {
        legend: {
          display: true,
          labels: {
            color: theme.text,
            font: { size: 11, family: 'Inter, system-ui, sans-serif' },
            usePointStyle: true,
            pointStyleWidth: 8,
            padding: 14,
          },
        },
        tooltip: {
          backgroundColor: theme.tooltipBg,
          borderColor: theme.tooltipBorder,
          borderWidth: 1,
          titleColor: 'rgba(255, 255, 255, 0.9)',
          bodyColor: theme.text,
          cornerRadius: 6,
          padding: 10,
          displayColors: true,
        },
      },
      scales: {
        x: {
          grid: { color: theme.grid },
          ticks: { color: theme.text, font: { size: 10 } },
        },
        y: {
          beginAtZero: false,
          grid: { color: theme.grid },
          ticks: { color: theme.text, font: { size: 10 } },
        },
      },
    };

    return {
      type: config.type || 'line',
      data: config.data,
      options: Object.assign({}, baseOptions, config.options || {}),
    };
  },

  subscribeToThemeChanges() {
    this._onThemeChange = () => this._applyThemeToChart();
    document.addEventListener('themechange', this._onThemeChange);
  },

  unsubscribeFromThemeChanges() {
    if (this._onThemeChange) {
      document.removeEventListener('themechange', this._onThemeChange);
      this._onThemeChange = null;
    }
  },

  _readConfig() {
    const raw = this.el.dataset.config;
    if (!raw) return null;
    try {
      return JSON.parse(raw);
    } catch (_parseError) {
      return null;
    }
  },

  _resolveTheme() {
    const wdt = typeof window !== 'undefined' && window.DashboardTheme;
    if (wdt && wdt.chart && Array.isArray(wdt.chart.palette)) {
      return {
        palette: wdt.chart.palette,
        grid: wdt.chart.grid || 'rgba(255, 255, 255, 0.06)',
        text: wdt.chart.text || 'rgba(255, 255, 255, 0.6)',
        tooltipBg: 'rgba(17, 24, 39, 0.95)',
        tooltipBorder: 'rgba(255, 255, 255, 0.1)',
      };
    }
    return _tokenMapFromCss();
  },

  _applyThemeToChart() {
    if (!this._chart) return;
    const theme = this._resolveTheme();
    const opts = this._chart.options;

    if (opts.plugins && opts.plugins.legend && opts.plugins.legend.labels) {
      opts.plugins.legend.labels.color = theme.text;
    }
    if (opts.plugins && opts.plugins.tooltip) {
      opts.plugins.tooltip.backgroundColor = theme.tooltipBg;
      opts.plugins.tooltip.borderColor = theme.tooltipBorder;
      opts.plugins.tooltip.bodyColor = theme.text;
    }
    ['x', 'y'].forEach((axis) => {
      if (opts.scales && opts.scales[axis]) {
        if (opts.scales[axis].grid) opts.scales[axis].grid.color = theme.grid;
        if (opts.scales[axis].ticks) opts.scales[axis].ticks.color = theme.text;
      }
    });

    this._chart.update('none');
  },
};

export default ChartVisualizer;
