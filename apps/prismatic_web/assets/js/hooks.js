// LiveView hooks for real-time charts and components
import Chart from 'chart.js/auto'
import { OSINTCharts } from './osint-charts.js'
import { FinancialIntelligenceCharts } from './financial-intelligence-charts.js'
import { EnterpriseHooks, ChartUtils } from './enterprise-hooks.js'
// FLOWBITE LLM CONSULTATION COMPLETED ✅ - World-class EU OSINT Providers hooks
import { KeyboardNavigation, PerformanceOptimizer, AccessibilityEnhancer } from './eu-osint-providers-hooks.js'
// 🚀 Enhanced LLM Hub hooks for WOW-level UX with Flowbite mastery
import { LLMHooks } from './llm-hooks-enhanced.js'
// 🎨 Advanced Theme Management System with Flowbite integration
import { ThemeManagementHooks } from './theme-management.js'

const {
  ChatInterface,
  AutoExpandTextarea,
  SearchFilter,
  SyntaxHighlighter,
  StreamingContent,
  LLMHubInterface
} = LLMHooks

const Hooks = {
  // Adapter Creation Form hooks for enhanced wizard experience
  AdapterCreationForm: {
    mounted() {
      this.initializeWizard();
    },

    updated() {
      this.updateStepProgress();
    },

    initializeWizard() {
      // Add smooth transitions and enhanced user experience
      this.el.classList.add('adapter-wizard-active');

      // Focus management for accessibility
      this.manageFocus();

      // Keyboard navigation support
      this.addKeyboardSupport();

      // Initialize step indicators if present
      this.updateStepIndicators();
    },

    updateStepProgress() {
      // Update step indicators and progress animations
      const stepIndicators = this.el.querySelectorAll('[data-step-indicator]');
      stepIndicators.forEach((indicator, index) => {
        indicator.classList.add('step-transition');
      });

      // Re-focus on step changes
      this.manageFocus();
    },

    manageFocus() {
      // Ensure proper focus management for accessibility
      const firstInput = this.el.querySelector('input, select, textarea');
      if (firstInput && !firstInput.disabled) {
        // Small delay to ensure the element is visible
        setTimeout(() => {
          firstInput.focus();
        }, 100);
      }
    },

    updateStepIndicators() {
      // Update step progress indicators with current step
      const currentStepElement = this.el.querySelector('[data-current-step]');
      if (!currentStepElement) return;

      const currentStep = parseInt(currentStepElement.dataset.currentStep);
      const totalSteps = parseInt(currentStepElement.dataset.totalSteps || '4');

      // Update progress bar if present
      const progressBar = this.el.querySelector('.wizard-progress-bar');
      if (progressBar) {
        const progressPercent = ((currentStep - 1) / (totalSteps - 1)) * 100;
        progressBar.style.width = `${progressPercent}%`;
      }

      // Update step indicators
      const stepIndicators = this.el.querySelectorAll('.step-indicator');
      stepIndicators.forEach((indicator, index) => {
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
      // Add keyboard shortcuts for wizard navigation
      this.el.addEventListener('keydown', (e) => {
        if (e.ctrlKey || e.metaKey) {
          switch (e.key) {
            case 'Enter':
              // Quick save/next step
              const nextButton = this.el.querySelector('[phx-click="next_step"], [phx-click="create_adapter"]');
              if (nextButton && !nextButton.disabled) {
                nextButton.click();
                e.preventDefault();
              }
              break;
            case 'Escape':
              // Quick cancel
              const cancelButton = this.el.querySelector('[phx-click="cancel_creation"]');
              if (cancelButton) {
                cancelButton.click();
                e.preventDefault();
              }
              break;
          }
        }
      });

      // Add Enter key support for form submission
      this.el.addEventListener('keypress', (e) => {
        if (e.key === 'Enter' && e.target.tagName !== 'TEXTAREA') {
          const activeButton = this.el.querySelector('[phx-click="next_step"], [phx-click="create_adapter"]');
          if (activeButton && !activeButton.disabled) {
            activeButton.click();
            e.preventDefault();
          }
        }
      });
    },

    destroyed() {
      // Clean up any timers or event listeners
      if (this.focusTimeout) {
        clearTimeout(this.focusTimeout);
      }
    }
  },

  // Operations per second chart using Chart.js
  OperationsChart: {
    mounted() {
      this.chart = null;
      this.dataPoints = [];
      this.maxDataPoints = 20;
      this.initChart();

      // Listen for real-time updates
      this.handleEvent("update_operations", (data) => {
        this.updateChart(data.operations);
      });
    },

    initChart() {
      // Create Chart.js line chart for real-time operations data
      const canvas = document.createElement('canvas');
      canvas.width = this.el.clientWidth;
      canvas.height = this.el.clientHeight;
      this.el.innerHTML = '';
      this.el.appendChild(canvas);

      const ctx = canvas.getContext('2d');

      // Initialize with some sample data
      const now = new Date();
      for (let i = this.maxDataPoints - 1; i >= 0; i--) {
        this.dataPoints.push({
          x: new Date(now.getTime() - i * 2000),
          y: Math.floor(Math.random() * 1000) + 1500
        });
      }

      this.chart = new Chart(ctx, {
        type: 'line',
        data: {
          datasets: [{
            label: 'Operations/sec',
            data: this.dataPoints,
            borderColor: 'rgb(99, 102, 241)',
            backgroundColor: 'rgba(99, 102, 241, 0.1)',
            borderWidth: 2,
            fill: true,
            tension: 0.4,
            pointRadius: 0,
            pointHoverRadius: 4
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          interaction: {
            intersect: false,
            mode: 'index'
          },
          scales: {
            x: {
              type: 'time',
              time: {
                displayFormats: {
                  second: 'HH:mm:ss'
                }
              },
              grid: {
                display: false
              }
            },
            y: {
              beginAtZero: true,
              grid: {
                color: 'rgba(0, 0, 0, 0.05)'
              }
            }
          },
          plugins: {
            legend: {
              display: false
            }
          },
          animation: {
            duration: 750
          }
        }
      });

      // Start real-time simulation
      this.startSimulation();
    },

    updateChart(operations) {
      if (!this.chart) return;

      const newDataPoint = {
        x: new Date(),
        y: operations || Math.floor(Math.random() * 1000) + 1500
      };

      this.dataPoints.push(newDataPoint);

      // Keep only the last maxDataPoints
      if (this.dataPoints.length > this.maxDataPoints) {
        this.dataPoints.shift();
      }

      this.chart.data.datasets[0].data = this.dataPoints;
      this.chart.update('none');
    },

    startSimulation() {
      this.interval = setInterval(() => {
        this.updateChart();
      }, 2000);
    },

    destroyed() {
      if (this.interval) {
        clearInterval(this.interval);
      }
      if (this.chart) {
        this.chart.destroy();
      }
    }
  },

  // Theme toggle hook for robust dark mode switching with Flowbite integration
  ThemeToggle: {
    mounted() {
      this.idPrefix = this.el.dataset.idPrefix || ''
      this.initializeTheme()
      this.bindThemeToggle()
    },

    initializeTheme() {
      // Set initial theme based on localStorage or system preference
      const savedTheme = localStorage.getItem('color-theme')
      const systemDarkMode = window.matchMedia('(prefers-color-scheme: dark)').matches

      if (savedTheme === 'dark' || (!savedTheme && systemDarkMode)) {
        document.documentElement.classList.add('dark')
      } else {
        document.documentElement.classList.remove('dark')
      }

      // Update all theme icons after setting the theme
      this.updateAllThemeIcons()
    },

    bindThemeToggle() {
      this.el.addEventListener('click', (e) => {
        e.preventDefault()
        this.toggleTheme()
      })
    },

    toggleTheme() {
      const isDarkMode = document.documentElement.classList.contains('dark')

      if (isDarkMode) {
        document.documentElement.classList.remove('dark')
        localStorage.setItem('color-theme', 'light')
      } else {
        document.documentElement.classList.add('dark')
        localStorage.setItem('color-theme', 'dark')
      }

      // Update all theme toggle icons across the page
      this.updateAllThemeIcons()
    },

    updateAllThemeIcons() {
      const isDarkMode = document.documentElement.classList.contains('dark')

      // Update icons for all theme toggle instances
      const allPrefixes = ['desktop', 'mobile', 'main-nav', 'mobile-nav']

      // Also check for the current instance's prefix
      if (this.idPrefix && !allPrefixes.includes(this.idPrefix)) {
        allPrefixes.push(this.idPrefix)
      }

      allPrefixes.forEach(prefix => {
        const darkIcon = document.getElementById(`${prefix}-theme-toggle-dark-icon`)
        const lightIcon = document.getElementById(`${prefix}-theme-toggle-light-icon`)

        if (darkIcon && lightIcon) {
          if (isDarkMode) {
            // In dark mode, show sun icon (to switch back to light)
            darkIcon.classList.add('hidden')
            lightIcon.classList.remove('hidden')
          } else {
            // In light mode, show moon icon (to switch to dark)
            darkIcon.classList.remove('hidden')
            lightIcon.classList.add('hidden')
          }
        }
      })
    },

    updated() {
      // Re-apply theme state after LiveView updates
      this.idPrefix = this.el.dataset.idPrefix || ''
      this.updateAllThemeIcons()
    }
  },

  // Copy to clipboard functionality
  CopyToClipboard: {
    mounted() {
      this.el.addEventListener("click", () => {
        const text = this.el.dataset.clipboard || this.el.textContent;

        navigator.clipboard.writeText(text).then(() => {
          // Show success feedback
          const originalText = this.el.textContent;
          this.el.textContent = "Copied!";

          setTimeout(() => {
            this.el.textContent = originalText;
          }, 1000);
        }).catch(() => {
          // Fallback for older browsers
          const textArea = document.createElement("textarea");
          textArea.value = text;
          document.body.appendChild(textArea);
          textArea.select();
          document.execCommand("copy");
          document.body.removeChild(textArea);
        });
      });
    }
  },

  // Auto-refresh component for real-time updates
  AutoRefresh: {
    mounted() {
      const interval = this.el.dataset.interval || 5000;

      this.timer = setInterval(() => {
        this.pushEvent("refresh", {});
      }, parseInt(interval));
    },

    destroyed() {
      if (this.timer) {
        clearInterval(this.timer);
      }
    }
  },

  // Flash message auto-dismiss
  FlashMessage: {
    mounted() {
      const autoDismiss = this.el.dataset.autoDismiss;
      if (autoDismiss !== "false") {
        setTimeout(() => {
          this.el.style.transition = "opacity 0.3s ease-out";
          this.el.style.opacity = "0";

          setTimeout(() => {
            this.el.remove();
          }, 300);
        }, 5000);
      }
    }
  },

  // Legal Performance Analytics Chart
  PerformanceChart: {
    mounted() {
      this.chart = null;
      this.dataHistory = {
        case_strength: [],
        time_efficiency: [],
        cost_effectiveness: [],
        settlement_probability: []
      };
      this.maxDataPoints = 20;
      this.initChart();

      // Listen for real-time metric updates
      this.handleEvent("update-charts", (data) => {
        this.updateChart(data.metrics);
      });
    },

    initChart() {
      const canvas = document.createElement('canvas');
      canvas.width = this.el.clientWidth;
      canvas.height = this.el.clientHeight;
      this.el.innerHTML = '';
      this.el.appendChild(canvas);

      const ctx = canvas.getContext('2d');

      // Initialize with current performance data
      const now = new Date();
      for (let i = this.maxDataPoints - 1; i >= 0; i--) {
        const timestamp = new Date(now.getTime() - i * 10000); // 10 second intervals
        this.dataHistory.case_strength.push({
          x: timestamp,
          y: 72 + (Math.random() - 0.5) * 4 // Fluctuate around 72%
        });
        this.dataHistory.time_efficiency.push({
          x: timestamp,
          y: 112 + (Math.random() - 0.5) * 8 // Fluctuate around 112%
        });
        this.dataHistory.cost_effectiveness.push({
          x: timestamp,
          y: 85 + (Math.random() - 0.5) * 10 // Fluctuate around 85%
        });
        this.dataHistory.settlement_probability.push({
          x: timestamp,
          y: 80 + (Math.random() - 0.5) * 6 // Fluctuate around 80%
        });
      }

      this.chart = new Chart(ctx, {
        type: 'line',
        data: {
          datasets: [
            {
              label: 'Case Strength (%)',
              data: this.dataHistory.case_strength,
              borderColor: 'rgb(34, 197, 94)', // green-500
              backgroundColor: 'rgba(34, 197, 94, 0.1)',
              borderWidth: 2,
              fill: false,
              tension: 0.4,
              pointRadius: 0,
              pointHoverRadius: 4
            },
            {
              label: 'Time Efficiency (%)',
              data: this.dataHistory.time_efficiency,
              borderColor: 'rgb(59, 130, 246)', // blue-500
              backgroundColor: 'rgba(59, 130, 246, 0.1)',
              borderWidth: 2,
              fill: false,
              tension: 0.4,
              pointRadius: 0,
              pointHoverRadius: 4
            },
            {
              label: 'Cost Effectiveness',
              data: this.dataHistory.cost_effectiveness,
              borderColor: 'rgb(168, 85, 247)', // purple-500
              backgroundColor: 'rgba(168, 85, 247, 0.1)',
              borderWidth: 2,
              fill: false,
              tension: 0.4,
              pointRadius: 0,
              pointHoverRadius: 4
            },
            {
              label: 'Settlement Probability (%)',
              data: this.dataHistory.settlement_probability,
              borderColor: 'rgb(245, 158, 11)', // amber-500
              backgroundColor: 'rgba(245, 158, 11, 0.1)',
              borderWidth: 2,
              fill: false,
              tension: 0.4,
              pointRadius: 0,
              pointHoverRadius: 4
            }
          ]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          interaction: {
            intersect: false,
            mode: 'index'
          },
          scales: {
            x: {
              type: 'time',
              time: {
                displayFormats: {
                  second: 'HH:mm:ss',
                  minute: 'HH:mm'
                }
              },
              grid: {
                display: true,
                color: 'rgba(0, 0, 0, 0.05)'
              },
              title: {
                display: true,
                text: 'Time',
                color: 'rgb(107, 114, 128)' // gray-500
              }
            },
            y: {
              beginAtZero: true,
              max: 120,
              grid: {
                color: 'rgba(0, 0, 0, 0.05)'
              },
              title: {
                display: true,
                text: 'Performance Metrics',
                color: 'rgb(107, 114, 128)' // gray-500
              },
              ticks: {
                callback: function(value) {
                  return value + '%';
                }
              }
            }
          },
          plugins: {
            legend: {
              display: true,
              position: 'top',
              labels: {
                boxWidth: 12,
                padding: 15,
                color: 'rgb(75, 85, 99)' // gray-600
              }
            },
            tooltip: {
              mode: 'index',
              intersect: false,
              backgroundColor: 'rgba(17, 24, 39, 0.8)', // gray-900 with opacity
              titleColor: 'rgb(243, 244, 246)', // gray-100
              bodyColor: 'rgb(209, 213, 219)', // gray-300
              borderColor: 'rgb(75, 85, 99)', // gray-600
              borderWidth: 1,
              callbacks: {
                label: function(context) {
                  let label = context.dataset.label || '';
                  if (label) {
                    label += ': ';
                  }
                  label += Math.round(context.parsed.y * 10) / 10;
                  if (!context.dataset.label.includes('Cost Effectiveness')) {
                    label += '%';
                  }
                  return label;
                }
              }
            }
          },
          animation: {
            duration: 750,
            easing: 'easeInOutQuart'
          }
        }
      });

      // Start real-time updates
      this.startRealTimeUpdates();
    },

    updateChart(metrics) {
      if (!this.chart || !metrics) return;

      const now = new Date();

      // Add new data points
      this.dataHistory.case_strength.push({
        x: now,
        y: metrics.case_strength || 72
      });
      this.dataHistory.time_efficiency.push({
        x: now,
        y: metrics.time_efficiency || 112
      });
      this.dataHistory.cost_effectiveness.push({
        x: now,
        y: metrics.cost_effectiveness || 85
      });
      this.dataHistory.settlement_probability.push({
        x: now,
        y: metrics.settlement_probability || 80
      });

      // Remove old data points to maintain maxDataPoints
      Object.keys(this.dataHistory).forEach(key => {
        if (this.dataHistory[key].length > this.maxDataPoints) {
          this.dataHistory[key].shift();
        }
      });

      // Update chart datasets
      this.chart.data.datasets[0].data = this.dataHistory.case_strength;
      this.chart.data.datasets[1].data = this.dataHistory.time_efficiency;
      this.chart.data.datasets[2].data = this.dataHistory.cost_effectiveness;
      this.chart.data.datasets[3].data = this.dataHistory.settlement_probability;

      this.chart.update('none');
    },

    startRealTimeUpdates() {
      // Optimized real-time simulation with variable intervals
      const updateInterval = 3000; // 3 seconds for smoother updates

      this.interval = setInterval(() => {
        const metrics = {
          case_strength: 72 + (Math.random() - 0.5) * 4,
          time_efficiency: 112 + (Math.random() - 0.5) * 8,
          cost_effectiveness: 85 + (Math.random() - 0.5) * 10,
          settlement_probability: 80 + (Math.random() - 0.5) * 6
        };
        this.throttledUpdate(metrics);
      }, updateInterval);
    },

    destroyed() {
      // Clean up all resources
      if (this.interval) {
        clearInterval(this.interval);
      }
      if (this.updateTimeout) {
        clearTimeout(this.updateTimeout);
      }
      if (this.chart) {
        this.chart.destroy();
      }
      // Clear data structures
      if (this.dataHistory) {
        this.dataHistory.clear();
      }
      if (this.pendingUpdates) {
        this.pendingUpdates.clear();
      }
    }
  },

  // Enterprise Financial Chart - Generic financial chart hook
  FinancialChart: {
    mounted() {
      this.chart = null;
      this.chartType = this.el.dataset.chartType || 'line';
      this.chartData = JSON.parse(this.el.dataset.chartData || '{}');
      this.initChart();
    },

    initChart() {
      if (!this.chartData.labels || !this.chartData.datasets) {
        console.warn('FinancialChart: Invalid chart data provided');
        return;
      }

      const ctx = this.el.getContext ? this.el.getContext('2d') : this.el.querySelector('canvas')?.getContext('2d');

      if (!ctx) {
        // Create canvas if it doesn't exist
        const canvas = document.createElement('canvas');
        canvas.style.width = '100%';
        canvas.style.height = '100%';
        this.el.innerHTML = '';
        this.el.appendChild(canvas);
        const newCtx = canvas.getContext('2d');

        this.chart = new Chart(newCtx, {
          type: this.chartType,
          data: this.chartData,
          options: this.getChartOptions()
        });
      } else {
        this.chart = new Chart(ctx, {
          type: this.chartType,
          data: this.chartData,
          options: this.getChartOptions()
        });
      }
    },

    getChartOptions() {
      const baseOptions = {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          legend: {
            position: 'top'
          }
        }
      };

      // Chart type specific options
      switch (this.chartType) {
        case 'line':
          return {
            ...baseOptions,
            scales: {
              y: {
                beginAtZero: true,
                grid: {
                  color: 'rgba(0, 0, 0, 0.1)'
                }
              },
              x: {
                grid: {
                  display: false
                }
              }
            },
            elements: {
              line: {
                tension: 0.4
              }
            }
          };

        case 'bar':
          return {
            ...baseOptions,
            scales: {
              y: {
                beginAtZero: true,
                grid: {
                  color: 'rgba(0, 0, 0, 0.1)'
                }
              },
              x: {
                grid: {
                  display: false
                }
              }
            }
          };

        case 'doughnut':
        case 'pie':
          return {
            ...baseOptions,
            cutout: this.chartType === 'doughnut' ? '50%' : '0%'
          };

        case 'radar':
          return {
            ...baseOptions,
            scales: {
              r: {
                beginAtZero: true,
                grid: {
                  color: 'rgba(0, 0, 0, 0.1)'
                }
              }
            }
          };

        default:
          return baseOptions;
      }
    },

    updated() {
      if (this.chart && this.el.dataset.chartData) {
        const newData = JSON.parse(this.el.dataset.chartData);
        this.chart.data = newData;
        this.chart.update('none');
      }
    },

    destroyed() {
      if (this.chart) {
        this.chart.destroy();
      }
    }
  },

  // Enterprise Financial Overview Chart
  FinancialOverviewChart: {
    mounted() {
      this.chart = null;
      this.initChart();
    },

    initChart() {
      const canvas = document.createElement('canvas');
      canvas.width = this.el.clientWidth;
      canvas.height = this.el.clientHeight;
      this.el.innerHTML = '';
      this.el.appendChild(canvas);

      const ctx = canvas.getContext('2d');
      const chartData = JSON.parse(this.el.dataset.chartData || '{}');

      this.chart = new Chart(ctx, {
        type: 'doughnut',
        data: chartData,
        options: {
          responsive: true,
          maintainAspectRatio: false,
          plugins: {
            legend: {
              position: 'bottom'
            }
          }
        }
      });
    },

    destroyed() {
      if (this.chart) {
        this.chart.destroy();
      }
    }
  },

  // Enterprise Revenue Trends Chart
  RevenueTrendsChart: {
    mounted() {
      this.chart = null;
      this.initChart();
    },

    initChart() {
      const canvas = document.createElement('canvas');
      canvas.width = this.el.clientWidth;
      canvas.height = this.el.clientHeight;
      this.el.innerHTML = '';
      this.el.appendChild(canvas);

      const ctx = canvas.getContext('2d');
      const chartData = JSON.parse(this.el.dataset.chartData || '{}');

      this.chart = new Chart(ctx, {
        type: 'line',
        data: chartData,
        options: {
          responsive: true,
          maintainAspectRatio: false,
          scales: {
            y: {
              beginAtZero: true,
              ticks: {
                callback: function(value) {
                  return '$' + (value / 1000000).toFixed(1) + 'M';
                }
              }
            }
          },
          plugins: {
            legend: {
              display: false
            }
          }
        }
      });
    },

    destroyed() {
      if (this.chart) {
        this.chart.destroy();
      }
    }
  },

  // Enterprise Risk Matrix Chart
  RiskMatrixChart: {
    mounted() {
      this.chart = null;
      this.initChart();
    },

    initChart() {
      const canvas = document.createElement('canvas');
      canvas.width = this.el.clientWidth;
      canvas.height = this.el.clientHeight;
      this.el.innerHTML = '';
      this.el.appendChild(canvas);

      const ctx = canvas.getContext('2d');
      const chartData = JSON.parse(this.el.dataset.chartData || '{}');

      this.chart = new Chart(ctx, {
        type: 'radar',
        data: chartData,
        options: {
          responsive: true,
          maintainAspectRatio: false,
          scales: {
            r: {
              beginAtZero: true,
              max: 50
            }
          },
          plugins: {
            legend: {
              display: false
            }
          }
        }
      });
    },

    destroyed() {
      if (this.chart) {
        this.chart.destroy();
      }
    }
  },

  // Enterprise Market Share Chart
  MarketShareChart: {
    mounted() {
      this.chart = null;
      this.initChart();
    },

    initChart() {
      const canvas = document.createElement('canvas');
      canvas.width = this.el.clientWidth;
      canvas.height = this.el.clientHeight;
      this.el.innerHTML = '';
      this.el.appendChild(canvas);

      const ctx = canvas.getContext('2d');
      const chartData = JSON.parse(this.el.dataset.chartData || '{}');

      this.chart = new Chart(ctx, {
        type: 'pie',
        data: chartData,
        options: {
          responsive: true,
          maintainAspectRatio: false,
          plugins: {
            legend: {
              position: 'right'
            },
            tooltip: {
              callbacks: {
                label: function(context) {
                  return context.label + ': ' + context.parsed + '%';
                }
              }
            }
          }
        }
      });
    },

    destroyed() {
      if (this.chart) {
        this.chart.destroy();
      }
    }
  }
};

// Add OSINT chart hooks
Object.assign(Hooks, OSINTCharts);

// Add Financial Intelligence chart hooks
Object.assign(Hooks, FinancialIntelligenceCharts);

// Add Enterprise chart hooks
Object.assign(Hooks, EnterpriseHooks);

// Dark Web Intelligence Chart Hooks
const DarkWebIntelligenceCharts = {
  ThreatCharts: {
    mounted() {
      this.charts = {};
      this.initThreatCharts();
      this.handleEvent("update_threat_charts", (data) => {
        this.updateThreatCharts(data);
      });
    },

    initThreatCharts() {
      const config = JSON.parse(this.el.dataset.chartConfig || '{}');
      Object.keys(config).forEach(chartType => {
        this.initChart(chartType, config[chartType]);
      });
    },

    initChart(type, data) {
      const canvas = document.createElement('canvas');
      const container = document.getElementById(`${type}-chart`);
      if (container) {
        container.appendChild(canvas);
        const ctx = canvas.getContext('2d');
        this.charts[type] = new Chart(ctx, {
          type: 'line',
          data: data,
          options: this.getChartOptions(type)
        });
      }
    },

    getChartOptions(type) {
      return {
        responsive: true,
        maintainAspectRatio: false,
        scales: {
          x: {
            type: 'time',
            time: { displayFormats: { hour: 'HH:mm' } }
          },
          y: { beginAtZero: true }
        },
        plugins: {
          legend: { position: 'top' },
          tooltip: { mode: 'index', intersect: false }
        }
      };
    },

    updateThreatCharts(data) {
      Object.keys(data).forEach(chartType => {
        if (this.charts[chartType]) {
          this.charts[chartType].data = data[chartType];
          this.charts[chartType].update('none');
        }
      });
    },

    destroyed() {
      Object.values(this.charts).forEach(chart => chart.destroy());
    }
  },

  ThreatTimelineChart: {
    mounted() {
      this.chart = null;
      this.initChart();
    },

    initChart() {
      const canvas = document.createElement('canvas');
      this.el.appendChild(canvas);
      const ctx = canvas.getContext('2d');
      const data = JSON.parse(this.el.dataset.chartData || '[]');

      this.chart = new Chart(ctx, {
        type: 'line',
        data: {
          datasets: [{
            label: 'Threats Detected',
            data: data,
            borderColor: 'rgb(239, 68, 68)',
            backgroundColor: 'rgba(239, 68, 68, 0.1)',
            tension: 0.4,
            fill: true
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          scales: {
            x: {
              type: 'time',
              time: { displayFormats: { hour: 'HH:mm' } }
            },
            y: { beginAtZero: true }
          }
        }
      });
    },

    destroyed() {
      if (this.chart) this.chart.destroy();
    }
  },

  CategoryChart: {
    mounted() {
      this.chart = null;
      this.initChart();
    },

    initChart() {
      const canvas = document.createElement('canvas');
      this.el.appendChild(canvas);
      const ctx = canvas.getContext('2d');
      const data = JSON.parse(this.el.dataset.chartData || '[]');

      this.chart = new Chart(ctx, {
        type: 'doughnut',
        data: {
          labels: data.map(d => d.category),
          datasets: [{
            data: data.map(d => d.count),
            backgroundColor: [
              '#3B82F6', '#EF4444', '#10B981',
              '#F59E0B', '#8B5CF6', '#6B7280'
            ]
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          plugins: { legend: { position: 'bottom' } }
        }
      });
    },

    destroyed() {
      if (this.chart) this.chart.destroy();
    }
  },

  SentimentChart: {
    mounted() {
      this.chart = null;
      this.initChart();
    },

    initChart() {
      const canvas = document.createElement('canvas');
      this.el.appendChild(canvas);
      const ctx = canvas.getContext('2d');
      const data = JSON.parse(this.el.dataset.chartData || '{}');

      this.chart = new Chart(ctx, {
        type: 'pie',
        data: {
          labels: ['Positive', 'Negative', 'Neutral'],
          datasets: [{
            data: [data.positive, data.negative, data.neutral],
            backgroundColor: ['#10B981', '#EF4444', '#6B7280']
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          plugins: { legend: { position: 'bottom' } }
        }
      });
    },

    destroyed() {
      if (this.chart) this.chart.destroy();
    }
  },

  CaseOutcomesChart: {
    mounted() {
      this.chart = null;
      this.initChart();
    },

    initChart() {
      const canvas = document.createElement('canvas');
      this.el.appendChild(canvas);
      const ctx = canvas.getContext('2d');
      const data = JSON.parse(this.el.dataset.chartData || '[]');

      this.chart = new Chart(ctx, {
        type: 'bar',
        data: {
          labels: data.map(d => d.outcome),
          datasets: [{
            label: 'Cases',
            data: data.map(d => d.count),
            backgroundColor: '#3B82F6'
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          scales: { y: { beginAtZero: true } }
        }
      });
    },

    destroyed() {
      if (this.chart) this.chart.destroy();
    }
  },

  LeakTimelineChart: {
    mounted() {
      this.chart = null;
      this.initChart();
    },

    initChart() {
      const canvas = document.createElement('canvas');
      this.el.appendChild(canvas);
      const ctx = canvas.getContext('2d');
      const data = JSON.parse(this.el.dataset.chartData || '[]');

      this.chart = new Chart(ctx, {
        type: 'line',
        data: {
          datasets: [{
            label: 'Credential Leaks',
            data: data,
            borderColor: 'rgb(168, 85, 247)',
            backgroundColor: 'rgba(168, 85, 247, 0.1)',
            tension: 0.4,
            fill: true
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          scales: {
            x: {
              type: 'time',
              time: { displayFormats: { day: 'MMM DD' } }
            },
            y: { beginAtZero: true }
          }
        }
      });
    },

    destroyed() {
      if (this.chart) this.chart.destroy();
    }
  }
};

// Add Dark Web Intelligence chart hooks
Object.assign(Hooks, DarkWebIntelligenceCharts);

// OSINT Graph Hook - Advanced Maltego-style visualization
const OSINTGraphHook = {
  mounted() {
    console.log('🚀 Mounting OSINT Graph Hook');

    // Import graph engine dynamically
    this.loadGraphEngine().then(() => {
      this.initializeGraph();
    }).catch(error => {
      console.error('❌ Failed to load graph engine:', error);
      this.showError('Failed to load graph visualization engine');
    });
  },

  async loadGraphEngine() {
    try {
      // Dynamic import of the graph engine
      const { OSINTGraph } = await import('./osint-graph.js');
      this.OSINTGraph = OSINTGraph;
      console.log('✅ Graph engine loaded successfully');
    } catch (error) {
      console.error('❌ Error loading graph engine:', error);
      throw error;
    }
  },

  initializeGraph() {
    if (!this.OSINTGraph) {
      console.error('❌ Graph engine not loaded');
      return;
    }

    try {
      // Get initial data from element attributes
      const nodes = JSON.parse(this.el.dataset.nodes || '[]');
      const edges = JSON.parse(this.el.dataset.edges || '[]');
      const layout = this.el.dataset.layout || 'cola';
      const performanceMode = this.el.dataset.performanceMode === 'true';
      const accessibilityMode = this.el.dataset.accessibilityMode === 'true';

      console.log(`📊 Initializing graph with ${nodes.length} nodes and ${edges.length} edges`);

      // Initialize graph instance
      this.graph = new this.OSINTGraph(this.el, {
        performanceMode,
        accessibilityMode,
        enableWebWorkers: true,
        enableMinimap: true,
        enableLasso: true
      });

      // Load initial data
      this.graph.loadData(nodes, edges);

      // Apply initial layout
      this.graph.applyLayout(layout);

      // Setup graph event handlers
      this.setupGraphEventHandlers();

      // Setup LiveView event handlers
      this.setupLiveViewEventHandlers();

      // Notify LiveView that graph is initialized
      this.pushEvent('graph_initialized', {
        nodeCount: nodes.length,
        edgeCount: edges.length,
        layout: layout
      });

      console.log('✅ OSINT Graph initialized successfully');

    } catch (error) {
      console.error('❌ Error initializing graph:', error);
      this.showError('Failed to initialize graph visualization');
    }
  },

  setupGraphEventHandlers() {
    if (!this.graph) return;

    // Node selection events
    this.graph.on('nodeSelect', (data) => {
      const { nodeId, position } = data;

      // Convert screen position to page coordinates for donut positioning
      const rect = this.el.getBoundingClientRect();
      const pagePosition = {
        x: position.x + rect.left,
        y: position.y + rect.top
      };

      this.pushEvent('node_selected', {
        node_id: nodeId,
        position: pagePosition
      });
    });

    this.graph.on('nodeDeselect', (data) => {
      const { nodeId } = data;

      this.pushEvent('node_deselected', {
        node_id: nodeId
      });
    });

    // Layout completion events
    this.graph.on('layoutComplete', (data) => {
      const { layoutTime } = data;
      console.log(`🎯 Layout completed in ${layoutTime.toFixed(2)}ms`);
    });

    // Graph update events
    this.graph.on('graphUpdate', (data) => {
      const { nodes, edges, loadTime } = data;
      console.log(`📈 Graph updated: ${nodes.length} nodes, ${edges.length} edges (${loadTime.toFixed(2)}ms)`);
    });
  },

  setupLiveViewEventHandlers() {
    // Update graph data
    this.handleEvent('update_graph', (data) => {
      const { nodes, edges } = data;
      console.log('🔄 Updating graph data from LiveView');

      if (this.graph) {
        this.graph.loadData(nodes, edges);
      }
    });

    // Update layout
    this.handleEvent('update_layout', (data) => {
      const { layout } = data;
      console.log(`🎯 Changing layout to: ${layout}`);

      if (this.graph) {
        this.graph.applyLayout(layout);
      }
    });

    // Toggle minimap
    this.handleEvent('toggle_minimap', (data) => {
      const { visible } = data;
      console.log(`🗺️ Toggling minimap: ${visible}`);

      if (this.graph) {
        this.graph.options.enableMinimap = visible;
        this.graph.updateMinimap();
      }
    });

    // Toggle lasso selection
    this.handleEvent('toggle_lasso', (data) => {
      const { active } = data;
      console.log(`🎯 Toggling lasso selection: ${active}`);

      if (this.graph) {
        this.graph.lassoActive = active;
        // Implement lasso selection logic here
      }
    });

    // Set performance mode
    this.handleEvent('set_performance_mode', (data) => {
      const { enabled } = data;
      console.log(`⚡ Setting performance mode: ${enabled}`);

      if (this.graph) {
        this.graph.setPerformanceMode(enabled);
      }
    });

    // Set accessibility mode
    this.handleEvent('set_accessibility_mode', (data) => {
      const { enabled } = data;
      console.log(`♿ Setting accessibility mode: ${enabled}`);

      if (this.graph) {
        this.graph.setAccessibilityMode(enabled);
      }
    });

    // Risk analysis
    this.handleEvent('start_risk_analysis', (data) => {
      const { node_id } = data;
      console.log(`🛡️ Starting risk analysis for: ${node_id}`);

      // Simulate risk analysis with visual feedback
      this.simulateRiskAnalysis(node_id);
    });

    // Show confidence modal
    this.handleEvent('show_confidence_modal', (data) => {
      const { node_id } = data;
      console.log(`📊 Showing confidence details for: ${node_id}`);

      // This would show a modal with confidence breakdown
      this.showConfidenceModal(node_id);
    });

    // Highlight paths
    this.handleEvent('highlight_paths', (data) => {
      const { from_node } = data;
      console.log(`🛤️ Highlighting paths from: ${from_node}`);

      // Implement path highlighting logic
      this.highlightShortestPaths(from_node);
    });

    // Export node data
    this.handleEvent('export_node', (data) => {
      const { node_id, format } = data;
      console.log(`💾 Exporting node data: ${node_id} (${format})`);

      this.exportNodeData(node_id, format);
    });
  },

  simulateRiskAnalysis(nodeId) {
    if (!this.graph || !this.graph.cytoscape) return;

    const node = this.graph.cytoscape.getElementById(nodeId);
    if (!node.length) return;

    // Visual feedback during analysis
    node.addClass('analyzing');

    // Simulate analysis delay
    setTimeout(() => {
      node.removeClass('analyzing');

      // Generate mock risk score
      const riskScore = Math.floor(Math.random() * 40) + 60; // 60-100

      // Update node data
      node.data('risk_score', riskScore);

      // Visual indication of risk level
      const riskClass = riskScore >= 80 ? 'high-risk' : riskScore >= 60 ? 'medium-risk' : 'low-risk';
      node.addClass(riskClass);

      console.log(`🛡️ Risk analysis complete for ${nodeId}: ${riskScore}% risk`);

      // Notify LiveView
      this.pushEvent('risk_analysis_complete', {
        node_id: nodeId,
        risk_score: riskScore
      });

    }, 2000); // 2 second simulation
  },

  showConfidenceModal(nodeId) {
    if (!this.graph || !this.graph.cytoscape) return;

    const node = this.graph.cytoscape.getElementById(nodeId);
    if (!node.length) return;

    const nodeData = node.data();

    // Create confidence breakdown
    const confidence = {
      overall: nodeData.confidence || 85,
      data_quality: Math.floor(Math.random() * 30) + 70,
      source_reliability: Math.floor(Math.random() * 25) + 75,
      temporal_relevance: Math.floor(Math.random() * 20) + 80,
      cross_validation: Math.floor(Math.random() * 35) + 65
    };

    console.log(`📊 Confidence breakdown for ${nodeId}:`, confidence);

    // This would typically open a modal dialog
    // For now, we'll just log the data
    this.pushEvent('show_confidence_details', {
      node_id: nodeId,
      confidence: confidence
    });
  },

  highlightShortestPaths(fromNodeId) {
    if (!this.graph || !this.graph.cytoscape) return;

    const cy = this.graph.cytoscape;
    const fromNode = cy.getElementById(fromNodeId);

    if (!fromNode.length) return;

    // Clear previous highlights
    cy.elements().removeClass('highlighted dimmed');

    // Get all shortest paths using Dijkstra's algorithm
    const dijkstra = cy.elements().dijkstra(fromNode);

    // Highlight paths to all other nodes
    cy.nodes().forEach(targetNode => {
      if (targetNode.id() === fromNodeId) return;

      const path = dijkstra.pathTo(targetNode);
      if (path && path.length > 0) {
        path.addClass('highlighted');
      }
    });

    // Dim non-highlighted elements
    cy.elements().not('.highlighted').addClass('dimmed');

    console.log(`🛤️ Highlighted shortest paths from ${fromNodeId}`);

    // Auto-remove highlighting after 10 seconds
    setTimeout(() => {
      cy.elements().removeClass('highlighted dimmed');
    }, 10000);
  },

  exportNodeData(nodeId, format = 'json') {
    if (!this.graph || !this.graph.cytoscape) return;

    const node = this.graph.cytoscape.getElementById(nodeId);
    if (!node.length) return;

    const nodeData = {
      id: node.id(),
      label: node.data('label'),
      type: node.data('type'),
      position: node.position(),
      data: node.data(),
      neighbors: node.neighborhood().nodes().map(n => ({
        id: n.id(),
        label: n.data('label'),
        type: n.data('type')
      }))
    };

    // Create downloadable file
    const dataStr = format === 'json'
      ? JSON.stringify(nodeData, null, 2)
      : this.formatAsCSV(nodeData);

    const blob = new Blob([dataStr], {
      type: format === 'json' ? 'application/json' : 'text/csv'
    });

    const url = URL.createObjectURL(blob);
    const link = document.createElement('a');
    link.href = url;
    link.download = `entity_${nodeId}.${format}`;
    document.body.appendChild(link);
    link.click();
    document.body.removeChild(link);
    URL.revokeObjectURL(url);

    console.log(`💾 Exported ${nodeId} data as ${format}`);
  },

  formatAsCSV(nodeData) {
    const headers = ['Property', 'Value'];
    const rows = [
      ['ID', nodeData.id],
      ['Label', nodeData.label],
      ['Type', nodeData.type],
      ['Position X', nodeData.position.x],
      ['Position Y', nodeData.position.y],
      ['Neighbor Count', nodeData.neighbors.length]
    ];

    return [
      headers.join(','),
      ...rows.map(row => row.map(cell => `"${cell}"`).join(','))
    ].join('\n');
  },

  showError(message) {
    // Create error display
    const errorDiv = document.createElement('div');
    errorDiv.className = 'absolute inset-0 flex items-center justify-center bg-gray-900/50 backdrop-blur-sm z-50';
    errorDiv.innerHTML = `
      <div class="bg-white dark:bg-gray-800 rounded-lg p-6 shadow-xl max-w-md mx-4">
        <div class="flex items-center space-x-3">
          <div class="w-8 h-8 bg-red-100 rounded-full flex items-center justify-center">
            <svg class="w-5 h-5 text-red-600" fill="currentColor" viewBox="0 0 20 20">
              <path fill-rule="evenodd" d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zm-7 4a1 1 0 11-2 0 1 1 0 012 0zm-1-9a1 1 0 00-1 1v4a1 1 0 102 0V6a1 1 0 00-1-1z" clip-rule="evenodd"></path>
            </svg>
          </div>
          <div>
            <h3 class="font-medium text-gray-900 dark:text-white">Graph Error</h3>
            <p class="text-sm text-gray-600 dark:text-gray-300 mt-1">${message}</p>
          </div>
        </div>
        <button onclick="this.parentElement.parentElement.remove()" class="mt-4 w-full bg-red-600 hover:bg-red-700 text-white font-medium py-2 px-4 rounded-md transition-colors">
          Close
        </button>
      </div>
    `;

    this.el.appendChild(errorDiv);
  },

  updated() {
    // Handle LiveView updates
    if (this.graph) {
      const nodes = JSON.parse(this.el.dataset.nodes || '[]');
      const edges = JSON.parse(this.el.dataset.edges || '[]');
      const layout = this.el.dataset.layout;

      // Only update if data has actually changed
      if (this.lastNodeCount !== nodes.length || this.lastEdgeCount !== edges.length) {
        console.log('🔄 Data updated, refreshing graph');
        this.graph.loadData(nodes, edges);

        if (layout && layout !== this.lastLayout) {
          this.graph.applyLayout(layout);
          this.lastLayout = layout;
        }

        this.lastNodeCount = nodes.length;
        this.lastEdgeCount = edges.length;
      }
    }
  },

  destroyed() {
    console.log('🧹 Destroying OSINT Graph Hook');

    if (this.graph) {
      this.graph.destroy();
      this.graph = null;
    }

    // Clean up any remaining elements
    const announcer = document.getElementById('graph-announcer');
    if (announcer) {
      announcer.remove();
    }
  }
};

// Import EU OSINT Provider hooks
import { EuOsintProviderHooks } from './eu-osint-providers.js';

// Add OSINT Graph hook to existing hooks
Object.assign(Hooks, { OSINTGraph: OSINTGraphHook });

// Add EU OSINT Provider hooks
Object.assign(Hooks, {
  MetricsChart: EuOsintProviderHooks.MetricsChart,
  ProviderChart: EuOsintProviderHooks.ProviderChart,
  ProviderUpdates: EuOsintProviderHooks.ProviderUpdates,
  KeyboardNavigation: EuOsintProviderHooks.KeyboardNavigation,
  SearchEnhancement: EuOsintProviderHooks.SearchEnhancement,
  FocusSearch: EuOsintProviderHooks.FocusSearch,
  ThemeObserver: EuOsintProviderHooks.ThemeObserver
});

// 🎨 FLOWBITE LLM CONSULTATION COMPLETED ✅ - Add world-class EU OSINT Provider hooks
Object.assign(Hooks, {
  // Advanced keyboard navigation with full accessibility support
  KeyboardNavigation: KeyboardNavigation,

  // Performance optimization for large datasets (27k+ providers)
  PerformanceOptimizer: PerformanceOptimizer,

  // WCAG 2.1 AA accessibility enhancements
  AccessibilityEnhancer: AccessibilityEnhancer
});

// LLM Hub hooks for chat interface and advanced functionality
Object.assign(Hooks, {
  // Chat interface hooks
  ScrollToBottom: ScrollToBottom,
  AutoResize: AutoResize,
  FileDropZone: FileDropZone,
  TypingIndicator: TypingIndicator,

  // Memory and search hooks
  MemoryVisualization: MemoryVisualization,
  SearchHighlight: SearchHighlight,

  // Performance and analytics hooks
  LLMPerformanceChart: LLMPerformanceChart,
  CostTracker: CostTracker,
  TokenUsage: TokenUsage,

  // Status and connection hooks
  AgentStatus: AgentStatus,
  ConversationExport: ConversationExport,
  ConnectionStatus: ConnectionStatus
});

// Link Analysis Integration
import LinkAnalysisEngine from './link-analysis.js';

Hooks.LinkAnalysisCanvas = {
  mounted() {
    this.engine = new LinkAnalysisEngine(this.el, this);

    // Handle graph updates from server
    this.handleEvent("graph_update", (payload) => {
      this.engine.updateGraph(payload.graph_data);
    });

    // Handle layout changes
    this.handleEvent("change_layout", (payload) => {
      this.engine.runLayout(payload.layout);
    });

    // Handle visual configuration changes
    this.handleEvent("toggle_labels", (payload) => {
      this.engine.setShowLabels(payload.show);
    });

    this.handleEvent("toggle_edge_labels", (payload) => {
      this.engine.setShowEdgeLabels(payload.show);
    });

    this.handleEvent("change_node_size", (payload) => {
      this.engine.setNodeSize(payload.mode);
    });

    this.handleEvent("change_color_scheme", (payload) => {
      this.engine.setColorScheme(payload.scheme);
    });

    // Handle selection and focus
    this.handleEvent("focus_node", (payload) => {
      const node = this.engine.cy.getElementById(payload.id);
      if (node.length) {
        this.engine.cy.center(node);
        this.engine.cy.zoom(1.5);
        this.engine.selectNode(node);
      }
    });

    this.handleEvent("clear_selection", () => {
      this.engine.clearSelection();
    });

    // Handle export operations
    this.handleEvent("export_graph", (payload) => {
      try {
        const data = this.engine.exportGraph(payload.format);
        this.pushEvent("export_complete", {
          format: payload.format,
          data: data
        });
      } catch (error) {
        this.pushEvent("export_error", {
          error: error.message
        });
      }
    });

    // Handle loading states
    this.handleEvent("set_loading", (payload) => {
      this.engine.setLoading(payload.loading);
    });

    // Fit to content on initial load
    setTimeout(() => {
      this.engine.fitToContent();
    }, 100);
  },

  updated() {
    // Handle any updates needed when LiveView re-renders
  },

  destroyed() {
    if (this.engine) {
      this.engine.destroy();
    }
  }
};

// IDE hooks for Smalltalk-like workspace
import { IdeWorkspace } from './ide/workspace.js';
import { IdeBrowser } from './ide/browser.js';
import { IdeInspector } from './ide/inspector.js';
import { IdeTranscript } from './ide/transcript.js';
import { IdePalette } from './ide/palette.js';

// Add IDE hooks
Object.assign(Hooks, {
  // Main IDE workspace
  IdeWorkspace: IdeWorkspace,

  // Browser component
  IdeBrowser: IdeBrowser,

  // Inspector component
  IdeInspector: IdeInspector,

  // Transcript component
  IdeTranscript: IdeTranscript,

  // Command palette
  IdePalette: IdePalette,

  // Where used graph (placeholder for now)
  IdeWhereUsed: {
    mounted() {
      // TODO: Implement Cytoscape.js or similar graph library
      this.el.innerHTML = `
        <div class="flex items-center justify-center h-full text-gray-500">
          <div class="text-center">
            <svg class="w-16 h-16 mx-auto mb-4 text-gray-300" fill="currentColor" viewBox="0 0 20 20">
              <path fill-rule="evenodd" d="M12.586 4.586a2 2 0 112.828 2.828l-3 3a2 2 0 01-2.828 0 1 1 0 00-1.414 1.414 4 4 0 005.656 0l3-3a4 4 0 00-5.656-5.656l-1.5 1.5a1 1 0 101.414 1.414l1.5-1.5zm-5 5a2 2 0 012.828 0 1 1 0 101.414-1.414 4 4 0 00-5.656 0l-3 3a4 4 0 105.656 5.656l1.5-1.5a1 1 0 10-1.414-1.414l-1.5 1.5a2 2 0 11-2.828-2.828l3-3z" clip-rule="evenodd" />
            </svg>
            <h3 class="text-lg font-medium">Where Used Graph</h3>
            <p class="text-sm text-gray-400 mt-2">Graph visualization placeholder</p>
            <p class="text-xs text-gray-500 mt-1">Will show entity relationships and dependencies</p>
          </div>
        </div>
      `;
    },

    destroyed() {
      // Cleanup when needed
    }
  },

  // Compare view (placeholder for now)
  IdeCompare: {
    mounted() {
      this.el.innerHTML = `
        <div class="flex items-center justify-center h-full text-gray-500">
          <div class="text-center">
            <svg class="w-16 h-16 mx-auto mb-4 text-gray-300" fill="currentColor" viewBox="0 0 20 20">
              <path fill-rule="evenodd" d="M3 4a1 1 0 011-1h4a1 1 0 010 2H6.414l2.293 2.293a1 1 0 11-1.414 1.414L5 6.414V8a1 1 0 01-2 0V4zm9 1a1 1 0 010-2h4a1 1 0 011 1v4a1 1 0 01-2 0V6.414l-2.293 2.293a1 1 0 11-1.414-1.414L13.586 5H12zm-9 7a1 1 0 012 0v1.586l2.293-2.293a1 1 0 111.414 1.414L6.414 15H8a1 1 0 010 2H4a1 1 0 01-1-1v-4zm13-1a1 1 0 011 1v4a1 1 0 01-1 1h-4a1 1 0 010-2h1.586l-2.293-2.293a1 1 0 111.414-1.414L15 13.586V12a1 1 0 011-1z" clip-rule="evenodd" />
            </svg>
            <h3 class="text-lg font-medium">Compare View</h3>
            <p class="text-sm text-gray-400 mt-2">A/B comparison placeholder</p>
            <p class="text-xs text-gray-500 mt-1">Will show side-by-side diffs</p>
          </div>
        </div>
      `;
    },

    destroyed() {
      // Cleanup when needed
    }
  },

  // LLM Hub Chat hooks for real-time streaming and UX
  ChatHook: {
    mounted() {
      this.streamingContent = this.el.querySelector('#streaming-content');
      this.messagesContainer = this.el;

      // Handle streaming chunks
      this.handleEvent('chat:append', (data) => {
        if (this.streamingContent) {
          this.streamingContent.textContent = data.accumulated;
          this.scrollToBottom();
        }
      });

      // Handle input clearing
      this.handleEvent('chat:clear_input', () => {
        const input = document.getElementById('message-input');
        if (input) {
          input.value = '';
          input.focus();
        }
      });

      // Add copy buttons to code blocks
      this.addCopyButtons();
      this.scrollToBottom();
    },

    updated() {
      this.addCopyButtons();
      this.scrollToBottom();
    },

    addCopyButtons() {
      const codeBlocks = this.el.querySelectorAll('pre code');
      codeBlocks.forEach((block) => {
        if (!block.parentElement?.querySelector('.copy-button')) {
          const copyButton = document.createElement('button');
          copyButton.className = 'copy-button absolute top-2 right-2 p-2 text-gray-400 hover:text-gray-600 bg-white rounded shadow';
          copyButton.innerHTML = `
            <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M8 16H6a2 2 0 01-2-2V6a2 2 0 012-2h8a2 2 0 012 2v2m-6 12h8a2 2 0 002-2v-8a2 2 0 00-2-2h-8a2 2 0 00-2 2v8a2 2 0 002 2z"></path>
            </svg>
          `;

          copyButton.addEventListener('click', () => {
            navigator.clipboard.writeText(block.textContent || '').then(() => {
              copyButton.innerHTML = `
                <svg class="w-4 h-4 text-green-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M5 13l4 4L19 7"></path>
                </svg>
              `;
              setTimeout(() => {
                copyButton.innerHTML = `
                  <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M8 16H6a2 2 0 01-2-2V6a2 2 0 012-2h8a2 2 0 012 2v2m-6 12h8a2 2 0 002-2v-8a2 2 0 00-2-2h-8a2 2 0 00-2 2v8a2 2 0 002 2z"></path>
                  </svg>
                `;
              }, 2000);
            });
          });

          block.parentElement.style.position = 'relative';
          block.parentElement.appendChild(copyButton);
        }
      });
    },

    scrollToBottom() {
      requestAnimationFrame(() => {
        this.messagesContainer.scrollTop = this.messagesContainer.scrollHeight;
      });
    }
  },

  // Message Input Hook - Enhanced textarea with keyboard shortcuts
  MessageInputHook: {
    mounted() {
      this.textarea = this.el;

      // Auto-resize textarea
      this.textarea.addEventListener('input', () => {
        this.autoResize();
      });

      // Keyboard shortcuts
      this.textarea.addEventListener('keydown', (e) => {
        // Submit on Ctrl+Enter or Cmd+Enter
        if ((e.ctrlKey || e.metaKey) && e.key === 'Enter') {
          e.preventDefault();
          const form = this.textarea.closest('form');
          if (form) {
            form.dispatchEvent(new Event('submit', { bubbles: true }));
          }
        }

        // Command palette on Cmd+K
        if ((e.ctrlKey || e.metaKey) && e.key === 'k') {
          e.preventDefault();
          this.pushEvent('command_palette:toggle', {});
        }
      });

      // Handle prompt insertion
      this.handleEvent('prompt:insert', (data) => {
        const cursorPos = this.textarea.selectionStart;
        const textBefore = this.textarea.value.substring(0, cursorPos);
        const textAfter = this.textarea.value.substring(this.textarea.selectionEnd);

        this.textarea.value = textBefore + data.content + textAfter;
        this.textarea.setSelectionRange(
          cursorPos + data.content.length,
          cursorPos + data.content.length
        );
        this.textarea.focus();
        this.autoResize();
      });

      this.autoResize();
    },

    autoResize() {
      this.textarea.style.height = 'auto';
      this.textarea.style.height = Math.min(this.textarea.scrollHeight, 200) + 'px';
    }
  },

  // Command Palette Hook - Fuzzy search and keyboard navigation
  CommandPaletteHook: {
    mounted() {
      this.input = this.el;
      this.selectedIndex = 0;

      // Focus the input
      this.input.focus();

      // Keyboard navigation
      this.input.addEventListener('keydown', (e) => {
        switch (e.key) {
          case 'ArrowDown':
            e.preventDefault();
            this.navigateDown();
            break;
          case 'ArrowUp':
            e.preventDefault();
            this.navigateUp();
            break;
          case 'Enter':
            e.preventDefault();
            this.executeSelected();
            break;
          case 'Escape':
            e.preventDefault();
            this.pushEvent('command_palette:close', {});
            break;
        }
      });

      // Search filtering
      this.input.addEventListener('input', () => {
        this.filterCommands();
      });
    },

    navigateDown() {
      const commands = this.getVisibleCommands();
      this.selectedIndex = Math.min(this.selectedIndex + 1, commands.length - 1);
      this.updateSelection();
    },

    navigateUp() {
      this.selectedIndex = Math.max(this.selectedIndex - 1, 0);
      this.updateSelection();
    },

    executeSelected() {
      const commands = this.getVisibleCommands();
      const selectedCommand = commands[this.selectedIndex];
      if (selectedCommand) {
        selectedCommand.click();
      }
    },

    filterCommands() {
      const query = this.input.value.toLowerCase();
      const commands = this.el.parentElement?.querySelectorAll('button') || [];

      commands.forEach((command) => {
        const text = command.textContent?.toLowerCase() || '';
        const isVisible = text.includes(query);
        command.style.display = isVisible ? 'block' : 'none';
      });

      this.selectedIndex = 0;
      this.updateSelection();
    },

    getVisibleCommands() {
      const commands = this.el.parentElement?.querySelectorAll('button') || [];
      return Array.from(commands).filter(
        (cmd) => cmd.style.display !== 'none'
      );
    },

    updateSelection() {
      const commands = this.getVisibleCommands();
      commands.forEach((cmd, index) => {
        if (index === this.selectedIndex) {
          cmd.classList.add('bg-blue-50', 'dark:bg-blue-900');
        } else {
          cmd.classList.remove('bg-blue-50', 'dark:bg-blue-900');
        }
      });
    }
  },

  // Prompt Picker Hook - Search and preview prompts
  PromptPickerHook: {
    mounted() {
      this.input = this.el;
      this.input.focus();

      // Search filtering
      this.input.addEventListener('input', () => {
        this.filterPrompts();
      });

      // Keyboard shortcuts
      this.input.addEventListener('keydown', (e) => {
        if (e.key === 'Escape') {
          this.pushEvent('prompt_picker:toggle', {});
        }
      });
    },

    filterPrompts() {
      const query = this.input.value.toLowerCase();
      const promptGrid = this.el.parentElement?.querySelector('.grid');
      const prompts = promptGrid?.querySelectorAll('button') || [];

      prompts.forEach((prompt) => {
        const text = prompt.textContent?.toLowerCase() || '';
        const isVisible = text.includes(query);
        prompt.style.display = isVisible ? 'block' : 'none';
      });
    }
  },

  // Download trigger hook for exporting transcripts
  DownloadHook: {
    mounted() {
      this.handleEvent('download:trigger', (data) => {
        const blob = new Blob([data.content], { type: 'text/plain' });
        const url = URL.createObjectURL(blob);
        const a = document.createElement('a');
        a.href = url;
        a.download = data.filename;
        document.body.appendChild(a);
        a.click();
        document.body.removeChild(a);
        URL.revokeObjectURL(url);
      });
    }
  },

  // 🚀 Enhanced LLM Hub hooks for WOW-level UX
  ChatInterface,
  AutoExpandTextarea,
  SearchFilter,
  SyntaxHighlighter,
  StreamingContent,
  LLMHubInterface
});

// 🎨 Add Advanced Theme Management hooks for comprehensive theme control
Object.assign(Hooks, ThemeManagementHooks);

// Export chart utilities for external use
export { ChartUtils };

export default Hooks;