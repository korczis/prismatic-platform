/**
 * Investigation Intelligence Dashboard Chart.js Hooks
 *
 * Real-time chart implementations for investigation intelligence platform.
 * Supports dark mode and follows Flowbite design system guidelines.
 */

import Chart from 'chart.js/auto';

// Chart.js default configuration for dark theme
const DARK_THEME_DEFAULTS = {
  responsive: true,
  maintainAspectRatio: false,
  interaction: {
    intersect: false,
    mode: 'index'
  },
  plugins: {
    legend: {
      labels: {
        color: '#e5e7eb', // gray-200
        font: {
          family: 'Inter, system-ui, sans-serif'
        }
      }
    },
    tooltip: {
      backgroundColor: 'rgba(17, 24, 39, 0.95)', // gray-900
      titleColor: '#f9fafb', // gray-50
      bodyColor: '#e5e7eb', // gray-200
      borderColor: '#374151', // gray-700
      borderWidth: 1
    }
  },
  scales: {
    x: {
      grid: {
        color: '#374151' // gray-700
      },
      ticks: {
        color: '#9ca3af' // gray-400
      }
    },
    y: {
      grid: {
        color: '#374151' // gray-700
      },
      ticks: {
        color: '#9ca3af' // gray-400
      }
    }
  }
};

/**
 * Investigation Timeline Chart Hook
 * Displays investigation activity over time with evidence collection metrics
 */
export const InvestigationTimelineChart = {
  mounted() {
    console.debug('InvestigationTimelineChart: Mounting');

    try {
      // Get initial data from element attribute
      const activityData = JSON.parse(this.el.dataset.activity || '[]');

      // Initialize chart
      this.chart = new Chart(this.el, {
        type: 'line',
        data: {
          labels: this.generateTimeLabels(activityData),
          datasets: [
            {
              label: 'Active Investigations',
              data: activityData.map(d => d.investigations || 0),
              borderColor: '#3b82f6', // blue-500
              backgroundColor: 'rgba(59, 130, 246, 0.1)',
              borderWidth: 2,
              fill: true,
              tension: 0.4,
              pointRadius: 3,
              pointHoverRadius: 6,
              pointBackgroundColor: '#3b82f6'
            },
            {
              label: 'Evidence Collected',
              data: activityData.map(d => d.evidence || 0),
              borderColor: '#10b981', // emerald-500
              backgroundColor: 'rgba(16, 185, 129, 0.1)',
              borderWidth: 2,
              fill: true,
              tension: 0.4,
              pointRadius: 3,
              pointHoverRadius: 6,
              pointBackgroundColor: '#10b981',
              yAxisID: 'y1'
            },
            {
              label: 'Entities Discovered',
              data: activityData.map(d => d.entities || 0),
              borderColor: '#8b5cf6', // violet-500
              backgroundColor: 'rgba(139, 92, 246, 0.1)',
              borderWidth: 2,
              fill: true,
              tension: 0.4,
              pointRadius: 3,
              pointHoverRadius: 6,
              pointBackgroundColor: '#8b5cf6',
              yAxisID: 'y1'
            }
          ]
        },
        options: {
          ...DARK_THEME_DEFAULTS,
          scales: {
            ...DARK_THEME_DEFAULTS.scales,
            y: {
              ...DARK_THEME_DEFAULTS.scales.y,
              type: 'linear',
              display: true,
              position: 'left',
              title: {
                display: true,
                text: 'Investigations',
                color: '#9ca3af'
              }
            },
            y1: {
              ...DARK_THEME_DEFAULTS.scales.y,
              type: 'linear',
              display: true,
              position: 'right',
              title: {
                display: true,
                text: 'Items Collected',
                color: '#9ca3af'
              },
              grid: {
                drawOnChartArea: false
              }
            }
          },
          plugins: {
            ...DARK_THEME_DEFAULTS.plugins,
            title: {
              display: false
            },
            legend: {
              ...DARK_THEME_DEFAULTS.plugins.legend,
              position: 'bottom'
            }
          }
        }
      });

      console.debug('InvestigationTimelineChart: Chart initialized successfully');
    } catch (error) {
      console.error('InvestigationTimelineChart: Initialization error', error);
    }
  },

  updated() {
    console.debug('InvestigationTimelineChart: Updating');
    this.updateChart();
  },

  destroyed() {
    console.debug('InvestigationTimelineChart: Destroying');
    if (this.chart) {
      this.chart.destroy();
    }
  },

  updateChart() {
    if (!this.chart) return;

    try {
      const activityData = JSON.parse(this.el.dataset.activity || '[]');

      this.chart.data.labels = this.generateTimeLabels(activityData);
      this.chart.data.datasets[0].data = activityData.map(d => d.investigations || 0);
      this.chart.data.datasets[1].data = activityData.map(d => d.evidence || 0);
      this.chart.data.datasets[2].data = activityData.map(d => d.entities || 0);

      this.chart.update('none'); // No animation for real-time updates
    } catch (error) {
      console.error('InvestigationTimelineChart: Update error', error);
    }
  },

  generateTimeLabels(data) {
    if (data.length === 0) {
      // Generate last 24 hours
      const labels = [];
      const now = new Date();
      for (let i = 23; i >= 0; i--) {
        const date = new Date(now - i * 3600000);
        labels.push(date.toLocaleTimeString('en-US', { hour: '2-digit', minute: '2-digit' }));
      }
      return labels;
    }

    return data.map(d => {
      const date = new Date(d.timestamp);
      return date.toLocaleTimeString('en-US', { hour: '2-digit', minute: '2-digit' });
    });
  }
};

/**
 * Evidence Status Chart Hook
 * Displays evidence vault status with verification metrics
 */
export const EvidenceStatusChart = {
  mounted() {
    console.debug('EvidenceStatusChart: Mounting');

    try {
      const statusData = JSON.parse(this.el.dataset.status || '{}');

      this.chart = new Chart(this.el, {
        type: 'doughnut',
        data: {
          labels: ['Verified', 'Pending', 'Failed'],
          datasets: [
            {
              data: [
                statusData.verified || 0,
                statusData.pending || 0,
                statusData.failed || 0
              ],
              backgroundColor: [
                'rgba(16, 185, 129, 0.8)', // green-500
                'rgba(251, 191, 36, 0.8)', // yellow-500
                'rgba(239, 68, 68, 0.8)'   // red-500
              ],
              borderColor: [
                '#10b981',
                '#fbbf24',
                '#ef4444'
              ],
              borderWidth: 2
            }
          ]
        },
        options: {
          ...DARK_THEME_DEFAULTS,
          plugins: {
            ...DARK_THEME_DEFAULTS.plugins,
            legend: {
              ...DARK_THEME_DEFAULTS.plugins.legend,
              position: 'bottom'
            },
            tooltip: {
              ...DARK_THEME_DEFAULTS.plugins.tooltip,
              callbacks: {
                label: function(context) {
                  const label = context.label || '';
                  const value = context.parsed || 0;
                  const total = context.dataset.data.reduce((a, b) => a + b, 0);
                  const percentage = total > 0 ? ((value / total) * 100).toFixed(1) : 0;
                  return `${label}: ${value} (${percentage}%)`;
                }
              }
            }
          }
        }
      });

      console.debug('EvidenceStatusChart: Chart initialized successfully');
    } catch (error) {
      console.error('EvidenceStatusChart: Initialization error', error);
    }
  },

  updated() {
    console.debug('EvidenceStatusChart: Updating');
    this.updateChart();
  },

  destroyed() {
    console.debug('EvidenceStatusChart: Destroying');
    if (this.chart) {
      this.chart.destroy();
    }
  },

  updateChart() {
    if (!this.chart) return;

    try {
      const statusData = JSON.parse(this.el.dataset.status || '{}');

      this.chart.data.datasets[0].data = [
        statusData.verified || 0,
        statusData.pending || 0,
        statusData.failed || 0
      ];

      this.chart.update('none');
    } catch (error) {
      console.error('EvidenceStatusChart: Update error', error);
    }
  }
};

/**
 * Graph Relationships Chart Hook
 * Displays entity relationship metrics and connection strength
 */
export const GraphRelationshipsChart = {
  mounted() {
    console.debug('GraphRelationshipsChart: Mounting');

    try {
      const graphData = JSON.parse(this.el.dataset.graph || '{}');

      this.chart = new Chart(this.el, {
        type: 'bar',
        data: {
          labels: ['Persons', 'Companies', 'Properties', 'Bank Accounts', 'Documents'],
          datasets: [
            {
              label: 'Entities',
              data: [
                graphData.persons || 0,
                graphData.companies || 0,
                graphData.properties || 0,
                graphData.bank_accounts || 0,
                graphData.documents || 0
              ],
              backgroundColor: 'rgba(59, 130, 246, 0.8)', // blue-500
              borderColor: '#3b82f6',
              borderWidth: 1
            },
            {
              label: 'Relationships',
              data: [
                graphData.person_rels || 0,
                graphData.company_rels || 0,
                graphData.property_rels || 0,
                graphData.account_rels || 0,
                graphData.document_rels || 0
              ],
              backgroundColor: 'rgba(139, 92, 246, 0.8)', // violet-500
              borderColor: '#8b5cf6',
              borderWidth: 1
            }
          ]
        },
        options: {
          ...DARK_THEME_DEFAULTS,
          scales: {
            ...DARK_THEME_DEFAULTS.scales,
            y: {
              ...DARK_THEME_DEFAULTS.scales.y,
              beginAtZero: true,
              title: {
                display: true,
                text: 'Count',
                color: '#9ca3af'
              }
            }
          },
          plugins: {
            ...DARK_THEME_DEFAULTS.plugins,
            legend: {
              ...DARK_THEME_DEFAULTS.plugins.legend,
              position: 'top'
            }
          }
        }
      });

      console.debug('GraphRelationshipsChart: Chart initialized successfully');
    } catch (error) {
      console.error('GraphRelationshipsChart: Initialization error', error);
    }
  },

  updated() {
    console.debug('GraphRelationshipsChart: Updating');
    this.updateChart();
  },

  destroyed() {
    console.debug('GraphRelationshipsChart: Destroying');
    if (this.chart) {
      this.chart.destroy();
    }
  },

  updateChart() {
    if (!this.chart) return;

    try {
      const graphData = JSON.parse(this.el.dataset.graph || '{}');

      this.chart.data.datasets[0].data = [
        graphData.persons || 0,
        graphData.companies || 0,
        graphData.properties || 0,
        graphData.bank_accounts || 0,
        graphData.documents || 0
      ];

      this.chart.data.datasets[1].data = [
        graphData.person_rels || 0,
        graphData.company_rels || 0,
        graphData.property_rels || 0,
        graphData.account_rels || 0,
        graphData.document_rels || 0
      ];

      this.chart.update('none');
    } catch (error) {
      console.error('GraphRelationshipsChart: Update error', error);
    }
  }
};
