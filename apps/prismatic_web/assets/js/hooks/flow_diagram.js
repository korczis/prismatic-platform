/**
 * FlowDiagram Hook - Real-time LLM Flow Visualization
 *
 * Provides interactive SVG-based flow diagram with real-time animations
 * for LLM request flows through the RuntimeAdapter system.
 */

export const FlowDiagram = {
  mounted() {
    this.initializeFlowDiagram();
    this.setupEventListeners();
  },

  updated() {
    this.refreshDiagram();
  },

  destroyed() {
    this.cleanup();
  },

  initializeFlowDiagram() {
    this.flowState = {
      activeFlows: new Map(),
      animationFrames: new Map(),
      nodeElements: new Map()
    };

    // Cache node elements for faster access
    this.cacheNodeElements();

    // Set up animation loop
    this.animationLoop();
  },

  setupEventListeners() {
    // Listen for flow updates from LiveView
    this.handleEvent("flow_update", (payload) => {
      this.startFlowAnimation(payload);
    });

    this.handleEvent("flow_complete", (payload) => {
      this.completeFlowAnimation(payload);
    });

    // Add mouse interactions
    this.addMouseInteractions();
  },

  cacheNodeElements() {
    const nodes = this.el.querySelectorAll('rect[phx-click="select_node"]');
    nodes.forEach(node => {
      const nodeId = node.getAttribute('phx-value-node_id');
      this.flowState.nodeElements.set(nodeId, node);
    });
  },

  startFlowAnimation(payload) {
    const { session_id, provider, timestamp } = payload;

    // Create flow animation object
    const flowAnimation = {
      sessionId: session_id,
      provider: provider,
      startTime: new Date(timestamp),
      progress: 0,
      phase: 'request' // request -> processing -> response
    };

    this.flowState.activeFlows.set(session_id, flowAnimation);

    // Start visual animation
    this.animateFlowPath(session_id);
  },

  completeFlowAnimation(payload) {
    const { session_id, duration_ms } = payload;
    const flowAnimation = this.flowState.activeFlows.get(session_id);

    if (flowAnimation) {
      flowAnimation.phase = 'complete';
      flowAnimation.duration = duration_ms;

      // Animate completion
      this.animateCompletion(session_id);

      // Remove after animation
      setTimeout(() => {
        this.flowState.activeFlows.delete(session_id);
        this.removeFlowVisuals(session_id);
      }, 2000);
    }
  },

  animateFlowPath(sessionId) {
    const flowAnimation = this.flowState.activeFlows.get(sessionId);
    if (!flowAnimation) return;

    // Create animated particle along the flow path
    this.createFlowParticle(sessionId, flowAnimation.provider);

    // Highlight active path
    this.highlightFlowPath(flowAnimation.provider);
  },

  createFlowParticle(sessionId, provider) {
    const svg = this.el.querySelector('svg');

    // Create animated circle (particle)
    const particle = document.createElementNS("http://www.w3.org/2000/svg", "circle");
    particle.setAttribute("r", "4");
    particle.setAttribute("fill", "#8b5cf6");
    particle.setAttribute("class", "flow-particle");
    particle.setAttribute("data-session", sessionId);

    // Start position (user input node)
    const startNode = this.flowState.nodeElements.get('user_input');
    if (startNode) {
      const rect = startNode.getBoundingClientRect();
      const svgRect = svg.getBoundingClientRect();

      particle.setAttribute("cx", "50");
      particle.setAttribute("cy", "200");
    }

    svg.appendChild(particle);

    // Animate particle along path
    this.animateParticleToProvider(particle, provider);
  },

  animateParticleToProvider(particle, provider) {
    // Define path: user_input -> runtime_adapter -> provider -> ui_response
    const path = [
      { x: 50, y: 200 },   // user_input
      { x: 200, y: 200 },  // runtime_adapter
      { x: 350, y: this.getProviderY(provider) }, // provider
      { x: 500, y: 250 }   // ui_response
    ];

    let segmentIndex = 0;
    const animationDuration = 2000; // 2 seconds total
    const segmentDuration = animationDuration / path.length;

    const animateSegment = () => {
      if (segmentIndex >= path.length - 1) {
        // Animation complete
        return;
      }

      const start = path[segmentIndex];
      const end = path[segmentIndex + 1];
      const startTime = Date.now();

      const animate = () => {
        const elapsed = Date.now() - startTime;
        const progress = Math.min(elapsed / segmentDuration, 1);

        // Easing function (ease-in-out)
        const eased = 0.5 - Math.cos(progress * Math.PI) / 2;

        const x = start.x + (end.x - start.x) * eased;
        const y = start.y + (end.y - start.y) * eased;

        particle.setAttribute("cx", x.toString());
        particle.setAttribute("cy", y.toString());

        if (progress < 1) {
          requestAnimationFrame(animate);
        } else {
          segmentIndex++;
          if (segmentIndex < path.length - 1) {
            animateSegment();
          } else {
            // Remove particle after completion
            setTimeout(() => {
              if (particle.parentNode) {
                particle.parentNode.removeChild(particle);
              }
            }, 500);
          }
        }
      };

      requestAnimationFrame(animate);
    };

    animateSegment();
  },

  getProviderY(provider) {
    const providerPositions = {
      'ollama': 150,
      'openai': 200,
      'anthropic': 250,
      'lm_studio': 300
    };
    return providerPositions[provider] || 200;
  },

  highlightFlowPath(provider) {
    // Highlight edges in the active flow path
    const svg = this.el.querySelector('svg');
    const lines = svg.querySelectorAll('line');

    lines.forEach(line => {
      line.classList.remove('active-flow');
    });

    // Add active class to relevant edges
    // This would require more sophisticated path tracking
    // For now, just add a subtle glow effect
    setTimeout(() => {
      lines.forEach(line => {
        line.classList.remove('active-flow');
      });
    }, 3000);
  },

  animateCompletion(sessionId) {
    const particle = this.el.querySelector(`[data-session="${sessionId}"]`);
    if (particle) {
      // Add completion effect
      particle.setAttribute("r", "8");
      particle.setAttribute("fill", "#10b981");

      // Fade out
      particle.style.opacity = "1";
      particle.style.transition = "all 1s ease-out";

      setTimeout(() => {
        particle.style.opacity = "0";
        particle.style.transform = "scale(2)";
      }, 100);
    }
  },

  removeFlowVisuals(sessionId) {
    const particles = this.el.querySelectorAll(`[data-session="${sessionId}"]`);
    particles.forEach(particle => {
      if (particle.parentNode) {
        particle.parentNode.removeChild(particle);
      }
    });
  },

  addMouseInteractions() {
    // Add hover effects to nodes
    const nodes = this.el.querySelectorAll('rect[phx-click="select_node"]');

    nodes.forEach(node => {
      node.addEventListener('mouseenter', () => {
        node.style.filter = 'brightness(1.1)';
        node.style.strokeWidth = '3';
      });

      node.addEventListener('mouseleave', () => {
        node.style.filter = 'brightness(1)';
        node.style.strokeWidth = '2';
      });
    });

    // Add edge hover effects
    const edges = this.el.querySelectorAll('line');
    edges.forEach(edge => {
      edge.addEventListener('mouseenter', () => {
        edge.style.strokeWidth = '3';
        edge.style.stroke = '#8b5cf6';
      });

      edge.addEventListener('mouseleave', () => {
        edge.style.strokeWidth = '2';
        edge.style.stroke = '#9ca3af';
      });
    });
  },

  animationLoop() {
    // Main animation loop for smooth updates
    const animate = () => {
      this.updateFlowAnimations();
      this.animationFrameId = requestAnimationFrame(animate);
    };

    this.animationFrameId = requestAnimationFrame(animate);
  },

  updateFlowAnimations() {
    // Update any ongoing animations
    for (const [sessionId, flowAnimation] of this.flowState.activeFlows) {
      if (flowAnimation.phase === 'processing') {
        // Update processing animations
        this.updateProcessingAnimation(sessionId);
      }
    }
  },

  updateProcessingAnimation(sessionId) {
    const node = this.flowState.nodeElements.get('runtime_adapter');
    if (node) {
      // Add subtle pulse effect to runtime adapter during processing
      const time = Date.now() * 0.003;
      const opacity = 0.8 + 0.2 * Math.sin(time);
      node.style.opacity = opacity.toString();
    }
  },

  refreshDiagram() {
    // Re-cache elements after updates
    this.cacheNodeElements();
  },

  cleanup() {
    if (this.animationFrameId) {
      cancelAnimationFrame(this.animationFrameId);
    }

    // Clean up any remaining particles
    const particles = this.el.querySelectorAll('.flow-particle');
    particles.forEach(particle => {
      if (particle.parentNode) {
        particle.parentNode.removeChild(particle);
      }
    });
  }
};

export default FlowDiagram;