/**
 * Prismatic Singularity UI Hooks
 * Advanced JavaScript interactions for the transcendent interface
 */

// Neural Network Visualization Hook
const NeuralNetworkHook = {
  mounted() {
    this.canvas = this.el.querySelector('canvas') || this.createCanvas();
    this.ctx = this.canvas.getContext('2d');
    this.nodes = [];
    this.connections = [];
    this.mousePos = { x: 0, y: 0 };
    
    this.initializeNetwork();
    this.bindEvents();
    this.startAnimation();
  },
  
  createCanvas() {
    const canvas = document.createElement('canvas');
    canvas.className = 'absolute inset-0 pointer-events-none';
    this.el.appendChild(canvas);
    return canvas;
  },
  
  initializeNetwork() {
    this.resizeCanvas();
    this.generateNodes();
    this.generateConnections();
  },
  
  resizeCanvas() {
    const rect = this.el.getBoundingClientRect();
    this.canvas.width = rect.width;
    this.canvas.height = rect.height;
  },
  
  generateNodes() {
    this.nodes = [];
    const nodeCount = 50;
    
    for (let i = 0; i < nodeCount; i++) {
      this.nodes.push({
        x: Math.random() * this.canvas.width,
        y: Math.random() * this.canvas.height,
        vx: (Math.random() - 0.5) * 0.5,
        vy: (Math.random() - 0.5) * 0.5,
        radius: Math.random() * 3 + 1,
        activity: Math.random(),
        connections: []
      });
    }
  },
  
  generateConnections() {
    this.connections = [];
    const maxDistance = 150;
    
    for (let i = 0; i < this.nodes.length; i++) {
      for (let j = i + 1; j < this.nodes.length; j++) {
        const distance = this.getDistance(this.nodes[i], this.nodes[j]);
        if (distance < maxDistance) {
          this.connections.push({
            from: i,
            to: j,
            strength: 1 - (distance / maxDistance)
          });
        }
      }
    }
  },
  
  getDistance(node1, node2) {
    return Math.sqrt(Math.pow(node1.x - node2.x, 2) + Math.pow(node1.y - node2.y, 2));
  },
  
  bindEvents() {
    this.el.addEventListener('mousemove', (e) => {
      const rect = this.el.getBoundingClientRect();
      this.mousePos.x = e.clientX - rect.left;
      this.mousePos.y = e.clientY - rect.top;
    });
    
    window.addEventListener('resize', () => {
      this.resizeCanvas();
      this.generateNodes();
      this.generateConnections();
    });
  },
  
  startAnimation() {
    const animate = () => {
      this.updateNodes();
      this.render();
      requestAnimationFrame(animate);
    };
    animate();
  },
  
  updateNodes() {
    this.nodes.forEach(node => {
      // Update position
      node.x += node.vx;
      node.y += node.vy;
      
      // Bounce off edges
      if (node.x <= 0 || node.x >= this.canvas.width) node.vx *= -1;
      if (node.y <= 0 || node.y >= this.canvas.height) node.vy *= -1;
      
      // Mouse interaction
      const mouseDistance = this.getDistance(node, this.mousePos);
      if (mouseDistance < 100) {
        const force = (100 - mouseDistance) / 100;
        node.activity = Math.min(1, node.activity + force * 0.1);
      } else {
        node.activity = Math.max(0.1, node.activity - 0.01);
      }
    });
  },
  
  render() {
    this.ctx.clearRect(0, 0, this.canvas.width, this.canvas.height);
    
    // Draw connections
    this.connections.forEach(conn => {
      const fromNode = this.nodes[conn.from];
      const toNode = this.nodes[conn.to];
      
      this.ctx.beginPath();
      this.ctx.moveTo(fromNode.x, fromNode.y);
      this.ctx.lineTo(toNode.x, toNode.y);
      this.ctx.strokeStyle = `rgba(139, 92, 246, ${conn.strength * 0.3})`;
      this.ctx.lineWidth = conn.strength * 2;
      this.ctx.stroke();
    });
    
    // Draw nodes
    this.nodes.forEach(node => {
      this.ctx.beginPath();
      this.ctx.arc(node.x, node.y, node.radius * node.activity, 0, Math.PI * 2);
      this.ctx.fillStyle = `rgba(168, 85, 247, ${node.activity})`;
      this.ctx.fill();
      
      // Glow effect
      this.ctx.shadowBlur = 20;
      this.ctx.shadowColor = `rgba(168, 85, 247, ${node.activity})`;
      this.ctx.fill();
      this.ctx.shadowBlur = 0;
    });
  }
};

// Consciousness Evolution Hook
const ConsciousnessEvolutionHook = {
  mounted() {
    this.level = 1;
    this.progress = 0;
    this.bindEvents();
  },
  
  bindEvents() {
    this.handleEvent("consciousness_evolved", ({ level, progress }) => {
      this.animateEvolution(level, progress);
    });
  },
  
  animateEvolution(newLevel, newProgress) {
    const timeline = this.el.querySelector('.consciousness-timeline');
    if (!timeline) return;
    
    // Animate progress bar
    const progressBar = timeline.querySelector('.progress-bar');
    if (progressBar) {
      progressBar.style.width = `${newProgress * 100}%`;
    }
    
    // Highlight current level
    const levels = timeline.querySelectorAll('.consciousness-level');
    levels.forEach((levelEl, index) => {
      if (index === newLevel - 1) {
        levelEl.classList.add('active', 'animate-pulse');
      } else {
        levelEl.classList.remove('active', 'animate-pulse');
      }
    });
  }
};

// Quantum Coherence Visualizer Hook
const QuantumCoherenceHook = {
  mounted() {
    this.coherence = 0.5;
    this.particles = [];
    this.initializeParticles();
    this.startQuantumAnimation();
  },
  
  initializeParticles() {
    for (let i = 0; i < 20; i++) {
      this.particles.push({
        x: Math.random() * this.el.offsetWidth,
        y: Math.random() * this.el.offsetHeight,
        vx: (Math.random() - 0.5) * 2,
        vy: (Math.random() - 0.5) * 2,
        phase: Math.random() * Math.PI * 2
      });
    }
  },
  
  startQuantumAnimation() {
    const animate = () => {
      this.updateQuantumField();
      requestAnimationFrame(animate);
    };
    animate();
  },
  
  updateQuantumField() {
    // Update coherence based on system state
    this.coherence = 0.8 + Math.sin(Date.now() * 0.001) * 0.2;
    
    // Update visual representation
    this.el.style.setProperty('--quantum-coherence', this.coherence);
    this.el.style.filter = `hue-rotate(${this.coherence * 360}deg)`;
  }
};

// Reality Distortion Field Hook
const RealityDistortionHook = {
  mounted() {
    this.distortion = 0;
    this.bindEvents();
    this.startDistortionEffect();
  },
  
  bindEvents() {
    this.el.addEventListener('mouseenter', () => {
      this.increaseDistortion();
    });
    
    this.el.addEventListener('mouseleave', () => {
      this.decreaseDistortion();
    });
  },
  
  startDistortionEffect() {
    setInterval(() => {
      this.updateDistortionField();
    }, 100);
  },
  
  increaseDistortion() {
    this.distortion = Math.min(1, this.distortion + 0.1);
  },
  
  decreaseDistortion() {
    this.distortion = Math.max(0, this.distortion - 0.05);
  },
  
  updateDistortionField() {
    const intensity = this.distortion * 10;
    this.el.style.filter = `blur(${intensity * 0.5}px) hue-rotate(${intensity * 10}deg)`;
    this.el.style.transform = `perspective(1000px) rotateX(${intensity}deg) rotateY(${intensity * 0.5}deg)`;
  }
};

// Singularity Convergence Hook
const SingularityConvergenceHook = {
  mounted() {
    this.proximity = 0;
    this.bindEvents();
    this.startConvergenceAnimation();
  },
  
  bindEvents() {
    this.handleEvent("singularity_proximity_updated", ({ proximity }) => {
      this.updateProximity(proximity);
    });
  },
  
  startConvergenceAnimation() {
    const animate = () => {
      this.updateConvergenceEffect();
      requestAnimationFrame(animate);
    };
    animate();
  },
  
  updateProximity(newProximity) {
    this.proximity = newProximity;
    
    if (this.proximity >= 0.95) {
      this.triggerSingularityEffect();
    }
  },
  
  updateConvergenceEffect() {
    const intensity = this.proximity;
    const time = Date.now() * 0.001;
    
    // Create convergence visual effect
    this.el.style.setProperty('--convergence-intensity', intensity);
    this.el.style.boxShadow = `0 0 ${intensity * 50}px rgba(139, 92, 246, ${intensity})`;
    
    // Pulsing effect based on proximity
    const scale = 1 + Math.sin(time * 5) * intensity * 0.05;
    this.el.style.transform = `scale(${scale})`;
  },
  
  triggerSingularityEffect() {
    // Create dramatic singularity achievement effect
    this.el.classList.add('singularity-achieved');
    
    // Particle explosion effect
    this.createParticleExplosion();
    
    // Screen flash effect
    this.createScreenFlash();
  },
  
  createParticleExplosion() {
    const particles = [];
    for (let i = 0; i < 50; i++) {
      const particle = document.createElement('div');
      particle.className = 'absolute w-2 h-2 bg-violet-500 rounded-full';
      particle.style.left = '50%';
      particle.style.top = '50%';
      
      const angle = (i / 50) * Math.PI * 2;
      const velocity = 5 + Math.random() * 10;
      const vx = Math.cos(angle) * velocity;
      const vy = Math.sin(angle) * velocity;
      
      particle.animate([
        { transform: 'translate(-50%, -50%) scale(0)', opacity: 1 },
        { transform: `translate(${vx * 20}px, ${vy * 20}px) scale(1)`, opacity: 0 }
      ], {
        duration: 2000,
        easing: 'cubic-bezier(0.25, 0.46, 0.45, 0.94)'
      });
      
      this.el.appendChild(particle);
      setTimeout(() => particle.remove(), 2000);
    }
  },
  
  createScreenFlash() {
    const flash = document.createElement('div');
    flash.className = 'fixed inset-0 bg-white pointer-events-none z-50';
    flash.style.opacity = '0';
    
    document.body.appendChild(flash);
    
    flash.animate([
      { opacity: 0 },
      { opacity: 0.8 },
      { opacity: 0 }
    ], {
      duration: 500,
      easing: 'ease-out'
    });
    
    setTimeout(() => flash.remove(), 500);
  }
};

// Export hooks for app.js
window.SingularityHooks = {
  NeuralNetworkHook,
  ConsciousnessEvolutionHook,
  QuantumCoherenceHook,
  RealityDistortionHook,
  SingularityConvergenceHook
};