/**
 * CytoscapeVisualizer — Generic Cytoscape.js LiveView hook (Dashboard Phase 2).
 *
 * Scales the Chart.js POC hook architecture (ChartVisualizer) to interactive
 * graphs. Reads a serialized graph config from `data-config`, instantiates a
 * themed Cytoscape instance, and tears it down on destroyed() to prevent leaks.
 *
 * HEEx server contract:
 *   <div id="my-graph"
 *        phx-hook="VisualizationCytoscape"
 *        phx-update="ignore"
 *        data-config={Jason.encode!(%{
 *          layout: "cose",
 *          elements: %{nodes: [...], edges: [...]},
 *          theme: %{node:, node_border:, edge:, label:, palette:, bg:}
 *        })}
 *        data-theme="dark"
 *   />
 */
import cytoscape from 'cytoscape';
import fcose from 'cytoscape-fcose';
import dagre from 'cytoscape-dagre';

// Register layout extensions once each. cytoscape.use is idempotent for the
// same extension (re-registration is a benign no-op), so this is SPA-safe.
// Each extension is guarded separately: a genuine failure registering one must
// NOT suppress the other, and must not leave the registry flagged as complete.
let _fcoseRegistered = false;
let _dagreRegistered = false;
function _registerExtensions() {
  if (!_fcoseRegistered) {
    try {
      cytoscape.use(fcose);
      _fcoseRegistered = true;
    } catch (_e) {
      // fcose unavailable — `fcose` layout will fall back; other layouts work.
    }
  }
  if (!_dagreRegistered) {
    try {
      cytoscape.use(dagre);
      _dagreRegistered = true;
    } catch (_e) {
      // dagre unavailable — `dagre` layout will fall back; other layouts work.
    }
  }
}

const CytoscapeVisualizer = {
  mounted() {
    this._cy = null;
    _registerExtensions();

    const config = this._readConfig('mount');
    if (!config) return;

    try {
      this._cy = cytoscape({
        container: this.el,
        elements: this._elements(config),
        style: this._buildStyle(config.theme),
        layout: this._layoutOptions(config.layout),
        wheelSensitivity: 0.2,
      });
    } catch (_constructError) {
      this.pushEvent('cytoscape_visualizer:error', {
        id: this.el.id,
        phase: 'mount',
        reason: 'cytoscape_constructor_failed',
      });
      return;
    }

    this._bindNodeSelection();

    // The container carries phx-update="ignore", so LiveView never patches it
    // and the updated() callback never fires. Live updates therefore arrive as
    // an explicit server push_event instead of attribute diffing.
    this.handleEvent(`cytoscape:${this.el.id}:update`, (payload) =>
      this._applyUpdate(payload),
    );

    this.pushEvent('cytoscape_visualizer:mounted', { id: this.el.id });
  },

  _applyUpdate(payload) {
    if (!this._cy || !payload) return;

    const elements = payload.elements || {};
    const layout = payload.layout || 'cose';
    const nextElements = [...(elements.nodes || []), ...(elements.edges || [])];

    // Snapshot the current graph so a throw from add() (duplicate ids, malformed
    // data) does not leave the canvas permanently blank — restore + report.
    const previous = this._cy.elements().jsons();

    try {
      this._cy.elements().remove();
      this._cy.add(nextElements);
      if (payload.theme) this._cy.style(this._buildStyle(payload.theme));
      this._cy.layout(this._layoutOptions(layout)).run();
    } catch (_updateError) {
      try {
        this._cy.elements().remove();
        this._cy.add(previous);
      } catch (_restoreError) {
        // Restore itself failed — nothing more we can safely do client-side.
      }
      this.pushEvent('cytoscape_visualizer:error', {
        id: this.el.id,
        phase: 'update',
        reason: 'apply_update_failed',
      });
    }
  },

  destroyed() {
    if (this._cy) {
      this._cy.destroy();
      this._cy = null;
    }
  },

  _readConfig(phase) {
    const raw = this.el.dataset.config;
    if (!raw) return null;
    try {
      return JSON.parse(raw);
    } catch (_parseError) {
      // Surface a serialization bug to the server instead of failing silently,
      // mirroring the constructor-failure path.
      this.pushEvent('cytoscape_visualizer:error', {
        id: this.el.id,
        phase: phase || 'read',
        reason: 'config_parse_failed',
      });
      return null;
    }
  },

  _elements(config) {
    const elements = config.elements || {};
    return [...(elements.nodes || []), ...(elements.edges || [])];
  },

  _layoutOptions(layout) {
    const name = layout || 'cose';
    return {
      name,
      animate: false,
      fit: true,
      padding: 24,
    };
  },

  _buildStyle(theme) {
    const t = theme || {};
    const nodeColor = t.node || '#00D4FF';
    const nodeBorder = t.node_border || '#1F2937';
    const edgeColor = t.edge || 'rgba(255, 255, 255, 0.06)';
    const labelColor = t.label || 'rgba(255, 255, 255, 0.6)';

    return [
      {
        selector: 'node',
        style: {
          'background-color': nodeColor,
          'border-color': nodeBorder,
          'border-width': 1.5,
          label: 'data(label)',
          color: labelColor,
          'font-size': 10,
          'font-family': 'Inter, system-ui, sans-serif',
          'text-valign': 'bottom',
          'text-margin-y': 4,
          width: 18,
          height: 18,
        },
      },
      {
        selector: 'edge',
        style: {
          'line-color': edgeColor,
          'target-arrow-color': edgeColor,
          'target-arrow-shape': 'triangle',
          'curve-style': 'bezier',
          width: 1,
          label: 'data(label)',
          color: labelColor,
          'font-size': 8,
        },
      },
      {
        selector: 'node:selected',
        style: {
          'border-color': nodeColor,
          'border-width': 3,
        },
      },
    ];
  },

  _bindNodeSelection() {
    this._cy.on('select', 'node', (evt) => {
      this.pushEvent('cytoscape_visualizer:node_selected', {
        id: this.el.id,
        node_id: evt.target.id(),
      });
    });
  },
};

export default CytoscapeVisualizer;
