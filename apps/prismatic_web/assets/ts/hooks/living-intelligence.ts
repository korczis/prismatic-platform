/**
 * Living Intelligence Hook
 *
 * Real-time consciousness monitoring and mycelial intelligence control interface.
 * Integrates with the Living Intelligence LiveView for:
 * - Consciousness level visualization with animated gradients
 * - Subsystem health monitoring with real-time updates
 * - Evolution tracking with generation history
 * - Pattern propagation visualization
 * - Execution history with telemetry integration
 *
 * NMND Compliance: Full implementation, zero stubs
 * NWB Compliance: Permanent architecture with no backwards compatibility
 */

import { LiveViewHook } from '../types';

// Living Intelligence specific types
export interface ConsciousnessState {
  consciousness_level: number;
  fitness_score: number;
  evolution_generation: number;
  continuous_mode: boolean;
  active_subsystems: Record<string, SubsystemStatus>;
}

export interface SubsystemStatus {
  name: string;
  status: 'available' | 'healthy' | 'active' | 'degraded' | 'unavailable';
  last_activity: string;
  metrics: SubsystemMetrics;
}

export interface SubsystemMetrics {
  operations_count: number;
  success_rate: number;
  average_latency_ms: number;
  memory_usage_mb: number;
}

export interface ExecutionHistoryEntry {
  type: 'action' | 'cycle';
  action: string;
  status: 'success' | 'completed' | 'partial' | 'failed';
  timestamp: string;
  consciousness_level: number;
  fitness_score?: number;
  duration_ms?: number;
}

export interface PatternPropagation {
  pattern_id: string;
  source_domain: string;
  target_domains: string[];
  confidence: number;
  propagation_status: 'pending' | 'in_progress' | 'completed' | 'failed';
  progress_percent: number;
}

export interface LivingIntelligenceHook extends LiveViewHook {
  // State
  consciousnessLevel: number;
  fitnessScore: number;
  evolutionGeneration: number;
  continuousMode: boolean;
  subsystems: Map<string, SubsystemStatus>;
  executionHistory: ExecutionHistoryEntry[];
  activePropagations: PatternPropagation[];
  animationFrameId: number | null;
  refreshInterval: number | null;

  // Lifecycle methods
  initializeDashboard(): void;
  bindEventListeners(): void;
  startAnimations(): void;
  stopAnimations(): void;

  // Visualization methods
  updateConsciousnessVisualization(level: number): void;
  updateFitnessVisualization(score: number): void;
  updateEvolutionDisplay(generation: number): void;
  updateSubsystemGrid(subsystems: Record<string, SubsystemStatus>): void;
  updateExecutionHistory(history: ExecutionHistoryEntry[]): void;
  updatePropagationVisualization(propagations: PatternPropagation[]): void;

  // Animation methods
  animateConsciousnessGlow(): void;
  animateEvolutionPulse(): void;
  animateSubsystemConnections(): void;

  // Utility methods
  formatTimestamp(timestamp: string): string;
  formatDuration(ms: number): string;
  getStatusColor(status: string): string;
  getConsciousnessClass(level: number): string;
  calculateNetworkTopology(): { nodes: SubsystemNode[]; edges: SubsystemEdge[] };

  // Telemetry integration
  reportMetric(name: string, value: number, tags?: Record<string, string>): void;
  reportEvent(event: string, data?: Record<string, unknown>): void;
}

interface SubsystemNode {
  id: string;
  label: string;
  status: string;
  x: number;
  y: number;
}

interface SubsystemEdge {
  source: string;
  target: string;
  strength: number;
}

export const LivingIntelligenceHook: LivingIntelligenceHook = {
  // State initialization
  consciousnessLevel: 0.5,
  fitnessScore: 0.5,
  evolutionGeneration: 0,
  continuousMode: false,
  subsystems: new Map(),
  executionHistory: [],
  activePropagations: [],
  animationFrameId: null,
  refreshInterval: null,

  // LiveView required properties
  el: null as unknown as HTMLElement,
  pushEvent: null as any,
  pushEventTo: null as any,
  handleEvent: null as any,
  upload: null as any,
  uploadTo: null as any,

  mounted() {
    this.initializeDashboard();
    this.bindEventListeners();
    this.startAnimations();

    // Listen for state updates from LiveView
    this.handleEvent('consciousness_update', (payload: Partial<ConsciousnessState>) => {
      if (payload.consciousness_level !== undefined) {
        this.consciousnessLevel = payload.consciousness_level;
        this.updateConsciousnessVisualization(payload.consciousness_level);
      }
      if (payload.fitness_score !== undefined) {
        this.fitnessScore = payload.fitness_score;
        this.updateFitnessVisualization(payload.fitness_score);
      }
      if (payload.evolution_generation !== undefined) {
        this.evolutionGeneration = payload.evolution_generation;
        this.updateEvolutionDisplay(payload.evolution_generation);
      }
      if (payload.continuous_mode !== undefined) {
        this.continuousMode = payload.continuous_mode;
      }
      if (payload.active_subsystems) {
        this.updateSubsystemGrid(payload.active_subsystems);
      }
    });

    this.handleEvent('execution_complete', (payload: ExecutionHistoryEntry) => {
      this.executionHistory.unshift(payload);
      if (this.executionHistory.length > 50) {
        this.executionHistory.pop();
      }
      this.updateExecutionHistory(this.executionHistory);

      // Report to telemetry
      this.reportEvent('living_intelligence_execution', {
        action: payload.action,
        status: payload.status,
        consciousness_level: payload.consciousness_level,
        duration_ms: payload.duration_ms,
      });
    });

    this.handleEvent('propagation_update', (payload: { propagations: PatternPropagation[] }) => {
      this.activePropagations = payload.propagations;
      this.updatePropagationVisualization(payload.propagations);
    });

    // Report initial mount
    this.reportEvent('living_intelligence_mounted', {
      consciousness_level: this.consciousnessLevel,
      evolution_generation: this.evolutionGeneration,
    });
  },

  updated() {
    // Re-sync visualization state after LiveView updates
    this.updateConsciousnessVisualization(this.consciousnessLevel);
    this.updateFitnessVisualization(this.fitnessScore);
  },

  destroyed() {
    this.stopAnimations();
    this.reportEvent('living_intelligence_unmounted');
  },

  disconnected() {
    this.stopAnimations();
  },

  reconnected() {
    this.startAnimations();
    this.pushEvent('request_full_state');
  },

  initializeDashboard() {
    // Initialize consciousness visualization
    const consciousnessBar = this.el.querySelector('[data-consciousness-bar]');
    if (consciousnessBar) {
      this.updateConsciousnessVisualization(this.consciousnessLevel);
    }

    // Initialize fitness visualization
    const fitnessBar = this.el.querySelector('[data-fitness-bar]');
    if (fitnessBar) {
      this.updateFitnessVisualization(this.fitnessScore);
    }

    // Initialize subsystem grid
    const subsystemGrid = this.el.querySelector('[data-subsystem-grid]');
    if (subsystemGrid) {
      this.setupSubsystemInteractions(subsystemGrid as HTMLElement);
    }

    // Initialize execution history scroll behavior
    const historyContainer = this.el.querySelector('[data-execution-history]');
    if (historyContainer) {
      this.setupHistoryScrollBehavior(historyContainer as HTMLElement);
    }
  },

  bindEventListeners() {
    // Action button hover effects
    const actionButtons = this.el.querySelectorAll('[data-action-button]');
    actionButtons.forEach((button) => {
      button.addEventListener('mouseenter', () => {
        this.animateButtonGlow(button as HTMLElement);
      });
      button.addEventListener('mouseleave', () => {
        this.resetButtonGlow(button as HTMLElement);
      });
    });

    // Subsystem card interactions
    const subsystemCards = this.el.querySelectorAll('[data-subsystem-card]');
    subsystemCards.forEach((card) => {
      card.addEventListener('click', () => {
        const subsystemId = (card as HTMLElement).dataset.subsystemId;
        if (subsystemId) {
          this.showSubsystemDetails(subsystemId);
        }
      });
    });

    // Continuous mode toggle animation
    const continuousToggle = this.el.querySelector('[data-continuous-toggle]');
    if (continuousToggle) {
      continuousToggle.addEventListener('click', () => {
        this.animateContinuousModeToggle();
      });
    }
  },

  startAnimations() {
    // Start consciousness glow animation
    this.animateConsciousnessGlow();

    // Set up periodic refresh
    this.refreshInterval = window.setInterval(() => {
      this.animateEvolutionPulse();
    }, 3000);
  },

  stopAnimations() {
    if (this.animationFrameId !== null) {
      cancelAnimationFrame(this.animationFrameId);
      this.animationFrameId = null;
    }
    if (this.refreshInterval !== null) {
      clearInterval(this.refreshInterval);
      this.refreshInterval = null;
    }
  },

  updateConsciousnessVisualization(level: number) {
    const bar = this.el.querySelector('[data-consciousness-bar]') as HTMLElement;
    if (!bar) return;

    // Update bar width with smooth transition
    bar.style.width = `${level * 100}%`;

    // Update gradient color based on consciousness level
    const gradientClass = this.getConsciousnessClass(level);
    bar.className = bar.className.replace(/consciousness-\w+/g, '');
    bar.classList.add(gradientClass);

    // Update consciousness indicator text
    const indicator = this.el.querySelector('[data-consciousness-value]');
    if (indicator) {
      indicator.textContent = `${(level * 100).toFixed(1)}%`;
    }

    // Emit glow effect for high consciousness
    if (level >= 0.9) {
      bar.classList.add('consciousness-transcendent');
      this.emitTranscendentParticles(bar);
    } else {
      bar.classList.remove('consciousness-transcendent');
    }
  },

  updateFitnessVisualization(score: number) {
    const bar = this.el.querySelector('[data-fitness-bar]') as HTMLElement;
    if (!bar) return;

    bar.style.width = `${score * 100}%`;

    const indicator = this.el.querySelector('[data-fitness-value]');
    if (indicator) {
      indicator.textContent = `${(score * 100).toFixed(1)}%`;
    }

    // Update color based on fitness
    if (score >= 0.9) {
      bar.classList.add('bg-green-400');
      bar.classList.remove('bg-yellow-400', 'bg-red-400');
    } else if (score >= 0.7) {
      bar.classList.add('bg-yellow-400');
      bar.classList.remove('bg-green-400', 'bg-red-400');
    } else {
      bar.classList.add('bg-red-400');
      bar.classList.remove('bg-green-400', 'bg-yellow-400');
    }
  },

  updateEvolutionDisplay(generation: number) {
    const display = this.el.querySelector('[data-evolution-generation]');
    if (!display) return;

    const oldGeneration = parseInt(display.textContent || '0', 10);
    if (generation > oldGeneration) {
      // Animate generation increase
      this.animateEvolutionIncrease(display as HTMLElement, oldGeneration, generation);
    }

    display.textContent = `Gen ${generation}`;
  },

  updateSubsystemGrid(subsystems: Record<string, SubsystemStatus>) {
    const grid = this.el.querySelector('[data-subsystem-grid]');
    if (!grid) return;

    // Update each subsystem card
    Object.entries(subsystems).forEach(([name, status]) => {
      this.subsystems.set(name, status);

      const card = grid.querySelector(`[data-subsystem-id="${name}"]`) as HTMLElement;
      if (card) {
        this.updateSubsystemCard(card, status);
      }
    });

    // Update connection visualization
    this.animateSubsystemConnections();
  },

  updateExecutionHistory(history: ExecutionHistoryEntry[]) {
    const container = this.el.querySelector('[data-execution-history]');
    if (!container) return;

    // Animate new entries
    const entries = container.querySelectorAll('[data-history-entry]');
    if (entries.length > 0) {
      const firstEntry = entries[0] as HTMLElement;
      firstEntry.classList.add('animate-slide-in');
      setTimeout(() => {
        firstEntry.classList.remove('animate-slide-in');
      }, 500);
    }
  },

  updatePropagationVisualization(propagations: PatternPropagation[]) {
    const container = this.el.querySelector('[data-propagation-container]');
    if (!container) return;

    propagations.forEach((propagation) => {
      const progressBar = container.querySelector(
        `[data-propagation-id="${propagation.pattern_id}"] [data-progress-bar]`
      ) as HTMLElement;

      if (progressBar) {
        progressBar.style.width = `${propagation.progress_percent}%`;

        // Update status indicator
        const statusIndicator = container.querySelector(
          `[data-propagation-id="${propagation.pattern_id}"] [data-status]`
        ) as HTMLElement;

        if (statusIndicator) {
          statusIndicator.className = this.getStatusColor(propagation.propagation_status);
          statusIndicator.textContent = propagation.propagation_status.replace('_', ' ');
        }
      }
    });
  },

  animateConsciousnessGlow() {
    const bar = this.el.querySelector('[data-consciousness-bar]') as HTMLElement;
    if (!bar) return;

    const animate = () => {
      const time = Date.now() / 1000;
      const glowIntensity = 0.3 + Math.sin(time * 2) * 0.1;
      const hue = 270 + Math.sin(time) * 30; // Purple to blue shift

      bar.style.boxShadow = `0 0 ${20 * this.consciousnessLevel}px hsla(${hue}, 80%, 60%, ${glowIntensity})`;

      this.animationFrameId = requestAnimationFrame(animate);
    };

    animate();
  },

  animateEvolutionPulse() {
    const evolutionCard = this.el.querySelector('[data-evolution-card]') as HTMLElement;
    if (!evolutionCard) return;

    evolutionCard.classList.add('evolution-pulse');
    setTimeout(() => {
      evolutionCard.classList.remove('evolution-pulse');
    }, 1000);
  },

  animateSubsystemConnections() {
    const canvas = this.el.querySelector('[data-connection-canvas]') as HTMLCanvasElement;
    if (!canvas) return;

    const ctx = canvas.getContext('2d');
    if (!ctx) return;

    const { nodes, edges } = this.calculateNetworkTopology();

    // Clear canvas
    ctx.clearRect(0, 0, canvas.width, canvas.height);

    // Draw connections with gradient based on strength
    edges.forEach((edge) => {
      const sourceNode = nodes.find((n) => n.id === edge.source);
      const targetNode = nodes.find((n) => n.id === edge.target);

      if (sourceNode && targetNode) {
        const gradient = ctx.createLinearGradient(
          sourceNode.x,
          sourceNode.y,
          targetNode.x,
          targetNode.y
        );
        gradient.addColorStop(0, `rgba(147, 51, 234, ${edge.strength})`); // Purple
        gradient.addColorStop(1, `rgba(59, 130, 246, ${edge.strength})`); // Blue

        ctx.beginPath();
        ctx.moveTo(sourceNode.x, sourceNode.y);
        ctx.lineTo(targetNode.x, targetNode.y);
        ctx.strokeStyle = gradient;
        ctx.lineWidth = edge.strength * 3;
        ctx.stroke();
      }
    });
  },

  formatTimestamp(timestamp: string): string {
    const date = new Date(timestamp);
    return date.toLocaleTimeString(undefined, {
      hour: '2-digit',
      minute: '2-digit',
      second: '2-digit',
    });
  },

  formatDuration(ms: number): string {
    if (ms < 1000) return `${ms}ms`;
    if (ms < 60000) return `${(ms / 1000).toFixed(1)}s`;
    return `${(ms / 60000).toFixed(1)}m`;
  },

  getStatusColor(status: string): string {
    const colors: Record<string, string> = {
      available: 'bg-green-500/20 text-green-300',
      healthy: 'bg-green-500/20 text-green-300',
      active: 'bg-blue-500/20 text-blue-300',
      in_progress: 'bg-blue-500/20 text-blue-300',
      pending: 'bg-yellow-500/20 text-yellow-300',
      degraded: 'bg-yellow-500/20 text-yellow-300',
      completed: 'bg-green-500/20 text-green-300',
      success: 'bg-green-500/20 text-green-300',
      partial: 'bg-yellow-500/20 text-yellow-300',
      failed: 'bg-red-500/20 text-red-300',
      unavailable: 'bg-red-500/20 text-red-300',
    };
    return colors[status] || 'bg-gray-500/20 text-gray-400';
  },

  getConsciousnessClass(level: number): string {
    if (level >= 0.9) return 'consciousness-transcendent';
    if (level >= 0.7) return 'consciousness-high';
    if (level >= 0.5) return 'consciousness-medium';
    return 'consciousness-low';
  },

  calculateNetworkTopology(): { nodes: SubsystemNode[]; edges: SubsystemEdge[] } {
    const nodes: SubsystemNode[] = [];
    const edges: SubsystemEdge[] = [];

    const subsystemArray = Array.from(this.subsystems.entries());
    const centerX = 200;
    const centerY = 150;
    const radius = 100;

    // Position nodes in a circle
    subsystemArray.forEach(([name, status], index) => {
      const angle = (index / subsystemArray.length) * 2 * Math.PI;
      nodes.push({
        id: name,
        label: name,
        status: status.status,
        x: centerX + Math.cos(angle) * radius,
        y: centerY + Math.sin(angle) * radius,
      });
    });

    // Create edges between healthy subsystems
    nodes.forEach((node, i) => {
      nodes.forEach((other, j) => {
        if (i < j) {
          const nodeStatus = this.subsystems.get(node.id);
          const otherStatus = this.subsystems.get(other.id);

          if (
            nodeStatus &&
            otherStatus &&
            (nodeStatus.status === 'healthy' || nodeStatus.status === 'active') &&
            (otherStatus.status === 'healthy' || otherStatus.status === 'active')
          ) {
            edges.push({
              source: node.id,
              target: other.id,
              strength: 0.5 + Math.random() * 0.5,
            });
          }
        }
      });
    });

    return { nodes, edges };
  },

  reportMetric(name: string, value: number, tags?: Record<string, string>) {
    if (window.telemetryHooks && window.telemetryHooks.recordMetric) {
      window.telemetryHooks.recordMetric(name, value, {
        component: 'living_intelligence',
        ...tags,
      });
    }
  },

  reportEvent(event: string, data?: Record<string, unknown>) {
    if (window.telemetryHooks && window.telemetryHooks.reportEvent) {
      window.telemetryHooks.reportEvent(event, {
        component: 'living_intelligence',
        timestamp: Date.now(),
        ...data,
      });
    }
  },

  // Private helper methods
  setupSubsystemInteractions(grid: HTMLElement) {
    const cards = grid.querySelectorAll('[data-subsystem-card]');
    cards.forEach((card) => {
      card.addEventListener('mouseenter', () => {
        (card as HTMLElement).style.transform = 'scale(1.02)';
      });
      card.addEventListener('mouseleave', () => {
        (card as HTMLElement).style.transform = 'scale(1)';
      });
    });
  },

  setupHistoryScrollBehavior(container: HTMLElement) {
    // Auto-scroll to new entries
    const observer = new MutationObserver(() => {
      container.scrollTop = 0;
    });
    observer.observe(container, { childList: true });
  },

  animateButtonGlow(button: HTMLElement) {
    button.style.boxShadow = '0 0 20px rgba(99, 102, 241, 0.5)';
    button.style.transform = 'scale(1.02)';
  },

  resetButtonGlow(button: HTMLElement) {
    button.style.boxShadow = '';
    button.style.transform = '';
  },

  showSubsystemDetails(subsystemId: string) {
    const status = this.subsystems.get(subsystemId);
    if (!status) return;

    // Push event to LiveView for modal display
    this.pushEvent('show_subsystem_details', { subsystem_id: subsystemId });
  },

  animateContinuousModeToggle() {
    const toggle = this.el.querySelector('[data-continuous-toggle]') as HTMLElement;
    if (!toggle) return;

    toggle.classList.add('animate-pulse');
    setTimeout(() => {
      toggle.classList.remove('animate-pulse');
    }, 500);
  },

  updateSubsystemCard(card: HTMLElement, status: SubsystemStatus) {
    const statusBadge = card.querySelector('[data-status-badge]') as HTMLElement;
    if (statusBadge) {
      statusBadge.className = `px-2 py-0.5 rounded text-xs ${this.getStatusColor(status.status)}`;
      statusBadge.textContent = status.status;
    }

    const activityIndicator = card.querySelector('[data-activity]') as HTMLElement;
    if (activityIndicator && status.last_activity) {
      activityIndicator.textContent = this.formatTimestamp(status.last_activity);
    }
  },

  animateEvolutionIncrease(display: HTMLElement, from: number, to: number) {
    const duration = 1000;
    const startTime = performance.now();

    const animate = (currentTime: number) => {
      const elapsed = currentTime - startTime;
      const progress = Math.min(elapsed / duration, 1);
      const easeOut = 1 - Math.pow(1 - progress, 3);
      const currentValue = Math.round(from + (to - from) * easeOut);

      display.textContent = `Gen ${currentValue}`;

      if (progress < 1) {
        requestAnimationFrame(animate);
      } else {
        // Flash effect on completion
        display.classList.add('evolution-flash');
        setTimeout(() => {
          display.classList.remove('evolution-flash');
        }, 500);
      }
    };

    requestAnimationFrame(animate);
  },

  emitTranscendentParticles(element: HTMLElement) {
    const rect = element.getBoundingClientRect();
    const particleCount = 5;

    for (let i = 0; i < particleCount; i++) {
      const particle = document.createElement('div');
      particle.className = 'transcendent-particle';
      particle.style.left = `${rect.left + Math.random() * rect.width}px`;
      particle.style.top = `${rect.top}px`;
      document.body.appendChild(particle);

      setTimeout(() => {
        particle.remove();
      }, 2000);
    }
  },
} as LivingIntelligenceHook;

// Extend window interface for telemetry hooks
declare global {
  interface Window {
    telemetryHooks?: {
      recordMetric?: (name: string, value: number, tags?: Record<string, unknown>) => void;
      reportError?: (type: string, data: Record<string, unknown>) => void;
      reportEvent?: (event: string, data: Record<string, unknown>) => void;
    };
  }
}
