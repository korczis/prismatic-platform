// Prismatic Visual Runtime — ChartHook (Chart.js placeholder)
//
// Mounts a Chart.js chart from a LiveView-provided payload. In this
// foundation pass the hook is a safe placeholder: it renders the
// payload digest as text so that visual continuity is preserved while
// the real Chart.js dependency is verified at the asset-bundle level.
//
// Payload contract: `{ data: { series: [...] }, options: {...} }`.
//
// Wire into apps/prismatic_web/assets/js/app.js by adding to the
// Hooks object: `import { ChartHook } from "./hooks/prismatic/chart_hook"`.

import { parsePayload, renderPlaceholder, clearPlaceholder } from "./widget_bus";

export const ChartHook = {
  mounted() {
    this._render();
  },

  updated() {
    this._render();
  },

  destroyed() {
    clearPlaceholder(this.el);
    if (this._chart && typeof this._chart.destroy === "function") {
      this._chart.destroy();
      this._chart = null;
    }
  },

  _render() {
    const payload = parsePayload(this.el);
    const series = payload && payload.data && payload.data.series;

    if (!series || series.length === 0) {
      renderPlaceholder(this.el, "chart · awaiting series");
      return;
    }

    clearPlaceholder(this.el);
    renderPlaceholder(this.el, `chart · ${series.length} series · payload ready`);
    // Real Chart.js construction goes here in a follow-up widget PR.
  },
};
