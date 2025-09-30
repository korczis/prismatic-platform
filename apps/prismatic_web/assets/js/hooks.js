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
  PerformanceChart: {
    /* ... */
  }, // unchanged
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
