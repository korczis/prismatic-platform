/**
 * Agent Coordination Visualizer JavaScript Hooks - Deliverable 3
 *
 * D3.js-based network visualization hooks for real-time agent coordination monitoring.
 * Provides interactive network graph with zoom, pan, filtering, and real-time updates.
 */

// Dark theme configuration for consistency
const DARK_THEME = {
  backgroundColor: '#111827', // gray-900
  textColor: '#f3f4f6',      // gray-100
  primaryColor: '#3b82f6',    // blue-500
  successColor: '#10b981',    // green-500
  warningColor: '#f59e0b',    // yellow-500
  errorColor: '#ef4444',      // red-500
  gridColor: '#374151'        // gray-700
};

/**
 * Main Agent Network Visualization Hook
 *
 * Creates an interactive D3.js force-directed graph showing agent relationships,
 * status updates, and real-time coordination events.
 */
export const AgentNetworkVisualization = {
  mounted() {
    // Listen for D3.js availability events
    this.d3LoadedHandler = () => {
      if (window.d3 && !this.simulation) {
        this.initializeVisualization();
        this.setupEventHandlers();
        this.setupResizeObserver();
      }
    };

    this.d3UnavailableHandler = () => {
      this.renderD3UnavailableMessage();
    };

    window.addEventListener('d3:loaded', this.d3LoadedHandler);
    window.addEventListener('d3:unavailable', this.d3UnavailableHandler);

    this.initializeVisualization();
    this.setupEventHandlers();
    this.setupResizeObserver();

    // Handle initial data
    this.handleEvent('initialize_network', this.handleNetworkInitialization.bind(this));
    this.handleEvent('update_agent_states', this.handleAgentStateUpdate.bind(this));
    this.handleEvent('update_network_topology', this.handleTopologyUpdate.bind(this));
    this.handleEvent('new_coordination_event', this.handleCoordinationEvent.bind(this));
    this.handleEvent('agent_status_change', this.handleAgentStatusChange.bind(this));
    this.handleEvent('task_event', this.handleTaskEvent.bind(this));
    this.handleEvent('network_topology_change', this.handleNetworkTopologyChange.bind(this));
    this.handleEvent('update_network_filter', this.handleNetworkFilter.bind(this));
    this.handleEvent('agent_selected', this.handleAgentSelection.bind(this));
    this.handleEvent('change_network_layout', this.handleLayoutChange.bind(this));
    this.handleEvent('zoom_to_fit', this.zoomToFit.bind(this));
    this.handleEvent('reset_zoom', this.resetZoom.bind(this));
    this.handleEvent('export_network_svg', this.exportSVG.bind(this));
    this.handleEvent('export_network_png', this.exportPNG.bind(this));
  },

  destroyed() {
    if (this.simulation) {
      this.simulation.stop();
    }
    if (this.resizeObserver) {
      this.resizeObserver.disconnect();
    }

    // Clean up D3.js event listeners
    if (this.d3LoadedHandler) {
      window.removeEventListener('d3:loaded', this.d3LoadedHandler);
    }
    if (this.d3UnavailableHandler) {
      window.removeEventListener('d3:unavailable', this.d3UnavailableHandler);
    }
  },

  initializeVisualization() {
    // d3 loaded dynamically by app.js - resolve from window at call time
    const d3 = window.d3;
    if (!d3) {
      this.renderD3UnavailableMessage();
      return;
    }

    const container = this.el;
    const rect = container.getBoundingClientRect();

    this.width = rect.width;
    this.height = rect.height;

    // Clear any existing content
    container.innerHTML = '';

    // Create SVG
    this.svg = d3.select(container)
      .append('svg')
      .attr('width', this.width)
      .attr('height', this.height)
      .style('background-color', DARK_THEME.backgroundColor);

    // Create main group for zooming/panning
    this.mainGroup = this.svg.append('g')
      .attr('class', 'main-group');

    // Setup zoom behavior
    this.zoom = d3.zoom()
      .scaleExtent([0.1, 5])
      .on('zoom', (event) => {
        this.mainGroup.attr('transform', event.transform);
      });

    this.svg.call(this.zoom);

    // Create groups for different elements (order matters for layering)
    this.edgesGroup = this.mainGroup.append('g').attr('class', 'edges');
    this.nodesGroup = this.mainGroup.append('g').attr('class', 'nodes');
    this.labelsGroup = this.mainGroup.append('g').attr('class', 'labels');

    // Initialize data
    this.nodes = [];
    this.edges = [];
    this.filteredNodes = [];
    this.filteredEdges = [];
    this.currentLayout = 'force';

    // Setup force simulation
    this.setupForceSimulation();

  },

  setupForceSimulation() {
    this.simulation = d3.forceSimulation()
      .force('link', d3.forceLink().id(d => d.id).distance(100).strength(0.5))
      .force('charge', d3.forceManyBody().strength(-300))
      .force('center', d3.forceCenter(this.width / 2, this.height / 2))
      .force('collision', d3.forceCollide().radius(d => d.size + 5))
      .on('tick', () => {
        this.updatePositions();
      });
  },

  setupEventHandlers() {
    // Handle clicks outside nodes to deselect
    this.svg.on('click', (event) => {
      if (event.target === this.svg.node()) {
        this.deselectAllNodes();
      }
    });
  },

  setupResizeObserver() {
    this.resizeObserver = new ResizeObserver(entries => {
      for (let entry of entries) {
        const { width, height } = entry.contentRect;
        this.handleResize(width, height);
      }
    });

    this.resizeObserver.observe(this.el);
  },

  handleResize(width, height) {
    this.width = width;
    this.height = height;

    this.svg
      .attr('width', width)
      .attr('height', height);

    // Update force simulation center
    this.simulation
      .force('center', d3.forceCenter(width / 2, height / 2))
      .alpha(0.3)
      .restart();
  },

  handleNetworkInitialization({ nodes, edges, metrics }) {

    this.nodes = nodes.map(node => ({ ...node }));
    this.edges = edges.map(edge => ({ ...edge }));

    this.applyCurrentFilter();
    this.updateVisualization();

    // Initial zoom to fit
    setTimeout(() => {
      this.zoomToFit();
    }, 1000);
  },

  handleAgentStateUpdate({ agents, metrics, tasks }) {
    // Update node statuses and properties
    this.nodes.forEach(node => {
      const agentState = agents[node.id];
      if (agentState) {
        node.status = agentState.status;
        node.color = this.getStatusColor(agentState.status);
        node.metadata = { ...node.metadata, ...agentState.metadata };

        // Update size based on activity
        const hasActiveTask = Object.values(tasks).some(task => task.agent_id === node.id);
        node.size = this.calculateNodeSize(agentState, hasActiveTask);
      }
    });

    this.updateNodeStyles();
  },

  handleTopologyUpdate({ nodes, edges }) {

    // Update existing nodes and add new ones
    const nodeMap = new Map(this.nodes.map(n => [n.id, n]));

    nodes.forEach(newNode => {
      const existingNode = nodeMap.get(newNode.id);
      if (existingNode) {
        // Update existing node but preserve position
        Object.assign(existingNode, newNode, {
          x: existingNode.x,
          y: existingNode.y,
          vx: existingNode.vx,
          vy: existingNode.vy
        });
      } else {
        // Add new node
        this.nodes.push({ ...newNode });
      }
    });

    // Remove nodes that no longer exist
    const newNodeIds = new Set(nodes.map(n => n.id));
    this.nodes = this.nodes.filter(n => newNodeIds.has(n.id));

    // Update edges
    this.edges = edges.map(edge => ({ ...edge }));

    this.applyCurrentFilter();
    this.updateVisualization();
  },

  handleCoordinationEvent(event) {

    // Find related nodes and highlight them briefly
    const relatedNode = this.nodes.find(n => n.id === event.agent_id);
    if (relatedNode) {
      this.highlightNode(relatedNode, event.type);
    }

    // Create a visual effect for the event
    this.createEventEffect(event);
  },

  handleAgentStatusChange({ agent_id, status, metadata, timestamp }) {
    const node = this.nodes.find(n => n.id === agent_id);
    if (node) {
      node.status = status;
      node.color = this.getStatusColor(status);
      node.metadata = { ...node.metadata, ...metadata };

      // Animate status change
      this.animateStatusChange(node, status);
    }
  },

  handleTaskEvent({ task_id, event_type, agent_id, data, timestamp }) {
    const node = this.nodes.find(n => n.id === agent_id);
    if (node) {
      // Visual feedback for task events
      this.createTaskEffect(node, event_type);
    }
  },

  handleNetworkTopologyChange(changes) {

    changes.forEach(change => {
      this.applyTopologyChange(change);
    });

    this.updateVisualization();
  },

  handleNetworkFilter({ filter, visible_agents }) {

    this.currentFilter = filter;
    this.visibleAgentIds = new Set(visible_agents);

    this.applyCurrentFilter();
    this.updateVisualization();
  },

  handleAgentSelection({ agent_id, details }) {
    this.selectedAgentId = agent_id;
    this.highlightSelectedAgent();
  },

  handleLayoutChange({ layout }) {

    this.currentLayout = layout;
    this.applyLayout(layout);
  },

  applyCurrentFilter() {
    if (!this.visibleAgentIds) {
      this.filteredNodes = [...this.nodes];
    } else {
      this.filteredNodes = this.nodes.filter(node => this.visibleAgentIds.has(node.id));
    }

    // Filter edges to only include those between visible nodes
    const visibleNodeIds = new Set(this.filteredNodes.map(n => n.id));
    this.filteredEdges = this.edges.filter(edge =>
      visibleNodeIds.has(edge.source.id || edge.source) &&
      visibleNodeIds.has(edge.target.id || edge.target)
    );
  },

  updateVisualization() {
    this.updateEdges();
    this.updateNodes();
    this.updateLabels();

    // Update simulation
    this.simulation
      .nodes(this.filteredNodes)
      .force('link').links(this.filteredEdges);

    this.simulation.alpha(0.3).restart();
  },

  updateEdges() {
    const edges = this.edgesGroup
      .selectAll('line')
      .data(this.filteredEdges, d => d.id);

    edges.exit().remove();

    edges.enter()
      .append('line')
      .merge(edges)
      .attr('stroke', '#4b5563') // gray-600
      .attr('stroke-width', d => d.strength * 3)
      .attr('stroke-opacity', 0.6)
      .style('pointer-events', 'none');
  },

  updateNodes() {
    const nodes = this.nodesGroup
      .selectAll('circle')
      .data(this.filteredNodes, d => d.id);

    nodes.exit().remove();

    const newNodes = nodes.enter()
      .append('circle')
      .attr('r', d => d.size)
      .attr('fill', d => d.color)
      .attr('stroke', '#1f2937') // gray-800
      .attr('stroke-width', 2)
      .style('cursor', 'pointer')
      .call(this.createDragBehavior());

    // Add hover effects
    newNodes
      .on('mouseenter', (event, d) => {
        this.showNodeTooltip(event, d);
        this.highlightNode(d, 'hover');
      })
      .on('mouseleave', (event, d) => {
        this.hideNodeTooltip();
        this.removeHighlight(d);
      })
      .on('click', (event, d) => {
        event.stopPropagation();
        this.selectAgent(d);
      });

    nodes.merge(newNodes)
      .transition()
      .duration(300)
      .attr('r', d => d.size)
      .attr('fill', d => d.color);
  },

  updateLabels() {
    const labels = this.labelsGroup
      .selectAll('text')
      .data(this.filteredNodes, d => d.id);

    labels.exit().remove();

    labels.enter()
      .append('text')
      .merge(labels)
      .attr('text-anchor', 'middle')
      .attr('dy', d => d.size + 15)
      .attr('fill', DARK_THEME.textColor)
      .attr('font-size', '10px')
      .attr('font-family', 'monospace')
      .style('pointer-events', 'none')
      .text(d => d.label);
  },

  updatePositions() {
    this.nodesGroup.selectAll('circle')
      .attr('cx', d => d.x)
      .attr('cy', d => d.y);

    this.edgesGroup.selectAll('line')
      .attr('x1', d => d.source.x)
      .attr('y1', d => d.source.y)
      .attr('x2', d => d.target.x)
      .attr('y2', d => d.target.y);

    this.labelsGroup.selectAll('text')
      .attr('x', d => d.x)
      .attr('y', d => d.y);
  },

  updateNodeStyles() {
    this.nodesGroup.selectAll('circle')
      .transition()
      .duration(500)
      .attr('r', d => d.size)
      .attr('fill', d => d.color);
  },

  createDragBehavior() {
    return d3.drag()
      .on('start', (event, d) => {
        if (!event.active) this.simulation.alphaTarget(0.3).restart();
        d.fx = d.x;
        d.fy = d.y;
      })
      .on('drag', (event, d) => {
        d.fx = event.x;
        d.fy = event.y;
      })
      .on('end', (event, d) => {
        if (!event.active) this.simulation.alphaTarget(0);
        d.fx = null;
        d.fy = null;
      });
  },

  applyLayout(layout) {
    switch (layout) {
      case 'circular':
        this.applyCircularLayout();
        break;
      case 'hierarchical':
        this.applyHierarchicalLayout();
        break;
      case 'grid':
        this.applyGridLayout();
        break;
      default:
        this.applyForceLayout();
    }
  },

  applyCircularLayout() {
    const radius = Math.min(this.width, this.height) / 3;
    const centerX = this.width / 2;
    const centerY = this.height / 2;

    this.filteredNodes.forEach((node, i) => {
      const angle = (i / this.filteredNodes.length) * 2 * Math.PI;
      node.fx = centerX + radius * Math.cos(angle);
      node.fy = centerY + radius * Math.sin(angle);
    });

    this.simulation.alpha(0.3).restart();

    setTimeout(() => {
      this.filteredNodes.forEach(node => {
        node.fx = null;
        node.fy = null;
      });
    }, 2000);
  },

  applyHierarchicalLayout() {
    // Group by agent type for hierarchical layout
    const groups = {};
    this.filteredNodes.forEach(node => {
      if (!groups[node.type]) groups[node.type] = [];
      groups[node.type].push(node);
    });

    const groupKeys = Object.keys(groups);
    const levelHeight = this.height / (groupKeys.length + 1);

    groupKeys.forEach((type, levelIndex) => {
      const nodes = groups[type];
      const y = levelHeight * (levelIndex + 1);
      const spacing = this.width / (nodes.length + 1);

      nodes.forEach((node, nodeIndex) => {
        node.fx = spacing * (nodeIndex + 1);
        node.fy = y;
      });
    });

    this.simulation.alpha(0.3).restart();

    setTimeout(() => {
      this.filteredNodes.forEach(node => {
        node.fx = null;
        node.fy = null;
      });
    }, 2000);
  },

  applyGridLayout() {
    const cols = Math.ceil(Math.sqrt(this.filteredNodes.length));
    const rows = Math.ceil(this.filteredNodes.length / cols);
    const cellWidth = this.width / cols;
    const cellHeight = this.height / rows;

    this.filteredNodes.forEach((node, i) => {
      const col = i % cols;
      const row = Math.floor(i / cols);

      node.fx = cellWidth * (col + 0.5);
      node.fy = cellHeight * (row + 0.5);
    });

    this.simulation.alpha(0.3).restart();

    setTimeout(() => {
      this.filteredNodes.forEach(node => {
        node.fx = null;
        node.fy = null;
      });
    }, 2000);
  },

  applyForceLayout() {
    // Reset fixed positions and let force simulation take over
    this.filteredNodes.forEach(node => {
      node.fx = null;
      node.fy = null;
    });

    this.simulation.alpha(0.3).restart();
  },

  zoomToFit() {
    if (this.filteredNodes.length === 0) return;

    const bounds = this.getNodeBounds();
    const width = bounds.x[1] - bounds.x[0];
    const height = bounds.y[1] - bounds.y[0];
    const midX = (bounds.x[0] + bounds.x[1]) / 2;
    const midY = (bounds.y[0] + bounds.y[1]) / 2;

    if (width === 0 || height === 0) return;

    const scale = 0.8 / Math.max(width / this.width, height / this.height);
    const translate = [this.width / 2 - scale * midX, this.height / 2 - scale * midY];

    this.svg.transition()
      .duration(750)
      .call(this.zoom.transform, d3.zoomIdentity.translate(translate[0], translate[1]).scale(scale));
  },

  resetZoom() {
    this.svg.transition()
      .duration(500)
      .call(this.zoom.transform, d3.zoomIdentity);
  },

  getNodeBounds() {
    const xs = this.filteredNodes.map(d => d.x).filter(x => x != null);
    const ys = this.filteredNodes.map(d => d.y).filter(y => y != null);

    return {
      x: d3.extent(xs),
      y: d3.extent(ys)
    };
  },

  highlightNode(node, type) {
    const element = this.nodesGroup.select(`circle[data-id="${node.id}"]`);
    if (element.empty()) return;

    const color = type === 'hover' ? '#60a5fa' : this.getEventColor(type);

    element
      .transition()
      .duration(200)
      .attr('stroke', color)
      .attr('stroke-width', 4);
  },

  removeHighlight(node) {
    const element = this.nodesGroup.select(`circle[data-id="${node.id}"]`);
    if (element.empty()) return;

    element
      .transition()
      .duration(200)
      .attr('stroke', '#1f2937')
      .attr('stroke-width', 2);
  },

  highlightSelectedAgent() {
    // Remove previous selections
    this.nodesGroup.selectAll('circle')
      .attr('stroke', '#1f2937')
      .attr('stroke-width', 2);

    if (this.selectedAgentId) {
      const selectedNode = this.nodesGroup.select(`circle[data-id="${this.selectedAgentId}"]`);
      selectedNode
        .attr('stroke', DARK_THEME.primaryColor)
        .attr('stroke-width', 4);
    }
  },

  deselectAllNodes() {
    this.selectedAgentId = null;
    this.nodesGroup.selectAll('circle')
      .attr('stroke', '#1f2937')
      .attr('stroke-width', 2);
  },

  selectAgent(node) {
    this.pushEvent('select_agent', { agent_id: node.id });
  },

  animateStatusChange(node, newStatus) {
    const element = this.nodesGroup.select(`circle[data-id="${node.id}"]`);
    if (element.empty()) return;

    // Pulse effect
    element
      .transition()
      .duration(300)
      .attr('r', node.size * 1.5)
      .transition()
      .duration(300)
      .attr('r', node.size);
  },

  createEventEffect(event) {
    // Create a ripple effect at the related node's position
    const relatedNode = this.filteredNodes.find(n => n.id === event.agent_id);
    if (!relatedNode || !relatedNode.x || !relatedNode.y) return;

    const effect = this.mainGroup
      .append('circle')
      .attr('cx', relatedNode.x)
      .attr('cy', relatedNode.y)
      .attr('r', relatedNode.size)
      .attr('fill', 'none')
      .attr('stroke', this.getEventColor(event.type))
      .attr('stroke-width', 2)
      .attr('opacity', 1);

    effect
      .transition()
      .duration(1000)
      .attr('r', relatedNode.size * 3)
      .attr('opacity', 0)
      .remove();
  },

  createTaskEffect(node, eventType) {
    if (!node.x || !node.y) return;

    const color = eventType === 'started' ? DARK_THEME.successColor :
                  eventType === 'completed' ? DARK_THEME.primaryColor :
                  DARK_THEME.errorColor;

    const effect = this.mainGroup
      .append('circle')
      .attr('cx', node.x)
      .attr('cy', node.y)
      .attr('r', 2)
      .attr('fill', color)
      .attr('opacity', 1);

    effect
      .transition()
      .duration(800)
      .attr('r', node.size * 2)
      .attr('opacity', 0)
      .remove();
  },

  showNodeTooltip(event, node) {
    // Create tooltip if it doesn't exist
    if (!this.tooltip) {
      this.tooltip = d3.select('body')
        .append('div')
        .attr('class', 'agent-tooltip')
        .style('position', 'absolute')
        .style('background', '#1f2937')
        .style('color', '#f3f4f6')
        .style('padding', '8px 12px')
        .style('border-radius', '6px')
        .style('font-size', '12px')
        .style('box-shadow', '0 4px 6px rgba(0, 0, 0, 0.1)')
        .style('pointer-events', 'none')
        .style('opacity', 0);
    }

    const tooltipContent = `
      <strong>${node.label}</strong><br/>
      Type: ${node.type}<br/>
      Status: ${node.status}<br/>
      Size: ${node.size}
    `;

    this.tooltip
      .html(tooltipContent)
      .style('left', (event.pageX + 10) + 'px')
      .style('top', (event.pageY - 10) + 'px')
      .transition()
      .duration(200)
      .style('opacity', 1);
  },

  hideNodeTooltip() {
    if (this.tooltip) {
      this.tooltip
        .transition()
        .duration(200)
        .style('opacity', 0);
    }
  },

  exportSVG({ filename }) {
    const svgData = new XMLSerializer().serializeToString(this.svg.node());
    const blob = new Blob([svgData], { type: 'image/svg+xml' });
    this.downloadBlob(blob, filename);
  },

  exportPNG({ filename }) {
    const canvas = document.createElement('canvas');
    const ctx = canvas.getContext('2d');
    const svgData = new XMLSerializer().serializeToString(this.svg.node());

    canvas.width = this.width;
    canvas.height = this.height;

    const img = new Image();
    img.onload = () => {
      ctx.drawImage(img, 0, 0);
      canvas.toBlob(blob => {
        this.downloadBlob(blob, filename);
      });
    };

    img.src = 'data:image/svg+xml;base64,' + btoa(svgData);
  },

  downloadBlob(blob, filename) {
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = filename;
    document.body.appendChild(a);
    a.click();
    document.body.removeChild(a);
    URL.revokeObjectURL(url);
  },

  getStatusColor(status) {
    switch (status) {
      case 'active': return DARK_THEME.successColor;
      case 'idle': return DARK_THEME.warningColor;
      case 'failed': return DARK_THEME.errorColor;
      default: return '#6b7280'; // gray-500
    }
  },

  getEventColor(eventType) {
    switch (eventType) {
      case 'task_started': return DARK_THEME.successColor;
      case 'task_completed': return DARK_THEME.primaryColor;
      case 'task_failed': return DARK_THEME.errorColor;
      case 'agent_connected': return DARK_THEME.warningColor;
      default: return DARK_THEME.primaryColor;
    }
  },

  calculateNodeSize(agentState, hasActiveTask) {
    let baseSize = 8;

    // Size based on performance
    if (agentState.metadata && agentState.metadata.performance_metrics && agentState.metadata.performance_metrics.tasks_per_hour) {
      const tph = agentState.metadata.performance_metrics.tasks_per_hour;
      if (tph > 30) baseSize += 6;
      else if (tph > 15) baseSize += 3;
    }

    // Size based on status
    switch (agentState.status) {
      case 'active': baseSize += 4; break;
      case 'failed': baseSize -= 2; break;
    }

    // Size based on active tasks
    if (hasActiveTask) baseSize += 2;

    return Math.max(baseSize, 4);
  },

  applyTopologyChange(change) {
    const [changeType, ...args] = change;

    switch (changeType) {
      case 'add_node':
        const [node] = args;
        this.nodes.push({ ...node });
        break;

      case 'remove_node':
        const [nodeId] = args;
        this.nodes = this.nodes.filter(n => n.id !== nodeId);
        break;

      case 'add_edge':
        const [edge] = args;
        this.edges.push({ ...edge });
        break;

      case 'remove_edge':
        const [edgeId] = args;
        this.edges = this.edges.filter(e => e.id !== edgeId);
        break;

      case 'update_node':
        const [updateNodeId, updates] = args;
        const nodeToUpdate = this.nodes.find(n => n.id === updateNodeId);
        if (nodeToUpdate) {
          Object.assign(nodeToUpdate, updates);
        }
        break;
    }
  },

  renderD3UnavailableMessage() {
    // Clear any existing content
    this.el.innerHTML = '';

    // Create main container with secure DOM methods
    const container = document.createElement('div');
    container.className = 'text-center p-8 bg-gray-800/50 rounded-lg border border-gray-700';

    // Warning icon
    const iconContainer = document.createElement('div');
    iconContainer.className = 'mb-4';
    const icon = document.createElement('div');
    icon.className = 'mx-auto h-12 w-12 text-yellow-400 flex items-center justify-center';
    icon.innerHTML = `
      <svg class="h-12 w-12" fill="none" viewBox="0 0 24 24" stroke="currentColor">
        <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-2.5L13.732 4c-.77-.833-1.963-.833-2.732 0L4.082 16.5c-.77.833.192 2.5 1.732 2.5z" />
      </svg>
    `;
    iconContainer.appendChild(icon);

    // Title
    const title = document.createElement('h3');
    title.className = 'text-lg font-medium text-gray-100 mb-3';
    title.textContent = 'Network Visualization Unavailable';

    // Message container
    const messageContainer = document.createElement('div');
    messageContainer.className = 'text-sm text-gray-300 space-y-2 max-w-md mx-auto';

    // Main message
    const mainMessage = document.createElement('p');
    mainMessage.className = 'mb-3';
    mainMessage.textContent = 'D3.js network visualization is blocked by browser security extensions.';

    // MetaMask info box
    const metaMaskBox = document.createElement('div');
    metaMaskBox.className = 'bg-gray-700/50 rounded p-3 text-left';
    const metaMaskTitle = document.createElement('p');
    metaMaskTitle.className = 'font-medium text-gray-200 mb-1';
    metaMaskTitle.textContent = '🦊 MetaMask Users:';
    const metaMaskDesc = document.createElement('p');
    metaMaskDesc.className = 'text-xs';
    metaMaskDesc.textContent = 'MetaMask\'s security features prevent D3.js from loading to protect against malicious scripts.';
    metaMaskBox.appendChild(metaMaskTitle);
    metaMaskBox.appendChild(metaMaskDesc);

    // Alternatives info
    const alternativesBox = document.createElement('div');
    alternativesBox.className = 'mt-4 text-xs text-gray-400';
    const altData = document.createElement('p');
    altData.innerHTML = '<strong>Alternative:</strong> Agent coordination data is available in the dashboard tables and Chart.js visualizations.';
    const enableInfo = document.createElement('p');
    enableInfo.className = 'mt-1';
    enableInfo.innerHTML = '<strong>To enable:</strong> Temporarily disable MetaMask on this page or use a different browser profile.';
    alternativesBox.appendChild(altData);
    alternativesBox.appendChild(enableInfo);

    // Retry button
    const buttonContainer = document.createElement('div');
    buttonContainer.className = 'mt-6';
    const retryButton = document.createElement('button');
    retryButton.className = 'px-4 py-2 bg-blue-600 hover:bg-blue-700 text-white text-sm rounded-lg transition-colors';
    retryButton.textContent = 'Retry Visualization';
    retryButton.addEventListener('click', () => window.location.reload());
    buttonContainer.appendChild(retryButton);

    // Assemble the message
    messageContainer.appendChild(mainMessage);
    messageContainer.appendChild(metaMaskBox);
    messageContainer.appendChild(alternativesBox);

    container.appendChild(iconContainer);
    container.appendChild(title);
    container.appendChild(messageContainer);
    container.appendChild(buttonContainer);

    this.el.appendChild(container);
  }
};

// D3.js is loaded dynamically in app.js via import('d3') and exposed as window.d3.
// No CDN fallback - if D3 is unavailable (e.g., MetaMask SES lockdown),
// visualizations degrade gracefully via the window.d3 guard in each hook.
