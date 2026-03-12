/**
 * EU OSINT Providers JavaScript Module
 *
 * Provides Chart.js integration, keyboard shortcuts, and real-time updates
 * for the EU OSINT Providers interface.
 */

import Chart from 'chart.js/auto';

// Chart.js default configuration
Chart.defaults.responsive = true;
Chart.defaults.maintainAspectRatio = false;
Chart.defaults.plugins.legend.display = false;
Chart.defaults.elements.point.radius = 2;
Chart.defaults.elements.point.hoverRadius = 4;
Chart.defaults.elements.line.tension = 0.2;

// Chart color schemes for dark/light mode
const getChartColors = () => {
  const isDark = document.documentElement && document.documentElement.classList.contains('dark');
  return {
    primary: isDark ? 'rgba(59, 130, 246, 0.8)' : 'rgba(59, 130, 246, 1)',
    primaryBg: isDark ? 'rgba(59, 130, 246, 0.1)' : 'rgba(59, 130, 246, 0.2)',
    success: isDark ? 'rgba(16, 185, 129, 0.8)' : 'rgba(16, 185, 129, 1)',
    successBg: isDark ? 'rgba(16, 185, 129, 0.1)' : 'rgba(16, 185, 129, 0.2)',
    warning: isDark ? 'rgba(245, 158, 11, 0.8)' : 'rgba(245, 158, 11, 1)',
    warningBg: isDark ? 'rgba(245, 158, 11, 0.1)' : 'rgba(245, 158, 11, 0.2)',
    danger: isDark ? 'rgba(239, 68, 68, 0.8)' : 'rgba(239, 68, 68, 1)',
    dangerBg: isDark ? 'rgba(239, 68, 68, 0.1)' : 'rgba(239, 68, 68, 0.2)',
    text: isDark ? 'rgba(229, 231, 235, 0.8)' : 'rgba(75, 85, 99, 0.8)',
    grid: isDark ? 'rgba(75, 85, 99, 0.2)' : 'rgba(156, 163, 175, 0.2)',
  };
};

// Common chart options
const getBaseChartOptions = () => {
  const colors = getChartColors();

  return {
    responsive: true,
    maintainAspectRatio: false,
    interaction: {
      intersect: false,
      mode: 'index',
    },
    plugins: {
      legend: {
        display: false,
      },
      tooltip: {
        backgroundColor: colors.text,
        titleColor: '#ffffff',
        bodyColor: '#ffffff',
        borderColor: colors.primary,
        borderWidth: 1,
        cornerRadius: 6,
        displayColors: false,
      },
    },
    scales: {
      x: {
        display: false,
        grid: {
          display: false,
        },
      },
      y: {
        display: false,
        grid: {
          display: false,
        },
      },
    },
    elements: {
      point: {
        radius: 0,
        hoverRadius: 4,
      },
      line: {
        borderWidth: 2,
        tension: 0.3,
      },
    },
    animation: {
      duration: 750,
      easing: 'easeInOutQuart',
    },
  };
};

// Metrics Chart Hook - Main dashboard summary charts
export const MetricsChart = {
  mounted() {
    this.initChart();
  },

  updated() {
    this.updateChart();
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  },

  initChart() {
    const canvas = this.el;
    const metrics = JSON.parse(canvas.dataset.metrics);
    const colors = getChartColors();

    // Create datasets for health status distribution
    const healthData = [
      metrics.healthy_count || 0,
      metrics.degraded_count || 0,
      metrics.unhealthy_count || 0,
    ];

    this.chart = new Chart(canvas, {
      type: 'doughnut',
      data: {
        labels: ['Healthy', 'Degraded', 'Unhealthy'],
        datasets: [
          {
            data: healthData,
            backgroundColor: [colors.success, colors.warning, colors.danger],
            borderWidth: 0,
          },
        ],
      },
      options: {
        ...getBaseChartOptions(),
        cutout: '70%',
        plugins: {
          ...getBaseChartOptions().plugins,
          tooltip: {
            ...getBaseChartOptions().plugins.tooltip,
            callbacks: {
              label: function (context) {
                const total = context.dataset.data.reduce((a, b) => a + b, 0);
                const percentage = ((context.parsed / total) * 100).toFixed(1);
                return `${context.label}: ${context.parsed} (${percentage}%)`;
              },
            },
          },
        },
      },
    });
  },

  updateChart() {
    if (!this.chart) {
      return;
    }

    const metrics = JSON.parse(this.el.dataset.metrics);
    const healthData = [
      metrics.healthy_count || 0,
      metrics.degraded_count || 0,
      metrics.unhealthy_count || 0,
    ];

    this.chart.data.datasets[0].data = healthData;
    this.chart.update('none');
  },
};

// Provider Chart Hook - Individual provider performance charts
export const ProviderChart = {
  mounted() {
    this.initChart();
  },

  updated() {
    this.updateChart();
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  },

  initChart() {
    const canvas = this.el;
    const chartType = canvas.dataset.chartType || 'line';
    const chartData = JSON.parse(canvas.dataset.chartData);
    const colors = getChartColors();

    // Apply color scheme to datasets
    chartData.datasets.forEach((dataset) => {
      if (!dataset) {
        return;
      }
      if (!dataset.borderColor) {
        dataset.borderColor = colors.primary;
      }
      if (!dataset.backgroundColor) {
        dataset.backgroundColor = colors.primaryBg;
      }
    });

    this.chart = new Chart(canvas, {
      type: chartType,
      data: chartData,
      options: {
        ...getBaseChartOptions(),
        plugins: {
          ...getBaseChartOptions().plugins,
          tooltip: {
            ...getBaseChartOptions().plugins.tooltip,
            callbacks: {
              label: function (context) {
                const value = context.parsed.y;
                const label = context.dataset.label;

                // Format values based on chart type
                if (label.includes('Time')) {
                  return `${label}: ${value}ms`;
                } else if (label.includes('Rate')) {
                  return `${label}: ${value}%`;
                } else {
                  return `${label}: ${value}`;
                }
              },
              title: function (tooltipItems) {
                const timestamp = tooltipItems[0].label;
                return new Date(timestamp).toLocaleDateString('en-US', {
                  month: 'short',
                  day: 'numeric',
                  hour: '2-digit',
                  minute: '2-digit',
                });
              },
            },
          },
        },
      },
    });
  },

  updateChart() {
    if (!this.chart) {
      return;
    }

    const chartData = JSON.parse(this.el.dataset.chartData);

    this.chart.data = chartData;
    this.chart.update('active');
  },
};

// Real-time Updates Hook - Handles provider status updates
export const ProviderUpdates = {
  mounted() {
    this.handleEvent('provider_update', (payload) => {
      this.updateProviderStatus(payload);
    });

    this.handleEvent('metrics_update', (payload) => {
      this.updateMetrics(payload);
    });
  },

  updateProviderStatus(payload) {
    const { provider_id, status, event } = payload;

    // Find provider card
    const providerCard = document.querySelector(`[phx-value-id="${provider_id}"]`);
    if (!providerCard) {
      return;
    }

    // Update health indicator
    const healthIndicator = providerCard.querySelector('.health-indicator');
    if (healthIndicator) {
      healthIndicator.className = `health-indicator health-${status}`;
    }

    // Show test status
    if (event === 'test_started') {
      this.showTestRunning(provider_id);
    } else if (event === 'test_completed') {
      this.hideTestRunning(provider_id);
    }
  },

  updateMetrics(payload) {
    // Update dashboard metrics
    const metricsCards = document.querySelectorAll('[data-metric]');
    metricsCards.forEach((card) => {
      if (!card) {
        return;
      }
      const metric = card.dataset.metric;
      if (payload[metric] !== undefined) {
        const valueElement = card.querySelector('.metric-value');
        if (valueElement) {
          valueElement.textContent = this.formatMetricValue(payload[metric], metric);
        }
      }
    });
  },

  showTestRunning(providerId) {
    const providerCard = document.querySelector(`[phx-value-id="${providerId}"]`);
    if (!providerCard) {
      return;
    }

    // Add test running indicator
    const existingIndicator = providerCard.querySelector('.test-running-indicator');
    if (existingIndicator) {
      return;
    }

    const indicator = document.createElement('div');
    indicator.className =
      'test-running-indicator absolute top-2 right-2 flex items-center space-x-2 bg-blue-100 text-blue-800 px-2 py-1 rounded-full text-xs';
    indicator.innerHTML = `
      <div class="animate-spin rounded-full h-3 w-3 border-b-2 border-blue-600"></div>
      <span>Testing</span>
    `;

    providerCard.style.position = 'relative';
    providerCard.appendChild(indicator);
  },

  hideTestRunning(providerId) {
    const providerCard = document.querySelector(`[phx-value-id="${providerId}"]`);
    if (!providerCard) {
      return;
    }

    const indicator = providerCard.querySelector('.test-running-indicator');
    if (indicator) {
      indicator.remove();
    }
  },

  formatMetricValue(value, metric) {
    switch (metric) {
      case 'avg_response_time':
        return `${value}ms`;
      case 'success_rate':
        return `${value}%`;
      case 'total_providers':
        return this.formatNumber(value);
      default:
        return value.toString();
    }
  },

  formatNumber(num) {
    if (num >= 1000000) {
      return (num / 1000000).toFixed(1) + 'M';
    } else if (num >= 1000) {
      return (num / 1000).toFixed(1) + 'K';
    }
    return num.toString();
  },
};

// Keyboard Navigation Hook
export const KeyboardNavigation = {
  mounted() {
    this.selectedIndex = -1;
    this.providers = [];

    // Update providers list when content changes
    this.observer = new MutationObserver(() => {
      this.updateProvidersList();
    });

    this.observer.observe(document.querySelector('.providers-grid') || document.body, {
      childList: true,
      subtree: true,
    });

    this.updateProvidersList();

    // Handle keyboard events
    document.addEventListener('keydown', this.handleKeydown.bind(this));
  },

  destroyed() {
    if (this.observer) {
      this.observer.disconnect();
    }
    document.removeEventListener('keydown', this.handleKeydown.bind(this));
  },

  updateProvidersList() {
    this.providers = Array.from(document.querySelectorAll('[phx-value-id]'));
  },

  handleKeydown(event) {
    // Only handle navigation in provider list view
    if (!window.location.pathname.includes('/osint/eu/providers')) {
      return;
    }
    if (document.activeElement.tagName === 'INPUT') {
      return;
    }

    switch (event.key) {
      case '/':
        event.preventDefault();
        this.focusSearch();
        break;
      case 'j':
        event.preventDefault();
        this.moveSelection(1);
        break;
      case 'k':
        event.preventDefault();
        this.moveSelection(-1);
        break;
      case 'Enter':
        if (this.selectedIndex >= 0) {
          event.preventDefault();
          this.openSelected();
        }
        break;
      case 'Escape':
        this.clearSelection();
        break;
    }
  },

  focusSearch() {
    const searchInput = document.querySelector('#provider-search');
    if (searchInput) {
      searchInput.focus();
    }
  },

  moveSelection(direction) {
    if (this.providers.length === 0) {
      return;
    }

    // Clear previous selection
    this.clearSelection();

    // Update index
    this.selectedIndex += direction;

    if (this.selectedIndex < 0) {
      this.selectedIndex = this.providers.length - 1;
    } else if (this.selectedIndex >= this.providers.length) {
      this.selectedIndex = 0;
    }

    // Apply selection
    const selectedProvider = this.providers[this.selectedIndex];
    if (selectedProvider) {
      selectedProvider.classList.add('ring-2', 'ring-blue-500', 'border-blue-500');
      selectedProvider.scrollIntoView({
        behavior: 'smooth',
        block: 'nearest',
      });
    }
  },

  clearSelection() {
    this.providers.forEach((provider) => {
      provider.classList.remove('ring-2', 'ring-blue-500', 'border-blue-500');
    });
    this.selectedIndex = -1;
  },

  openSelected() {
    if (this.selectedIndex >= 0 && this.providers[this.selectedIndex]) {
      this.providers[this.selectedIndex].click();
    }
  },
};

// Search Enhancement Hook
export const SearchEnhancement = {
  mounted() {
    this.searchInput = this.el;
    this.searchHistory = JSON.parse(localStorage.getItem('osint_search_history') || '[]');

    // Add search suggestions
    this.createSuggestionsList();

    // Handle focus events
    this.searchInput.addEventListener('focus', this.showSuggestions.bind(this));
    this.searchInput.addEventListener('blur', this.hideSuggestions.bind(this));
    this.searchInput.addEventListener('input', this.handleInput.bind(this));

    // Handle keyboard navigation in suggestions
    this.searchInput.addEventListener('keydown', this.handleKeydown.bind(this));
  },

  createSuggestionsList() {
    this.suggestions = document.createElement('div');
    this.suggestions.className =
      'absolute z-10 w-full bg-white dark:bg-gray-800 border border-gray-200 dark:border-gray-600 rounded-md shadow-lg mt-1 hidden';
    this.suggestions.innerHTML =
      '<div class="p-2 text-sm text-gray-500 dark:text-gray-400">Start typing to search...</div>';

    // Insert after search input
    this.searchInput.parentNode.style.position = 'relative';
    this.searchInput.parentNode.appendChild(this.suggestions);
  },

  showSuggestions() {
    if (this.searchHistory.length > 0) {
      this.updateSuggestions();
      this.suggestions.classList.remove('hidden');
    }
  },

  hideSuggestions() {
    // Delay hiding to allow click events
    setTimeout(() => {
      this.suggestions.classList.add('hidden');
    }, 150);
  },

  handleInput(event) {
    const value = event.target.value.trim();

    if (value.length >= 2) {
      this.updateSuggestions(value);
      this.suggestions.classList.remove('hidden');
    } else {
      this.suggestions.classList.add('hidden');
    }

    // Save to history when search is performed
    if (value.length > 0 && !this.searchHistory.includes(value)) {
      this.searchHistory.unshift(value);
      this.searchHistory = this.searchHistory.slice(0, 10); // Keep last 10
      localStorage.setItem('osint_search_history', JSON.stringify(this.searchHistory));
    }
  },

  updateSuggestions(currentValue = '') {
    const filteredHistory = this.searchHistory.filter((term) =>
      term.toLowerCase().includes(currentValue.toLowerCase())
    );

    if (filteredHistory.length === 0) {
      this.suggestions.innerHTML =
        '<div class="p-2 text-sm text-gray-500 dark:text-gray-400">No recent searches</div>';
      return;
    }

    const suggestionsHTML = filteredHistory
      .map(
        (term) =>
          `<div class="suggestion-item p-2 text-sm cursor-pointer hover:bg-gray-100 dark:hover:bg-gray-700 text-gray-900 dark:text-white" data-value="${term}">
        <svg class="inline w-4 h-4 mr-2 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 8v4l3 3m6-3a9 9 0 11-18 0 9 9 0 0118 0z"></path>
        </svg>
        ${term}
      </div>`
      )
      .join('');

    this.suggestions.innerHTML = suggestionsHTML;

    // Add click handlers
    this.suggestions.querySelectorAll('.suggestion-item').forEach((item) => {
      item.addEventListener('click', () => {
        this.searchInput.value = item.dataset.value;
        this.searchInput.dispatchEvent(new Event('input', { bubbles: true }));
        this.hideSuggestions();
      });
    });
  },

  handleKeydown(event) {
    // Handle arrow keys for suggestion navigation
    if (event.key === 'ArrowDown' || event.key === 'ArrowUp') {
      event.preventDefault();
      // Implementation for suggestion navigation
    }
  },
};

// Focus Search Hook - Triggered by "/" keyboard shortcut
export const FocusSearch = {
  mounted() {
    this.handleEvent('focus_search', () => {
      const searchInput = document.querySelector('#provider-search');
      if (searchInput) {
        searchInput.focus();
      }
    });
  },
};

// Theme Observer Hook - Updates charts when theme changes
export const ThemeObserver = {
  mounted() {
    this.observer = new MutationObserver((mutations) => {
      mutations.forEach((mutation) => {
        if (mutation.attributeName === 'class') {
          // Theme changed, update all charts
          const charts = Chart.getChart ? Chart.instances : [];
          Object.values(charts).forEach((chart) => {
            if (chart && chart.update) {
              chart.update('none');
            }
          });
        }
      });
    });

    this.observer.observe(document.documentElement, {
      attributes: true,
      attributeFilter: ['class'],
    });
  },

  destroyed() {
    if (this.observer) {
      this.observer.disconnect();
    }
  },
};

// Export all hooks for use in hooks.js
export const EuOsintProviderHooks = {
  MetricsChart,
  ProviderChart,
  ProviderUpdates,
  KeyboardNavigation,
  SearchEnhancement,
  FocusSearch,
  ThemeObserver,
};
