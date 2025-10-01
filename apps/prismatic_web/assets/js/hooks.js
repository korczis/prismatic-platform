import Chart from 'chart.js/auto';
import { OSINTCharts } from './osint-charts.js';
import { FinancialIntelligenceCharts } from './financial-intelligence-charts.js';
import { EnterpriseHooks, ChartUtils } from './enterprise-hooks.js';
import {
  KeyboardNavigation,
  PerformanceOptimizer,
  AccessibilityEnhancer,
} from './eu-osint-providers-hooks.js';
import { LLMHooks } from './llm-hooks-enhanced.js';
import {
  MemoryVisualization,
  SearchHighlight,
  PerformanceChart as LLMPerformanceChart,
  CostTracker,
  TokenUsage,
  AgentStatus,
  ConversationExport,
  ScrollToBottom,
  ConnectionStatus,
} from './llm-hooks.js';
import ThemeManagementHooks from './theme-management.js';

const {
  ChatInterface,
  AutoExpandTextarea,
  SearchFilter,
  SyntaxHighlighter,
  StreamingContent,
  LLMHubInterface,
} = LLMHooks;

const Hooks = {
  // REMOVED: NavigationDropdown hook - it was interfering with LiveView phx-click events
  // Navigation dropdowns are now handled entirely by LiveView JS commands
  // See apps/prismatic_web/lib/prismatic_web/components/navigation.ex for implementation
  AdapterCreationForm: {
    mounted() {
      this.initializeWizard();
    },
    updated() {
      this.updateStepProgress();
    },
    initializeWizard() {
      if (this.el) {
        this.el.classList.add('adapter-wizard-active');
      }
      this.manageFocus();
      this.addKeyboardSupport();
      this.updateStepIndicators();
    },
    updateStepProgress() {
      const stepIndicators = this.el.querySelectorAll('[data-step-indicator]');
      stepIndicators.forEach(
        (indicator) => indicator && indicator.classList.add('step-transition')
      );
      this.manageFocus();
    },
    manageFocus() {
      const firstInput = this.el.querySelector('input, select, textarea');
      if (firstInput && !firstInput.disabled) {
        setTimeout(() => firstInput.focus(), 100);
      }
    },
    updateStepIndicators() {
      const currentStepElement = this.el.querySelector('[data-current-step]');
      if (!currentStepElement) {
        return;
      }
      const currentStep = parseInt(currentStepElement.dataset.currentStep);
      const totalSteps = parseInt(currentStepElement.dataset.totalSteps || '4');
      const progressBar = this.el.querySelector('.wizard-progress-bar');
      if (progressBar) {
        progressBar.style.width = `${((currentStep - 1) / (totalSteps - 1)) * 100}%`;
      }
      const stepIndicators = this.el.querySelectorAll('.step-indicator');
      stepIndicators.forEach((indicator, index) => {
        if (!indicator) {
          return;
        }
        const stepNumber = index + 1;
        indicator.classList.remove('current', 'completed', 'pending');
        if (stepNumber < currentStep) {
          indicator.classList.add('completed');
        } else if (stepNumber === currentStep) {
          indicator.classList.add('current');
        } else {
          indicator.classList.add('pending');
        }
      });
    },
    addKeyboardSupport() {
      this.el.addEventListener('keydown', (e) => {
        if (e.ctrlKey || e.metaKey) {
          switch (e.key) {
            case 'Enter': {
              const nextButton = this.el.querySelector(
                '[phx-click="next_step"], [phx-click="create_adapter"]'
              );
              if (nextButton && !nextButton.disabled) {
                nextButton.click();
                e.preventDefault();
              }
              break;
            }
            case 'Escape': {
              const cancelButton = this.el.querySelector('[phx-click="cancel_creation"]');
              if (cancelButton) {
                cancelButton.click();
                e.preventDefault();
              }
              break;
            }
          }
        }
      });
      this.el.addEventListener('keypress', (e) => {
        if (e.key === 'Enter' && e.target.tagName !== 'TEXTAREA') {
          const activeButton = this.el.querySelector(
            '[phx-click="next_step"], [phx-click="create_adapter"]'
          );
          if (activeButton && !activeButton.disabled) {
            activeButton.click();
            e.preventDefault();
          }
        }
      });
    },
    destroyed() {
      if (this.focusTimeout) {
        clearTimeout(this.focusTimeout);
      }
    },
  },
  OperationsChart: {
    /* ... */
  }, // unchanged
  ThemeToggle: {
    /* ... */
  }, // unchanged
  CopyToClipboard: {
    /* ... */
  }, // unchanged
  AutoRefresh: {
    /* ... */
  }, // unchanged
  FlashMessage: {
    /* ... */
  }, // unchanged
  LegalPerformanceChart: {
    mounted() {
      this.initChart();
      this.handleEvent('update-charts', (payload) => {
        this.updateChart(payload.metrics);
      });
    },
    destroyed() {
      if (this.chart) {
        this.chart.destroy();
      }
    },
    initChart() {
      const ctx = this.el.getContext('2d');
      this.chart = new Chart(ctx, {
        type: 'line',
        data: {
          labels: [],
          datasets: [
            {
              label: 'Case Strength',
              data: [],
              borderColor: 'rgb(34, 197, 94)',
              backgroundColor: 'rgba(34, 197, 94, 0.1)',
              tension: 0.4,
            },
            {
              label: 'Time Efficiency',
              data: [],
              borderColor: 'rgb(59, 130, 246)',
              backgroundColor: 'rgba(59, 130, 246, 0.1)',
              tension: 0.4,
            },
            {
              label: 'Settlement Probability',
              data: [],
              borderColor: 'rgb(168, 85, 247)',
              backgroundColor: 'rgba(168, 85, 247, 0.1)',
              tension: 0.4,
            },
          ],
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          plugins: {
            legend: {
              display: true,
              position: 'top',
            },
            tooltip: {
              mode: 'index',
              intersect: false,
            },
          },
          scales: {
            y: {
              beginAtZero: true,
              max: 100,
              ticks: {
                callback: function (value) {
                  return value + '%';
                },
              },
            },
            x: {
              display: true,
            },
          },
          interaction: {
            mode: 'nearest',
            axis: 'x',
            intersect: false,
          },
        },
      });
    },
    updateChart(metrics) {
      if (!this.chart) {
        return;
      }

      const now = new Date().toLocaleTimeString();

      // Add new data point
      this.chart.data.labels.push(now);
      this.chart.data.datasets[0].data.push(metrics.case_strength);
      this.chart.data.datasets[1].data.push(metrics.time_efficiency);
      this.chart.data.datasets[2].data.push(metrics.settlement_probability);

      // Keep only last 20 data points
      if (this.chart.data.labels.length > 20) {
        this.chart.data.labels.shift();
        this.chart.data.datasets.forEach((dataset) => dataset.data.shift());
      }

      this.chart.update('none'); // Update without animation for smoother real-time
    },
  },
  PerformanceChart: {
    mounted() {
      this.initChart();
      this.handleEvent('update-charts', (payload) => {
        this.updateChart(payload.metrics);
      });
    },
    initChart() {
      const ctx = this.el;
      this.chart = new Chart(ctx, {
        type: 'line',
        data: {
          labels: [],
          datasets: [
            {
              label: 'Case Strength',
              data: [],
              borderColor: 'rgb(59, 130, 246)',
              backgroundColor: 'rgba(59, 130, 246, 0.1)',
              tension: 0.4,
              fill: true,
            },
            {
              label: 'Time Efficiency',
              data: [],
              borderColor: 'rgb(34, 197, 94)',
              backgroundColor: 'rgba(34, 197, 94, 0.1)',
              tension: 0.4,
              fill: true,
            },
            {
              label: 'Cost Effectiveness',
              data: [],
              borderColor: 'rgb(251, 191, 36)',
              backgroundColor: 'rgba(251, 191, 36, 0.1)',
              tension: 0.4,
              fill: true,
            },
            {
              label: 'Settlement Probability',
              data: [],
              borderColor: 'rgb(168, 85, 247)',
              backgroundColor: 'rgba(168, 85, 247, 0.1)',
              tension: 0.4,
              fill: true,
            },
          ],
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          plugins: {
            legend: {
              position: 'top',
              labels: {
                color:
                  getComputedStyle(document.documentElement).getPropertyValue('--text-color') ||
                  '#1f2937',
                font: {
                  family: 'Inter, sans-serif',
                },
              },
            },
            tooltip: {
              mode: 'index',
              intersect: false,
              callbacks: {
                label: function (context) {
                  return context.dataset.label + ': ' + context.parsed.y.toFixed(1) + '%';
                },
              },
            },
          },
          scales: {
            x: {
              grid: {
                color: 'rgba(156, 163, 175, 0.1)',
              },
              ticks: {
                color:
                  getComputedStyle(document.documentElement).getPropertyValue('--text-color') ||
                  '#6b7280',
              },
            },
            y: {
              min: 0,
              max: 100,
              grid: {
                color: 'rgba(156, 163, 175, 0.1)',
              },
              ticks: {
                color:
                  getComputedStyle(document.documentElement).getPropertyValue('--text-color') ||
                  '#6b7280',
                callback: function (value) {
                  return value + '%';
                },
              },
            },
          },
          interaction: {
            mode: 'nearest',
            axis: 'x',
            intersect: false,
          },
        },
      });

      // Initialize with current time
      this.startTime = Date.now();
      this.maxDataPoints = 20;
    },
    updateChart(metrics) {
      if (!this.chart) {
        return;
      }

      const now = new Date();
      const timeLabel = now.toLocaleTimeString('cs-CZ', {
        hour: '2-digit',
        minute: '2-digit',
        second: '2-digit',
      });

      // Add new data point
      this.chart.data.labels.push(timeLabel);
      this.chart.data.datasets[0].data.push(metrics.case_strength);
      this.chart.data.datasets[1].data.push(metrics.time_efficiency);
      this.chart.data.datasets[2].data.push(metrics.cost_effectiveness);
      this.chart.data.datasets[3].data.push(metrics.settlement_probability);

      // Keep only last N data points
      if (this.chart.data.labels.length > this.maxDataPoints) {
        this.chart.data.labels.shift();
        this.chart.data.datasets.forEach((dataset) => dataset.data.shift());
      }

      this.chart.update('none'); // Update without animation for smoothness
    },
    destroyed() {
      if (this.chart) {
        this.chart.destroy();
      }
    },
  },
  FinancialChart: {
    /* ... */
  }, // unchanged
  FinancialOverviewChart: {
    /* ... */
  }, // unchanged
  RevenueTrendsChart: {
    /* ... */
  }, // unchanged
  RiskMatrixChart: {
    /* ... */
  }, // unchanged
  MarketShareChart: {
    /* ... */
  }, // unchanged
};

Object.assign(Hooks, OSINTCharts);
Object.assign(Hooks, FinancialIntelligenceCharts);
Object.assign(Hooks, EnterpriseHooks);
// ... (other assignments remain unchanged)

Object.assign(Hooks, {
  ChatInterface,
  AutoExpandTextarea,
  SearchFilter,
  SyntaxHighlighter,
  StreamingContent,
  LLMHubInterface,
  ScrollToBottom,
  MemoryVisualization,
  SearchHighlight,
  LLMPerformanceChart,
  CostTracker,
  TokenUsage,
  AgentStatus,
  ConversationExport,
  ConnectionStatus,
});

Object.assign(Hooks, ThemeManagementHooks);

export { ChartUtils };
export default Hooks;
