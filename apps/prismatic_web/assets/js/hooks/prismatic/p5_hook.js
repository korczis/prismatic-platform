// Prismatic Visual Runtime — P5Hook (p5.js placeholder)
//
// Mounts a p5.js sketch from a LiveView-provided payload. Placeholder
// implementation surfaces sketch metadata; the real p5 instance is
// constructed in a follow-up widget PR.

import { parsePayload, renderPlaceholder, clearPlaceholder } from "./widget_bus";

export const P5Hook = {
  mounted() {
    this._render();
  },

  updated() {
    this._render();
  },

  destroyed() {
    if (this._sketch && typeof this._sketch.remove === "function") {
      this._sketch.remove();
      this._sketch = null;
    }
    clearPlaceholder(this.el);
  },

  _render() {
    const payload = parsePayload(this.el);
    const sketch = payload && payload.options && payload.options.sketch;

    if (!sketch) {
      renderPlaceholder(this.el, "p5 · awaiting sketch definition");
      return;
    }

    clearPlaceholder(this.el);
    renderPlaceholder(this.el, `p5 · sketch ${sketch} · ready`);
  },
};
