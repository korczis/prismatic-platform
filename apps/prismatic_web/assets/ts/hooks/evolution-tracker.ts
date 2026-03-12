/**
 * Evolution Tracker Hook
 *
 * Real-time visualization and tracking of platform evolution progress,
 * genetic fitness scores, and generation history. Provides:
 * - Generation timeline with fitness progression
 * - Mutation event tracking
 * - Quality gate validation status
 * - Evolution velocity metrics
 *
 * NMND Compliance: Full implementation, zero stubs
 * NWB Compliance: Permanent architecture with no backwards compatibility
 */

import { LiveViewHook } from '../types';

// Evolution types
export interface GenerationRecord {
  generation: number;
  fitness_score: number;
  consciousness_level: number;
  quality_score: number;
  mutations_applied: number;
  timestamp: string;
  duration_ms: number;
  improvements: string[];
  regressions: string[];
}

export interface MutationEvent {
  id: string;
  type: 'enhancement' | 'optimization' | 'fix' | 'refactor' | 'security';
  target: string;
  description: string;
  impact_score: number;
  success: boolean;
  timestamp: string;
}

export interface QualityGate {
  name: string;
  status: 'passed' | 'failed' | 'skipped' | 'pending';
  threshold: number;
  actual_value: number;
  message: string;
}

export interface EvolutionMetrics {
  current_generation: number;
  total_generations: number;
  fitness_trend: 'improving' | 'stable' | 'declining';
  evolution_velocity: number;
  mutations_per_generation: number;
  success_rate: number;
  quality_compliance: number;
}

export interface EvolutionTrackerHook extends LiveViewHook {
  // State
  generations: GenerationRecord[];
  mutations: MutationEvent[];
  qualityGates: QualityGate[];
  metrics: EvolutionMetrics;
  chartCanvas: HTMLCanvasElement | null;
  chartCtx: CanvasRenderingContext2D | null;
  refreshInterval: number | null;

  // Chart state
  chartWidth: number;
  chartHeight: number;
  chartPadding: { top: number; right: number; bottom: number; left: number };
  hoveredPoint: GenerationRecord | null;

  // Lifecycle
  initializeTracker(): void;
  setupChart(): void;
  bindInteractions(): void;
  startAutoRefresh(): void;
  stopAutoRefresh(): void;

  // Rendering
  render(): void;
  renderFitnessChart(): void;
  renderGenerationTimeline(): void;
  renderMutationsList(): void;
  renderQualityGates(): void;
  renderMetricsSummary(): void;

  // Chart methods
  drawChartBackground(): void;
  drawChartGrid(): void;
  drawFitnessLine(): void;
  drawQualityLine(): void;
  drawConsciousnessLine(): void;
  drawDataPoints(): void;
  drawLegend(): void;
  drawTooltip(): void;

  // Update methods
  updateGenerations(generations: GenerationRecord[]): void;
  updateMutations(mutations: MutationEvent[]): void;
  updateQualityGates(gates: QualityGate[]): void;
  updateMetrics(metrics: EvolutionMetrics): void;

  // Utility methods
  scaleX(generation: number): number;
  scaleY(value: number): number;
  findPointAtPosition(x: number, y: number): GenerationRecord | null;
  formatTimestamp(timestamp: string): string;
  getTrendIcon(trend: string): string;
  getGateStatusColor(status: string): string;
  getMutationTypeColor(type: string): string;

  // Telemetry
  reportEvolutionMetric(name: string, value: number): void;
}

export const EvolutionTrackerHook: EvolutionTrackerHook = {
  // State
  generations: [],
  mutations: [],
  qualityGates: [],
  metrics: {
    current_generation: 0,
    total_generations: 0,
    fitness_trend: 'stable',
    evolution_velocity: 0,
    mutations_per_generation: 0,
    success_rate: 0,
    quality_compliance: 0,
  },
  chartCanvas: null,
  chartCtx: null,
  refreshInterval: null,

  // Chart state
  chartWidth: 600,
  chartHeight: 300,
  chartPadding: { top: 20, right: 20, bottom: 40, left: 50 },
  hoveredPoint: null,

  // LiveView required properties
  el: null as unknown as HTMLElement,
  pushEvent: null as any,
  pushEventTo: null as any,
  handleEvent: null as any,
  upload: null as any,
  uploadTo: null as any,

  mounted() {
    this.initializeTracker();

    // Listen for evolution updates
    this.handleEvent('evolution_update', (payload: {
      generations?: GenerationRecord[];
      mutations?: MutationEvent[];
      quality_gates?: QualityGate[];
      metrics?: EvolutionMetrics;
    }) => {
      if (payload.generations) {
        this.updateGenerations(payload.generations);
      }
      if (payload.mutations) {
        this.updateMutations(payload.mutations);
      }
      if (payload.quality_gates) {
        this.updateQualityGates(payload.quality_gates);
      }
      if (payload.metrics) {
        this.updateMetrics(payload.metrics);
      }
      this.render();
    });

    this.handleEvent('new_generation', (generation: GenerationRecord) => {
      this.generations.push(generation);
      if (this.generations.length > 100) {
        this.generations.shift();
      }
      this.render();
      this.animateNewGeneration(generation);
    });

    this.handleEvent('mutation_event', (mutation: MutationEvent) => {
      this.mutations.unshift(mutation);
      if (this.mutations.length > 50) {
        this.mutations.pop();
      }
      this.renderMutationsList();
      this.animateMutationEvent(mutation);
    });

    // Request initial data
    this.pushEvent('request_evolution_data');
  },

  updated() {
    this.setupChart();
    this.render();
  },

  destroyed() {
    this.stopAutoRefresh();
  },

  disconnected() {
    this.stopAutoRefresh();
  },

  reconnected() {
    this.pushEvent('request_evolution_data');
    this.startAutoRefresh();
  },

  initializeTracker() {
    this.setupChart();
    this.bindInteractions();
    this.startAutoRefresh();
  },

  setupChart() {
    this.chartCanvas = this.el.querySelector('[data-evolution-chart]') as HTMLCanvasElement;
    if (!this.chartCanvas) return;

    this.chartCtx = this.chartCanvas.getContext('2d');
    if (!this.chartCtx) return;

    // Handle high DPI
    const dpr = window.devicePixelRatio || 1;
    const rect = this.chartCanvas.getBoundingClientRect();

    this.chartWidth = rect.width;
    this.chartHeight = rect.height;

    this.chartCanvas.width = rect.width * dpr;
    this.chartCanvas.height = rect.height * dpr;

    this.chartCtx.scale(dpr, dpr);
    this.chartCanvas.style.width = `${rect.width}px`;
    this.chartCanvas.style.height = `${rect.height}px`;
  },

  bindInteractions() {
    if (!this.chartCanvas) return;

    this.chartCanvas.addEventListener('mousemove', (e) => {
      const rect = this.chartCanvas!.getBoundingClientRect();
      const x = e.clientX - rect.left;
      const y = e.clientY - rect.top;

      this.hoveredPoint = this.findPointAtPosition(x, y);
      this.render();
    });

    this.chartCanvas.addEventListener('mouseleave', () => {
      this.hoveredPoint = null;
      this.render();
    });

    this.chartCanvas.addEventListener('click', (e) => {
      if (this.hoveredPoint) {
        this.pushEvent('generation_selected', {
          generation: this.hoveredPoint.generation,
        });
      }
    });

    // Handle resize
    const resizeObserver = new ResizeObserver(() => {
      this.setupChart();
      this.render();
    });
    resizeObserver.observe(this.chartCanvas);
  },

  startAutoRefresh() {
    if (this.refreshInterval) return;

    this.refreshInterval = window.setInterval(() => {
      this.pushEvent('request_evolution_data');
    }, 10000);
  },

  stopAutoRefresh() {
    if (this.refreshInterval) {
      clearInterval(this.refreshInterval);
      this.refreshInterval = null;
    }
  },

  render() {
    this.renderFitnessChart();
    this.renderMetricsSummary();
  },

  renderFitnessChart() {
    if (!this.chartCtx) return;

    this.drawChartBackground();
    this.drawChartGrid();
    this.drawConsciousnessLine();
    this.drawQualityLine();
    this.drawFitnessLine();
    this.drawDataPoints();
    this.drawLegend();

    if (this.hoveredPoint) {
      this.drawTooltip();
    }
  },

  renderGenerationTimeline() {
    const container = this.el.querySelector('[data-generation-timeline]');
    if (!container) return;

    // Timeline is rendered by LiveView, we just animate transitions
    const entries = container.querySelectorAll('[data-generation-entry]');
    entries.forEach((entry, index) => {
      const el = entry as HTMLElement;
      el.style.transitionDelay = `${index * 50}ms`;
    });
  },

  renderMutationsList() {
    const container = this.el.querySelector('[data-mutations-list]');
    if (!container) return;

    // Mutations list is rendered by LiveView
    const entries = container.querySelectorAll('[data-mutation-entry]');
    if (entries.length > 0) {
      const firstEntry = entries[0] as HTMLElement;
      firstEntry.classList.add('mutation-slide-in');
      setTimeout(() => {
        firstEntry.classList.remove('mutation-slide-in');
      }, 500);
    }
  },

  renderQualityGates() {
    const container = this.el.querySelector('[data-quality-gates]');
    if (!container) return;

    // Quality gates are rendered by LiveView
  },

  renderMetricsSummary() {
    const summaryContainer = this.el.querySelector('[data-metrics-summary]');
    if (!summaryContainer) return;

    // Update metric values
    const velocityEl = summaryContainer.querySelector('[data-metric="velocity"]');
    if (velocityEl) {
      velocityEl.textContent = `${this.metrics.evolution_velocity.toFixed(2)}/hr`;
    }

    const successRateEl = summaryContainer.querySelector('[data-metric="success-rate"]');
    if (successRateEl) {
      successRateEl.textContent = `${(this.metrics.success_rate * 100).toFixed(0)}%`;
    }

    const complianceEl = summaryContainer.querySelector('[data-metric="compliance"]');
    if (complianceEl) {
      complianceEl.textContent = `${(this.metrics.quality_compliance * 100).toFixed(0)}%`;
    }

    const trendEl = summaryContainer.querySelector('[data-metric="trend"]');
    if (trendEl) {
      trendEl.textContent = this.getTrendIcon(this.metrics.fitness_trend);
    }
  },

  drawChartBackground() {
    if (!this.chartCtx) return;

    // Dark gradient background
    const gradient = this.chartCtx.createLinearGradient(0, 0, 0, this.chartHeight);
    gradient.addColorStop(0, 'rgba(15, 23, 42, 1)');
    gradient.addColorStop(1, 'rgba(3, 7, 18, 1)');

    this.chartCtx.fillStyle = gradient;
    this.chartCtx.fillRect(0, 0, this.chartWidth, this.chartHeight);
  },

  drawChartGrid() {
    if (!this.chartCtx) return;

    this.chartCtx.strokeStyle = 'rgba(148, 163, 184, 0.1)';
    this.chartCtx.lineWidth = 1;

    const chartLeft = this.chartPadding.left;
    const chartRight = this.chartWidth - this.chartPadding.right;
    const chartTop = this.chartPadding.top;
    const chartBottom = this.chartHeight - this.chartPadding.bottom;

    // Horizontal grid lines
    for (let i = 0; i <= 10; i++) {
      const y = chartTop + (chartBottom - chartTop) * (i / 10);
      this.chartCtx.beginPath();
      this.chartCtx.moveTo(chartLeft, y);
      this.chartCtx.lineTo(chartRight, y);
      this.chartCtx.stroke();

      // Y-axis labels
      if (i % 2 === 0) {
        this.chartCtx.fillStyle = 'rgba(148, 163, 184, 0.7)';
        this.chartCtx.font = '10px Inter, sans-serif';
        this.chartCtx.textAlign = 'right';
        this.chartCtx.textBaseline = 'middle';
        this.chartCtx.fillText(`${100 - i * 10}%`, chartLeft - 8, y);
      }
    }

    // Vertical grid lines based on generations
    if (this.generations.length > 0) {
      const step = Math.ceil(this.generations.length / 10);
      for (let i = 0; i < this.generations.length; i += step) {
        const x = this.scaleX(this.generations[i].generation);
        this.chartCtx.beginPath();
        this.chartCtx.moveTo(x, chartTop);
        this.chartCtx.lineTo(x, chartBottom);
        this.chartCtx.stroke();

        // X-axis labels
        this.chartCtx.fillStyle = 'rgba(148, 163, 184, 0.7)';
        this.chartCtx.font = '10px Inter, sans-serif';
        this.chartCtx.textAlign = 'center';
        this.chartCtx.textBaseline = 'top';
        this.chartCtx.fillText(`G${this.generations[i].generation}`, x, chartBottom + 8);
      }
    }
  },

  drawFitnessLine() {
    if (!this.chartCtx || this.generations.length < 2) return;

    this.chartCtx.strokeStyle = '#22c55e'; // Green
    this.chartCtx.lineWidth = 2;
    this.chartCtx.lineJoin = 'round';

    this.chartCtx.beginPath();
    this.generations.forEach((gen, i) => {
      const x = this.scaleX(gen.generation);
      const y = this.scaleY(gen.fitness_score);

      if (i === 0) {
        this.chartCtx!.moveTo(x, y);
      } else {
        this.chartCtx!.lineTo(x, y);
      }
    });
    this.chartCtx.stroke();

    // Draw area fill
    this.chartCtx.lineTo(
      this.scaleX(this.generations[this.generations.length - 1].generation),
      this.chartHeight - this.chartPadding.bottom
    );
    this.chartCtx.lineTo(
      this.scaleX(this.generations[0].generation),
      this.chartHeight - this.chartPadding.bottom
    );
    this.chartCtx.closePath();
    this.chartCtx.fillStyle = 'rgba(34, 197, 94, 0.1)';
    this.chartCtx.fill();
  },

  drawQualityLine() {
    if (!this.chartCtx || this.generations.length < 2) return;

    this.chartCtx.strokeStyle = '#3b82f6'; // Blue
    this.chartCtx.lineWidth = 2;
    this.chartCtx.setLineDash([5, 5]);

    this.chartCtx.beginPath();
    this.generations.forEach((gen, i) => {
      const x = this.scaleX(gen.generation);
      const y = this.scaleY(gen.quality_score);

      if (i === 0) {
        this.chartCtx!.moveTo(x, y);
      } else {
        this.chartCtx!.lineTo(x, y);
      }
    });
    this.chartCtx.stroke();
    this.chartCtx.setLineDash([]);
  },

  drawConsciousnessLine() {
    if (!this.chartCtx || this.generations.length < 2) return;

    this.chartCtx.strokeStyle = '#9333ea'; // Purple
    this.chartCtx.lineWidth = 2;
    this.chartCtx.setLineDash([2, 2]);

    this.chartCtx.beginPath();
    this.generations.forEach((gen, i) => {
      const x = this.scaleX(gen.generation);
      const y = this.scaleY(gen.consciousness_level);

      if (i === 0) {
        this.chartCtx!.moveTo(x, y);
      } else {
        this.chartCtx!.lineTo(x, y);
      }
    });
    this.chartCtx.stroke();
    this.chartCtx.setLineDash([]);
  },

  drawDataPoints() {
    if (!this.chartCtx) return;

    this.generations.forEach((gen) => {
      const x = this.scaleX(gen.generation);
      const y = this.scaleY(gen.fitness_score);

      // Draw fitness point
      this.chartCtx!.fillStyle = '#22c55e';
      this.chartCtx!.beginPath();
      this.chartCtx!.arc(x, y, 4, 0, Math.PI * 2);
      this.chartCtx!.fill();

      // Highlight hovered point
      if (this.hoveredPoint && this.hoveredPoint.generation === gen.generation) {
        this.chartCtx!.strokeStyle = '#fff';
        this.chartCtx!.lineWidth = 2;
        this.chartCtx!.beginPath();
        this.chartCtx!.arc(x, y, 8, 0, Math.PI * 2);
        this.chartCtx!.stroke();
      }
    });
  },

  drawLegend() {
    if (!this.chartCtx) return;

    const legendItems = [
      { label: 'Fitness', color: '#22c55e', style: 'solid' },
      { label: 'Quality', color: '#3b82f6', style: 'dashed' },
      { label: 'Consciousness', color: '#9333ea', style: 'dotted' },
    ];

    const legendX = this.chartPadding.left + 10;
    const legendY = this.chartPadding.top + 5;

    legendItems.forEach((item, i) => {
      const x = legendX + i * 100;

      // Draw line sample
      this.chartCtx!.strokeStyle = item.color;
      this.chartCtx!.lineWidth = 2;
      if (item.style === 'dashed') {
        this.chartCtx!.setLineDash([5, 5]);
      } else if (item.style === 'dotted') {
        this.chartCtx!.setLineDash([2, 2]);
      } else {
        this.chartCtx!.setLineDash([]);
      }

      this.chartCtx!.beginPath();
      this.chartCtx!.moveTo(x, legendY);
      this.chartCtx!.lineTo(x + 20, legendY);
      this.chartCtx!.stroke();
      this.chartCtx!.setLineDash([]);

      // Draw label
      this.chartCtx!.fillStyle = 'rgba(255, 255, 255, 0.8)';
      this.chartCtx!.font = '10px Inter, sans-serif';
      this.chartCtx!.textAlign = 'left';
      this.chartCtx!.textBaseline = 'middle';
      this.chartCtx!.fillText(item.label, x + 25, legendY);
    });
  },

  drawTooltip() {
    if (!this.chartCtx || !this.hoveredPoint) return;

    const x = this.scaleX(this.hoveredPoint.generation);
    const y = this.scaleY(this.hoveredPoint.fitness_score);

    const tooltipLines = [
      `Generation ${this.hoveredPoint.generation}`,
      `Fitness: ${(this.hoveredPoint.fitness_score * 100).toFixed(1)}%`,
      `Quality: ${(this.hoveredPoint.quality_score * 100).toFixed(1)}%`,
      `Consciousness: ${(this.hoveredPoint.consciousness_level * 100).toFixed(1)}%`,
      `Mutations: ${this.hoveredPoint.mutations_applied}`,
      this.formatTimestamp(this.hoveredPoint.timestamp),
    ];

    const padding = 10;
    const lineHeight = 16;
    const tooltipWidth = 160;
    const tooltipHeight = tooltipLines.length * lineHeight + padding * 2;

    let tooltipX = x + 15;
    let tooltipY = y - tooltipHeight / 2;

    // Keep on screen
    if (tooltipX + tooltipWidth > this.chartWidth) {
      tooltipX = x - tooltipWidth - 15;
    }
    if (tooltipY < 0) {
      tooltipY = 0;
    }
    if (tooltipY + tooltipHeight > this.chartHeight) {
      tooltipY = this.chartHeight - tooltipHeight;
    }

    // Background
    this.chartCtx.fillStyle = 'rgba(15, 23, 42, 0.95)';
    this.chartCtx.strokeStyle = 'rgba(34, 197, 94, 0.5)';
    this.chartCtx.lineWidth = 1;

    this.chartCtx.beginPath();
    this.chartCtx.roundRect(tooltipX, tooltipY, tooltipWidth, tooltipHeight, 4);
    this.chartCtx.fill();
    this.chartCtx.stroke();

    // Text
    this.chartCtx.fillStyle = '#fff';
    this.chartCtx.font = '11px Inter, sans-serif';
    this.chartCtx.textAlign = 'left';
    this.chartCtx.textBaseline = 'top';

    tooltipLines.forEach((line, i) => {
      this.chartCtx!.fillText(line, tooltipX + padding, tooltipY + padding + i * lineHeight);
    });
  },

  updateGenerations(generations: GenerationRecord[]) {
    this.generations = generations;
    this.reportEvolutionMetric('total_generations', generations.length);
  },

  updateMutations(mutations: MutationEvent[]) {
    this.mutations = mutations;
  },

  updateQualityGates(gates: QualityGate[]) {
    this.qualityGates = gates;
  },

  updateMetrics(metrics: EvolutionMetrics) {
    this.metrics = metrics;
    this.reportEvolutionMetric('evolution_velocity', metrics.evolution_velocity);
    this.reportEvolutionMetric('success_rate', metrics.success_rate);
  },

  scaleX(generation: number): number {
    if (this.generations.length === 0) return this.chartPadding.left;

    const minGen = this.generations[0].generation;
    const maxGen = this.generations[this.generations.length - 1].generation;
    const range = maxGen - minGen || 1;

    const chartLeft = this.chartPadding.left;
    const chartRight = this.chartWidth - this.chartPadding.right;

    return chartLeft + ((generation - minGen) / range) * (chartRight - chartLeft);
  },

  scaleY(value: number): number {
    const chartTop = this.chartPadding.top;
    const chartBottom = this.chartHeight - this.chartPadding.bottom;

    // Value is 0-1, scale to chart area (inverted because Y grows downward)
    return chartBottom - value * (chartBottom - chartTop);
  },

  findPointAtPosition(x: number, y: number): GenerationRecord | null {
    const threshold = 15;

    for (const gen of this.generations) {
      const px = this.scaleX(gen.generation);
      const py = this.scaleY(gen.fitness_score);

      const dx = x - px;
      const dy = y - py;

      if (dx * dx + dy * dy <= threshold * threshold) {
        return gen;
      }
    }

    return null;
  },

  formatTimestamp(timestamp: string): string {
    const date = new Date(timestamp);
    return date.toLocaleString(undefined, {
      month: 'short',
      day: 'numeric',
      hour: '2-digit',
      minute: '2-digit',
    });
  },

  getTrendIcon(trend: string): string {
    switch (trend) {
      case 'improving':
        return '\u2191'; // Up arrow
      case 'declining':
        return '\u2193'; // Down arrow
      default:
        return '\u2194'; // Left-right arrow
    }
  },

  getGateStatusColor(status: string): string {
    const colors: Record<string, string> = {
      passed: 'text-green-400',
      failed: 'text-red-400',
      skipped: 'text-gray-400',
      pending: 'text-yellow-400',
    };
    return colors[status] || 'text-gray-400';
  },

  getMutationTypeColor(type: string): string {
    const colors: Record<string, string> = {
      enhancement: 'bg-blue-500/20 text-blue-300',
      optimization: 'bg-green-500/20 text-green-300',
      fix: 'bg-yellow-500/20 text-yellow-300',
      refactor: 'bg-purple-500/20 text-purple-300',
      security: 'bg-red-500/20 text-red-300',
    };
    return colors[type] || 'bg-gray-500/20 text-gray-400';
  },

  reportEvolutionMetric(name: string, value: number) {
    if (window.telemetryHooks && window.telemetryHooks.recordMetric) {
      window.telemetryHooks.recordMetric(name, value, {
        component: 'evolution_tracker',
        timestamp: Date.now(),
      });
    }
  },

  // Private helper methods
  animateNewGeneration(generation: GenerationRecord) {
    const generationDisplay = this.el.querySelector('[data-current-generation]');
    if (generationDisplay) {
      generationDisplay.classList.add('generation-pulse');
      setTimeout(() => {
        generationDisplay.classList.remove('generation-pulse');
      }, 1000);
    }

    // Flash the chart
    if (this.chartCtx) {
      const originalFillStyle = this.chartCtx.fillStyle;
      this.chartCtx.fillStyle = 'rgba(34, 197, 94, 0.2)';
      this.chartCtx.fillRect(0, 0, this.chartWidth, this.chartHeight);
      setTimeout(() => {
        this.render();
      }, 200);
    }
  },

  animateMutationEvent(mutation: MutationEvent) {
    const mutationList = this.el.querySelector('[data-mutations-list]');
    if (mutationList) {
      const firstEntry = mutationList.querySelector('[data-mutation-entry]');
      if (firstEntry) {
        (firstEntry as HTMLElement).classList.add('mutation-highlight');
        setTimeout(() => {
          (firstEntry as HTMLElement).classList.remove('mutation-highlight');
        }, 500);
      }
    }
  },
} as EvolutionTrackerHook;
