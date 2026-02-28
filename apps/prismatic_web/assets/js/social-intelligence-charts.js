/**
 * Social Intelligence Chart.js Hooks
 *
 * Provides real-time chart visualization for social intelligence dashboards
 * with Chart.js integration and LiveView updates.
 *
 * Features:
 * - Activity timeline charts with real-time updates
 * - Engagement metrics visualization
 * - Network graph rendering
 * - Post metrics analysis
 * - Responsive design with dark mode support
 */

import Chart from 'chart.js/auto';

/**
 * Activity Timeline Chart Hook
 * Displays social media activity over time with line chart
 */
export const ActivityTimelineChart = {
  mounted() {
    this.initializeChart();
    this.setupEventHandlers();
  },

  updated() {
    this.updateChartData();
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  },

  initializeChart() {
    const ctx = this.el;
    const initialData = JSON.parse(this.el.dataset.initial || '{}');
    const isDark = document.documentElement.classList.contains('dark');

    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: initialData.labels || [],
        datasets: [
          {
            label: 'Activity Count',
            data: initialData.data || [],
            borderColor: 'rgb(99, 102, 241)',
            backgroundColor: 'rgba(99, 102, 241, 0.1)',
            tension: 0.4,
            fill: true,
            pointRadius: 4,
            pointHoverRadius: 6,
            pointBackgroundColor: 'rgb(99, 102, 241)',
            pointBorderColor: '#fff',
            pointBorderWidth: 2,
          },
        ],
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        interaction: {
          mode: 'index',
          intersect: false,
        },
        plugins: {
          legend: {
            display: true,
            position: 'top',
            labels: {
              color: isDark ? '#E5E7EB' : '#374151',
              font: {
                size: 12,
                weight: '500',
              },
              padding: 15,
              usePointStyle: true,
            },
          },
          tooltip: {
            enabled: true,
            backgroundColor: isDark ? '#1F2937' : '#FFFFFF',
            titleColor: isDark ? '#F3F4F6' : '#111827',
            bodyColor: isDark ? '#D1D5DB' : '#374151',
            borderColor: isDark ? '#374151' : '#E5E7EB',
            borderWidth: 1,
            padding: 12,
            displayColors: true,
            callbacks: {
              label: function (context) {
                return `${context.dataset.label}: ${context.parsed.y} activities`;
              },
            },
          },
        },
        scales: {
          x: {
            grid: {
              color: isDark ? '#374151' : '#F3F4F6',
              drawBorder: false,
            },
            ticks: {
              color: isDark ? '#9CA3AF' : '#6B7280',
              font: {
                size: 11,
              },
              maxRotation: 0,
              autoSkip: true,
              maxTicksLimit: 12,
            },
          },
          y: {
            beginAtZero: true,
            grid: {
              color: isDark ? '#374151' : '#F3F4F6',
              drawBorder: false,
            },
            ticks: {
              color: isDark ? '#9CA3AF' : '#6B7280',
              font: {
                size: 11,
              },
              callback: function (value) {
                return Math.floor(value);
              },
            },
          },
        },
      },
    });
  },

  setupEventHandlers() {
    this.handleEvent('update_activity_timeline', ({ data }) => {
      if (this.chart && data) {
        this.chart.data.labels = data.labels;
        this.chart.data.datasets[0].data = data.data;
        this.chart.update('none'); // Smooth update without animation
      }
    });
  },

  updateChartData() {
    // Called when component updates
    if (this.chart) {
      this.chart.update();
    }
  },
};

/**
 * Engagement Metrics Chart Hook
 * Displays engagement metrics (likes, comments, shares, etc.) with bar chart
 */
export const EngagementMetricsChart = {
  mounted() {
    this.initializeChart();
    this.setupEventHandlers();
  },

  updated() {
    this.updateChartData();
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  },

  initializeChart() {
    const ctx = this.el;
    const initialData = JSON.parse(this.el.dataset.initial || '{}');
    const isDark = document.documentElement.classList.contains('dark');

    this.chart = new Chart(ctx, {
      type: 'bar',
      data: {
        labels: initialData.labels || [],
        datasets: initialData.datasets || [],
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        interaction: {
          mode: 'index',
          intersect: false,
        },
        plugins: {
          legend: {
            display: true,
            position: 'top',
            labels: {
              color: isDark ? '#E5E7EB' : '#374151',
              font: {
                size: 12,
                weight: '500',
              },
              padding: 15,
              usePointStyle: true,
            },
          },
          tooltip: {
            enabled: true,
            backgroundColor: isDark ? '#1F2937' : '#FFFFFF',
            titleColor: isDark ? '#F3F4F6' : '#111827',
            bodyColor: isDark ? '#D1D5DB' : '#374151',
            borderColor: isDark ? '#374151' : '#E5E7EB',
            borderWidth: 1,
            padding: 12,
          },
        },
        scales: {
          x: {
            grid: {
              display: false,
            },
            ticks: {
              color: isDark ? '#9CA3AF' : '#6B7280',
              font: {
                size: 11,
              },
            },
          },
          y: {
            beginAtZero: true,
            grid: {
              color: isDark ? '#374151' : '#F3F4F6',
              drawBorder: false,
            },
            ticks: {
              color: isDark ? '#9CA3AF' : '#6B7280',
              font: {
                size: 11,
              },
            },
          },
        },
      },
    });
  },

  setupEventHandlers() {
    this.handleEvent('update_engagement_metrics', ({ data }) => {
      if (this.chart && data) {
        this.chart.data.labels = data.labels;
        this.chart.data.datasets = data.datasets;
        this.chart.update('none');
      }
    });
  },

  updateChartData() {
    if (this.chart) {
      this.chart.update();
    }
  },
};

/**
 * Network Graph Chart Hook
 * Displays social network connections (placeholder for future vis.js integration)
 */
export const NetworkGraphChart = {
  mounted() {
    this.initializePlaceholder();
    this.setupEventHandlers();
  },

  updated() {
    // Update network visualization
  },

  destroyed() {
    // Cleanup network visualization
  },

  initializePlaceholder() {
    // For now, display placeholder
    // TODO: Integrate vis.js or d3.js for network visualization
    this.el.innerHTML = `
      <div class="flex items-center justify-center h-full bg-gray-100 dark:bg-gray-700 rounded-lg">
        <div class="text-center">
          <svg class="mx-auto h-12 w-12 text-gray-400" fill="none" viewBox="0 0 24 24" stroke="currentColor">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M8.684 13.342C8.886 12.938 9 12.482 9 12c0-.482-.114-.938-.316-1.342m0 2.684a3 3 0 110-2.684m0 2.684l6.632 3.316m-6.632-6l6.632-3.316m0 0a3 3 0 105.367-2.684 3 3 0 00-5.367 2.684zm0 9.316a3 3 0 105.368 2.684 3 3 0 00-5.368-2.684z"/>
          </svg>
          <p class="mt-2 text-sm text-gray-600 dark:text-gray-400">
            Network graph visualization
          </p>
          <p class="mt-1 text-xs text-gray-500 dark:text-gray-500">
            Coming soon with vis.js integration
          </p>
        </div>
      </div>
    `;
  },

  setupEventHandlers() {
    this.handleEvent('update_network_graph', ({ data }) => {
      // TODO: Update network graph with new data
      console.debug('Network graph data:', data);
    });
  },
};

/**
 * Engagement Timeline Chart Hook (for Facebook Intelligence)
 * Similar to ActivityTimelineChart but specific for Facebook engagement
 */
export const EngagementTimelineChart = {
  mounted() {
    this.initializeChart();
    this.setupEventHandlers();
  },

  updated() {
    this.updateChartData();
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  },

  initializeChart() {
    const ctx = this.el;
    const initialData = JSON.parse(this.el.dataset.initial || '{}');
    const isDark = document.documentElement.classList.contains('dark');

    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: initialData.labels || [],
        datasets: [
          {
            label: 'Engagement',
            data: initialData.data || [],
            borderColor: 'rgb(59, 130, 246)',
            backgroundColor: 'rgba(59, 130, 246, 0.1)',
            tension: 0.4,
            fill: true,
            pointRadius: 3,
            pointHoverRadius: 5,
          },
        ],
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          legend: {
            display: true,
            labels: {
              color: isDark ? '#E5E7EB' : '#374151',
            },
          },
          tooltip: {
            backgroundColor: isDark ? '#1F2937' : '#FFFFFF',
            titleColor: isDark ? '#F3F4F6' : '#111827',
            bodyColor: isDark ? '#D1D5DB' : '#374151',
            borderColor: isDark ? '#374151' : '#E5E7EB',
            borderWidth: 1,
          },
        },
        scales: {
          x: {
            grid: {
              color: isDark ? '#374151' : '#F3F4F6',
            },
            ticks: {
              color: isDark ? '#9CA3AF' : '#6B7280',
            },
          },
          y: {
            beginAtZero: true,
            grid: {
              color: isDark ? '#374151' : '#F3F4F6',
            },
            ticks: {
              color: isDark ? '#9CA3AF' : '#6B7280',
            },
          },
        },
      },
    });
  },

  setupEventHandlers() {
    this.handleEvent('update_engagement_timeline', ({ data }) => {
      if (this.chart && data) {
        this.chart.data.labels = data.labels;
        this.chart.data.datasets[0].data = data.data;
        this.chart.update('none');
      }
    });
  },

  updateChartData() {
    if (this.chart) {
      this.chart.update();
    }
  },
};

/**
 * Post Metrics Chart Hook
 * Displays post-level metrics with bar chart
 */
export const PostMetricsChart = {
  mounted() {
    this.initializeChart();
    this.setupEventHandlers();
  },

  updated() {
    this.updateChartData();
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  },

  initializeChart() {
    const ctx = this.el;
    const initialData = JSON.parse(this.el.dataset.initial || '{}');
    const isDark = document.documentElement.classList.contains('dark');

    this.chart = new Chart(ctx, {
      type: 'bar',
      data: {
        labels: initialData.labels || [],
        datasets: initialData.datasets || [],
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          legend: {
            display: true,
            labels: {
              color: isDark ? '#E5E7EB' : '#374151',
            },
          },
        },
        scales: {
          x: {
            grid: {
              display: false,
            },
            ticks: {
              color: isDark ? '#9CA3AF' : '#6B7280',
            },
          },
          y: {
            beginAtZero: true,
            grid: {
              color: isDark ? '#374151' : '#F3F4F6',
            },
            ticks: {
              color: isDark ? '#9CA3AF' : '#6B7280',
            },
          },
        },
      },
    });
  },

  setupEventHandlers() {
    this.handleEvent('update_post_metrics', ({ data }) => {
      if (this.chart && data) {
        this.chart.data.labels = data.labels;
        this.chart.data.datasets = data.datasets;
        this.chart.update('none');
      }
    });
  },

  updateChartData() {
    if (this.chart) {
      this.chart.update();
    }
  },
};

/**
 * Facebook Network Graph Hook
 * Placeholder for Facebook-specific network visualization
 */
export const FacebookNetworkGraph = {
  mounted() {
    this.initializePlaceholder();
  },

  initializePlaceholder() {
    this.el.innerHTML = `
      <div class="flex items-center justify-center h-full bg-gray-100 dark:bg-gray-700 rounded-lg">
        <div class="text-center">
          <svg class="mx-auto h-12 w-12 text-blue-500" fill="none" viewBox="0 0 24 24" stroke="currentColor">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 4.354a4 4 0 110 5.292M15 21H3v-1a6 6 0 0112 0v1zm0 0h6v-1a6 6 0 00-9-5.197M13 7a4 4 0 11-8 0 4 4 0 018 0z"/>
          </svg>
          <p class="mt-2 text-sm text-gray-600 dark:text-gray-400">
            Facebook network visualization
          </p>
          <p class="mt-1 text-xs text-gray-500 dark:text-gray-500">
            Interactive graph coming soon
          </p>
        </div>
      </div>
    `;
  },
};

// Export all hooks as a single object
export const SocialIntelligenceCharts = {
  ActivityTimelineChart,
  EngagementMetricsChart,
  NetworkGraphChart,
  EngagementTimelineChart,
  PostMetricsChart,
  FacebookNetworkGraph,
};

export default SocialIntelligenceCharts;
