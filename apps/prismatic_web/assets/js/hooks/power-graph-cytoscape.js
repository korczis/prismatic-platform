/**
 * PowerGraphCytoscape Hook
 *
 * Cytoscape.js-based interactive graph visualization for the Power Graph
 * knowledge intelligence system. Renders entity nodes and relationship edges
 * with real-time updates from OSINT tool ingestion.
 *
 * Node types (color-coded):
 *   - person: blue (#3B82F6)
 *   - company: green (#10B981)
 *   - organization: violet (#8B5CF6)
 *   - domain: orange (#F59E0B)
 *   - ip_address: red (#EF4444)
 *   - email_address: yellow (#EAB308)
 *   - eu_institution: purple (#A855F7)
 *   - default: gray (#6B7280)
 *
 * LiveView Events:
 *   - Receives: "graph:load" - full graph reload
 *   - Receives: "graph:add_nodes" - incremental node addition
 *   - Receives: "graph:set_layout" - change layout algorithm
 *   - Receives: "graph:reset" - reset view
 *   - Sends: "node_selected" - user clicked a node
 *   - Sends: "node_deselected" - user clicked background
 */

const NODE_COLORS = {
  person: '#3B82F6',
  company: '#10B981',
  organization: '#8B5CF6',
  domain: '#F59E0B',
  ip_address: '#EF4444',
  email_address: '#EAB308',
  email: '#EAB308',
  ip: '#EF4444',
  eu_institution: '#A855F7',
  parliament_member: '#EC4899',
  senator: '#EC4899',
  minister: '#EC4899',
  political_party: '#14B8A6',
  government_body: '#14B8A6',
  jurisdiction: '#64748B',
  default: '#6B7280',
};

const EDGE_COLORS = {
  'co-domain': '#F59E0B',
  'co-country': '#64748B',
  'co-registry': '#10B981',
  'correlated': '#8B5CF6',
  'associated_with': '#3B82F6',
  'owns': '#10B981',
  'works_at': '#F59E0B',
  'controls': '#EF4444',
  default: '#374151',
};

const LAYOUT_CONFIGS = {
  cose: {
    name: 'cose',
    idealEdgeLength: 100,
    nodeOverlap: 20,
    refresh: 20,
    fit: true,
    padding: 30,
    randomize: false,
    componentSpacing: 100,
    nodeRepulsion: 400000,
    edgeElasticity: 100,
    nestingFactor: 5,
    gravity: 80,
    numIter: 1000,
    initialTemp: 200,
    coolingFactor: 0.95,
    minTemp: 1.0,
  },
  breadthfirst: {
    name: 'breadthfirst',
    fit: true,
    directed: false,
    padding: 30,
    spacingFactor: 1.5,
    animate: true,
  },
  circle: {
    name: 'circle',
    fit: true,
    padding: 30,
    animate: true,
    startAngle: (3 / 2) * Math.PI,
  },
  concentric: {
    name: 'concentric',
    fit: true,
    padding: 30,
    animate: true,
    concentric: (node) => node.degree(),
    levelWidth: () => 2,
  },
  grid: {
    name: 'grid',
    fit: true,
    padding: 30,
    animate: true,
    avoidOverlap: true,
  },
};

function buildCytoscapeElements(nodes, edges) {
  const cyNodes = nodes.map((node) => ({
    group: 'nodes',
    data: {
      id: node.id,
      label: truncateLabel(node.label || node.id, 25),
      type: node.type || 'default',
      confidence: node.confidence || 0.5,
      source: node.source || '',
      connection_count: node.connection_count || 0,
      ...node,
    },
  }));

  const nodeIds = new Set(nodes.map((n) => n.id));

  const cyEdges = edges
    .filter((e) => nodeIds.has(e.from) && nodeIds.has(e.to))
    .map((edge, idx) => ({
      group: 'edges',
      data: {
        id: `edge-${edge.from}-${edge.to}-${idx}`,
        source: edge.from,
        target: edge.to,
        label: edge.label || '',
        weight: edge.weight || 0.5,
      },
    }));

  return [...cyNodes, ...cyEdges];
}

function buildStylesheet() {
  return [
    {
      selector: 'node',
      style: {
        'background-color': (ele) => NODE_COLORS[ele.data('type')] || NODE_COLORS.default,
        'label': 'data(label)',
        'color': '#E5E7EB',
        'font-size': '10px',
        'font-family': 'Inter, sans-serif',
        'text-valign': 'bottom',
        'text-halign': 'center',
        'text-margin-y': '4px',
        'width': (ele) => Math.max(20, Math.min(60, 20 + ele.data('confidence') * 40)),
        'height': (ele) => Math.max(20, Math.min(60, 20 + ele.data('confidence') * 40)),
        'border-width': '2px',
        'border-color': (ele) => {
          const color = NODE_COLORS[ele.data('type')] || NODE_COLORS.default;
          return color;
        },
        'border-opacity': 0.6,
        'background-opacity': 0.85,
        'text-wrap': 'ellipsis',
        'text-max-width': '80px',
      },
    },
    {
      selector: 'node:selected',
      style: {
        'border-width': '3px',
        'border-color': '#FFFFFF',
        'border-opacity': 1,
        'background-opacity': 1,
        'font-weight': 'bold',
      },
    },
    {
      selector: 'node:hover',
      style: {
        'background-opacity': 1,
        'border-width': '3px',
        'border-color': '#FFFFFF',
        'cursor': 'pointer',
      },
    },
    {
      selector: 'edge',
      style: {
        'width': (ele) => Math.max(1, (ele.data('weight') || 0.5) * 3),
        'line-color': (ele) => EDGE_COLORS[ele.data('label')] || EDGE_COLORS.default,
        'line-opacity': 0.5,
        'target-arrow-color': (ele) => EDGE_COLORS[ele.data('label')] || EDGE_COLORS.default,
        'target-arrow-shape': 'vee',
        'curve-style': 'bezier',
        'arrow-scale': 0.7,
      },
    },
    {
      selector: 'edge:selected',
      style: {
        'line-opacity': 1.0,
        'width': 3,
      },
    },
  ];
}

function truncateLabel(label, maxLen) {
  if (!label) return '';
  return label.length > maxLen ? label.substring(0, maxLen) + '...' : label;
}

function loadCytoscape(callback) {
  if (window.cytoscape) {
    callback(window.cytoscape);
    return;
  }

  // Dynamically load cytoscape from CDN if not already available
  const script = document.createElement('script');
  script.src = 'https://cdnjs.cloudflare.com/ajax/libs/cytoscape/3.30.1/cytoscape.min.js';
  script.integrity = 'sha512-VdqgeoWrVJcsDXFlQEXFi4ZrMO9VzSknaJHNFbsOGcAP0G8hD9OaRIaxLQPzW9IUBbNEyB/RQbfCBJGm6LrA==';
  script.crossOrigin = 'anonymous';
  script.referrerPolicy = 'no-referrer';
  script.onload = () => callback(window.cytoscape);
  script.onerror = () => {
    console.error('PowerGraph: Failed to load Cytoscape.js from CDN');
    // Fallback: render static message
    callback(null);
  };
  document.head.appendChild(script);
}

const PowerGraphCytoscape = {
  cy: null,
  mounted() {
    const self = this;

    loadCytoscape((cytoscape) => {
      if (!cytoscape) {
        self.el.innerHTML = '<div style="display:flex;align-items:center;justify-content:center;height:100%;color:#6B7280;font-size:14px;">Graph library unavailable</div>';
        return;
      }

      const rawNodes = self.parseJson(self.el.dataset.nodes, []);
      const rawEdges = self.parseJson(self.el.dataset.edges, []);
      const layout = self.el.dataset.layout || 'cose';

      const elements = buildCytoscapeElements(rawNodes, rawEdges);

      self.cy = cytoscape({
        container: self.el,
        elements,
        style: buildStylesheet(),
        layout: LAYOUT_CONFIGS[layout] || LAYOUT_CONFIGS.cose,
        minZoom: 0.1,
        maxZoom: 5,
        wheelSensitivity: 0.3,
      });

      // Node click - send to LiveView
      self.cy.on('tap', 'node', (evt) => {
        const node = evt.target;
        self.pushEvent('node_selected', { id: node.id(), ...node.data() });
      });

      // Background click - deselect
      self.cy.on('tap', (evt) => {
        if (evt.target === self.cy) {
          self.pushEvent('node_deselected', {});
        }
      });

      // Tooltip on hover
      self.cy.on('mouseover', 'node', (evt) => {
        const node = evt.target;
        node.style('label', node.data('label'));
      });

      // Handle LiveView events
      self.handleEvent('graph:load', ({ data, layout: layoutName }) => {
        self.loadGraph(data, layoutName);
      });

      self.handleEvent('graph:add_nodes', ({ data }) => {
        self.addNodes(data);
      });

      self.handleEvent('graph:set_layout', ({ layout: layoutName }) => {
        self.runLayout(layoutName);
      });

      self.handleEvent('graph:reset', () => {
        self.cy.fit();
        self.cy.zoom(1);
      });
    });
  },

  updated() {
    // Re-render if data attributes changed
    if (this.cy) {
      const rawNodes = this.parseJson(this.el.dataset.nodes, []);
      const rawEdges = this.parseJson(this.el.dataset.edges, []);
      const layout = this.el.dataset.layout || 'cose';

      if (rawNodes.length > 0) {
        this.loadGraph({ nodes: rawNodes, edges: rawEdges }, layout);
      }
    }
  },

  destroyed() {
    if (this.cy) {
      this.cy.destroy();
      this.cy = null;
    }
  },

  loadGraph(data, layoutName) {
    if (!this.cy) return;

    const { nodes = [], edges = [] } = data;
    const elements = buildCytoscapeElements(nodes, edges);

    this.cy.elements().remove();
    this.cy.add(elements);

    this.runLayout(layoutName || 'cose');
  },

  addNodes(data) {
    if (!this.cy) return;

    const { nodes = [], edges = [] } = data;
    const elements = buildCytoscapeElements(nodes, edges);

    const existingIds = new Set(this.cy.nodes().map((n) => n.id()));
    const newElements = elements.filter((el) => !existingIds.has(el.data.id));

    if (newElements.length > 0) {
      this.cy.add(newElements);
      this.runLayout('cose');
    }
  },

  runLayout(layoutName) {
    if (!this.cy) return;

    const config = LAYOUT_CONFIGS[layoutName] || LAYOUT_CONFIGS.cose;
    const layout = this.cy.layout(config);
    layout.run();
  },

  parseJson(str, fallback) {
    try {
      return JSON.parse(str || 'null') || fallback;
    } catch (e) {
      return fallback;
    }
  },
};

export { PowerGraphCytoscape };
export default PowerGraphCytoscape;
