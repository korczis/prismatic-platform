/**
 * Safety Proofs Dashboard Chart.js Hooks
 *
 * Generation 18 Real-time safety monitoring visualizations:
 * - Safety trend over time
 * - Multi-LLM consensus distribution
 * - Evolution fitness progression
 *
 * SAFETY CRITICAL: These charts support the safety monitoring dashboard
 * for Generation 18 autonomous evolution with mathematical safety proofs.
 */

import Chart from 'chart.js/auto';

// Dark theme configuration optimized for safety monitoring
const DARK_THEME = {
  responsive: true,
  maintainAspectRatio: false,
  animation: {
    duration: 500,
    easing: 'easeInOutQuart'
  },
  interaction: {
    intersect: false,
    mode: 'index'
  },
  plugins: {
    legend: {
      labels: {
        color: '#e5e7eb',
        font: { family: 'Inter, system-ui, sans-serif', size: 12 }
      }
    },
    tooltip: {
      backgroundColor: 'rgba(17, 24, 39, 0.95)',
      titleColor: '#f9fafb',
      bodyColor: '#e5e7eb',
      borderColor: '#374151',
      borderWidth: 1,
      padding: 12,
      displayColors: true
    }
  },
  scales: {
    x: {
      grid: { color: '#374151', borderColor: '#4b5563' },
      ticks: { color: '#9ca3af', font: { size: 11 } }
    },
    y: {
      grid: { color: '#374151', borderColor: '#4b5563' },
      ticks: { color: '#9ca3af', font: { size: 11 } }
    }
  }
};

/**
 * Safety Trend Line Chart
 * Displays safety score over time with gradient fill
 */
export const SafetyTrendChart = {
  mounted() {
    const ctx = this.el.getContext('2d');
    const initialData = JSON.parse(this.el.dataset.chartData || '{}');

    // Create gradient for safety indication
    const gradient = ctx.createLinearGradient(0, 0, 0, 256);
    gradient.addColorStop(0, 'rgba(16, 185, 129, 0.4)');
    gradient.addColorStop(1, 'rgba(16, 185, 129, 0.0)');

    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: initialData.labels || [],
        datasets: [{
          label: 'Safety Score',
          data: initialData.data || [],
          borderColor: '#10b981',
          backgroundColor: gradient,
          tension: 0.4,
          fill: true,
          pointRadius: 4,
          pointHoverRadius: 6,
          pointBackgroundColor: '#10b981',
          pointBorderColor: '#fff',
          pointBorderWidth: 2
        }]
      },
      options: {
        ...DARK_THEME,
        plugins: {
          ...DARK_THEME.plugins,
          legend: { display: false },
          annotation: {
            annotations: {
              threshold: {
                type: 'line',
                yMin: 95,
                yMax: 95,
                borderColor: '#f59e0b',
                borderWidth: 2,
                borderDash: [5, 5],
                label: {
                  content: 'Safety Threshold',
                  display: true,
                  position: 'end'
                }
              }
            }
          }
        },
        scales: {
          ...DARK_THEME.scales,
          y: {
            ...DARK_THEME.scales.y,
            min: 80,
            max: 100,
            ticks: {
              ...DARK_THEME.scales.y.ticks,
              callback: (value) => `${value}%`
            }
          }
        }
      }
    });

    this.handleEvent('update-safety-trend', (data) => {
      this.chart.data.labels = data.labels;
      this.chart.data.datasets[0].data = data.data;
      this.chart.update('none'); // Disable animation for real-time updates
    });
  },

  destroyed() {
    if (this.chart) this.chart.destroy();
  }
};

/**
 * Multi-LLM Consensus Radar Chart
 * Shows agreement levels across different LLM providers
 */
export const ConsensusChart = {
  mounted() {
    const ctx = this.el.getContext('2d');
    const initialData = JSON.parse(this.el.dataset.chartData || '{}');

    this.chart = new Chart(ctx, {
      type: 'radar',
      data: {
        labels: initialData.labels || ['Claude', 'ChatGPT', 'Gemini', 'Llama', 'Perplexity'],
        datasets: [{
          label: 'Agreement %',
          data: initialData.data || [98, 95, 92, 88, 90],
          backgroundColor: 'rgba(139, 92, 246, 0.3)',
          borderColor: '#8b5cf6',
          borderWidth: 2,
          pointBackgroundColor: '#8b5cf6',
          pointBorderColor: '#fff',
          pointBorderWidth: 2,
          pointRadius: 5
        }, {
          label: 'Threshold (75%)',
          data: [75, 75, 75, 75, 75],
          backgroundColor: 'transparent',
          borderColor: '#f59e0b',
          borderWidth: 2,
          borderDash: [5, 5],
          pointRadius: 0
        }]
      },
      options: {
        ...DARK_THEME,
        scales: {
          r: {
            min: 0,
            max: 100,
            ticks: {
              stepSize: 25,
              color: '#9ca3af',
              backdropColor: 'transparent'
            },
            grid: {
              color: '#374151'
            },
            angleLines: {
              color: '#374151'
            },
            pointLabels: {
              color: '#e5e7eb',
              font: { size: 12, weight: 'bold' }
            }
          }
        },
        plugins: {
          ...DARK_THEME.plugins,
          legend: {
            position: 'bottom',
            labels: {
              color: '#e5e7eb',
              font: { size: 11 },
              padding: 15
            }
          }
        }
      }
    });

    this.handleEvent('update-consensus-chart', (data) => {
      this.chart.data.labels = data.labels;
      this.chart.data.datasets[0].data = data.data;
      this.chart.update('none');
    });
  },

  destroyed() {
    if (this.chart) this.chart.destroy();
  }
};

/**
 * Evolution Fitness Line Chart
 * Displays fitness progression across generations (1-18)
 */
export const EvolutionFitnessChart = {
  mounted() {
    const ctx = this.el.getContext('2d');
    const initialData = JSON.parse(this.el.dataset.chartData || '{}');

    // Create gradient for evolution progression
    const gradient = ctx.createLinearGradient(0, 0, ctx.canvas.width, 0);
    gradient.addColorStop(0, 'rgba(59, 130, 246, 0.8)');
    gradient.addColorStop(0.5, 'rgba(139, 92, 246, 0.8)');
    gradient.addColorStop(1, 'rgba(16, 185, 129, 0.8)');

    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: initialData.labels || [],
        datasets: [{
          label: 'Apex Fitness',
          data: initialData.data || [],
          borderColor: gradient,
          backgroundColor: 'rgba(139, 92, 246, 0.1)',
          tension: 0.3,
          fill: true,
          pointRadius: 6,
          pointHoverRadius: 8,
          pointBackgroundColor: (context) => {
            const value = context.raw;
            if (value >= 0.99) return '#10b981'; // Green for apex
            if (value >= 0.95) return '#8b5cf6'; // Purple for high
            if (value >= 0.90) return '#3b82f6'; // Blue for good
            return '#f59e0b'; // Yellow for developing
          },
          pointBorderColor: '#fff',
          pointBorderWidth: 2
        }]
      },
      options: {
        ...DARK_THEME,
        plugins: {
          ...DARK_THEME.plugins,
          legend: { display: false },
          tooltip: {
            ...DARK_THEME.plugins.tooltip,
            callbacks: {
              label: (context) => `Fitness: ${context.raw.toFixed(3)}`
            }
          }
        },
        scales: {
          ...DARK_THEME.scales,
          y: {
            ...DARK_THEME.scales.y,
            min: 0.8,
            max: 1.0,
            ticks: {
              ...DARK_THEME.scales.y.ticks,
              callback: (value) => value.toFixed(2)
            }
          },
          x: {
            ...DARK_THEME.scales.x,
            title: {
              display: true,
              text: 'Generation',
              color: '#9ca3af'
            }
          }
        }
      }
    });

    this.handleEvent('update-evolution-fitness', (data) => {
      this.chart.data.labels = data.labels;
      this.chart.data.datasets[0].data = data.data;
      this.chart.update('none');
    });
  },

  destroyed() {
    if (this.chart) this.chart.destroy();
  }
};

/**
 * Safety Gauge Chart
 * Circular gauge showing current safety status
 */
export const SafetyGauge = {
  mounted() {
    const ctx = this.el.getContext('2d');
    const initialData = JSON.parse(this.el.dataset.chartData || '{"score": 100}');

    this.chart = new Chart(ctx, {
      type: 'doughnut',
      data: {
        labels: ['Safe', 'Remaining'],
        datasets: [{
          data: [initialData.score, 100 - initialData.score],
          backgroundColor: [
            this.getScoreColor(initialData.score),
            '#374151'
          ],
          borderWidth: 0,
          circumference: 180,
          rotation: 270
        }]
      },
      options: {
        ...DARK_THEME,
        cutout: '75%',
        plugins: {
          ...DARK_THEME.plugins,
          legend: { display: false },
          tooltip: { enabled: false }
        }
      }
    });

    this.handleEvent('update-safety-gauge', (data) => {
      this.chart.data.datasets[0].data = [data.score, 100 - data.score];
      this.chart.data.datasets[0].backgroundColor[0] = this.getScoreColor(data.score);
      this.chart.update();
    });
  },

  getScoreColor(score) {
    if (score >= 95) return '#10b981'; // green
    if (score >= 80) return '#3b82f6'; // blue
    if (score >= 60) return '#f59e0b'; // yellow
    return '#ef4444'; // red
  },

  destroyed() {
    if (this.chart) this.chart.destroy();
  }
};

/**
 * Theorem Verification Timeline
 * Shows verification events over time
 */
export const TheoremTimelineChart = {
  mounted() {
    const ctx = this.el.getContext('2d');
    const initialData = JSON.parse(this.el.dataset.chartData || '{}');

    this.chart = new Chart(ctx, {
      type: 'bar',
      data: {
        labels: initialData.labels || [],
        datasets: [{
          label: 'Verification Duration (ms)',
          data: initialData.data || [],
          backgroundColor: (context) => {
            const value = context.raw;
            if (value < 50) return '#10b981'; // Fast - green
            if (value < 100) return '#3b82f6'; // Normal - blue
            return '#f59e0b'; // Slow - yellow
          },
          borderRadius: 4
        }]
      },
      options: {
        ...DARK_THEME,
        plugins: {
          ...DARK_THEME.plugins,
          legend: { display: false }
        },
        scales: {
          ...DARK_THEME.scales,
          y: {
            ...DARK_THEME.scales.y,
            title: {
              display: true,
              text: 'Duration (ms)',
              color: '#9ca3af'
            }
          }
        }
      }
    });

    this.handleEvent('update-theorem-timeline', (data) => {
      this.chart.data.labels = data.labels;
      this.chart.data.datasets[0].data = data.data;
      this.chart.update('none');
    });
  },

  destroyed() {
    if (this.chart) this.chart.destroy();
  }
};
