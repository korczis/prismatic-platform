/**
 * Mycelial Network Visualization Hook
 *
 * Real-time visualization of the mycelial network topology, pattern propagation,
 * and cross-domain knowledge flows. Provides:
 * - Interactive network graph with force-directed layout
 * - Pattern propagation flow visualization
 * - Domain health indicators
 * - Knowledge synthesis pathways
 *
 * NMND Compliance: Full implementation, zero stubs
 * NWB Compliance: Permanent architecture with no backwards compatibility
 */

import { LiveViewHook } from '../types';

// Mycelial Network types
export interface NetworkNode {
  id: string;
  type: 'domain' | 'pattern' | 'subsystem' | 'agent';
  label: string;
  health: number; // 0.0 - 1.0
  activity_level: number;
  connections: number;
  metadata: Record<string, unknown>;
  x?: number;
  y?: number;
  vx?: number;
  vy?: number;
}

export interface NetworkEdge {
  source: string;
  target: string;
  type: 'propagation' | 'dependency' | 'communication' | 'evolution';
  strength: number;
  active: boolean;
  data_flow_rate: number;
}

export interface PropagationEvent {
  id: string;
  pattern_id: string;
  source_domain: string;
  target_domain: string;
  status: 'started' | 'in_progress' | 'completed' | 'failed';
  progress: number;
  timestamp: string;
}

export interface NetworkStats {
  total_nodes: number;
  total_edges: number;
  average_health: number;
  propagation_success_rate: number;
  active_flows: number;
  network_coherence: number;
}

export interface MycelialNetworkHook extends LiveViewHook {
  // Canvas state
  canvas: HTMLCanvasElement | null;
  ctx: CanvasRenderingContext2D | null;
  width: number;
  height: number;

  // Network state
  nodes: Map<string, NetworkNode>;
  edges: NetworkEdge[];
  propagationEvents: PropagationEvent[];
  networkStats: NetworkStats;

  // Animation state
  animationFrameId: number | null;
  simulationRunning: boolean;
  lastFrameTime: number;

  // Interaction state
  hoveredNode: NetworkNode | null;
  selectedNode: NetworkNode | null;
  isDragging: boolean;
  dragOffset: { x: number; y: number };

  // Configuration
  config: NetworkConfig;

  // Lifecycle methods
  initializeNetwork(): void;
  setupCanvas(): void;
  bindCanvasEvents(): void;
  startSimulation(): void;
  stopSimulation(): void;

  // Rendering methods
  render(): void;
  renderNodes(): void;
  renderEdges(): void;
  renderPropagations(): void;
  renderStats(): void;
  renderTooltip(): void;

  // Simulation methods
  runSimulationStep(deltaTime: number): void;
  applyForces(): void;
  applyRepulsion(): void;
  applyAttraction(): void;
  applyCenter(): void;
  updatePositions(deltaTime: number): void;

  // Interaction methods
  handleMouseMove(event: MouseEvent): void;
  handleMouseDown(event: MouseEvent): void;
  handleMouseUp(event: MouseEvent): void;
  handleClick(event: MouseEvent): void;
  findNodeAtPosition(x: number, y: number): NetworkNode | null;

  // Update methods
  updateNetworkState(nodes: NetworkNode[], edges: NetworkEdge[]): void;
  updatePropagations(events: PropagationEvent[]): void;
  updateStats(stats: NetworkStats): void;

  // Utility methods
  getNodeColor(node: NetworkNode): string;
  getEdgeColor(edge: NetworkEdge): string;
  getNodeRadius(node: NetworkNode): number;
  formatNetworkStats(): string;

  // Telemetry
  reportNetworkMetric(name: string, value: number): void;
}

interface NetworkConfig {
  nodeRadius: { min: number; max: number };
  edgeWidth: { min: number; max: number };
  repulsionStrength: number;
  attractionStrength: number;
  centerStrength: number;
  dampingFactor: number;
  velocityDecay: number;
  maxVelocity: number;
  simulationAlpha: number;
  alphaDecay: number;
  alphaMin: number;
}

const DEFAULT_CONFIG: NetworkConfig = {
  nodeRadius: { min: 8, max: 24 },
  edgeWidth: { min: 1, max: 4 },
  repulsionStrength: 300,
  attractionStrength: 0.1,
  centerStrength: 0.02,
  dampingFactor: 0.9,
  velocityDecay: 0.4,
  maxVelocity: 50,
  simulationAlpha: 1.0,
  alphaDecay: 0.02,
  alphaMin: 0.001,
};

export const MycelialNetworkHook: MycelialNetworkHook = {
  // Canvas state
  canvas: null,
  ctx: null,
  width: 800,
  height: 600,

  // Network state
  nodes: new Map(),
  edges: [],
  propagationEvents: [],
  networkStats: {
    total_nodes: 0,
    total_edges: 0,
    average_health: 0,
    propagation_success_rate: 0,
    active_flows: 0,
    network_coherence: 0,
  },

  // Animation state
  animationFrameId: null,
  simulationRunning: false,
  lastFrameTime: 0,

  // Interaction state
  hoveredNode: null,
  selectedNode: null,
  isDragging: false,
  dragOffset: { x: 0, y: 0 },

  // Configuration
  config: { ...DEFAULT_CONFIG },

  // LiveView required properties
  el: null as unknown as HTMLElement,
  pushEvent: null as any,
  pushEventTo: null as any,
  handleEvent: null as any,
  upload: null as any,
  uploadTo: null as any,

  mounted() {
    this.initializeNetwork();

    // Listen for network updates
    this.handleEvent('network_update', (payload: { nodes: NetworkNode[]; edges: NetworkEdge[] }) => {
      this.updateNetworkState(payload.nodes, payload.edges);
    });

    this.handleEvent('propagation_events', (payload: { events: PropagationEvent[] }) => {
      this.updatePropagations(payload.events);
    });

    this.handleEvent('network_stats', (payload: NetworkStats) => {
      this.updateStats(payload);
    });

    // Request initial network state
    this.pushEvent('request_network_state');
  },

  updated() {
    // Handle resize on update
    this.setupCanvas();
  },

  destroyed() {
    this.stopSimulation();
  },

  disconnected() {
    this.stopSimulation();
  },

  reconnected() {
    this.pushEvent('request_network_state');
    this.startSimulation();
  },

  initializeNetwork() {
    this.setupCanvas();
    this.bindCanvasEvents();
    this.startSimulation();
  },

  setupCanvas() {
    this.canvas = this.el.querySelector('[data-network-canvas]') as HTMLCanvasElement;
    if (!this.canvas) return;

    this.ctx = this.canvas.getContext('2d');
    if (!this.ctx) return;

    // Handle high DPI displays
    const dpr = window.devicePixelRatio || 1;
    const rect = this.canvas.getBoundingClientRect();

    this.width = rect.width;
    this.height = rect.height;

    this.canvas.width = rect.width * dpr;
    this.canvas.height = rect.height * dpr;

    this.ctx.scale(dpr, dpr);
    this.canvas.style.width = `${rect.width}px`;
    this.canvas.style.height = `${rect.height}px`;
  },

  bindCanvasEvents() {
    if (!this.canvas) return;

    this.canvas.addEventListener('mousemove', (e) => this.handleMouseMove(e));
    this.canvas.addEventListener('mousedown', (e) => this.handleMouseDown(e));
    this.canvas.addEventListener('mouseup', (e) => this.handleMouseUp(e));
    this.canvas.addEventListener('click', (e) => this.handleClick(e));
    this.canvas.addEventListener('mouseleave', () => {
      this.hoveredNode = null;
      this.isDragging = false;
    });

    // Handle resize
    const resizeObserver = new ResizeObserver(() => {
      this.setupCanvas();
    });
    resizeObserver.observe(this.canvas);
  },

  startSimulation() {
    if (this.simulationRunning) return;

    this.simulationRunning = true;
    this.lastFrameTime = performance.now();
    this.config.simulationAlpha = 1.0;

    const animate = (currentTime: number) => {
      if (!this.simulationRunning) return;

      const deltaTime = Math.min((currentTime - this.lastFrameTime) / 1000, 0.1);
      this.lastFrameTime = currentTime;

      this.runSimulationStep(deltaTime);
      this.render();

      this.animationFrameId = requestAnimationFrame(animate);
    };

    this.animationFrameId = requestAnimationFrame(animate);
  },

  stopSimulation() {
    this.simulationRunning = false;
    if (this.animationFrameId !== null) {
      cancelAnimationFrame(this.animationFrameId);
      this.animationFrameId = null;
    }
  },

  runSimulationStep(deltaTime: number) {
    if (this.config.simulationAlpha < this.config.alphaMin) return;

    this.applyForces();
    this.updatePositions(deltaTime);

    this.config.simulationAlpha *= 1 - this.config.alphaDecay;
  },

  applyForces() {
    this.applyRepulsion();
    this.applyAttraction();
    this.applyCenter();
  },

  applyRepulsion() {
    const nodes: NetworkNode[] = Array.from(this.nodes.values());

    for (let i = 0; i < nodes.length; i++) {
      for (let j = i + 1; j < nodes.length; j++) {
        const nodeA = nodes[i];
        const nodeB = nodes[j];

        if (
          nodeA.x === undefined ||
          nodeA.y === undefined ||
          nodeB.x === undefined ||
          nodeB.y === undefined
        ) {
          continue;
        }

        const dx = nodeB.x - nodeA.x;
        const dy = nodeB.y - nodeA.y;
        const distance = Math.sqrt(dx * dx + dy * dy) || 1;

        const force = (this.config.repulsionStrength * this.config.simulationAlpha) / (distance * distance);

        const fx = (dx / distance) * force;
        const fy = (dy / distance) * force;

        nodeA.vx = (nodeA.vx || 0) - fx;
        nodeA.vy = (nodeA.vy || 0) - fy;
        nodeB.vx = (nodeB.vx || 0) + fx;
        nodeB.vy = (nodeB.vy || 0) + fy;
      }
    }
  },

  applyAttraction() {
    for (const edge of this.edges) {
      const source = this.nodes.get(edge.source);
      const target = this.nodes.get(edge.target);

      if (
        !source ||
        !target ||
        source.x === undefined ||
        source.y === undefined ||
        target.x === undefined ||
        target.y === undefined
      ) {
        continue;
      }

      const dx = target.x - source.x;
      const dy = target.y - source.y;
      const distance = Math.sqrt(dx * dx + dy * dy) || 1;

      const force = distance * this.config.attractionStrength * edge.strength * this.config.simulationAlpha;

      const fx = (dx / distance) * force;
      const fy = (dy / distance) * force;

      source.vx = (source.vx || 0) + fx;
      source.vy = (source.vy || 0) + fy;
      target.vx = (target.vx || 0) - fx;
      target.vy = (target.vy || 0) - fy;
    }
  },

  applyCenter() {
    const centerX = this.width / 2;
    const centerY = this.height / 2;

    for (const node of this.nodes.values()) {
      if (node.x === undefined || node.y === undefined) continue;

      const dx = centerX - node.x;
      const dy = centerY - node.y;

      node.vx = (node.vx || 0) + dx * this.config.centerStrength * this.config.simulationAlpha;
      node.vy = (node.vy || 0) + dy * this.config.centerStrength * this.config.simulationAlpha;
    }
  },

  updatePositions(deltaTime: number) {
    for (const node of this.nodes.values()) {
      if (this.isDragging && this.selectedNode && node.id === this.selectedNode.id) {
        continue;
      }

      // Apply velocity decay
      node.vx = (node.vx || 0) * this.config.velocityDecay;
      node.vy = (node.vy || 0) * this.config.velocityDecay;

      // Clamp velocity
      const speed = Math.sqrt((node.vx || 0) ** 2 + (node.vy || 0) ** 2);
      if (speed > this.config.maxVelocity) {
        const scale = this.config.maxVelocity / speed;
        node.vx = (node.vx || 0) * scale;
        node.vy = (node.vy || 0) * scale;
      }

      // Update position
      node.x = (node.x || this.width / 2) + (node.vx || 0) * deltaTime;
      node.y = (node.y || this.height / 2) + (node.vy || 0) * deltaTime;

      // Keep within bounds
      const radius = this.getNodeRadius(node);
      node.x = Math.max(radius, Math.min(this.width - radius, node.x));
      node.y = Math.max(radius, Math.min(this.height - radius, node.y));
    }
  },

  render() {
    if (!this.ctx || !this.canvas) return;

    // Clear canvas with dark background
    this.ctx.fillStyle = 'rgba(3, 7, 18, 1)';
    this.ctx.fillRect(0, 0, this.width, this.height);

    // Render layers in order
    this.renderEdges();
    this.renderPropagations();
    this.renderNodes();
    this.renderStats();
    this.renderTooltip();
  },

  renderNodes() {
    if (!this.ctx) return;

    for (const node of this.nodes.values()) {
      if (node.x === undefined || node.y === undefined) continue;

      const radius = this.getNodeRadius(node);
      const color = this.getNodeColor(node);

      // Draw glow for active nodes
      if (node.activity_level > 0.5) {
        const gradient = this.ctx.createRadialGradient(
          node.x,
          node.y,
          0,
          node.x,
          node.y,
          radius * 2
        );
        gradient.addColorStop(0, `${color}80`);
        gradient.addColorStop(1, 'transparent');

        this.ctx.fillStyle = gradient;
        this.ctx.beginPath();
        this.ctx.arc(node.x, node.y, radius * 2, 0, Math.PI * 2);
        this.ctx.fill();
      }

      // Draw node
      this.ctx.fillStyle = color;
      this.ctx.beginPath();
      this.ctx.arc(node.x, node.y, radius, 0, Math.PI * 2);
      this.ctx.fill();

      // Draw border for selected/hovered nodes
      if (this.selectedNode && this.selectedNode.id === node.id) {
        this.ctx.strokeStyle = '#fff';
        this.ctx.lineWidth = 3;
        this.ctx.stroke();
      } else if (this.hoveredNode && this.hoveredNode.id === node.id) {
        this.ctx.strokeStyle = 'rgba(255, 255, 255, 0.5)';
        this.ctx.lineWidth = 2;
        this.ctx.stroke();
      }

      // Draw label
      if (radius > 10) {
        this.ctx.fillStyle = '#fff';
        this.ctx.font = '10px Inter, sans-serif';
        this.ctx.textAlign = 'center';
        this.ctx.textBaseline = 'middle';
        this.ctx.fillText(node.label.substring(0, 8), node.x, node.y + radius + 12);
      }
    }
  },

  renderEdges() {
    if (!this.ctx) return;

    for (const edge of this.edges) {
      const source = this.nodes.get(edge.source);
      const target = this.nodes.get(edge.target);

      if (
        !source ||
        !target ||
        source.x === undefined ||
        source.y === undefined ||
        target.x === undefined ||
        target.y === undefined
      ) {
        continue;
      }

      const color = this.getEdgeColor(edge);
      const width =
        this.config.edgeWidth.min +
        (this.config.edgeWidth.max - this.config.edgeWidth.min) * edge.strength;

      // Draw edge
      this.ctx.strokeStyle = color;
      this.ctx.lineWidth = width;
      this.ctx.globalAlpha = edge.active ? 0.8 : 0.3;

      this.ctx.beginPath();
      this.ctx.moveTo(source.x, source.y);
      this.ctx.lineTo(target.x, target.y);
      this.ctx.stroke();

      this.ctx.globalAlpha = 1;

      // Draw data flow animation for active edges
      if (edge.active && edge.data_flow_rate > 0) {
        this.drawDataFlow(source, target, edge.data_flow_rate);
      }
    }
  },

  renderPropagations() {
    if (!this.ctx) return;

    const activePropagations = this.propagationEvents.filter(
      (p) => p.status === 'started' || p.status === 'in_progress'
    );

    for (const propagation of activePropagations) {
      const sourceNode = this.findNodeByDomain(propagation.source_domain);
      const targetNode = this.findNodeByDomain(propagation.target_domain);

      if (!sourceNode || !targetNode) continue;
      if (
        sourceNode.x === undefined ||
        sourceNode.y === undefined ||
        targetNode.x === undefined ||
        targetNode.y === undefined
      ) {
        continue;
      }

      // Draw propagation arc
      const midX = (sourceNode.x + targetNode.x) / 2;
      const midY = (sourceNode.y + targetNode.y) / 2 - 30;

      const gradient = this.ctx.createLinearGradient(
        sourceNode.x,
        sourceNode.y,
        targetNode.x,
        targetNode.y
      );
      gradient.addColorStop(0, 'rgba(147, 51, 234, 0.8)');
      gradient.addColorStop(propagation.progress / 100, 'rgba(59, 130, 246, 0.8)');
      gradient.addColorStop(1, 'rgba(59, 130, 246, 0.2)');

      this.ctx.strokeStyle = gradient;
      this.ctx.lineWidth = 3;
      this.ctx.setLineDash([5, 5]);

      this.ctx.beginPath();
      this.ctx.moveTo(sourceNode.x, sourceNode.y);
      this.ctx.quadraticCurveTo(midX, midY, targetNode.x, targetNode.y);
      this.ctx.stroke();

      this.ctx.setLineDash([]);

      // Draw progress indicator
      const progressX = sourceNode.x + (targetNode.x - sourceNode.x) * (propagation.progress / 100);
      const progressY = sourceNode.y + (targetNode.y - sourceNode.y) * (propagation.progress / 100);

      this.ctx.fillStyle = '#9333ea';
      this.ctx.beginPath();
      this.ctx.arc(progressX, progressY, 5, 0, Math.PI * 2);
      this.ctx.fill();
    }
  },

  renderStats() {
    if (!this.ctx) return;

    const statsText = this.formatNetworkStats();
    const lines = statsText.split('\n');

    this.ctx.fillStyle = 'rgba(255, 255, 255, 0.7)';
    this.ctx.font = '11px Inter, sans-serif';
    this.ctx.textAlign = 'left';
    this.ctx.textBaseline = 'top';

    lines.forEach((line, index) => {
      this.ctx!.fillText(line, 10, 10 + index * 16);
    });
  },

  renderTooltip() {
    if (!this.ctx || !this.hoveredNode) return;

    const node = this.hoveredNode;
    if (node.x === undefined || node.y === undefined) return;

    const tooltipText = [
      `${node.label}`,
      `Type: ${node.type}`,
      `Health: ${(node.health * 100).toFixed(0)}%`,
      `Connections: ${node.connections}`,
    ];

    const padding = 8;
    const lineHeight = 16;
    const tooltipWidth = 140;
    const tooltipHeight = tooltipText.length * lineHeight + padding * 2;

    let tooltipX = node.x + 20;
    let tooltipY = node.y - tooltipHeight / 2;

    // Keep tooltip on screen
    if (tooltipX + tooltipWidth > this.width) {
      tooltipX = node.x - tooltipWidth - 20;
    }
    if (tooltipY < 0) {
      tooltipY = 0;
    }
    if (tooltipY + tooltipHeight > this.height) {
      tooltipY = this.height - tooltipHeight;
    }

    // Draw tooltip background
    this.ctx.fillStyle = 'rgba(15, 23, 42, 0.95)';
    this.ctx.strokeStyle = 'rgba(148, 163, 184, 0.3)';
    this.ctx.lineWidth = 1;

    this.ctx.beginPath();
    this.ctx.roundRect(tooltipX, tooltipY, tooltipWidth, tooltipHeight, 4);
    this.ctx.fill();
    this.ctx.stroke();

    // Draw tooltip text
    this.ctx.fillStyle = '#fff';
    this.ctx.font = '11px Inter, sans-serif';
    this.ctx.textAlign = 'left';
    this.ctx.textBaseline = 'top';

    tooltipText.forEach((line, index) => {
      this.ctx!.fillText(line, tooltipX + padding, tooltipY + padding + index * lineHeight);
    });
  },

  handleMouseMove(event: MouseEvent) {
    if (!this.canvas) return;

    const rect = this.canvas.getBoundingClientRect();
    const x = event.clientX - rect.left;
    const y = event.clientY - rect.top;

    if (this.isDragging && this.selectedNode) {
      this.selectedNode.x = x - this.dragOffset.x;
      this.selectedNode.y = y - this.dragOffset.y;
      this.selectedNode.vx = 0;
      this.selectedNode.vy = 0;
      // Reheat simulation
      this.config.simulationAlpha = 0.3;
    } else {
      this.hoveredNode = this.findNodeAtPosition(x, y);
      this.canvas.style.cursor = this.hoveredNode ? 'pointer' : 'default';
    }
  },

  handleMouseDown(event: MouseEvent) {
    if (!this.canvas) return;

    const rect = this.canvas.getBoundingClientRect();
    const x = event.clientX - rect.left;
    const y = event.clientY - rect.top;

    const node = this.findNodeAtPosition(x, y);
    if (node && node.x !== undefined && node.y !== undefined) {
      this.selectedNode = node;
      this.isDragging = true;
      this.dragOffset = {
        x: x - node.x,
        y: y - node.y,
      };
    }
  },

  handleMouseUp(_event: MouseEvent) {
    this.isDragging = false;
  },

  handleClick(event: MouseEvent) {
    if (!this.canvas || this.isDragging) return;

    const rect = this.canvas.getBoundingClientRect();
    const x = event.clientX - rect.left;
    const y = event.clientY - rect.top;

    const node = this.findNodeAtPosition(x, y);
    if (node) {
      this.selectedNode = node;
      this.pushEvent('node_selected', { node_id: node.id, node_type: node.type });
    } else {
      this.selectedNode = null;
    }
  },

  findNodeAtPosition(x: number, y: number): NetworkNode | null {
    for (const node of this.nodes.values()) {
      if (node.x === undefined || node.y === undefined) continue;

      const radius = this.getNodeRadius(node);
      const dx = x - node.x;
      const dy = y - node.y;

      if (dx * dx + dy * dy <= radius * radius) {
        return node;
      }
    }
    return null;
  },

  updateNetworkState(nodes: NetworkNode[], edges: NetworkEdge[]) {
    // Update nodes, preserving positions
    for (const newNode of nodes) {
      const existingNode = this.nodes.get(newNode.id);
      if (existingNode) {
        // Preserve position and velocity
        newNode.x = existingNode.x;
        newNode.y = existingNode.y;
        newNode.vx = existingNode.vx;
        newNode.vy = existingNode.vy;
      } else {
        // Initialize new node position randomly around center
        newNode.x = this.width / 2 + (Math.random() - 0.5) * 200;
        newNode.y = this.height / 2 + (Math.random() - 0.5) * 200;
        newNode.vx = 0;
        newNode.vy = 0;
      }
      this.nodes.set(newNode.id, newNode);
    }

    // Remove nodes that no longer exist
    const newNodeIds = new Set(nodes.map((n) => n.id));
    for (const id of this.nodes.keys()) {
      if (!newNodeIds.has(id)) {
        this.nodes.delete(id);
      }
    }

    this.edges = edges;

    // Reheat simulation
    this.config.simulationAlpha = 0.5;

    this.reportNetworkMetric('network_nodes', this.nodes.size);
    this.reportNetworkMetric('network_edges', this.edges.length);
  },

  updatePropagations(events: PropagationEvent[]) {
    this.propagationEvents = events;
  },

  updateStats(stats: NetworkStats) {
    this.networkStats = stats;
  },

  getNodeColor(node: NetworkNode): string {
    const typeColors: Record<string, string> = {
      domain: '#9333ea', // Purple
      pattern: '#3b82f6', // Blue
      subsystem: '#22c55e', // Green
      agent: '#f59e0b', // Amber
    };

    const baseColor = typeColors[node.type] || '#6b7280';

    // Adjust brightness based on health
    if (node.health < 0.5) {
      return this.adjustBrightness(baseColor, -0.3);
    }
    return baseColor;
  },

  getEdgeColor(edge: NetworkEdge): string {
    const typeColors: Record<string, string> = {
      propagation: '#9333ea',
      dependency: '#6b7280',
      communication: '#3b82f6',
      evolution: '#22c55e',
    };
    return typeColors[edge.type] || '#6b7280';
  },

  getNodeRadius(node: NetworkNode): number {
    const baseRadius =
      this.config.nodeRadius.min +
      (this.config.nodeRadius.max - this.config.nodeRadius.min) *
        Math.min(node.connections / 10, 1);
    return baseRadius * (0.8 + node.activity_level * 0.4);
  },

  formatNetworkStats(): string {
    return [
      `Nodes: ${this.networkStats.total_nodes}`,
      `Edges: ${this.networkStats.total_edges}`,
      `Health: ${(this.networkStats.average_health * 100).toFixed(0)}%`,
      `Coherence: ${(this.networkStats.network_coherence * 100).toFixed(0)}%`,
      `Active Flows: ${this.networkStats.active_flows}`,
    ].join('\n');
  },

  reportNetworkMetric(name: string, value: number) {
    if (window.telemetryHooks && window.telemetryHooks.recordMetric) {
      window.telemetryHooks.recordMetric(name, value, {
        component: 'mycelial_network',
        timestamp: Date.now(),
      });
    }
  },

  // Private helper methods
  drawDataFlow(
    source: NetworkNode,
    target: NetworkNode,
    rate: number
  ) {
    if (!this.ctx || source.x === undefined || source.y === undefined ||
        target.x === undefined || target.y === undefined) return;

    const time = Date.now() / 1000;
    const dx = target.x - source.x;
    const dy = target.y - source.y;
    const distance = Math.sqrt(dx * dx + dy * dy);

    const particleCount = Math.ceil(rate * 3);

    for (let i = 0; i < particleCount; i++) {
      const t = ((time * rate + i / particleCount) % 1);
      const x = source.x + dx * t;
      const y = source.y + dy * t;

      this.ctx.fillStyle = 'rgba(147, 51, 234, 0.8)';
      this.ctx.beginPath();
      this.ctx.arc(x, y, 2, 0, Math.PI * 2);
      this.ctx.fill();
    }
  },

  findNodeByDomain(domain: string): NetworkNode | undefined {
    for (const node of this.nodes.values()) {
      if (node.type === 'domain' && node.label.toLowerCase() === domain.toLowerCase()) {
        return node;
      }
    }
    return undefined;
  },

  adjustBrightness(color: string, percent: number): string {
    // Parse hex color
    const num = parseInt(color.replace('#', ''), 16);
    const r = Math.min(255, Math.max(0, (num >> 16) + Math.round(255 * percent)));
    const g = Math.min(255, Math.max(0, ((num >> 8) & 0x00ff) + Math.round(255 * percent)));
    const b = Math.min(255, Math.max(0, (num & 0x0000ff) + Math.round(255 * percent)));
    return `#${((r << 16) | (g << 8) | b).toString(16).padStart(6, '0')}`;
  },
} as MycelialNetworkHook;
