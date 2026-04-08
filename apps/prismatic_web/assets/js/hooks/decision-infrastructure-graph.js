/**
 * DecisionInfraGraph - D3.js Force-Directed Knowledge Graph Hook
 *
 * Interactive force-directed graph for Prismatic Decision Infrastructure.
 * Supports 6 node types (ENTITY, RELATION, EVENT, CONTEXT, EVIDENCE, UNCERTAINTY),
 * drag/zoom/pan, click-to-select with LiveView pushEvent, incremental updates,
 * directed edge arrows, weight-based node sizing, and hover tooltips.
 *
 * D3.js v7 loaded dynamically via window.d3 (see app.js).
 *
 * @module DecisionInfraGraph
 */

const NODE_TYPES = {
  ENTITY: { color: '#3B82F6', shape: 'circle' },
  RELATION: { color: '#10B981', shape: 'diamond' },
  EVENT: { color: '#F59E0B', shape: 'square' },
  CONTEXT: { color: '#8B5CF6', shape: 'hexagon' },
  EVIDENCE: { color: '#EF4444', shape: 'triangle' },
  UNCERTAINTY: { color: '#6B7280', shape: 'pentagon' }
};

const EDGE_COLOR = '#4B5563';
const LABEL_COLOR = '#FFFFFF';
const DEFAULT_RADIUS = 8;
const ARROW_SIZE = 6;

/**
 * Custom hexagon path generator.
 * @param {number} r - Radius of the hexagon
 * @returns {string} SVG path data
 */
function hexagonPath(r) {
  const angles = [0, 60, 120, 180, 240, 300].map((a) => (a * Math.PI) / 180);
  const points = angles.map((a) => [r * Math.cos(a), r * Math.sin(a)]);
  return 'M' + points.map((p) => p.join(',')).join('L') + 'Z';
}

/**
 * Custom pentagon path generator.
 * @param {number} r - Radius of the pentagon
 * @returns {string} SVG path data
 */
function pentagonPath(r) {
  const angles = [0, 72, 144, 216, 288].map((a) => ((a - 90) * Math.PI) / 180);
  const points = angles.map((a) => [r * Math.cos(a), r * Math.sin(a)]);
  return 'M' + points.map((p) => p.join(',')).join('L') + 'Z';
}

/**
 * Custom diamond path generator.
 * @param {number} r - Radius (half-diagonal) of the diamond
 * @returns {string} SVG path data
 */
function diamondPath(r) {
  return `M0,${-r} L${r},0 L0,${r} L${-r},0 Z`;
}

/**
 * Custom triangle path generator (equilateral, pointing up).
 * @param {number} r - Radius of the circumscribed circle
 * @returns {string} SVG path data
 */
function trianglePath(r) {
  const h = r * Math.sqrt(3) / 2;
  return `M0,${-r} L${h},${r / 2} L${-h},${r / 2} Z`;
}

/**
 * Returns the SVG path for a node based on its type and radius.
 * Returns null for circle type (use <circle> element instead).
 * @param {string} type - Node type key from NODE_TYPES
 * @param {number} r - Radius for sizing
 * @returns {string|null} SVG path data or null for circles
 */
function nodeShapePath(type, r) {
  const config = NODE_TYPES[type] || NODE_TYPES.ENTITY;
  switch (config.shape) {
    case 'circle':
      return null;
    case 'diamond':
      return diamondPath(r);
    case 'square': {
      const s = r * 0.85;
      return `M${-s},${-s} L${s},${-s} L${s},${s} L${-s},${s} Z`;
    }
    case 'hexagon':
      return hexagonPath(r);
    case 'triangle':
      return trianglePath(r);
    case 'pentagon':
      return pentagonPath(r);
    default:
      return null;
  }
}

/**
 * Computes radius from weight property.
 * @param {object} node - Node data with optional weight property
 * @returns {number} Pixel radius
 */
function nodeRadius(node) {
  const weight = node.weight || 1;
  return DEFAULT_RADIUS * Math.sqrt(Math.max(weight, 0.5));
}

/**
 * Returns fill color for a node type.
 * @param {string} type - Node type key (case-insensitive)
 * @returns {string} Hex color string
 */
function nodeColor(type) {
  return (NODE_TYPES[type] || NODE_TYPES.ENTITY).color;
}

export const DecisionInfraGraph = {
  mounted() {
    this._nodes = [];
    this._edges = [];
    this._simulation = null;
    this._svg = null;
    this._g = null;
    this._zoom = null;
    this._tooltip = null;
    this._resizeObserver = null;
    this._d3RetryTimer = null;
    this._selectedNodeId = null;
    this._width = 0;
    this._height = 0;

    this.handleEvent('graph:load', (payload) => {
      this._nodes = (payload.nodes || []).map((n) => ({ ...n }));
      this._edges = (payload.edges || []).map((e) => ({ ...e }));
      this._renderGraph();
    });

    this.handleEvent('graph:update', (payload) => {
      this._mergeData(payload);
      this._updateGraph();
    });

    this._initSvg();
    this._setupResizeObserver();
  },

  updated() {
    this._measureContainer();
  },

  destroyed() {
    if (this._d3RetryTimer) {
      clearTimeout(this._d3RetryTimer);
      this._d3RetryTimer = null;
    }
    if (this._simulation) {
      this._simulation.stop();
      this._simulation = null;
    }
    if (this._resizeObserver) {
      this._resizeObserver.disconnect();
      this._resizeObserver = null;
    }
    if (this._tooltip && this._tooltip.parentNode) {
      this._tooltip.parentNode.removeChild(this._tooltip);
    }
    this._tooltip = null;
    if (this._svg) {
      this._svg.remove();
      this._svg = null;
    }
    this._g = null;
    this._zoom = null;
    this._nodes = [];
    this._edges = [];
    this._selectedNodeId = null;
  },

  // ---------------------------------------------------------------------------
  // Initialization
  // ---------------------------------------------------------------------------

  _initSvg() {
    const d3 = window.d3;
    if (!d3) {
      console.warn('[DecisionInfraGraph] D3.js not loaded yet, retrying in 200ms');
      this._d3RetryTimer = setTimeout(() => this._initSvg(), 200);
      return;
    }

    this._measureContainer();

    this._svg = d3.select(this.el)
      .append('svg')
      .attr('width', '100%')
      .attr('height', '100%')
      .attr('class', 'decision-infra-graph');

    // Arrow marker definition for directed edges
    const defs = this._svg.append('defs');
    defs.append('marker')
      .attr('id', 'di-arrow')
      .attr('viewBox', `0 -${ARROW_SIZE / 2} ${ARROW_SIZE} ${ARROW_SIZE}`)
      .attr('refX', ARROW_SIZE)
      .attr('refY', 0)
      .attr('markerWidth', ARROW_SIZE)
      .attr('markerHeight', ARROW_SIZE)
      .attr('orient', 'auto')
      .append('path')
      .attr('d', `M0,${-ARROW_SIZE / 2}L${ARROW_SIZE},0L0,${ARROW_SIZE / 2}`)
      .attr('fill', EDGE_COLOR);

    this._g = this._svg.append('g').attr('class', 'graph-container');

    // Zoom and pan
    this._zoom = d3.zoom()
      .scaleExtent([0.1, 8])
      .on('zoom', (event) => {
        this._g.attr('transform', event.transform);
      });
    this._svg.call(this._zoom);

    // Tooltip element (appended to document body for correct positioning)
    this._tooltip = document.createElement('div');
    this._tooltip.className =
      'fixed z-[9999] hidden px-3 py-2 text-sm bg-gray-900 text-white ' +
      'rounded-lg shadow-lg border border-gray-700 pointer-events-none max-w-xs';
    document.body.appendChild(this._tooltip);
  },

  _measureContainer() {
    const rect = this.el.getBoundingClientRect();
    this._width = rect.width || 800;
    this._height = rect.height || 600;
  },

  _setupResizeObserver() {
    this._resizeObserver = new ResizeObserver(() => {
      this._measureContainer();
      if (this._simulation && window.d3) {
        this._simulation
          .force('center', window.d3.forceCenter(this._width / 2, this._height / 2));
        this._simulation.alpha(0.1).restart();
      }
    });
    this._resizeObserver.observe(this.el);
  },

  // ---------------------------------------------------------------------------
  // Data management
  // ---------------------------------------------------------------------------

  _mergeData(payload) {
    const incomingNodes = payload.nodes || [];
    const incomingEdges = payload.edges || [];

    // Merge nodes: update existing, add new
    const nodeMap = new Map(this._nodes.map((n) => [n.id, n]));
    for (const incoming of incomingNodes) {
      const existing = nodeMap.get(incoming.id);
      if (existing) {
        Object.assign(existing, incoming);
      } else {
        const newNode = { ...incoming };
        this._nodes.push(newNode);
        nodeMap.set(newNode.id, newNode);
      }
    }

    // Merge edges: update existing, add new
    const edgeKey = (e) => `${e.source?.id || e.source}->${e.target?.id || e.target}`;
    const edgeMap = new Map(this._edges.map((e) => [edgeKey(e), e]));
    for (const incoming of incomingEdges) {
      const key = edgeKey(incoming);
      const existing = edgeMap.get(key);
      if (existing) {
        Object.assign(existing, incoming);
      } else {
        const newEdge = { ...incoming };
        this._edges.push(newEdge);
        edgeMap.set(key, newEdge);
      }
    }
  },

  // ---------------------------------------------------------------------------
  // Full render
  // ---------------------------------------------------------------------------

  _renderGraph() {
    const d3 = window.d3;
    if (!d3 || !this._g) return;

    // Clear previous elements
    this._g.selectAll('*').remove();

    if (this._simulation) {
      this._simulation.stop();
    }

    if (this._nodes.length === 0) return;

    // Create link group, node group, label group (order = draw order)
    const linkGroup = this._g.append('g').attr('class', 'links');
    const nodeGroup = this._g.append('g').attr('class', 'nodes');
    const labelGroup = this._g.append('g').attr('class', 'labels');

    // Simulation
    this._simulation = d3.forceSimulation(this._nodes)
      .force('link', d3.forceLink(this._edges)
        .id((d) => d.id)
        .distance(100))
      .force('charge', d3.forceManyBody().strength(-200))
      .force('center', d3.forceCenter(this._width / 2, this._height / 2))
      .force('collision', d3.forceCollide().radius((d) => nodeRadius(d) + 4));

    // Draw edges
    const links = linkGroup.selectAll('line')
      .data(this._edges)
      .join('line')
      .attr('stroke', EDGE_COLOR)
      .attr('stroke-width', 1.5)
      .attr('stroke-opacity', 0.6)
      .attr('marker-end', 'url(#di-arrow)');

    // Draw nodes
    const nodes = nodeGroup.selectAll('g')
      .data(this._nodes, (d) => d.id)
      .join('g')
      .attr('cursor', 'pointer')
      .call(this._dragBehavior(d3));

    nodes.each(function (d) {
      const el = d3.select(this);
      const r = nodeRadius(d);
      const type = (d.type || 'ENTITY').toUpperCase();
      const color = nodeColor(type);
      const shapePath = nodeShapePath(type, r);

      if (shapePath === null) {
        el.append('circle')
          .attr('r', r)
          .attr('fill', color)
          .attr('stroke', '#1F2937')
          .attr('stroke-width', 1.5);
      } else {
        el.append('path')
          .attr('d', shapePath)
          .attr('fill', color)
          .attr('stroke', '#1F2937')
          .attr('stroke-width', 1.5);
      }
    });

    // Draw labels
    const labels = labelGroup.selectAll('text')
      .data(this._nodes, (d) => d.id)
      .join('text')
      .text((d) => d.label || d.id)
      .attr('text-anchor', 'middle')
      .attr('dy', (d) => nodeRadius(d) + 14)
      .attr('fill', LABEL_COLOR)
      .attr('font-size', '11px')
      .attr('font-family', 'Inter, system-ui, sans-serif')
      .attr('pointer-events', 'none')
      .attr('paint-order', 'stroke')
      .attr('stroke', '#111827')
      .attr('stroke-width', 3)
      .attr('stroke-linecap', 'round')
      .attr('stroke-linejoin', 'round');

    // Interactions
    const self = this;

    nodes
      .on('click', function (_event, d) {
        self._selectedNodeId = d.id;
        self._highlightSelected(d3, nodes);
        self.pushEvent('node_clicked', {
          id: d.id,
          type: d.type || 'ENTITY',
          label: d.label || d.id
        });
      })
      .on('mouseover', function (event, d) {
        self._showTooltip(event, d);
        d3.select(this).select('circle, path')
          .attr('stroke', '#FBBF24')
          .attr('stroke-width', 2.5);
      })
      .on('mouseout', function () {
        self._hideTooltip();
        d3.select(this).select('circle, path')
          .attr('stroke', '#1F2937')
          .attr('stroke-width', 1.5);
      });

    // Tick handler
    this._simulation.on('tick', () => {
      links
        .attr('x1', (d) => d.source.x)
        .attr('y1', (d) => d.source.y)
        .attr('x2', (d) => {
          const r = nodeRadius(d.target) + ARROW_SIZE;
          const dx = d.target.x - d.source.x;
          const dy = d.target.y - d.source.y;
          const dist = Math.sqrt(dx * dx + dy * dy) || 1;
          return d.target.x - (dx / dist) * r;
        })
        .attr('y2', (d) => {
          const r = nodeRadius(d.target) + ARROW_SIZE;
          const dx = d.target.x - d.source.x;
          const dy = d.target.y - d.source.y;
          const dist = Math.sqrt(dx * dx + dy * dy) || 1;
          return d.target.y - (dy / dist) * r;
        });

      nodes.attr('transform', (d) => `translate(${d.x},${d.y})`);
      labels.attr('x', (d) => d.x).attr('y', (d) => d.y);
    });

    // Zoom to fit once simulation settles
    this._simulation.on('end', () => {
      this._zoomToFit(d3);
    });
  },

  // ---------------------------------------------------------------------------
  // Incremental update (graph:update)
  // ---------------------------------------------------------------------------

  _updateGraph() {
    // Re-render with merged data; simulation preserves node positions via x/y
    this._renderGraph();
  },

  // ---------------------------------------------------------------------------
  // Drag behavior
  // ---------------------------------------------------------------------------

  _dragBehavior(d3) {
    const simulation = this._simulation;

    function dragStarted(event, d) {
      if (!event.active) simulation.alphaTarget(0.3).restart();
      d.fx = d.x;
      d.fy = d.y;
    }

    function dragged(event, d) {
      d.fx = event.x;
      d.fy = event.y;
    }

    function dragEnded(event, d) {
      if (!event.active) simulation.alphaTarget(0);
      d.fx = null;
      d.fy = null;
    }

    return d3.drag()
      .on('start', dragStarted)
      .on('drag', dragged)
      .on('end', dragEnded);
  },

  // ---------------------------------------------------------------------------
  // Selection highlight
  // ---------------------------------------------------------------------------

  _highlightSelected(d3, nodeElements) {
    const selectedId = this._selectedNodeId;
    nodeElements.select('circle, path')
      .attr('stroke', (d) => d.id === selectedId ? '#FBBF24' : '#1F2937')
      .attr('stroke-width', (d) => d.id === selectedId ? 3 : 1.5);
  },

  // ---------------------------------------------------------------------------
  // Tooltip (safe DOM construction, no innerHTML)
  // ---------------------------------------------------------------------------

  _showTooltip(event, d) {
    if (!this._tooltip) return;

    // Clear previous content
    while (this._tooltip.firstChild) {
      this._tooltip.removeChild(this._tooltip.firstChild);
    }

    const type = (d.type || 'ENTITY').toUpperCase();
    const color = nodeColor(type);
    const weight = d.weight != null ? d.weight : 1;

    // Label
    const labelEl = document.createElement('div');
    labelEl.className = 'font-semibold';
    labelEl.textContent = d.label || d.id;
    this._tooltip.appendChild(labelEl);

    // Type badge with color dot
    const typeRow = document.createElement('div');
    typeRow.className = 'flex items-center gap-1.5 mt-1';
    const dot = document.createElement('span');
    dot.className = 'inline-block w-2.5 h-2.5 rounded-full';
    dot.style.backgroundColor = color;
    typeRow.appendChild(dot);
    const typeLabel = document.createElement('span');
    typeLabel.className = 'text-gray-400 text-xs';
    typeLabel.textContent = type;
    typeRow.appendChild(typeLabel);
    this._tooltip.appendChild(typeRow);

    // Description (if present)
    if (d.description) {
      const descEl = document.createElement('div');
      descEl.className = 'text-gray-400 text-xs mt-1';
      descEl.textContent = d.description;
      this._tooltip.appendChild(descEl);
    }

    // Weight
    const weightEl = document.createElement('div');
    weightEl.className = 'text-gray-500 text-xs mt-1';
    weightEl.textContent = `Weight: ${weight}`;
    this._tooltip.appendChild(weightEl);

    this._tooltip.classList.remove('hidden');
    this._tooltip.style.left = `${event.pageX + 12}px`;
    this._tooltip.style.top = `${event.pageY - 10}px`;
  },

  _hideTooltip() {
    if (this._tooltip) {
      this._tooltip.classList.add('hidden');
    }
  },

  // ---------------------------------------------------------------------------
  // Zoom to fit
  // ---------------------------------------------------------------------------

  _zoomToFit(d3) {
    if (!this._svg || !this._g || this._nodes.length === 0) return;

    const padding = 40;
    const bounds = this._g.node().getBBox();
    if (bounds.width === 0 || bounds.height === 0) return;

    const fullWidth = this._width;
    const fullHeight = this._height;
    const scale = Math.min(
      (fullWidth - padding * 2) / bounds.width,
      (fullHeight - padding * 2) / bounds.height,
      2
    );
    const tx = fullWidth / 2 - (bounds.x + bounds.width / 2) * scale;
    const ty = fullHeight / 2 - (bounds.y + bounds.height / 2) * scale;

    this._svg.transition()
      .duration(500)
      .call(
        this._zoom.transform,
        d3.zoomIdentity.translate(tx, ty).scale(scale)
      );
  }
};
