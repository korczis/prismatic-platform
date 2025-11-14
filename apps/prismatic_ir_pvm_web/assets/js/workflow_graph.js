/**
 * Interactive IR Workflow Graph Visualization using D3.js
 *
 * Features:
 * - Node rendering with types (input, transform, output, decision, etc.)
 * - Edge rendering with directional arrows
 * - Interactive drag-and-drop
 * - Zoom and pan
 * - Node selection and highlighting
 * - Real-time updates via LiveView
 */

import * as d3 from "d3";

export class WorkflowGraph {
  constructor(container, options = {}) {
    this.container = container;
    this.width = options.width || container.clientWidth;
    this.height = options.height || 600;
    this.onNodeClick = options.onNodeClick || (() => {});
    this.onNodeDrag = options.onNodeDrag || (() => {});

    this.simulation = null;
    this.svg = null;
    this.g = null;

    this.init();
  }

  init() {
    // Create SVG
    this.svg = d3.select(this.container)
      .append("svg")
      .attr("width", this.width)
      .attr("height", this.height)
      .attr("class", "workflow-graph");

    // Add zoom behavior
    const zoom = d3.zoom()
      .scaleExtent([0.1, 4])
      .on("zoom", (event) => {
        this.g.attr("transform", event.transform);
      });

    this.svg.call(zoom);

    // Create main group for transforms
    this.g = this.svg.append("g");

    // Add arrow markers for edges
    this.svg.append("defs").selectAll("marker")
      .data(["arrow"])
      .enter().append("marker")
      .attr("id", d => d)
      .attr("viewBox", "0 -5 10 10")
      .attr("refX", 20)
      .attr("refY", 0)
      .attr("markerWidth", 6)
      .attr("markerHeight", 6)
      .attr("orient", "auto")
      .append("path")
      .attr("d", "M0,-5L10,0L0,5")
      .attr("fill", "#999");

    // Initialize force simulation
    this.simulation = d3.forceSimulation()
      .force("link", d3.forceLink().id(d => d.id).distance(150))
      .force("charge", d3.forceManyBody().strength(-300))
      .force("center", d3.forceCenter(this.width / 2, this.height / 2))
      .force("collision", d3.forceCollide().radius(50));
  }

  render(data) {
    const { nodes, edges } = data;

    // Convert edges to links with source/target
    const links = edges.map(edge => ({
      source: edge.from,
      target: edge.to,
      label: edge.from_output || ""
    }));

    // Update simulation
    this.simulation.nodes(nodes);
    this.simulation.force("link").links(links);

    // Render edges
    this.renderEdges(links);

    // Render nodes
    this.renderNodes(nodes);

    // Restart simulation
    this.simulation.alpha(1).restart();
  }

  renderEdges(links) {
    // Remove old edges
    this.g.selectAll(".edge").remove();

    // Create edge group
    const edgeGroup = this.g.append("g")
      .attr("class", "edges");

    // Create edges
    const edge = edgeGroup.selectAll(".edge")
      .data(links)
      .enter().append("g")
      .attr("class", "edge");

    // Add edge lines
    edge.append("line")
      .attr("stroke", "#999")
      .attr("stroke-width", 2)
      .attr("marker-end", "url(#arrow)");

    // Add edge labels
    edge.append("text")
      .attr("class", "edge-label")
      .attr("font-size", "10px")
      .attr("fill", "#666")
      .text(d => d.label);

    // Update edge positions on tick
    this.simulation.on("tick", () => {
      edge.select("line")
        .attr("x1", d => d.source.x)
        .attr("y1", d => d.source.y)
        .attr("x2", d => d.target.x)
        .attr("y2", d => d.target.y);

      edge.select("text")
        .attr("x", d => (d.source.x + d.target.x) / 2)
        .attr("y", d => (d.source.y + d.target.y) / 2);
    });
  }

  renderNodes(nodes) {
    // Remove old nodes
    this.g.selectAll(".node").remove();

    // Create node group
    const nodeGroup = this.g.append("g")
      .attr("class", "nodes");

    // Create nodes
    const node = nodeGroup.selectAll(".node")
      .data(nodes)
      .enter().append("g")
      .attr("class", "node")
      .call(this.drag());

    // Add node circles
    node.append("circle")
      .attr("r", 30)
      .attr("fill", d => this.getNodeColor(d.kind))
      .attr("stroke", "#fff")
      .attr("stroke-width", 3)
      .on("click", (event, d) => {
        this.onNodeClick(d);
      });

    // Add node labels
    node.append("text")
      .attr("text-anchor", "middle")
      .attr("dy", ".35em")
      .attr("font-size", "12px")
      .attr("fill", "#fff")
      .text(d => this.getNodeLabel(d));

    // Add node type labels
    node.append("text")
      .attr("text-anchor", "middle")
      .attr("dy", "2.5em")
      .attr("font-size", "10px")
      .attr("fill", "#333")
      .text(d => d.op || d.kind);

    // Update node positions on tick
    this.simulation.on("tick", () => {
      node.attr("transform", d => `translate(${d.x},${d.y})`);
    });
  }

  drag() {
    return d3.drag()
      .on("start", (event, d) => {
        if (!event.active) this.simulation.alphaTarget(0.3).restart();
        d.fx = d.x;
        d.fy = d.y;
      })
      .on("drag", (event, d) => {
        d.fx = event.x;
        d.fy = event.y;
        this.onNodeDrag(d);
      })
      .on("end", (event, d) => {
        if (!event.active) this.simulation.alphaTarget(0);
        d.fx = null;
        d.fy = null;
      });
  }

  getNodeColor(kind) {
    const colors = {
      input: "#3b82f6",      // blue
      transform: "#8b5cf6",  // purple
      side_effect: "#ef4444", // red
      decision: "#f59e0b",   // amber
      aggregate: "#10b981",  // green
      mcp_call: "#06b6d4",   // cyan
      output: "#6366f1"      // indigo
    };
    return colors[kind] || "#6b7280"; // default gray
  }

  getNodeLabel(node) {
    // Extract node number from id (e.g., "n1" -> "1")
    return node.id.replace(/[^0-9]/g, "");
  }

  highlightNode(nodeId) {
    this.g.selectAll(".node circle")
      .attr("stroke", d => d.id === nodeId ? "#fbbf24" : "#fff")
      .attr("stroke-width", d => d.id === nodeId ? 5 : 3);
  }

  updateNodePosition(nodeId, x, y) {
    const node = this.simulation.nodes().find(n => n.id === nodeId);
    if (node) {
      node.x = x;
      node.y = y;
      node.fx = x;
      node.fy = y;
      this.simulation.alpha(0.3).restart();
    }
  }

  destroy() {
    if (this.simulation) {
      this.simulation.stop();
    }
    if (this.svg) {
      this.svg.remove();
    }
  }
}
