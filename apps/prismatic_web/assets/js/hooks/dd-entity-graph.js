/**
 * DD Entity Graph - Interactive Cytoscape.js Visualization
 *
 * Renders entities as nodes and relationships as edges in an interactive
 * force-directed graph. Supports zoom, pan, click-to-navigate, and
 * layout switching.
 */

import cytoscape from 'cytoscape';
import fcose from 'cytoscape-fcose';
import cola from 'cytoscape-cola';
import dagre from 'cytoscape-dagre';

// Register layout extensions (idempotent)
try { cytoscape.use(fcose); } catch (e) { console.warn('[DDEntityGraph] fcose already registered:', e.message); }
try { cytoscape.use(cola); } catch (e) { console.warn('[DDEntityGraph] cola already registered:', e.message); }
try { cytoscape.use(dagre); } catch (e) { console.warn('[DDEntityGraph] dagre already registered:', e.message); }

const NODE_COLORS = {
  person: { bg: '#8B5CF6', border: '#7C3AED', text: '#FFFFFF' },
  company: { bg: '#3B82F6', border: '#1E40AF', text: '#FFFFFF' },
  domain: { bg: '#10B981', border: '#047857', text: '#FFFFFF' },
  asset: { bg: '#F59E0B', border: '#D97706', text: '#FFFFFF' },
  document: { bg: '#EF4444', border: '#DC2626', text: '#FFFFFF' },
  default: { bg: '#6B7280', border: '#4B5563', text: '#FFFFFF' }
};

const NODE_SHAPES = {
  person: 'ellipse',
  company: 'round-rectangle',
  domain: 'diamond',
  asset: 'hexagon',
  document: 'rectangle'
};

const EDGE_COLORS = {
  owns: '#3B82F6',
  owned_by: '#3B82F6',
  director_of: '#8B5CF6',
  has_director: '#8B5CF6',
  shareholder_of: '#F59E0B',
  has_shareholder: '#F59E0B',
  partner_with: '#10B981',
  employee_of: '#6366F1',
  employs: '#6366F1',
  related_to: '#6B7280',
  invested_in: '#EC4899',
  has_investor: '#EC4899',
  founded: '#14B8A6',
  founded_by: '#14B8A6',
  family_of: '#F97316',
  associated_with: '#6B7280'
};

const LAYOUTS = {
  fcose: {
    name: 'fcose',
    animate: true,
    animationDuration: 500,
    quality: 'default',
    randomize: true,
    nodeDimensionsIncludeLabels: true,
    idealEdgeLength: 120,
    nodeRepulsion: 8000,
    edgeElasticity: 0.45,
    gravity: 0.25
  },
  cola: {
    name: 'cola',
    animate: true,
    maxSimulationTime: 2000,
    nodeSpacing: 40,
    edgeLength: 120,
    convergenceThreshold: 0.01
  },
  dagre: {
    name: 'dagre',
    animate: true,
    rankDir: 'TB',
    nodeSep: 60,
    rankSep: 80,
    edgeSep: 20
  },
  circle: {
    name: 'circle',
    animate: true,
    padding: 30
  },
  grid: {
    name: 'grid',
    animate: true,
    padding: 30,
    rows: undefined,
    cols: undefined
  }
};

export const DDEntityGraph = {
  mounted() {
    this.cy = null;
    this.currentLayout = 'fcose';
    this.tooltip = null;

    this.handleEvent('graph_data', (data) => {
      this.renderGraph(data);
    });

    this.handleEvent('graph_layout', ({ layout }) => {
      if (LAYOUTS[layout]) {
        this.currentLayout = layout;
        this.runLayout();
      }
    });

    // Initial render from data attributes if available
    const initialData = this.el.dataset.graphData;
    if (initialData) {
      try {
        this.renderGraph(JSON.parse(initialData));
        const data = JSON.parse(initialData);
        // Check if data is empty or invalid
        if (!data || !data.nodes || data.nodes.length === 0) {
          const container = this.el.querySelector("[data-graph-container]");
          if (container) {
            container.textContent = '';
            const msg = document.createElement('div');
            msg.className = 'flex items-center justify-center h-full text-gray-500';
            msg.textContent = 'No graph data available';
            container.appendChild(msg);
          }
          return;
        }
        this.renderGraph(data);
      } catch (e) {
        console.warn('[DDEntityGraph] Failed to parse initial graph data:', e.message);
      }
    }

    // Resize observer to handle container size changes
    this.resizeObserver = new ResizeObserver(() => {
      if (this.cy) {
        this.cy.resize();
        this.cy.fit();
      }
    });
    this.resizeObserver.observe(this.el);
  },

  updated() {
    const dataAttr = this.el.dataset.graphData;
    if (dataAttr) {
      try {
        const data = JSON.parse(dataAttr);
        if (this.cy && data && data.nodes && data.nodes.length > 0) {
          // Only update if we have valid data
          this.renderGraph(data); // Re-render the graph with new data
        } else if (this.cy && (!data || !data.nodes || data.nodes.length === 0)) {
          // If data becomes empty, destroy graph and show message
          this.cy.destroy();
          this.cy = null;
          const container = this.el.querySelector("[data-graph-container]");
          if (container) {
            container.textContent = '';
            const msg = document.createElement('div');
            msg.className = 'flex items-center justify-center h-full text-gray-500';
            msg.textContent = 'No graph data available';
            container.appendChild(msg);
          }
        }
      } catch (e) {
        console.warn('[DDEntityGraph] Failed to update graph data:', e.message);
      }
    }
  },

  destroyed() {
    if (this.cy) {
      this.cy.destroy();
      this.cy = null;
    }
    this.removeTooltip();
  },

  renderGraph({ nodes, edges }) {
    const container = this.el.querySelector('[data-graph-container]');
    if (!container) return;

    // Destroy previous instance
    if (this.cy) {
      this.cy.destroy();
    }

    const elements = [];

    // Build nodes
    (nodes || []).forEach(node => {
      const colors = NODE_COLORS[node.type] || NODE_COLORS.default;
      elements.push({
        group: 'nodes',
        data: {
          id: node.id,
          label: node.name,
          type: node.type || 'default',
          identifiers: node.identifiers || '',
          entityUrl: node.url || null,
          bgColor: colors.bg,
          borderColor: colors.border,
          textColor: colors.text,
          shape: NODE_SHAPES[node.type] || 'ellipse'
        }
      });
    });

    // Build edges
    (edges || []).forEach(edge => {
      elements.push({
        group: 'edges',
        data: {
          id: edge.id || `${edge.source}-${edge.type}-${edge.target}`,
          source: edge.source,
          target: edge.target,
          label: edge.label || edge.type,
          type: edge.type,
          edgeColor: EDGE_COLORS[edge.type] || '#6B7280'
        }
      });
    });

    if (elements.length === 0) return;

    this.cy = cytoscape({
      container: container,
      elements: elements,
      minZoom: 0.2,
      maxZoom: 4,
      wheelSensitivity: 0.3,

      style: [
        {
          selector: 'node',
          style: {
            'background-color': 'data(bgColor)',
            'border-color': 'data(borderColor)',
            'border-width': 2,
            'shape': 'data(shape)',
            'width': 50,
            'height': 50,
            'label': 'data(label)',
            'text-valign': 'bottom',
            'text-halign': 'center',
            'text-margin-y': 8,
            'font-size': '11px',
            'font-family': 'Inter, system-ui, sans-serif',
            'color': '#e5e7eb',
            'text-outline-color': '#111827',
            'text-outline-width': 2,
            'text-max-width': '100px',
            'text-wrap': 'ellipsis',
            'overlay-opacity': 0,
            'transition-property': 'border-width, border-color, width, height',
            'transition-duration': '0.15s'
          }
        },
        {
          selector: 'node:active',
          style: {
            'overlay-opacity': 0.1,
            'overlay-color': '#3B82F6'
          }
        },
        {
          selector: 'node.highlighted',
          style: {
            'border-width': 4,
            'border-color': '#FBBF24',
            'width': 60,
            'height': 60
          }
        },
        {
          selector: 'node.dimmed',
          style: {
            'opacity': 0.25
          }
        },
        {
          selector: 'edge',
          style: {
            'width': 2,
            'line-color': 'data(edgeColor)',
            'target-arrow-color': 'data(edgeColor)',
            'target-arrow-shape': 'triangle',
            'curve-style': 'bezier',
            'label': 'data(label)',
            'font-size': '9px',
            'font-family': 'Inter, system-ui, sans-serif',
            'color': '#9ca3af',
            'text-rotation': 'autorotate',
            'text-outline-color': '#111827',
            'text-outline-width': 1.5,
            'text-margin-y': -8,
            'overlay-opacity': 0,
            'transition-property': 'width, line-color',
            'transition-duration': '0.15s'
          }
        },
        {
          selector: 'edge.highlighted',
          style: {
            'width': 4,
            'line-color': '#FBBF24',
            'target-arrow-color': '#FBBF24'
          }
        },
        {
          selector: 'edge.dimmed',
          style: {
            'opacity': 0.15
          }
        }
      ]
    });

    // Run layout
    this.runLayout();

    // Setup interactions
    this.setupInteractions();
  },

  runLayout() {
    if (!this.cy) return;
    const opts = LAYOUTS[this.currentLayout] || LAYOUTS.fcose;
    this.cy.layout(opts).run();
  },

  setupInteractions() {
    if (!this.cy) return;

    // Click node -> navigate to entity
    this.cy.on('tap', 'node', (evt) => {
      const node = evt.target;
      const url = node.data('entityUrl');
      if (url) {
        this.pushEvent('navigate_entity', { url: url });
      }
    });

    // Hover node -> highlight neighbors
    this.cy.on('mouseover', 'node', (evt) => {
      const node = evt.target;
      const neighborhood = node.closedNeighborhood();

      this.cy.elements().addClass('dimmed');
      neighborhood.removeClass('dimmed');
      node.addClass('highlighted');
      neighborhood.edges().addClass('highlighted');

      this.showTooltip(evt, node);
    });

    this.cy.on('mouseout', 'node', () => {
      this.cy.elements().removeClass('dimmed highlighted');
      this.removeTooltip();
    });

    // Hover edge -> highlight
    this.cy.on('mouseover', 'edge', (evt) => {
      const edge = evt.target;
      const connectedNodes = edge.connectedNodes();

      this.cy.elements().addClass('dimmed');
      edge.removeClass('dimmed').addClass('highlighted');
      connectedNodes.removeClass('dimmed').addClass('highlighted');
    });

    this.cy.on('mouseout', 'edge', () => {
      this.cy.elements().removeClass('dimmed highlighted');
    });

    // Fit to viewport after layout
    this.cy.on('layoutstop', () => {
      this.cy.fit(undefined, 30);
    });
  },

  showTooltip(evt, node) {
    this.removeTooltip();

    const container = this.el.querySelector('[data-graph-container]');
    if (!container) return;

    const pos = evt.renderedPosition || evt.position;
    const tooltip = document.createElement('div');
    tooltip.className = 'absolute z-50 px-3 py-2 text-sm bg-gray-900 text-white rounded-lg shadow-lg border border-gray-700 pointer-events-none max-w-xs';
    tooltip.style.left = `${pos.x + 15}px`;
    tooltip.style.top = `${pos.y - 10}px`;

    const type = node.data('type');
    const identifiers = node.data('identifiers');

    const labelDiv = document.createElement('div');
    labelDiv.className = 'font-semibold';
    labelDiv.textContent = node.data('label');
    tooltip.appendChild(labelDiv);

    const typeDiv = document.createElement('div');
    typeDiv.className = 'text-gray-400 text-xs mt-0.5';
    typeDiv.textContent = type;
    tooltip.appendChild(typeDiv);

    if (identifiers) {
      const idDiv = document.createElement('div');
      idDiv.className = 'text-gray-400 text-xs mt-1 truncate';
      idDiv.textContent = identifiers;
      tooltip.appendChild(idDiv);
    }

    container.style.position = 'relative';
    container.appendChild(tooltip);
    this.tooltip = tooltip;
  },

  removeTooltip() {
    if (this.tooltip && this.tooltip.parentNode) {
      this.tooltip.parentNode.removeChild(this.tooltip);
    }
    this.tooltip = null;
  }
};
