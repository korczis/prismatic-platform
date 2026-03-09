/**
 * Academy P5.js Creative Visualizations
 *
 * Enhances the Prismatic Academy with creative, interactive P5.js visualizations
 * that complement the existing Chart.js and Alpine.js components.
 *
 * Features:
 * - Signal synthesis visualizations for OSINT topics
 * - Network analysis visualizations for threat hunting
 * - Interactive data flow diagrams
 * - Real-time learning progress visualizations
 * - Particle systems for confidence evolution
 * - Neural network-style interconnection displays
 *
 * Integration:
 * - Works alongside Chart.js (no conflicts)
 * - Integrates with Alpine.js Academy components
 * - Connects to LiveView events via PubSub
 * - Responsive design with Flowbite UI
 */

// P5.js instances registry for cleanup and management
window.AcademyP5Instances = window.AcademyP5Instances || new Map();

// Academy P5.js Hooks for LiveView integration
export const AcademyP5Hooks = {

  /**
   * Signal Synthesis Visualization - Interactive OSINT signal correlation
   * Shows conflicting signals as particles that interact based on confidence levels
   */
  SignalSynthesisVisualization: {
    mounted() {
      this.initP5Sketch();
    },

    destroyed() {
      this.cleanup();
    },

    initP5Sketch() {
      const sketch = (p) => {
        let signals = [];
        let connections = [];
        let canvas;
        let mouseInteraction = false;

        p.setup = () => {
          const container = this.el;
          const width = container.offsetWidth || 600;
          const height = container.offsetHeight || 400;

          canvas = p.createCanvas(width, height);
          canvas.parent(container);

          // Initialize signals with Academy topic data
          this.initializeSignals(p);

          // Listen for LiveView updates
          this.handleEvent('evidence_recorded', (evidence) => {
            this.updateSignals(p, evidence);
          });

          this.handleEvent('signals_updated', (data) => {
            this.refreshSignals(p, data.signals);
          });
        };

        p.draw = () => {
          // Dark theme background matching Academy design
          p.background(17, 24, 39); // gray-900

          // Update signal physics
          this.updatePhysics(p);

          // Draw connections between signals
          this.drawConnections(p);

          // Draw signal nodes
          this.drawSignals(p);

          // Draw interaction indicators
          this.drawInteractions(p);

          // Draw confidence indicators
          this.drawConfidenceField(p);
        };

        p.windowResized = () => {
          const container = this.el;
          const width = container.offsetWidth || 600;
          const height = container.offsetHeight || 400;
          p.resizeCanvas(width, height);
        };

        p.mousePressed = () => {
          // Check if mouse is over a signal
          const clickedSignal = this.getSignalAtPosition(p, p.mouseX, p.mouseY);
          if (clickedSignal) {
            this.selectSignal(clickedSignal);
          }
        };

        // Store sketch reference for cleanup
        this.p5Sketch = p;
      };

      // Create P5.js instance
      this.p5Instance = new p5(sketch);
      window.AcademyP5Instances.set(this.el.id, this.p5Instance);
    },

    initializeSignals(p) {
      const signals = [
        { id: 'whois', name: 'WHOIS', x: p.width * 0.3, y: p.height * 0.4,
          confidence: 0.85, risk: 'high', color: [239, 68, 68] },
        { id: 'social', name: 'Social Media', x: p.width * 0.7, y: p.height * 0.3,
          confidence: 0.70, risk: 'low', color: [34, 197, 94] },
        { id: 'technical', name: 'Technical', x: p.width * 0.5, y: p.height * 0.7,
          confidence: 0.60, risk: 'medium', color: [245, 158, 11] },
        { id: 'behavioral', name: 'Behavioral', x: p.width * 0.2, y: p.height * 0.6,
          confidence: 0.90, risk: 'high', color: [139, 69, 19] }
      ];

      this.signals = signals.map(signal => ({
        ...signal,
        vx: 0,
        vy: 0,
        size: 20 + (signal.confidence * 30),
        pulsePhase: p.random(p.TWO_PI),
        selected: false
      }));

      // Initialize connections based on conflicts
      this.connections = [
        { from: 'whois', to: 'social', strength: 0.8, conflict: true },
        { from: 'technical', to: 'behavioral', strength: 0.6, conflict: false },
        { from: 'whois', to: 'behavioral', strength: 0.9, conflict: false }
      ];
    },

    updatePhysics(p) {
      // Apply forces between signals
      for (let i = 0; i < this.signals.length; i++) {
        const signal = this.signals[i];

        // Reset forces
        let fx = 0;
        let fy = 0;

        // Repulsion from other signals
        for (let j = 0; j < this.signals.length; j++) {
          if (i !== j) {
            const other = this.signals[j];
            const dx = signal.x - other.x;
            const dy = signal.y - other.y;
            const dist = Math.sqrt(dx * dx + dy * dy);

            if (dist > 0 && dist < 150) {
              const force = 200 / (dist * dist);
              fx += (dx / dist) * force;
              fy += (dy / dist) * force;
            }
          }
        }

        // Attraction to connections
        this.connections.forEach(conn => {
          const isSource = conn.from === signal.id;
          const isTarget = conn.to === signal.id;

          if (isSource || isTarget) {
            const otherId = isSource ? conn.to : conn.from;
            const other = this.signals.find(s => s.id === otherId);

            if (other) {
              const dx = other.x - signal.x;
              const dy = other.y - signal.y;
              const dist = Math.sqrt(dx * dx + dy * dy);

              if (dist > 0) {
                const force = conn.strength * 0.001;
                fx += (dx / dist) * force * (conn.conflict ? -0.5 : 1);
                fy += (dy / dist) * force * (conn.conflict ? -0.5 : 1);
              }
            }
          }
        });

        // Apply forces with damping
        signal.vx += fx;
        signal.vy += fy;
        signal.vx *= 0.95; // Damping
        signal.vy *= 0.95;

        // Update position
        signal.x += signal.vx;
        signal.y += signal.vy;

        // Boundary constraints
        signal.x = p.constrain(signal.x, 30, p.width - 30);
        signal.y = p.constrain(signal.y, 30, p.height - 30);
      }
    },

    drawConnections(p) {
      this.connections.forEach(conn => {
        const source = this.signals.find(s => s.id === conn.from);
        const target = this.signals.find(s => s.id === conn.to);

        if (source && target) {
          p.strokeWeight(2 + conn.strength * 4);

          if (conn.conflict) {
            // Conflict connection - red, dashed effect
            p.stroke(239, 68, 68, 150);

            // Create dashed line effect
            const dx = target.x - source.x;
            const dy = target.y - source.y;
            const segments = 8;

            for (let i = 0; i < segments; i += 2) {
              const t1 = i / segments;
              const t2 = (i + 1) / segments;

              p.line(
                source.x + dx * t1, source.y + dy * t1,
                source.x + dx * t2, source.y + dy * t2
              );
            }
          } else {
            // Harmonious connection - blue, flowing
            p.stroke(59, 130, 246, 180);
            p.line(source.x, source.y, target.x, target.y);

            // Add flow indicators
            const flow = (p.millis() * 0.005) % 1;
            const flowX = p.lerp(source.x, target.x, flow);
            const flowY = p.lerp(source.y, target.y, flow);

            p.fill(59, 130, 246, 255);
            p.noStroke();
            p.circle(flowX, flowY, 4);
          }
        }
      });
    },

    drawSignals(p) {
      this.signals.forEach(signal => {
        // Pulsing effect based on confidence
        const pulse = Math.sin(p.millis() * 0.003 + signal.pulsePhase) * 0.3 + 1;
        const size = signal.size * (signal.selected ? 1.3 : pulse);

        // Risk level glow
        const glowSize = size + 20;
        p.fill(signal.color[0], signal.color[1], signal.color[2], 30);
        p.noStroke();
        p.circle(signal.x, signal.y, glowSize);

        // Main signal node
        p.fill(signal.color[0], signal.color[1], signal.color[2], 200);
        p.stroke(255, 255, 255, signal.selected ? 255 : 120);
        p.strokeWeight(signal.selected ? 3 : 1);
        p.circle(signal.x, signal.y, size);

        // Confidence indicator
        p.fill(255);
        p.noStroke();
        p.textAlign(p.CENTER, p.CENTER);
        p.textSize(10);
        p.text(`${Math.round(signal.confidence * 100)}%`, signal.x, signal.y);

        // Signal name
        p.textSize(12);
        p.text(signal.name, signal.x, signal.y + size/2 + 15);
      });
    },

    drawInteractions(p) {
      // Draw mouse interaction radius
      const nearbySignals = this.signals.filter(signal => {
        const dist = p.dist(p.mouseX, p.mouseY, signal.x, signal.y);
        return dist < 100;
      });

      if (nearbySignals.length > 0) {
        p.stroke(255, 255, 255, 50);
        p.strokeWeight(1);
        p.noFill();
        p.circle(p.mouseX, p.mouseY, 100);
      }
    },

    drawConfidenceField(p) {
      // Draw confidence field as particle system
      const particles = 50;
      const time = p.millis() * 0.001;

      p.noStroke();
      for (let i = 0; i < particles; i++) {
        const x = (i / particles) * p.width + Math.sin(time + i * 0.1) * 30;
        const y = p.height * 0.1 + Math.cos(time * 0.7 + i * 0.15) * 20;

        // Calculate average confidence in area
        let totalConfidence = 0;
        let nearbyCount = 0;

        this.signals.forEach(signal => {
          const dist = p.dist(x, y, signal.x, signal.y);
          if (dist < 200) {
            totalConfidence += signal.confidence * (1 - dist / 200);
            nearbyCount++;
          }
        });

        if (nearbyCount > 0) {
          const avgConfidence = totalConfidence / nearbyCount;
          const alpha = avgConfidence * 80;
          const hue = avgConfidence > 0.7 ? [34, 197, 94] : avgConfidence > 0.4 ? [245, 158, 11] : [239, 68, 68];

          p.fill(hue[0], hue[1], hue[2], alpha);
          p.circle(x, y, 4);
        }
      }
    },

    getSignalAtPosition(p, x, y) {
      return this.signals.find(signal => {
        const dist = p.dist(x, y, signal.x, signal.y);
        return dist < signal.size / 2;
      });
    },

    selectSignal(signal) {
      // Clear previous selection
      this.signals.forEach(s => s.selected = false);

      // Select clicked signal
      signal.selected = true;

      // Dispatch to Alpine.js components
      this.pushEvent('signal_selected', {
        signal: signal.id,
        confidence: signal.confidence,
        risk: signal.risk
      });
    },

    updateSignals(p, evidence) {
      const signal = this.signals.find(s => s.id === evidence.signal_id);
      if (signal) {
        signal.confidence = evidence.confidence;
        signal.size = 20 + (signal.confidence * 30);
      }
    },

    refreshSignals(p, signalData) {
      signalData.forEach(data => {
        const signal = this.signals.find(s => s.id === data.id);
        if (signal) {
          Object.assign(signal, data);
        }
      });
    },

    cleanup() {
      if (this.p5Instance) {
        this.p5Instance.remove();
        window.AcademyP5Instances.delete(this.el.id);
      }
    }
  },

  /**
   * Network Analysis Visualization - Threat hunting network topology
   * Interactive graph showing entities, relationships, and threat indicators
   */
  NetworkAnalysisVisualization: {
    mounted() {
      this.initP5Sketch();
    },

    destroyed() {
      this.cleanup();
    },

    initP5Sketch() {
      const sketch = (p) => {
        let nodes = [];
        let edges = [];
        let selectedNode = null;
        let camera = { x: 0, y: 0, zoom: 1 };

        p.setup = () => {
          const container = this.el;
          const width = container.offsetWidth || 800;
          const height = container.offsetHeight || 600;

          const canvas = p.createCanvas(width, height);
          canvas.parent(container);

          this.initializeNetwork(p);

          this.handleEvent('network_updated', (data) => {
            this.updateNetwork(p, data);
          });

          this.handleEvent('threat_detected', (threat) => {
            this.addThreatIndicator(p, threat);
          });
        };

        p.draw = () => {
          p.background(15, 23, 42); // slate-900

          // Apply camera transform
          p.translate(camera.x, camera.y);
          p.scale(camera.zoom);

          // Update network physics
          this.updateNetworkPhysics(p);

          // Draw edges first
          this.drawEdges(p);

          // Draw nodes
          this.drawNodes(p);

          // Draw threat indicators
          this.drawThreatIndicators(p);

          // Draw selection indicators
          this.drawSelection(p);

          // Reset transform for UI
          p.resetMatrix();

          // Draw UI overlay
          this.drawUI(p);
        };

        p.mousePressed = () => {
          const worldPos = this.screenToWorld(p, p.mouseX, p.mouseY);
          const clickedNode = this.getNodeAtPosition(p, worldPos.x, worldPos.y);

          if (clickedNode) {
            this.selectNode(clickedNode);
          } else {
            selectedNode = null;
          }
        };

        p.mouseDragged = () => {
          if (!selectedNode) {
            // Pan camera
            camera.x += p.mouseX - p.pmouseX;
            camera.y += p.mouseY - p.pmouseY;
          }
        };

        p.mouseWheel = (event) => {
          // Zoom camera
          const zoomFactor = event.delta > 0 ? 0.9 : 1.1;
          camera.zoom = p.constrain(camera.zoom * zoomFactor, 0.3, 3);
          return false;
        };

        this.p5Sketch = p;
      };

      this.p5Instance = new p5(sketch);
      window.AcademyP5Instances.set(this.el.id, this.p5Instance);
    },

    initializeNetwork(p) {
      // Initialize network nodes with different entity types
      this.nodes = [
        { id: 'attacker', type: 'threat', x: 100, y: 100, vx: 0, vy: 0,
          color: [239, 68, 68], size: 30, label: 'Threat Actor' },
        { id: 'victim', type: 'target', x: 300, y: 150, vx: 0, vy: 0,
          color: [34, 197, 94], size: 25, label: 'Target System' },
        { id: 'infrastructure', type: 'asset', x: 200, y: 200, vx: 0, vy: 0,
          color: [59, 130, 246], size: 20, label: 'Infrastructure' },
        { id: 'indicator', type: 'ioc', x: 400, y: 100, vx: 0, vy: 0,
          color: [245, 158, 11], size: 18, label: 'IoC' }
      ];

      // Initialize edges showing relationships
      this.edges = [
        { from: 'attacker', to: 'infrastructure', type: 'uses', strength: 0.8 },
        { from: 'infrastructure', to: 'victim', type: 'attacks', strength: 0.9 },
        { from: 'victim', to: 'indicator', type: 'generates', strength: 0.6 },
        { from: 'attacker', to: 'indicator', type: 'leaves', strength: 0.7 }
      ];

      this.selectedNode = null;
      this.threats = [];
    },

    updateNetworkPhysics(p) {
      // Force-directed graph layout
      this.nodes.forEach((node, i) => {
        let fx = 0;
        let fy = 0;

        // Repulsion between nodes
        this.nodes.forEach((other, j) => {
          if (i !== j) {
            const dx = node.x - other.x;
            const dy = node.y - other.y;
            const dist = Math.sqrt(dx * dx + dy * dy);

            if (dist > 0) {
              const force = 500 / (dist * dist);
              fx += (dx / dist) * force;
              fy += (dy / dist) * force;
            }
          }
        });

        // Attraction along edges
        this.edges.forEach(edge => {
          const isSource = edge.from === node.id;
          const isTarget = edge.to === node.id;

          if (isSource || isTarget) {
            const otherId = isSource ? edge.to : edge.from;
            const other = this.nodes.find(n => n.id === otherId);

            if (other) {
              const dx = other.x - node.x;
              const dy = other.y - node.y;
              const dist = Math.sqrt(dx * dx + dy * dy);
              const targetDist = 80;

              if (dist > 0) {
                const force = (dist - targetDist) * 0.01 * edge.strength;
                fx += (dx / dist) * force;
                fy += (dy / dist) * force;
              }
            }
          }
        });

        // Apply forces
        node.vx += fx;
        node.vy += fy;
        node.vx *= 0.9; // Damping
        node.vy *= 0.9;

        // Update position
        if (!node.selected) {
          node.x += node.vx;
          node.y += node.vy;
        }
      });
    },

    drawEdges(p) {
      this.edges.forEach(edge => {
        const source = this.nodes.find(n => n.id === edge.from);
        const target = this.nodes.find(n => n.id === edge.to);

        if (source && target) {
          // Edge style based on type
          const styles = {
            'uses': { color: [239, 68, 68], width: 2 },
            'attacks': { color: [239, 68, 68], width: 4 },
            'generates': { color: [59, 130, 246], width: 1 },
            'leaves': { color: [245, 158, 11], width: 1 }
          };

          const style = styles[edge.type] || { color: [156, 163, 175], width: 1 };

          p.stroke(style.color[0], style.color[1], style.color[2], 150);
          p.strokeWeight(style.width);

          // Draw arrow
          const dx = target.x - source.x;
          const dy = target.y - source.y;
          const dist = Math.sqrt(dx * dx + dy * dy);

          if (dist > 0) {
            const arrowSize = 8;
            const angle = Math.atan2(dy, dx);

            // Main line
            p.line(source.x, source.y, target.x, target.y);

            // Arrow head
            const arrowX = target.x - Math.cos(angle) * target.size;
            const arrowY = target.y - Math.sin(angle) * target.size;

            p.line(arrowX, arrowY,
                   arrowX - Math.cos(angle - 0.5) * arrowSize,
                   arrowY - Math.sin(angle - 0.5) * arrowSize);
            p.line(arrowX, arrowY,
                   arrowX - Math.cos(angle + 0.5) * arrowSize,
                   arrowY - Math.sin(angle + 0.5) * arrowSize);
          }
        }
      });
    },

    drawNodes(p) {
      this.nodes.forEach(node => {
        // Selection glow
        if (node.selected) {
          p.fill(255, 255, 255, 50);
          p.noStroke();
          p.circle(node.x, node.y, node.size + 20);
        }

        // Node body
        p.fill(node.color[0], node.color[1], node.color[2], 200);
        p.stroke(255, 255, 255, node.selected ? 255 : 120);
        p.strokeWeight(node.selected ? 3 : 1);
        p.circle(node.x, node.y, node.size);

        // Type indicator
        const icons = {
          'threat': '⚠',
          'target': '🎯',
          'asset': '🏗',
          'ioc': '🔍'
        };

        p.fill(255);
        p.noStroke();
        p.textAlign(p.CENTER, p.CENTER);
        p.textSize(12);
        p.text(icons[node.type] || '?', node.x, node.y);

        // Label
        p.textSize(10);
        p.text(node.label, node.x, node.y + node.size/2 + 12);
      });
    },

    drawThreatIndicators(p) {
      this.threats.forEach((threat, index) => {
        const age = (p.millis() - threat.timestamp) / 1000;
        const alpha = Math.max(0, 255 - age * 50); // Fade over 5 seconds

        p.fill(239, 68, 68, alpha);
        p.noStroke();

        const pulseSize = 10 + Math.sin(p.millis() * 0.01 + index) * 5;
        p.circle(threat.x, threat.y, pulseSize);

        // Remove old threats
        if (alpha <= 0) {
          this.threats.splice(index, 1);
        }
      });
    },

    drawSelection(p) {
      if (this.selectedNode) {
        // Highlight connected nodes
        this.edges.forEach(edge => {
          const isConnected = edge.from === this.selectedNode.id || edge.to === this.selectedNode.id;
          if (isConnected) {
            const otherId = edge.from === this.selectedNode.id ? edge.to : edge.from;
            const other = this.nodes.find(n => n.id === otherId);

            if (other) {
              p.fill(255, 255, 0, 100);
              p.noStroke();
              p.circle(other.x, other.y, other.size + 10);
            }
          }
        });
      }
    },

    drawUI(p) {
      // Camera info
      p.fill(255, 255, 255, 150);
      p.noStroke();
      p.textAlign(p.LEFT, p.TOP);
      p.textSize(12);
      p.text(`Zoom: ${this.camera.zoom.toFixed(2)}`, 10, 10);

      // Selection info
      if (this.selectedNode) {
        p.text(`Selected: ${this.selectedNode.label} (${this.selectedNode.type})`, 10, 30);
      }

      // Threat count
      p.text(`Active Threats: ${this.threats.length}`, 10, 50);
    },

    screenToWorld(p, screenX, screenY) {
      return {
        x: (screenX - this.camera.x) / this.camera.zoom,
        y: (screenY - this.camera.y) / this.camera.zoom
      };
    },

    getNodeAtPosition(p, x, y) {
      return this.nodes.find(node => {
        const dist = p.dist(x, y, node.x, node.y);
        return dist < node.size / 2;
      });
    },

    selectNode(node) {
      this.nodes.forEach(n => n.selected = false);
      node.selected = true;
      this.selectedNode = node;

      this.pushEvent('node_selected', {
        node: node.id,
        type: node.type,
        label: node.label
      });
    },

    updateNetwork(p, data) {
      // Update nodes and edges from LiveView
      if (data.nodes) {
        data.nodes.forEach(nodeData => {
          const node = this.nodes.find(n => n.id === nodeData.id);
          if (node) {
            Object.assign(node, nodeData);
          } else {
            this.nodes.push({...nodeData, vx: 0, vy: 0, selected: false});
          }
        });
      }

      if (data.edges) {
        this.edges = data.edges;
      }
    },

    addThreatIndicator(p, threat) {
      this.threats.push({
        x: threat.x || p.random(p.width),
        y: threat.y || p.random(p.height),
        timestamp: p.millis(),
        type: threat.type
      });
    },

    cleanup() {
      if (this.p5Instance) {
        this.p5Instance.remove();
        window.AcademyP5Instances.delete(this.el.id);
      }
    }
  },

  /**
   * Data Flow Visualization - Interactive pipeline visualization
   * Shows data flowing through Academy learning processes with particle effects
   */
  DataFlowVisualization: {
    mounted() {
      this.initP5Sketch();
    },

    destroyed() {
      this.cleanup();
    },

    initP5Sketch() {
      const sketch = (p) => {
        let stages = [];
        let particles = [];
        let flowActive = false;

        p.setup = () => {
          const container = this.el;
          const width = container.offsetWidth || 700;
          const height = container.offsetHeight || 300;

          const canvas = p.createCanvas(width, height);
          canvas.parent(container);

          this.initializeDataFlow(p);

          this.handleEvent('flow_started', (data) => {
            this.startFlow(p, data);
          });

          this.handleEvent('flow_stopped', () => {
            this.stopFlow(p);
          });

          this.handleEvent('stage_completed', (stage) => {
            this.completeStage(p, stage);
          });
        };

        p.draw = () => {
          p.background(15, 23, 42); // slate-900

          // Draw pipeline stages
          this.drawStages(p);

          // Update and draw particles
          if (flowActive) {
            this.updateParticles(p);
          }
          this.drawParticles(p);

          // Draw flow indicators
          this.drawFlowIndicators(p);

          // Draw performance metrics
          this.drawMetrics(p);
        };

        p.mousePressed = () => {
          // Check if clicking on a stage
          const clickedStage = this.getStageAtPosition(p, p.mouseX, p.mouseY);
          if (clickedStage) {
            this.selectStage(clickedStage);
          }
        };

        this.p5Sketch = p;
      };

      this.p5Instance = new p5(sketch);
      window.AcademyP5Instances.set(this.el.id, this.p5Instance);
    },

    initializeDataFlow(p) {
      const stageWidth = p.width / 5;

      this.stages = [
        { id: 'input', name: 'Input', x: stageWidth * 0.5, y: p.height / 2,
          status: 'active', progress: 0, color: [59, 130, 246] },
        { id: 'process', name: 'Process', x: stageWidth * 1.5, y: p.height / 2,
          status: 'waiting', progress: 0, color: [245, 158, 11] },
        { id: 'analyze', name: 'Analyze', x: stageWidth * 2.5, y: p.height / 2,
          status: 'waiting', progress: 0, color: [139, 69, 19] },
        { id: 'synthesize', name: 'Synthesize', x: stageWidth * 3.5, y: p.height / 2,
          status: 'waiting', progress: 0, color: [168, 85, 247] },
        { id: 'output', name: 'Output', x: stageWidth * 4.5, y: p.height / 2,
          status: 'waiting', progress: 0, color: [34, 197, 94] }
      ];

      this.particles = [];
      this.flowActive = false;
      this.selectedStage = null;
    },

    drawStages(p) {
      // Draw connections between stages
      for (let i = 0; i < this.stages.length - 1; i++) {
        const current = this.stages[i];
        const next = this.stages[i + 1];

        p.stroke(75, 85, 99, 120); // gray-600
        p.strokeWeight(3);
        p.line(current.x + 30, current.y, next.x - 30, next.y);

        // Draw flow arrows if active
        if (current.status === 'completed' || current.status === 'active') {
          const arrowPos = p.lerp(current.x + 30, next.x - 30,
                                 (p.millis() * 0.003) % 1);

          p.fill(59, 130, 246, 150);
          p.noStroke();
          p.triangle(arrowPos, current.y - 5,
                    arrowPos, current.y + 5,
                    arrowPos + 8, current.y);
        }
      }

      // Draw stages
      this.stages.forEach((stage, index) => {
        const size = 60;

        // Stage background
        const statusColors = {
          'waiting': [75, 85, 99, 100],
          'active': [59, 130, 246, 150],
          'processing': [245, 158, 11, 150],
          'completed': [34, 197, 94, 150],
          'error': [239, 68, 68, 150]
        };

        const bgColor = statusColors[stage.status] || [75, 85, 99, 100];
        p.fill(bgColor[0], bgColor[1], bgColor[2], bgColor[3]);
        p.stroke(255, 255, 255, stage.selected ? 255 : 120);
        p.strokeWeight(stage.selected ? 3 : 1);
        p.circle(stage.x, stage.y, size);

        // Progress indicator
        if (stage.progress > 0) {
          p.noFill();
          p.stroke(stage.color[0], stage.color[1], stage.color[2], 255);
          p.strokeWeight(4);

          const progressAngle = p.map(stage.progress, 0, 100, 0, p.TWO_PI);
          p.arc(stage.x, stage.y, size + 10, size + 10,
                -p.HALF_PI, -p.HALF_PI + progressAngle);
        }

        // Stage icon/number
        p.fill(255);
        p.noStroke();
        p.textAlign(p.CENTER, p.CENTER);
        p.textSize(16);
        p.text(index + 1, stage.x, stage.y);

        // Stage name
        p.textSize(12);
        p.text(stage.name, stage.x, stage.y + size/2 + 15);

        // Status indicator
        p.textSize(10);
        p.fill(200);
        p.text(stage.status.toUpperCase(), stage.x, stage.y - size/2 - 15);
      });
    },

    updateParticles(p) {
      // Generate new particles at input stage
      if (p.frameCount % 10 === 0) {
        this.particles.push({
          x: this.stages[0].x,
          y: this.stages[0].y + p.random(-20, 20),
          targetStage: 0,
          speed: p.random(1, 3),
          size: p.random(3, 8),
          color: [p.random(100, 255), p.random(100, 255), p.random(100, 255)],
          life: 1.0
        });
      }

      // Update particle positions
      this.particles.forEach((particle, index) => {
        const targetStage = this.stages[particle.targetStage];

        if (targetStage && targetStage.status === 'active') {
          // Move towards next stage
          const nextStageIndex = particle.targetStage + 1;
          if (nextStageIndex < this.stages.length) {
            const nextStage = this.stages[nextStageIndex];
            const dx = nextStage.x - particle.x;
            const dy = nextStage.y - particle.y;
            const dist = Math.sqrt(dx * dx + dy * dy);

            if (dist > 10) {
              particle.x += (dx / dist) * particle.speed;
              particle.y += (dy / dist) * particle.speed;
            } else {
              particle.targetStage = nextStageIndex;

              // Add processing effect
              if (nextStage.status === 'waiting') {
                nextStage.status = 'active';
              }
            }
          } else {
            // Particle reached end, fade out
            particle.life -= 0.02;
            if (particle.life <= 0) {
              this.particles.splice(index, 1);
            }
          }
        }

        // Add some randomness
        particle.y += Math.sin(p.millis() * 0.01 + index) * 0.5;
      });
    },

    drawParticles(p) {
      this.particles.forEach(particle => {
        const alpha = particle.life * 255;
        p.fill(particle.color[0], particle.color[1], particle.color[2], alpha);
        p.noStroke();
        p.circle(particle.x, particle.y, particle.size);

        // Particle trail effect
        p.fill(particle.color[0], particle.color[1], particle.color[2], alpha * 0.3);
        p.circle(particle.x - particle.speed, particle.y, particle.size * 0.7);
      });
    },

    drawFlowIndicators(p) {
      // Draw throughput indicator
      const throughput = this.particles.length;
      p.fill(255, 255, 255, 150);
      p.noStroke();
      p.textAlign(p.RIGHT, p.TOP);
      p.textSize(14);
      p.text(`Throughput: ${throughput} items/s`, p.width - 10, 10);

      // Draw active stages count
      const activeStages = this.stages.filter(s => s.status === 'active').length;
      p.text(`Active Stages: ${activeStages}`, p.width - 10, 30);

      // Draw flow status
      const status = this.flowActive ? 'ACTIVE' : 'INACTIVE';
      const statusColor = this.flowActive ? [34, 197, 94] : [156, 163, 175];
      p.fill(statusColor[0], statusColor[1], statusColor[2]);
      p.text(`Flow: ${status}`, p.width - 10, 50);
    },

    drawMetrics(p) {
      // Draw completion percentage
      const completedStages = this.stages.filter(s => s.status === 'completed').length;
      const completion = (completedStages / this.stages.length) * 100;

      p.fill(255, 255, 255, 200);
      p.noStroke();
      p.textAlign(p.LEFT, p.BOTTOM);
      p.textSize(16);
      p.text(`Completion: ${completion.toFixed(1)}%`, 10, p.height - 30);

      // Draw progress bar
      p.stroke(255, 255, 255, 100);
      p.strokeWeight(2);
      p.noFill();
      p.rect(10, p.height - 25, 200, 10);

      p.fill(34, 197, 94, 200);
      p.noStroke();
      p.rect(10, p.height - 25, (completion / 100) * 200, 10);
    },

    getStageAtPosition(p, x, y) {
      return this.stages.find(stage => {
        const dist = p.dist(x, y, stage.x, stage.y);
        return dist < 30;
      });
    },

    selectStage(stage) {
      this.stages.forEach(s => s.selected = false);
      stage.selected = true;
      this.selectedStage = stage;

      this.pushEvent('stage_selected', {
        stage: stage.id,
        status: stage.status,
        progress: stage.progress
      });
    },

    startFlow(p, data) {
      this.flowActive = true;
      this.stages[0].status = 'active';
    },

    stopFlow(p) {
      this.flowActive = false;
      this.stages.forEach(stage => {
        if (stage.status === 'active') {
          stage.status = 'waiting';
        }
      });
    },

    completeStage(p, stageData) {
      const stage = this.stages.find(s => s.id === stageData.stage_id);
      if (stage) {
        stage.status = 'completed';
        stage.progress = 100;
      }
    },

    cleanup() {
      if (this.p5Instance) {
        this.p5Instance.remove();
        window.AcademyP5Instances.delete(this.el.id);
      }
    }
  },

  /**
   * Learning Progress Visualization - Particle system for confidence evolution
   * Beautiful particle effects showing learning progress and knowledge acquisition
   */
  LearningProgressVisualization: {
    mounted() {
      this.initP5Sketch();
    },

    destroyed() {
      this.cleanup();
    },

    initP5Sketch() {
      const sketch = (p) => {
        let knowledgeParticles = [];
        let confidenceField = [];
        let learningPath = [];
        let currentProgress = 0;

        p.setup = () => {
          const container = this.el;
          const width = container.offsetWidth || 600;
          const height = container.offsetHeight || 400;

          const canvas = p.createCanvas(width, height);
          canvas.parent(container);

          this.initializeProgress(p);

          this.handleEvent('progress_updated', (progress) => {
            this.updateProgress(p, progress);
          });

          this.handleEvent('knowledge_gained', (knowledge) => {
            this.addKnowledgeParticle(p, knowledge);
          });

          this.handleEvent('confidence_changed', (confidence) => {
            this.updateConfidenceField(p, confidence);
          });
        };

        p.draw = () => {
          // Gradient background representing learning journey
          this.drawLearningBackground(p);

          // Update and draw knowledge particles
          this.updateKnowledgeParticles(p);
          this.drawKnowledgeParticles(p);

          // Draw confidence field
          this.drawConfidenceField(p);

          // Draw learning path
          this.drawLearningPath(p);

          // Draw progress indicators
          this.drawProgressIndicators(p);

          // Draw interactive elements
          this.drawInteractiveElements(p);
        };

        p.mousePressed = () => {
          // Add burst of knowledge particles on interaction
          this.addKnowledgeBurst(p, p.mouseX, p.mouseY);
        };

        this.p5Sketch = p;
      };

      this.p5Instance = new p5(sketch);
      window.AcademyP5Instances.set(this.el.id, this.p5Instance);
    },

    initializeProgress(p) {
      this.knowledgeParticles = [];
      this.confidenceField = [];
      this.learningPath = [];
      this.currentProgress = 0;

      // Initialize confidence field grid
      const gridSize = 20;
      for (let x = 0; x < p.width; x += gridSize) {
        for (let y = 0; y < p.height; y += gridSize) {
          this.confidenceField.push({
            x: x,
            y: y,
            confidence: p.random(0.2, 0.6),
            baseConfidence: p.random(0.2, 0.6),
            influence: 0
          });
        }
      }
    },

    drawLearningBackground(p) {
      // Create gradient background showing learning progression
      for (let y = 0; y < p.height; y++) {
        const progress = y / p.height;
        const r = p.map(progress, 0, 1, 15, 45); // Dark blue to darker
        const g = p.map(progress, 0, 1, 23, 55);
        const b = p.map(progress, 0, 1, 42, 85);

        p.stroke(r, g, b);
        p.line(0, y, p.width, y);
      }

      // Add subtle learning milestone markers
      const milestones = [0.2, 0.4, 0.6, 0.8, 1.0];
      milestones.forEach((milestone, index) => {
        const y = milestone * p.height;
        p.stroke(255, 255, 255, 30);
        p.strokeWeight(1);
        p.line(0, y, p.width, y);

        // Milestone labels
        p.fill(255, 255, 255, 80);
        p.noStroke();
        p.textAlign(p.RIGHT, p.CENTER);
        p.textSize(10);
        p.text(`Level ${index + 1}`, p.width - 10, y);
      });
    },

    updateKnowledgeParticles(p) {
      // Update existing particles
      this.knowledgeParticles.forEach((particle, index) => {
        // Gravity effect - knowledge rises with understanding
        const gravity = particle.understanding * -0.2;
        particle.vy += gravity;
        particle.vy += p.random(-0.1, 0.1); // Brownian motion

        // Apply velocity
        particle.x += particle.vx;
        particle.y += particle.vy;

        // Apply damping
        particle.vx *= 0.98;
        particle.vy *= 0.98;

        // Age the particle
        particle.age += 1;
        particle.life = Math.max(0, particle.life - 0.005);

        // Remove dead particles
        if (particle.life <= 0) {
          this.knowledgeParticles.splice(index, 1);
        }

        // Wrap around edges
        if (particle.x < 0) particle.x = p.width;
        if (particle.x > p.width) particle.x = 0;
        if (particle.y < 0) particle.y = p.height;
        if (particle.y > p.height) particle.y = 0;

        // Update confidence field around particle
        this.influenceConfidenceField(p, particle);
      });

      // Generate ambient knowledge particles
      if (p.frameCount % 60 === 0) {
        this.addKnowledgeParticle(p, {
          type: 'ambient',
          confidence: p.random(0.3, 0.7),
          x: p.random(p.width),
          y: p.height + 10
        });
      }
    },

    drawKnowledgeParticles(p) {
      this.knowledgeParticles.forEach(particle => {
        const alpha = particle.life * 255;

        // Particle glow effect
        const glowSize = particle.size * 3;
        p.fill(particle.color[0], particle.color[1], particle.color[2], alpha * 0.3);
        p.noStroke();
        p.circle(particle.x, particle.y, glowSize);

        // Main particle
        p.fill(particle.color[0], particle.color[1], particle.color[2], alpha);
        p.circle(particle.x, particle.y, particle.size);

        // Inner light
        p.fill(255, 255, 255, alpha * 0.8);
        p.circle(particle.x, particle.y, particle.size * 0.3);

        // Knowledge type indicator
        if (particle.type === 'major') {
          // Pulsing ring for major knowledge gains
          const pulseSize = particle.size + Math.sin(particle.age * 0.1) * 5;
          p.noFill();
          p.stroke(particle.color[0], particle.color[1], particle.color[2], alpha * 0.5);
          p.strokeWeight(2);
          p.circle(particle.x, particle.y, pulseSize);
        }
      });
    },

    drawConfidenceField(p) {
      // Draw confidence field as flowing energy
      this.confidenceField.forEach(point => {
        const confidence = point.confidence + point.influence;
        const alpha = confidence * 100;

        if (alpha > 10) {
          const hue = p.map(confidence, 0, 1, 0, 240); // Red to blue
          const color = this.hslToRgb(hue, 70, 50);

          p.fill(color[0], color[1], color[2], alpha);
          p.noStroke();
          p.circle(point.x, point.y, 4);
        }

        // Decay influence
        point.influence *= 0.95;
      });
    },

    drawLearningPath(p) {
      if (this.learningPath.length > 1) {
        // Draw path as flowing line
        p.noFill();
        p.stroke(59, 130, 246, 150);
        p.strokeWeight(3);

        p.beginShape();
        this.learningPath.forEach(point => {
          p.curveVertex(point.x, point.y);
        });
        p.endShape();

        // Add flow indicators along path
        for (let i = 1; i < this.learningPath.length; i++) {
          const prev = this.learningPath[i - 1];
          const curr = this.learningPath[i];
          const progress = (p.millis() * 0.002 + i * 0.1) % 1;

          const flowX = p.lerp(prev.x, curr.x, progress);
          const flowY = p.lerp(prev.y, curr.y, progress);

          p.fill(255, 255, 255, 200);
          p.noStroke();
          p.circle(flowX, flowY, 3);
        }
      }
    },

    drawProgressIndicators(p) {
      // Overall progress bar
      const progressBarWidth = p.width * 0.8;
      const progressBarHeight = 20;
      const progressBarX = (p.width - progressBarWidth) / 2;
      const progressBarY = p.height - 40;

      // Background
      p.fill(0, 0, 0, 100);
      p.noStroke();
      p.rect(progressBarX, progressBarY, progressBarWidth, progressBarHeight);

      // Progress fill
      const fillWidth = (this.currentProgress / 100) * progressBarWidth;
      const progressColor = this.getProgressColor(this.currentProgress);
      p.fill(progressColor[0], progressColor[1], progressColor[2], 200);
      p.rect(progressBarX, progressBarY, fillWidth, progressBarHeight);

      // Progress text
      p.fill(255);
      p.textAlign(p.CENTER, p.CENTER);
      p.textSize(12);
      p.text(`${this.currentProgress.toFixed(1)}%`, p.width / 2, progressBarY + progressBarHeight / 2);

      // Knowledge count
      p.textAlign(p.LEFT, p.TOP);
      p.text(`Knowledge Particles: ${this.knowledgeParticles.length}`, 10, 10);

      // Average confidence
      const avgConfidence = this.getAverageConfidence();
      p.text(`Average Confidence: ${(avgConfidence * 100).toFixed(1)}%`, 10, 30);
    },

    drawInteractiveElements(p) {
      // Mouse interaction area
      const mouseRadius = 50;
      const nearbyParticles = this.knowledgeParticles.filter(particle => {
        const dist = p.dist(p.mouseX, p.mouseY, particle.x, particle.y);
        return dist < mouseRadius;
      });

      if (nearbyParticles.length > 0) {
        p.noFill();
        p.stroke(255, 255, 255, 50);
        p.strokeWeight(1);
        p.circle(p.mouseX, p.mouseY, mouseRadius * 2);

        // Show interaction hint
        p.fill(255, 255, 255, 150);
        p.noStroke();
        p.textAlign(p.CENTER, p.CENTER);
        p.textSize(10);
        p.text('Click to add knowledge', p.mouseX, p.mouseY - 30);
      }
    },

    addKnowledgeParticle(p, knowledge) {
      const particle = {
        x: knowledge.x || p.random(p.width),
        y: knowledge.y || p.height,
        vx: p.random(-2, 2),
        vy: p.random(-5, -1),
        size: p.map(knowledge.confidence, 0, 1, 5, 15),
        color: this.getKnowledgeColor(knowledge.type),
        life: 1.0,
        age: 0,
        understanding: knowledge.confidence || 0.5,
        type: knowledge.type || 'normal'
      };

      this.knowledgeParticles.push(particle);

      // Add to learning path
      this.learningPath.push({x: particle.x, y: particle.y});

      // Keep path manageable
      if (this.learningPath.length > 20) {
        this.learningPath.shift();
      }
    },

    addKnowledgeBurst(p, x, y) {
      // Create burst of particles on interaction
      for (let i = 0; i < 5; i++) {
        this.addKnowledgeParticle(p, {
          x: x + p.random(-20, 20),
          y: y + p.random(-20, 20),
          type: 'interaction',
          confidence: p.random(0.6, 0.9)
        });
      }
    },

    influenceConfidenceField(p, particle) {
      // Particle influences nearby confidence field points
      this.confidenceField.forEach(point => {
        const dist = p.dist(particle.x, particle.y, point.x, point.y);
        if (dist < 50) {
          const influence = (50 - dist) / 50;
          point.influence += influence * particle.understanding * 0.1;
        }
      });
    },

    updateProgress(p, progress) {
      this.currentProgress = progress.percentage || 0;

      // Generate progress celebration particles
      if (progress.milestone_reached) {
        for (let i = 0; i < 10; i++) {
          this.addKnowledgeParticle(p, {
            x: p.random(p.width),
            y: p.random(p.height),
            type: 'major',
            confidence: 0.9
          });
        }
      }
    },

    updateConfidenceField(p, confidence) {
      // Update base confidence of field
      this.confidenceField.forEach(point => {
        point.baseConfidence = p.lerp(point.baseConfidence, confidence.value, 0.02);
        point.confidence = point.baseConfidence;
      });
    },

    getKnowledgeColor(type) {
      const colors = {
        'normal': [59, 130, 246],      // Blue
        'major': [34, 197, 94],        // Green
        'interaction': [245, 158, 11], // Amber
        'ambient': [156, 163, 175]     // Gray
      };
      return colors[type] || colors.normal;
    },

    getProgressColor(progress) {
      if (progress < 25) return [239, 68, 68];   // Red
      if (progress < 50) return [245, 158, 11];  // Amber
      if (progress < 75) return [59, 130, 246];  // Blue
      return [34, 197, 94];                       // Green
    },

    getAverageConfidence() {
      if (this.confidenceField.length === 0) return 0;
      const sum = this.confidenceField.reduce((acc, point) => acc + point.confidence, 0);
      return sum / this.confidenceField.length;
    },

    hslToRgb(h, s, l) {
      h /= 360;
      s /= 100;
      l /= 100;

      const hue2rgb = (p, q, t) => {
        if (t < 0) t += 1;
        if (t > 1) t -= 1;
        if (t < 1/6) return p + (q - p) * 6 * t;
        if (t < 1/2) return q;
        if (t < 2/3) return p + (q - p) * (2/3 - t) * 6;
        return p;
      };

      const q = l < 0.5 ? l * (1 + s) : l + s - l * s;
      const p = 2 * l - q;

      const r = Math.round(hue2rgb(p, q, h + 1/3) * 255);
      const g = Math.round(hue2rgb(p, q, h) * 255);
      const b = Math.round(hue2rgb(p, q, h - 1/3) * 255);

      return [r, g, b];
    },

    cleanup() {
      if (this.p5Instance) {
        this.p5Instance.remove();
        window.AcademyP5Instances.delete(this.el.id);
      }
    }
  }
};

// Export for ES6 modules
export default AcademyP5Hooks;