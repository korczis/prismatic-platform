// Prismatic Visual Runtime — CytoscapeHook (Cytoscape.js placeholder)
//
// Renders a topology graph from a GraphSnapshot payload. Placeholder
// implementation surfaces node/edge counts; the real Cytoscape.js
// instantiation lands in the GraphTopologyPanel widget PR.

import { parsePayload, renderPlaceholder, clearPlaceholder, pushInteraction } from "./widget_bus";

export const CytoscapeHook = {
  mounted() {
    this._render();
  },

  updated() {
    this._render();
  },

  destroyed() {
    if (this._cy && typeof this._cy.destroy === "function") {
      this._cy.destroy();
      this._cy = null;
    }
    clearPlaceholder(this.el);
  },

  _render() {
    const payload = parsePayload(this.el);
    const graph = payload && payload.data;

    if (!graph || !graph.nodes || graph.nodes.length === 0) {
      renderPlaceholder(this.el, "cytoscape · awaiting topology");
      return;
    }

    clearPlaceholder(this.el);
    renderPlaceholder(
      this.el,
      `cytoscape · ${graph.nodes.length} nodes · ${(graph.edges || []).length} edges`,
    );

    // Forward node-click events to the LiveView. Hook stub — real
    // Cytoscape instance attaches `cy.on('tap', 'node', ...)` here.
    this._registerInteractions();
  },

  _registerInteractions() {
    // No-op until real Cytoscape instance is mounted. Documented hook:
    //   pushInteraction(this, "node_select", { id: tappedNode.id() });
    void pushInteraction;
  },
};
