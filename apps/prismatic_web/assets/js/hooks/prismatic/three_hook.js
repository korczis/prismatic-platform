// Prismatic Visual Runtime — ThreeHook (Three.js placeholder)
//
// Mounts a Three.js scene from a LiveView-provided payload. Placeholder
// implementation surfaces scene metadata only; real scene mounting is
// owned by a follow-up widget PR (camera, lights, geometry, controls).

import { parsePayload, renderPlaceholder, clearPlaceholder } from "./widget_bus";

export const ThreeHook = {
  mounted() {
    this._render();
    window.addEventListener("resize", this._resizeBound = this._resize.bind(this));
  },

  updated() {
    this._render();
  },

  destroyed() {
    if (this._renderer && typeof this._renderer.dispose === "function") {
      this._renderer.dispose();
      this._renderer = null;
    }
    window.removeEventListener("resize", this._resizeBound);
    clearPlaceholder(this.el);
  },

  _render() {
    const payload = parsePayload(this.el);
    const scene = payload && payload.options && payload.options.scene;

    if (!scene) {
      renderPlaceholder(this.el, "three · awaiting scene definition");
      return;
    }

    clearPlaceholder(this.el);
    renderPlaceholder(this.el, `three · scene ${scene} · ready`);
  },

  _resize() {
    // Real renderer resize handler will live here.
  },
};
