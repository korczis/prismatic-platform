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
    // Create canvas-based network visualization using safe DOM methods
    const container = document.createElement('div');
    container.className = 'relative h-full bg-gray-100 dark:bg-gray-700 rounded-lg';

    const canvas = document.createElement('canvas');
    canvas.id = `network-canvas-${this.el.id}`;
    canvas.className = 'w-full h-full rounded-lg';

    const info = document.createElement('div');
    info.className = 'absolute top-2 right-2';

    const infoText = document.createElement('div');
    infoText.className = 'text-xs text-gray-600 dark:text-gray-400 bg-white dark:bg-gray-800 px-2 py-1 rounded shadow';
    infoText.textContent = 'Network Graph';

    info.appendChild(infoText);
    container.appendChild(canvas);
    container.appendChild(info);

    this.el.appendChild(container);

    this.canvas = canvas;
    this.ctx = this.canvas.getContext('2d');
    this.setupCanvas();
    this.renderSampleNetwork();
  },

  setupCanvas() {
    const rect = this.canvas.getBoundingClientRect();
    this.canvas.width = rect.width * window.devicePixelRatio;
    this.canvas.height = rect.height * window.devicePixelRatio;
    this.ctx.scale(window.devicePixelRatio, window.devicePixelRatio);
    this.canvas.style.width = rect.width + 'px';
    this.canvas.style.height = rect.height + 'px';
  },

  renderSampleNetwork() {
    const width = this.canvas.clientWidth;
    const height = this.canvas.clientHeight;

    // Sample network data
    const nodes = [
      { id: 'central', x: width / 2, y: height / 2, label: 'User', type: 'user' },
      { id: 'contact1', x: width / 2 - 80, y: height / 2 - 60, label: 'Contact 1', type: 'contact' },
      { id: 'contact2', x: width / 2 + 80, y: height / 2 - 60, label: 'Contact 2', type: 'contact' },
      { id: 'contact3', x: width / 2, y: height / 2 + 80, label: 'Contact 3', type: 'contact' },
    ];

    const edges = [
      { from: 'central', to: 'contact1', strength: 0.8 },
      { from: 'central', to: 'contact2', strength: 0.6 },
      { from: 'central', to: 'contact3', strength: 0.7 },
      { from: 'contact1', to: 'contact2', strength: 0.3 },
    ];

    this.renderNetwork(nodes, edges);
  },

  renderNetwork(nodes, edges) {
    this.ctx.clearRect(0, 0, this.canvas.clientWidth, this.canvas.clientHeight);

    // Draw edges
    this.ctx.strokeStyle = '#e5e7eb';
    this.ctx.lineWidth = 2;
    edges.forEach(edge => {
      const fromNode = nodes.find(n => n.id === edge.from);
      const toNode = nodes.find(n => n.id === edge.to);
      if (fromNode && toNode) {
        this.ctx.globalAlpha = edge.strength;
        this.ctx.beginPath();
        this.ctx.moveTo(fromNode.x, fromNode.y);
        this.ctx.lineTo(toNode.x, toNode.y);
        this.ctx.stroke();
      }
    });

    // Draw nodes
    this.ctx.globalAlpha = 1;
    nodes.forEach(node => {
      // Node circle
      this.ctx.fillStyle = node.type === 'user' ? '#3b82f6' : '#10b981';
      this.ctx.beginPath();
      this.ctx.arc(node.x, node.y, 12, 0, 2 * Math.PI);
      this.ctx.fill();

      // Node border
      this.ctx.strokeStyle = '#ffffff';
      this.ctx.lineWidth = 2;
      this.ctx.stroke();

      // Node label
      this.ctx.fillStyle = '#374151';
      this.ctx.font = '11px Inter, sans-serif';
      this.ctx.textAlign = 'center';
      this.ctx.fillText(node.label, node.x, node.y + 25);
    });
  },

  setupEventHandlers() {
    this.handleEvent('update_network_graph', ({ data }) => {
      if (data.nodes && data.edges) {
        this.renderNetwork(data.nodes, data.edges);
      }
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
