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
  NavigationDropdown: {
    mounted() {
      console.log('[DROPDOWN HOOK] Navigation dropdown hook mounted');
      this.initializeDropdown();
    },
    updated() {
      console.log('[DROPDOWN HOOK] Navigation dropdown hook updated');
      this.initializeDropdown();
    },
    initializeDropdown() {
      const button = this.el.querySelector('[data-dropdown-toggle]');
      const targetId = button?.getAttribute('data-dropdown-toggle');

      if (!button || !targetId) {
        console.warn('[DROPDOWN HOOK] No dropdown button or target found in hook element');
        return;
      }

      const dropdown = document.getElementById(targetId);

      if (!dropdown) {
        console.warn(`[DROPDOWN HOOK] Target dropdown not found: ${targetId}`);
        return;
      }

      console.log(`[DROPDOWN HOOK] Setting up dropdown: ${targetId}`);

      // Remove existing handler to prevent duplicates
      if (button._dropdownClickHandler) {
        button.removeEventListener('click', button._dropdownClickHandler);
        delete button._dropdownClickHandler;
      }

      // Create the click handler
      const clickHandler = (e) => {
        e.preventDefault();
        e.stopPropagation();

        console.log(`[DROPDOWN HOOK] Button clicked: ${targetId}`);

        // Close all other dropdowns
        document
          .querySelectorAll('[id$="-dropdown"], [id*="dropdown"]')
          .forEach((otherDropdown) => {
            if (!otherDropdown || otherDropdown.id === targetId) {
              return;
            }

            if (!otherDropdown.classList.contains('hidden')) {
              console.log(`[DROPDOWN HOOK] Closing other dropdown: ${otherDropdown.id}`);
              otherDropdown.classList.add('hidden');
            }

            const otherButton = document.querySelector(
              `[data-dropdown-toggle="${otherDropdown.id}"]`
            );
            if (otherButton) {
              otherButton.setAttribute('aria-expanded', 'false');
            }
          });

        // Toggle current dropdown
        const isHidden = dropdown.classList.contains('hidden');
        if (isHidden) {
          console.log(`[DROPDOWN HOOK] Opening dropdown: ${targetId}`);
          dropdown.classList.remove('hidden');
          button.setAttribute('aria-expanded', 'true');
        } else {
          console.log(`[DROPDOWN HOOK] Closing dropdown: ${targetId}`);
          dropdown.classList.add('hidden');
          button.setAttribute('aria-expanded', 'false');
        }
      };

      // Attach the event listener
      button._dropdownClickHandler = clickHandler;
      button.addEventListener('click', clickHandler);

      // Set ARIA attributes
      button.setAttribute('aria-expanded', 'false');
      button.setAttribute('aria-haspopup', 'true');

      // Handle dropdown links
      const links = dropdown.querySelectorAll('a, [navigate]');
      links.forEach((link) => {
        if (link._navHandler) {
          link.removeEventListener('click', link._navHandler);
          delete link._navHandler;
        }

        link._navHandler = (evt) => {
          console.log(`[DROPDOWN HOOK] Link clicked, closing dropdown: ${targetId}`);
          setTimeout(() => {
            dropdown.classList.add('hidden');
            button.setAttribute('aria-expanded', 'false');
          }, 100);
        };

        link.addEventListener('click', link._navHandler);
      });

      console.log(`[DROPDOWN HOOK] Dropdown initialized successfully: ${targetId}`);

      // Set up global click handler for this dropdown (only once)
      this.setupGlobalClickHandler();
    },
    setupGlobalClickHandler() {
      if (window._navigationDropdownGlobalHandler) {
        return;
      }

      console.log('[DROPDOWN HOOK] Setting up global click handler');

      window._navigationDropdownGlobalHandler = (e) => {
        // Check if click is on a dropdown toggle or inside a dropdown
        const clickedDropdownToggle = e.target.closest('[data-dropdown-toggle]');
        const clickedDropdownMenu = e.target.closest('[id$="-dropdown"], [id*="dropdown"]');

        // If click is outside both toggle buttons and dropdown menus, close all dropdowns
        if (!clickedDropdownToggle && !clickedDropdownMenu) {
          document.querySelectorAll('[id$="-dropdown"], [id*="dropdown"]').forEach((dropdown) => {
            if (!dropdown || dropdown.classList.contains('hidden')) {
              return;
            }

            console.log(`[DROPDOWN HOOK] Closing dropdown via outside click: ${dropdown.id}`);
            dropdown.classList.add('hidden');

            const button = document.querySelector(`[data-dropdown-toggle="${dropdown.id}"]`);
            if (button) {
              button.setAttribute('aria-expanded', 'false');
            }
          });
        }
      };

      document.addEventListener('click', window._navigationDropdownGlobalHandler);
    },
  },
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
