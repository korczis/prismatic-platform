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
import OSINTGraph from './osint-graph.js';
import { EntityTypes } from './osint-graph.js';
import { VoiceIO } from './voice_io_hook.js';
import KernelHooks from './kernel-hooks.js';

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

  // Relationship Graph Visualization Hook
  RelationshipGraph: {
    mounted() {
      this.initializeGraph();
      this.handleEvent('update_graph', (data) => {
        this.updateGraph(data);
      });
      this.handleEvent('toggle_temporal_view', ({ enabled }) => {
        this.toggleTemporalView(enabled);
      });
    },

    initializeGraph() {
      const graphData = JSON.parse(this.el.dataset.graph);
      const canvas = this.el;

      // Simple D3-like force-directed graph using Canvas API
      const ctx = canvas.getContext('2d');
      const width = canvas.clientWidth;
      const height = canvas.clientHeight;

      canvas.width = width;
      canvas.height = height;

      // Physics simulation
      const nodes = graphData.nodes.map((node, i) => ({
        ...node,
        x: width / 2 + (Math.random() - 0.5) * 200,
        y: height / 2 + (Math.random() - 0.5) * 200,
        vx: 0,
        vy: 0,
        radius: node.is_central ? 30 : 20
      }));

      const edges = graphData.edges;

      // Animation loop
      const animate = () => {
        ctx.clearRect(0, 0, width, height);

        // Apply forces
        nodes.forEach(node => {
          // Center force
          node.vx += (width / 2 - node.x) * 0.001;
          node.vy += (height / 2 - node.y) * 0.001;

          // Apply velocity
          node.x += node.vx;
          node.y += node.vy;

          // Damping
          node.vx *= 0.95;
          node.vy *= 0.95;
        });

        // Repulsion between nodes
        for (let i = 0; i < nodes.length; i++) {
          for (let j = i + 1; j < nodes.length; j++) {
            const dx = nodes[j].x - nodes[i].x;
            const dy = nodes[j].y - nodes[i].y;
            const dist = Math.sqrt(dx * dx + dy * dy) || 1;
            const force = 100 / (dist * dist);
            nodes[i].vx -= (dx / dist) * force;
            nodes[i].vy -= (dy / dist) * force;
            nodes[j].vx += (dx / dist) * force;
            nodes[j].vy += (dy / dist) * force;
          }
        }

        // Draw edges
        edges.forEach(edge => {
          const source = nodes.find(n => n.id === edge.source);
          const target = nodes.find(n => n.id === edge.target);
          if (source && target) {
            ctx.beginPath();
            ctx.moveTo(source.x, source.y);
            ctx.lineTo(target.x, target.y);
            ctx.strokeStyle = this.getEdgeColor(edge.type);
            ctx.lineWidth = edge.strength * 3;
            ctx.stroke();

            // Draw edge label
            const midX = (source.x + target.x) / 2;
            const midY = (source.y + target.y) / 2;
            ctx.fillStyle = '#666';
            ctx.font = '10px sans-serif';
            ctx.fillText(edge.label, midX, midY);
          }
        });

        // Draw nodes
        nodes.forEach(node => {
          ctx.beginPath();
          ctx.arc(node.x, node.y, node.radius, 0, 2 * Math.PI);
          ctx.fillStyle = this.getNodeColor(node.type, node.is_central);
          ctx.fill();
          ctx.strokeStyle = '#fff';
          ctx.lineWidth = 2;
          ctx.stroke();

          // Draw label
          ctx.fillStyle = '#000';
          ctx.font = node.is_central ? 'bold 12px sans-serif' : '11px sans-serif';
          ctx.textAlign = 'center';
          ctx.fillText(node.label, node.x, node.y + node.radius + 15);
        });

        requestAnimationFrame(animate);
      };

      animate();

      // Handle clicks
      canvas.addEventListener('click', (e) => {
        const rect = canvas.getBoundingClientRect();
        const x = e.clientX - rect.left;
        const y = e.clientY - rect.top;

        nodes.forEach(node => {
          const dist = Math.sqrt((x - node.x) ** 2 + (y - node.y) ** 2);
          if (dist < node.radius) {
            this.pushEvent('select_node', { id: node.id });
          }
        });
      });

      this.nodes = nodes;
      this.edges = edges;
      this.ctx = ctx;
      this.canvas = canvas;
    },

    updateGraph(data) {
      // Re-initialize with new data
      this.el.dataset.graph = JSON.stringify(data);
      this.initializeGraph();
    },

    toggleTemporalView(enabled) {
      // Add temporal visualization overlay
      if (enabled) {
        // Show timeline slider or temporal controls
        console.log('Temporal view enabled');
      }
    },

    getNodeColor(type, isCentral) {
      if (isCentral) return '#3B82F6'; // Blue for central node
      switch (type) {
        case 'person': return '#10B981'; // Green
        case 'company': return '#6366F1'; // Indigo
        case 'organization': return '#8B5CF6'; // Purple
        default: return '#6B7280'; // Gray
      }
    },

    getEdgeColor(type) {
      switch (type) {
        case 'family': return '#A78BFA'; // Purple
        case 'business': return '#60A5FA'; // Blue
        case 'political': return '#F87171'; // Red
        case 'social': return '#34D399'; // Green
        default: return '#9CA3AF'; // Gray
      }
    }
  },

  // OSINT Graph Visualization Hook (Cytoscape.js)
  OSINTGraph: {
    mounted() {
      console.log('🚀 Mounting OSINTGraph hook');

      // Parse data from LiveView
      const nodes = JSON.parse(this.el.dataset.nodes || '[]');
      const edges = JSON.parse(this.el.dataset.edges || '[]');
      const layout = this.el.dataset.layout || 'cola';
      const performanceMode = this.el.dataset.performanceMode === 'true';
      const accessibilityMode = this.el.dataset.accessibilityMode === 'true';

      console.log(`📊 Graph data: ${nodes.length} nodes, ${edges.length} edges, layout: ${layout}`);

      // Initialize OSINT Graph
      this.graph = new OSINTGraph(this.el, {
        performanceMode: performanceMode,
        accessibilityMode: accessibilityMode
      });

      // Load initial data
      this.graph.loadData(nodes, edges);

      // Apply layout
      this.graph.applyLayout(layout);

      // Event bridges to LiveView
      this.graph.on('nodeSelect', ({ nodeId, position }) => {
        console.log(`📍 Node selected: ${nodeId}`, position);
        this.pushEvent('node_selected', {
          node_id: nodeId,
          position: { x: position.x, y: position.y }
        });
      });

      this.graph.on('nodeDeselect', ({ nodeId }) => {
        console.log(`📍 Node deselected: ${nodeId}`);
        this.pushEvent('node_deselected', { node_id: nodeId });
      });

      this.graph.on('graphUpdate', ({ loadTime }) => {
        console.log(`⚡ Graph updated in ${loadTime.toFixed(2)}ms`);
        this.pushEvent('graph_updated', { load_time: loadTime });
      });

      this.graph.on('layoutComplete', ({ layoutTime }) => {
        console.log(`🎯 Layout completed in ${layoutTime.toFixed(2)}ms`);
        this.pushEvent('layout_completed', { layout_time: layoutTime });
      });

      // Handle LiveView events
      this.handleEvent('update_graph', ({ nodes, edges }) => {
        console.log('🔄 Updating graph from LiveView');
        this.graph.loadData(nodes, edges);
      });

      this.handleEvent('change_layout', ({ layout, options }) => {
        console.log(`🎯 Changing layout to: ${layout}`);
        this.graph.applyLayout(layout, options || {});
      });

      this.handleEvent('toggle_performance_mode', ({ enabled }) => {
        console.log(`⚡ Performance mode: ${enabled ? 'enabled' : 'disabled'}`);
        this.graph.setPerformanceMode(enabled);
      });

      this.handleEvent('toggle_accessibility_mode', ({ enabled }) => {
        console.log(`♿ Accessibility mode: ${enabled ? 'enabled' : 'disabled'}`);
        this.graph.setAccessibilityMode(enabled);
      });

      this.handleEvent('fit_graph', () => {
        console.log('🔍 Fitting graph to view');
        this.graph.fitGraph();
      });

      this.handleEvent('select_all_nodes', () => {
        console.log('📋 Selecting all nodes');
        this.graph.selectAllNodes();
      });

      this.handleEvent('clear_selection', () => {
        console.log('🗑️ Clearing all selections');
        this.graph.clearSelection();
      });

      console.log('✅ OSINTGraph hook mounted successfully');
    },

    updated() {
      console.log('🔄 OSINTGraph hook updated');

      // Re-read data attributes in case they changed
      const nodes = JSON.parse(this.el.dataset.nodes || '[]');
      const edges = JSON.parse(this.el.dataset.edges || '[]');
      const layout = this.el.dataset.layout || 'cola';

      if (this.graph) {
        // Update graph data
        this.graph.loadData(nodes, edges);

        // Apply layout if it changed
        const currentLayout = this.graph.cytoscape?.layout()?.options?.name;
        if (currentLayout !== layout) {
          this.graph.applyLayout(layout);
        }
      }
    },

    destroyed() {
      console.log('🧹 Destroying OSINTGraph hook');

      if (this.graph) {
        this.graph.destroy();
        this.graph = null;
      }
    }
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

      // Ensure chart respects container size before update
      this.chart.resize();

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
    mounted() {
      this.initChart();
      this.handleEvent('update_financial_chart', (data) => {
        this.updateChart(data);
      });
    },

    initChart() {
      // Create canvas element inside the div container
      const canvas = document.createElement('canvas');
      canvas.width = this.el.clientWidth;
      canvas.height = this.el.clientHeight;
      canvas.style.width = '100%';
      canvas.style.height = '100%';
      
      // Clear container and add canvas
      this.el.innerHTML = '';
      this.el.appendChild(canvas);
      
      const ctx = canvas.getContext('2d');
      const chartType = this.el.dataset.chartType || 'line';
      const chartData = JSON.parse(this.el.dataset.chartData || '{}');

      // Chart configuration based on type
      const config = this.getChartConfig(chartType, chartData);
      this.chart = new Chart(ctx, config);

      // Store chart type for updates
      this.chartType = chartType;
      this.canvas = canvas;
    },

    getChartConfig(type, data) {
      const configs = {
        line: {
          type: 'line',
          data: {
            labels: data.labels || [],
            datasets: data.datasets || []
          },
          options: {
            responsive: true,
            maintainAspectRatio: false,
            plugins: {
              legend: {
                display: true,
                position: 'top',
                labels: {
                  color: 'rgb(156, 163, 175)',
                  font: { family: 'Inter, sans-serif' }
                }
              },
              tooltip: {
                mode: 'index',
                intersect: false,
                backgroundColor: 'rgba(17, 24, 39, 0.9)',
                titleColor: 'rgb(243, 244, 246)',
                bodyColor: 'rgb(209, 213, 219)'
              }
            },
            scales: {
              x: {
                grid: { color: 'rgba(75, 85, 99, 0.2)' },
                ticks: { color: 'rgb(156, 163, 175)' }
              },
              y: {
                beginAtZero: true,
                grid: { color: 'rgba(75, 85, 99, 0.2)' },
                ticks: {
                  color: 'rgb(156, 163, 175)',
                  callback: function(value) {
                    return new Intl.NumberFormat('en-US', {
                      style: 'currency',
                      currency: 'USD',
                      minimumFractionDigits: 0,
                      maximumFractionDigits: 0
                    }).format(value);
                  }
                }
              }
            },
            interaction: {
              mode: 'nearest',
              axis: 'x',
              intersect: false
            }
          }
        },
        doughnut: {
          type: 'doughnut',
          data: {
            labels: data.labels || [],
            datasets: data.datasets || []
          },
          options: {
            responsive: true,
            maintainAspectRatio: false,
            plugins: {
              legend: {
                display: true,
                position: 'right',
                labels: {
                  color: 'rgb(156, 163, 175)',
                  font: { family: 'Inter, sans-serif' },
                  usePointStyle: true,
                  padding: 20
                }
              },
              tooltip: {
                backgroundColor: 'rgba(17, 24, 39, 0.9)',
                titleColor: 'rgb(243, 244, 246)',
                bodyColor: 'rgb(209, 213, 219)',
                callbacks: {
                  label: function(context) {
                    const value = context.parsed;
                    const total = context.dataset.data.reduce((a, b) => a + b, 0);
                    const percentage = ((value / total) * 100).toFixed(1);
                    return `${context.label}: ${new Intl.NumberFormat('en-US', {
                      style: 'currency',
                      currency: 'USD',
                      minimumFractionDigits: 0
                    }).format(value)} (${percentage}%)`;
                  }
                }
              }
            }
          }
        },
        bar: {
          type: 'bar',
          data: {
            labels: data.labels || [],
            datasets: data.datasets || []
          },
          options: {
            responsive: true,
            maintainAspectRatio: false,
            plugins: {
              legend: {
                display: true,
                position: 'top',
                labels: {
                  color: 'rgb(156, 163, 175)',
                  font: { family: 'Inter, sans-serif' }
                }
              },
              tooltip: {
                backgroundColor: 'rgba(17, 24, 39, 0.9)',
                titleColor: 'rgb(243, 244, 246)',
                bodyColor: 'rgb(209, 213, 219)'
              }
            },
            scales: {
              x: {
                grid: { color: 'rgba(75, 85, 99, 0.2)' },
                ticks: { color: 'rgb(156, 163, 175)' }
              },
              y: {
                beginAtZero: true,
                grid: { color: 'rgba(75, 85, 99, 0.2)' },
                ticks: {
                  color: 'rgb(156, 163, 175)',
                  callback: function(value) {
                    return new Intl.NumberFormat('en-US', {
                      style: 'currency',
                      currency: 'USD',
                      minimumFractionDigits: 0,
                      maximumFractionDigits: 0
                    }).format(value);
                  }
                }
              }
            }
          }
        },
        radar: {
          type: 'radar',
          data: {
            labels: data.labels || [],
            datasets: data.datasets || []
          },
          options: {
            responsive: true,
            maintainAspectRatio: false,
            plugins: {
              legend: {
                display: true,
                position: 'top',
                labels: {
                  color: 'rgb(156, 163, 175)',
                  font: { family: 'Inter, sans-serif' }
                }
              },
              tooltip: {
                backgroundColor: 'rgba(17, 24, 39, 0.9)',
                titleColor: 'rgb(243, 244, 246)',
                bodyColor: 'rgb(209, 213, 219)'
              }
            },
            scales: {
              r: {
                beginAtZero: true,
                grid: { color: 'rgba(75, 85, 99, 0.2)' },
                pointLabels: { color: 'rgb(156, 163, 175)' },
                ticks: { color: 'rgb(156, 163, 175)' }
              }
            }
          }
        }
      };

      return configs[type] || configs.line;
    },

    updateChart(data) {
      if (!this.chart || !data) return;

      // Update chart data based on type
      if (this.chartType === 'line') {
        this.updateLineChart(data);
      } else if (this.chartType === 'doughnut') {
        this.updateDoughnutChart(data);
      } else if (this.chartType === 'bar') {
        this.updateBarChart(data);
      } else if (this.chartType === 'radar') {
        this.updateRadarChart(data);
      }

      this.chart.update('none');
    },

    updateLineChart(data) {
      if (data.labels && data.datasets) {
        this.chart.data.labels = data.labels;
        this.chart.data.datasets = data.datasets;
      } else if (data.current_value !== undefined) {
        // Add new real-time data point
        const now = new Date().toLocaleTimeString('en-US', {
          hour: '2-digit',
          minute: '2-digit',
          second: '2-digit'
        });
        
        this.chart.data.labels.push(now);
        this.chart.data.datasets[0].data.push(data.current_value);

        // Keep only last 20 data points
        if (this.chart.data.labels.length > 20) {
          this.chart.data.labels.shift();
          this.chart.data.datasets[0].data.shift();
        }
      }
    },

    updateDoughnutChart(data) {
      if (data.labels && data.datasets) {
        this.chart.data.labels = data.labels;
        this.chart.data.datasets = data.datasets;
      }
    },

    updateBarChart(data) {
      if (data.labels && data.datasets) {
        this.chart.data.labels = data.labels;
        this.chart.data.datasets = data.datasets;
      }
    },

    updateRadarChart(data) {
      if (data.labels && data.datasets) {
        this.chart.data.labels = data.labels;
        this.chart.data.datasets = data.datasets;
      }
    },

    destroyed() {
      if (this.chart) {
        this.chart.destroy();
      }
    }
  },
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
  VoiceIO,
});

// Import and assign kernel hooks
Object.assign(Hooks, KernelHooks);

Object.assign(Hooks, ThemeManagementHooks);

// Import and assign cognitive hooks
import CognitiveHooks from './cognitive-hooks';
Object.assign(Hooks, CognitiveHooks);

// Import and assign singularity hooks
if (typeof window.SingularityHooks !== 'undefined') {
  Object.assign(Hooks, window.SingularityHooks);
}

// Analytics Chart Hook for ML and other analytics types
Hooks.AnalyticsChart = {
  mounted() {
    this.initChart();
    this.handleEvent('update_analytics_chart', (data) => {
      this.updateChart(data);
    });
  },

  initChart() {
    const ctx = this.el.getContext('2d');
    const analyticsType = this.getAnalyticsType();

    const config = this.getChartConfig(analyticsType);
    this.chart = new Chart(ctx, config);
  },

  getAnalyticsType() {
    // Get analytics type from URL path
    const path = window.location.pathname;
    if (path.includes('/analytics/ml')) return 'ml';
    if (path.includes('/analytics/latency')) return 'latency';
    if (path.includes('/analytics/operations')) return 'operations';
    return 'general';
  },

  getChartConfig(type) {
    const configs = {
      ml: {
        type: 'line',
        data: {
          datasets: [{
            label: 'Model Accuracy (%)',
            data: [],
            borderColor: 'rgb(147, 51, 234)',
            backgroundColor: 'rgba(147, 51, 234, 0.1)',
            borderWidth: 3,
            fill: true,
            tension: 0.3
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          scales: {
            x: {
              type: 'time',
              time: {
                displayFormats: {
                  second: 'HH:mm:ss'
                }
              },
              title: {
                display: true,
                text: 'Time'
              }
            },
            y: {
              beginAtZero: false,
              min: 85,
              max: 100,
              title: {
                display: true,
                text: 'Model Accuracy (%)'
              }
            }
          },
          plugins: {
            legend: { display: true },
            tooltip: {
              backgroundColor: 'rgba(0, 0, 0, 0.8)',
              titleColor: '#fff',
              bodyColor: '#fff',
              callbacks: {
                label: function(context) {
                  return `Accuracy: ${context.parsed.y.toFixed(2)}%`;
                }
              }
            }
          }
        }
      },
      latency: {
        type: 'line',
        data: {
          datasets: [{
            label: 'Latency (ms)',
            data: [],
            borderColor: 'rgb(34, 197, 94)',
            backgroundColor: 'rgba(34, 197, 94, 0.1)',
            borderWidth: 3,
            fill: true,
            tension: 0.3
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          scales: {
            x: {
              type: 'time',
              time: {
                displayFormats: {
                  second: 'HH:mm:ss'
                }
              },
              title: {
                display: true,
                text: 'Time'
              }
            },
            y: {
              beginAtZero: true,
              title: {
                display: true,
                text: 'Latency (ms)'
              }
            }
          }
        }
      },
      operations: {
        type: 'line',
        data: {
          datasets: [{
            label: 'Operations/sec',
            data: [],
            borderColor: 'rgb(79, 70, 229)',
            backgroundColor: 'rgba(79, 70, 229, 0.1)',
            borderWidth: 3,
            fill: true,
            tension: 0.3
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          scales: {
            x: {
              type: 'time',
              time: {
                displayFormats: {
                  second: 'HH:mm:ss'
                }
              },
              title: {
                display: true,
                text: 'Time'
              }
            },
            y: {
              beginAtZero: true,
              title: {
                display: true,
                text: 'Operations per Second'
              }
            }
          }
        }
      }
    };

    return configs[type] || configs.operations;
  },

  updateChart(data) {
    if (!this.chart) return;

    const analyticsType = this.getAnalyticsType();
    const now = new Date();
    let value;

    switch (analyticsType) {
      case 'ml':
        value = data.model_accuracy || 0;
        break;
      case 'latency':
        value = data.current_value || 0;
        break;
      case 'operations':
        value = data.current_value || 0;
        break;
      default:
        value = data.current_value || 0;
    }

    // Add new data point
    this.chart.data.datasets[0].data.push({
      x: now,
      y: value
    });

    // Keep only last 30 data points
    if (this.chart.data.datasets[0].data.length > 30) {
      this.chart.data.datasets[0].data.shift();
    }

    this.chart.update('none'); // No animation for real-time updates
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  }
};

// Crawler Statistics Chart Hook - Real-time crawl history visualization
Hooks.CrawlerChart = {
  mounted() {
    const canvas = this.el;
    const ctx = canvas.getContext('2d');
    const chartType = this.el.dataset.chartType || 'articles';

    const configs = {
      articles: {
        label: 'Articles Crawled',
        borderColor: 'rgb(59, 130, 246)',
        backgroundColor: 'rgba(59, 130, 246, 0.1)'
      },
      places: {
        label: 'Places Extracted',
        borderColor: 'rgb(16, 185, 129)',
        backgroundColor: 'rgba(16, 185, 129, 0.1)'
      },
      success: {
        label: 'Success Rate (%)',
        borderColor: 'rgb(34, 197, 94)',
        backgroundColor: 'rgba(34, 197, 94, 0.1)'
      }
    };

    const config = configs[chartType] || configs.articles;
    this.chartType = chartType;

    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: [],
        datasets: [{
          label: config.label,
          data: [],
          borderColor: config.borderColor,
          backgroundColor: config.backgroundColor,
          borderWidth: 2,
          tension: 0.4,
          fill: true,
          pointRadius: 3,
          pointHoverRadius: 6
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          legend: {
            display: true,
            position: 'top',
            labels: {
              color: 'rgb(156, 163, 175)',
              font: { size: 12 }
            }
          },
          tooltip: {
            enabled: true,
            backgroundColor: 'rgba(17, 24, 39, 0.9)',
            titleColor: 'rgb(243, 244, 246)',
            bodyColor: 'rgb(209, 213, 219)'
          }
        },
        scales: {
          x: {
            grid: { color: 'rgba(75, 85, 99, 0.2)' },
            ticks: { color: 'rgb(156, 163, 175)' }
          },
          y: {
            beginAtZero: true,
            grid: { color: 'rgba(75, 85, 99, 0.2)' },
            ticks: { color: 'rgb(156, 163, 175)' }
          }
        }
      }
    });

    this.handleEvent('update_crawler_chart', (data) => {
      this.updateChart(data);
    });
  },

  updateChart(data) {
    if (!this.chart) return;

    const timestamp = new Date(data.timestamp).toLocaleTimeString('en-US', {
      hour: '2-digit',
      minute: '2-digit',
      hour12: false
    });

    let value = 0;
    if (this.chartType === 'articles') {
      value = data.success || 0;
    } else if (this.chartType === 'places') {
      value = data.places || 0;
    } else if (this.chartType === 'success') {
      const total = (data.success || 0) + (data.failed || 0);
      value = total > 0 ? Math.round((data.success / total) * 100) : 0;
    }

    this.chart.data.labels.push(timestamp);
    this.chart.data.datasets[0].data.push(value);

    if (this.chart.data.labels.length > 20) {
      this.chart.data.labels.shift();
      this.chart.data.datasets[0].data.shift();
    }

    this.chart.update('none');
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  }
};

// System Health Chart Hook - Real-time CPU/Memory/Storage monitoring
Hooks.SystemChart = {
  mounted() {
    const canvas = this.el;
    const ctx = canvas.getContext('2d');

    // Get system type from parent element or default to 'cpu'
    const systemType = this.el.closest('[data-system-type]')?.dataset.systemType || 'cpu';

    // Configuration per system type
    const configs = {
      cpu: {
        label: 'CPU Usage (%)',
        borderColor: 'rgb(59, 130, 246)',
        backgroundColor: 'rgba(59, 130, 246, 0.1)',
        yMax: 100,
        dataField: 'cpu_usage'
      },
      memory: {
        label: 'Memory Usage (%)',
        borderColor: 'rgb(16, 185, 129)',
        backgroundColor: 'rgba(16, 185, 129, 0.1)',
        yMax: 100,
        dataField: 'memory_usage'
      },
      storage: {
        label: 'Storage Usage (%)',
        borderColor: 'rgb(245, 158, 11)',
        backgroundColor: 'rgba(245, 158, 11, 0.1)',
        yMax: 100,
        dataField: 'storage_usage'
      }
    };

    const config = configs[systemType] || configs.cpu;
    this.systemType = systemType;
    this.dataField = config.dataField;

    // Initialize Chart.js
    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: [],
        datasets: [{
          label: config.label,
          data: [],
          borderColor: config.borderColor,
          backgroundColor: config.backgroundColor,
          borderWidth: 2,
          tension: 0.4,
          fill: true,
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
        plugins: {
          legend: {
            display: true,
            position: 'top',
            labels: {
              color: 'rgb(156, 163, 175)',
              font: { size: 12 }
            }
          },
          tooltip: {
            enabled: true,
            mode: 'index',
            intersect: false,
            backgroundColor: 'rgba(17, 24, 39, 0.9)',
            titleColor: 'rgb(243, 244, 246)',
            bodyColor: 'rgb(209, 213, 219)',
            borderColor: 'rgba(75, 85, 99, 0.5)',
            borderWidth: 1,
            callbacks: {
              label: function(context) {
                return config.label + ': ' + context.parsed.y.toFixed(1) + '%';
              }
            }
          }
        },
        scales: {
          x: {
            display: true,
            grid: {
              color: 'rgba(75, 85, 99, 0.2)',
              drawBorder: false
            },
            ticks: {
              color: 'rgb(156, 163, 175)',
              maxRotation: 0,
              autoSkipPadding: 20
            }
          },
          y: {
            display: true,
            min: 0,
            max: config.yMax,
            grid: {
              color: 'rgba(75, 85, 99, 0.2)',
              drawBorder: false
            },
            ticks: {
              color: 'rgb(156, 163, 175)',
              callback: function(value) {
                return value + '%';
              }
            }
          }
        },
        animation: {
          duration: 0 // Disable initial animation for real-time feel
        }
      }
    });

    // Listen for server-sent updates
    this.handleEvent('update_system_chart', (data) => {
      this.updateChart(data);
    });
  },

  updateChart(data) {
    if (!this.chart) return;

    // Extract current usage based on configured data field
    const currentValue = data[this.dataField] || 0;

    // Generate timestamp label
    const now = new Date();
    const timeLabel = now.toLocaleTimeString('en-US', {
      hour: '2-digit',
      minute: '2-digit',
      second: '2-digit',
      hour12: false
    });

    // Add new data point
    this.chart.data.labels.push(timeLabel);
    this.chart.data.datasets[0].data.push(currentValue);

    // Keep only last 30 data points for performance
    if (this.chart.data.labels.length > 30) {
      this.chart.data.labels.shift();
      this.chart.data.datasets[0].data.shift();
    }

    // Update chart without animation for real-time updates
    this.chart.update('none');
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  }
};

// OSINT Intelligence Graph Hook
Hooks.IntelligenceGraph = {
  mounted() {
    console.log('🌐 Initializing Intelligence Graph');

    const graphData = JSON.parse(this.el.dataset.graph || '{}');
    const layout = this.el.dataset.layout || 'force-directed';
    const zoom = parseFloat(this.el.dataset.zoom || '1.0');

    // Map layout name to OSINTGraph layout type
    const layoutMap = {
      'force-directed': 'cola',
      'hierarchical': 'dagre',
      'circular': 'circle',
      'radial': 'concentric'
    };

    // Transform graph data to OSINTGraph format
    const elements = {
      nodes: (graphData.nodes || []).map(node => ({
        data: {
          id: node.id,
          label: node.label,
          type: this.mapNodeType(node.type),
          ...node
        }
      })),
      edges: (graphData.edges || []).map(edge => ({
        data: {
          id: `edge-${edge.from}-${edge.to}`,
          source: edge.from,
          target: edge.to,
          label: edge.label,
          weight: edge.weight || 1.0
        }
      }))
    };

    // Initialize OSINTGraph
    this.graph = new OSINTGraph(this.el.id, elements, {
      layout: layoutMap[layout] || 'cola',
      initialZoom: zoom,
      onNodeClick: (node) => {
        this.pushEvent('node_clicked', { id: node.id() });
      },
      onEdgeClick: (edge) => {
        console.log('Edge clicked:', edge.id());
      }
    });

    this.graph.render();
  },

  updated() {
    const graphData = JSON.parse(this.el.dataset.graph || '{}');
    const layout = this.el.dataset.layout || 'force-directed';
    const zoom = parseFloat(this.el.dataset.zoom || '1.0');

    if (this.graph) {
      // Update graph data
      const elements = {
        nodes: (graphData.nodes || []).map(node => ({
          data: {
            id: node.id,
            label: node.label,
            type: this.mapNodeType(node.type),
            ...node
          }
        })),
        edges: (graphData.edges || []).map(edge => ({
          data: {
            id: `edge-${edge.from}-${edge.to}`,
            source: edge.from,
            target: edge.to,
            label: edge.label,
            weight: edge.weight || 1.0
          }
        }))
      };

      this.graph.updateGraph(elements);
    }
  },

  destroyed() {
    if (this.graph) {
      this.graph.destroy();
    }
  },

  mapNodeType(type) {
    const typeMap = {
      'person': EntityTypes.PERSON,
      'email': EntityTypes.EMAIL,
      'organization': EntityTypes.ORGANIZATION,
      'domain': EntityTypes.DOMAIN,
      'location': EntityTypes.UNKNOWN,
      'phone': EntityTypes.PHONE,
      'ip': EntityTypes.IP
    };
    return typeMap[type] || EntityTypes.UNKNOWN;
  }
};

// ============================================================================
// IRC-STYLE LLM INTERFACE HOOKS
// ============================================================================

Hooks.AutoResize = {
  mounted() {
    this.resize();
    this.el.addEventListener('input', () => this.resize());
  },

  resize() {
    this.el.style.height = 'auto';
    this.el.style.height = `${this.el.scrollHeight}px`;
  }
};

Hooks.MessageStream = {
  mounted() {
    this.scrollToBottom();
    this.observer = new MutationObserver(() => this.scrollToBottom());
    this.observer.observe(this.el, { childList: true, subtree: true });

    // Handle scroll-to-top for history loading
    this.el.addEventListener('scroll', () => this.handleScroll());
    this.isAtBottom = true;
  },

  updated() {
    if (this.isAtBottom) {
      this.scrollToBottom();
    }
  },

  scrollToBottom() {
    requestAnimationFrame(() => {
      this.el.scrollTop = this.el.scrollHeight;
      this.isAtBottom = true;
    });
  },

  handleScroll() {
    const { scrollTop, scrollHeight, clientHeight } = this.el;
    this.isAtBottom = scrollHeight - scrollTop - clientHeight < 50;

    // Load more history when scrolled to top
    if (scrollTop < 100) {
      this.pushEvent('load_history', {});
    }
  },

  destroyed() {
    if (this.observer) {
      this.observer.disconnect();
    }
  }
};

// Copy to clipboard functionality
window.addEventListener('prismatic:copy-text', (e) => {
  const text = e.detail.text;
  if (navigator.clipboard && navigator.clipboard.writeText) {
    navigator.clipboard.writeText(text).then(() => {
      console.log('Text copied to clipboard');
    }).catch(err => {
      console.error('Failed to copy text:', err);
    });
  } else {
    // Fallback for older browsers
    const textarea = document.createElement('textarea');
    textarea.value = text;
    textarea.style.position = 'fixed';
    textarea.style.opacity = '0';
    document.body.appendChild(textarea);
    textarea.select();
    try {
      document.execCommand('copy');
      console.log('Text copied to clipboard (fallback)');
    } catch (err) {
      console.error('Failed to copy text:', err);
    }
    document.body.removeChild(textarea);
  }
});

export { ChartUtils };
export default Hooks;
