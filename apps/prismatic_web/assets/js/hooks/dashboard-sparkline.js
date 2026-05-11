/**
 * DashboardSparkline — Chart.js mini line/area sparkline hook.
 *
 * Companion to `PrismaticWeb.DashboardComponents.Sparkline`.
 *
 * Server passes:
 *   - data-sparkline (JSON array of numbers)
 *   - data-color (hex string from DashboardTheme.status_color/1)
 *   - data-fill-color (rgba with 0.18 alpha)
 *   - data-fill ("true" | "false")
 *
 * Live updates:
 *   - "sparkline:append" event with {id, value} appends one point (drops oldest if > 60)
 *   - "sparkline:replace" event with {id, data} replaces full dataset
 *
 * Lifecycle:
 *   - mounted: dynamic-import Chart.js, build instance, store on this._chart
 *   - updated: re-read data attr only if changed (avoid redraw thrash)
 *   - destroyed: chart.destroy() + window event listener cleanup
 */

const DashboardSparkline = {
  async mounted() {
    const { default: Chart } = await import('chart.js/auto');

    const initial = this._readData();
    const color = this.el.dataset.color || '#00D4FF';
    const fillColor = this.el.dataset.fillColor || 'rgba(0, 212, 255, 0.18)';
    const fill = this.el.dataset.fill === 'true';

    this._chart = new Chart(this.el.getContext('2d'), {
      type: 'line',
      data: {
        labels: initial.map((_, i) => i),
        datasets: [
          {
            data: initial,
            borderColor: color,
            backgroundColor: fillColor,
            borderWidth: 1.5,
            pointRadius: 0,
            pointHoverRadius: 0,
            tension: 0.35,
            fill: fill,
          },
        ],
      },
      options: {
        responsive: false,
        animation: false,
        maintainAspectRatio: false,
        plugins: { legend: { display: false }, tooltip: { enabled: false } },
        scales: {
          x: { display: false },
          y: { display: false, beginAtZero: false },
        },
        elements: { line: { borderJoinStyle: 'round' } },
      },
    });

    this._onAppend = (e) => this._append(e?.detail);
    this._onReplace = (e) => this._replace(e?.detail);
    window.addEventListener('sparkline:append', this._onAppend);
    window.addEventListener('sparkline:replace', this._onReplace);
  },

  updated() {
    if (!this._chart) return;
    const next = this._readData();
    const ds = this._chart.data.datasets[0];
    if (this._sameArray(ds.data, next)) return;
    ds.data = next;
    this._chart.data.labels = next.map((_, i) => i);
    this._chart.update('none');
  },

  destroyed() {
    if (this._chart) this._chart.destroy();
    if (this._onAppend) window.removeEventListener('sparkline:append', this._onAppend);
    if (this._onReplace) window.removeEventListener('sparkline:replace', this._onReplace);
    this._chart = null;
  },

  _readData() {
    try {
      return JSON.parse(this.el.dataset.sparkline || '[]');
    } catch {
      return [];
    }
  },

  _append(detail) {
    if (!this._chart || !detail || detail.id !== this.el.id) return;
    const ds = this._chart.data.datasets[0];
    ds.data.push(detail.value);
    if (ds.data.length > 60) ds.data.shift();
    this._chart.data.labels = ds.data.map((_, i) => i);
    this._chart.update('none');
  },

  _replace(detail) {
    if (!this._chart || !detail || detail.id !== this.el.id) return;
    const next = Array.isArray(detail.data) ? detail.data : [];
    this._chart.data.datasets[0].data = next;
    this._chart.data.labels = next.map((_, i) => i);
    this._chart.update('none');
  },

  _sameArray(a, b) {
    if (a.length !== b.length) return false;
    for (let i = 0; i < a.length; i++) if (a[i] !== b[i]) return false;
    return true;
  },
};

export default DashboardSparkline;
