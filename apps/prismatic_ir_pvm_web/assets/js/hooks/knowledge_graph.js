// Knowledge Graph D3.js Hook for Phoenix LiveView
// Visualizes session context relationships as an interactive force-directed graph

export const KnowledgeGraph = {
  mounted() {
    this.initializeGraph();
    this.renderGraph();
  },

  updated() {
    this.renderGraph();
  },

  initializeGraph() {
    // Get container dimensions
    const container = this.el;
    const width = container.clientWidth;
    const height = container.clientHeight;

    // Create SVG
    this.svg = d3.select(this.el)
      .append("svg")
      .attr("width", width)
      .attr("height", height)
      .attr("class", "knowledge-graph-svg");

    // Create zoom behavior
    const zoom = d3.zoom()
      .scaleExtent([0.1, 10])
      .on("zoom", (event) => {
        this.g.attr("transform", event.transform);
      });

    this.svg.call(zoom);

    // Create main group for zooming/panning
    this.g = this.svg.append("g");

    // Create arrow markers for edges
    this.svg.append("defs").selectAll("marker")
      .data(["MODIFIED", "CREATED", "COMPLETED", "MADE_DECISION", "IMPACTS", "DEPENDS_ON", "FOLLOWS", "USED_AGENT"])
      .enter().append("marker")
      .attr("id", d => `arrow-${d}`)
      .attr("viewBox", "0 -5 10 10")
      .attr("refX", 20)
      .attr("refY", 0)
      .attr("markerWidth", 6)
      .attr("markerHeight", 6)
      .attr("orient", "auto")
      .append("path")
      .attr("d", "M0,-5L10,0L0,5")
      .attr("fill", "#999");

    // Initialize simulation
    this.simulation = d3.forceSimulation()
      .force("link", d3.forceLink().id(d => d.id).distance(100))
      .force("charge", d3.forceManyBody().strength(-300))
      .force("center", d3.forceCenter(width / 2, height / 2))
      .force("collision", d3.forceCollide().radius(30));
  },

  renderGraph() {
    const graphData = JSON.parse(this.el.dataset.graph);

    if (!graphData || !graphData.nodes || graphData.nodes.length === 0) {
      return;
    }

    // Clear existing elements
    this.g.selectAll(".links").remove();
    this.g.selectAll(".nodes").remove();

    // Create links
    const link = this.g.append("g")
      .attr("class", "links")
      .selectAll("line")
      .data(graphData.edges)
      .enter().append("line")
      .attr("stroke", "#999")
      .attr("stroke-opacity", 0.6)
      .attr("stroke-width", d => Math.sqrt(d.weight || 1))
      .attr("marker-end", d => `url(#arrow-${d.type})`);

    // Create nodes
    const node = this.g.append("g")
      .attr("class", "nodes")
      .selectAll("g")
      .data(graphData.nodes)
      .enter().append("g")
      .call(d3.drag()
        .on("start", (event, d) => this.dragStarted(event, d))
        .on("drag", (event, d) => this.dragged(event, d))
        .on("end", (event, d) => this.dragEnded(event, d)));

    // Add circles to nodes
    node.append("circle")
      .attr("r", d => this.getNodeRadius(d))
      .attr("fill", d => this.getNodeColor(d.type))
      .attr("stroke", "#fff")
      .attr("stroke-width", 2);

    // Add labels to nodes
    node.append("text")
      .text(d => this.getNodeLabel(d))
      .attr("x", 12)
      .attr("y", 4)
      .attr("class", "node-label")
      .style("font-size", "10px")
      .style("fill", "#333");

    // Add tooltips
    node.append("title")
      .text(d => this.getNodeTooltip(d));

    // Click handler for nodes
    node.on("click", (event, d) => {
      event.stopPropagation();
      this.pushEvent("select_node", {
        node_id: d.id,
        node_type: d.type,
        node_data: d
      });
    });

    // Double-click to expand
    node.on("dblclick", (event, d) => {
      event.stopPropagation();
      this.pushEvent("expand_node", {
        node_id: d.id,
        node_type: d.type
      });
    });

    // Update simulation
    this.simulation
      .nodes(graphData.nodes)
      .on("tick", () => {
        link
          .attr("x1", d => d.source.x)
          .attr("y1", d => d.source.y)
          .attr("x2", d => d.target.x)
          .attr("y2", d => d.target.y);

        node.attr("transform", d => `translate(${d.x},${d.y})`);
      });

    this.simulation.force("link")
      .links(graphData.edges);

    this.simulation.alpha(1).restart();
  },

  getNodeRadius(node) {
    const baseRadius = 8;
    const scaleFactor = {
      "Session": 1.5,
      "File": 1.2,
      "Decision": 1.3,
      "Ticket": 1.1,
      "Action": 1.0,
      "Agent": 1.4
    };
    return baseRadius * (scaleFactor[node.type] || 1);
  },

  getNodeColor(type) {
    const colors = {
      "Session": "#3b82f6",    // blue-500
      "File": "#10b981",       // green-500
      "Decision": "#f59e0b",   // yellow-500
      "Ticket": "#ef4444",     // red-500
      "Action": "#8b5cf6",     // purple-500
      "Agent": "#f97316"       // orange-500
    };
    return colors[type] || "#6b7280"; // gray-500
  },

  getNodeLabel(node) {
    if (node.name) return node.name.substring(0, 20);
    if (node.session_id) return node.session_id.substring(0, 15);
    if (node.path) return node.path.split('/').pop().substring(0, 15);
    return node.id.substring(0, 15);
  },

  getNodeTooltip(node) {
    const lines = [
      `Type: ${node.type}`,
      `ID: ${node.id}`
    ];

    if (node.name) lines.push(`Name: ${node.name}`);
    if (node.session_id) lines.push(`Session: ${node.session_id}`);
    if (node.path) lines.push(`Path: ${node.path}`);
    if (node.description) lines.push(`Description: ${node.description}`);
    if (node.status) lines.push(`Status: ${node.status}`);

    return lines.join('\n');
  },

  dragStarted(event, d) {
    if (!event.active) this.simulation.alphaTarget(0.3).restart();
    d.fx = d.x;
    d.fy = d.y;
  },

  dragged(event, d) {
    d.fx = event.x;
    d.fy = event.y;
  },

  dragEnded(event, d) {
    if (!event.active) this.simulation.alphaTarget(0);
    d.fx = null;
    d.fy = null;
  },

  destroyed() {
    if (this.simulation) {
      this.simulation.stop();
    }
  }
};
