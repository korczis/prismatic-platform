import Chart from 'chart.js/auto';
import {
  QualityPredictionChart,
  DebtVelocityChart,
  DebtTrendChart,
  IntegrationMapChart,
  LatencyHeatmapChart,
  HealingTimelineChart
} from './hooks/intelligence-charts.js';
import { OSINTCharts } from './osint-charts.js';
import { FinancialIntelligenceCharts } from './financial-intelligence-charts.js';
import { EnterpriseHooks, ChartUtils } from './enterprise-hooks.js';
import { DemoPerformanceChart } from './hooks/demo-performance-chart.js';
import { DemoCorrelationChart } from './hooks/demo-correlation-chart.js';
import { AcademyConfidenceChart } from './hooks/academy-confidence-chart.js';
import {
  IntelligenceActivityChart,
  EntityDistributionChart,
  MiniTrendChart,
  CSVDownload,
  ChartThemeToggle,
  ChartPerformanceMonitor
} from './hooks/osint-intelligence-charts.js';
import {
  SystemResourcesChart,
  PerformanceTrendsChart,
  CommandTerminal,
  HealthGauges,
  AlertNotifications
} from './hooks/system-command-charts.js';
import {
  AgentNetworkVisualization
} from './hooks/agent-coordination-charts.js';
import {
  InvestigationTimelineChart,
  EvidenceStatusChart,
  GraphRelationshipsChart
} from './hooks/investigation-charts.js';
import {
  QueueActivityChart,
  QueueScoreTrendingChart
} from './hooks/queue-charts.js';
import {
  QualityScoreGauge,
  ViolationsPieChart,
  ViolationsBarChart,
  RolloutProgressChart,
  QualityTrendChart,
  ChaosTestingChart,
  EventRateChart
} from './hooks/quality-gates-charts.js';
import {
  QueueActivityChart as DashboardQueueActivityChart,
  ScoreTrendingChart as DashboardScoreTrendingChart
} from './hooks/queue-dashboard-charts.js';
import {
  ObservabilityChart
} from './observability-charts.js';
import { Sparkline } from './hooks/sparkline.js';
import DashboardSparkline from './hooks/dashboard-sparkline.js';
import ChartVisualizer from './hooks/chart_visualizer.js';
import CytoscapeVisualizer from './hooks/cytoscape_visualizer.js';
import VisualizationP5 from './hooks/visualization_p5.js';
import { MycelialHeartbeatChart } from './hooks/mycelial-heartbeat-chart.js';
import { Download } from './hooks/download.js';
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
  MarkdownRenderer,
} from './llm-hooks.js';
import ThemeManagementHooks from './theme-management.js';
// OSINTGraph loaded dynamically to reduce initial bundle (~1.5MB Cytoscape savings)
let OSINTGraph = null;
let EntityTypes = null;
const loadOSINTGraph = () => import('./osint-graph.js').then(m => { OSINTGraph = m.default; EntityTypes = m.EntityTypes; return m; });
import { VoiceIO } from './voice_io_hook.js';
import VoiceTestHook from './voice_test_hook.js';
import LiveTranscriptionHook from './live_transcription_hook.js';
// DDEntityGraph loaded dynamically to reduce initial bundle (~500KB Cytoscape savings)
let DDEntityGraph = null;
const loadDDEntityGraph = () => import('./hooks/dd-entity-graph.js').then(m => { DDEntityGraph = m.DDEntityGraph; return m; });
import { DDChart } from './hooks/dd-charts.js';
// Decision Infrastructure Dashboard - D3.js knowledge graph + Chart.js metrics
import { DecisionInfraGraph } from './hooks/decision-infrastructure-graph.js';
import {
  InfraPipelineChart,
  InfraScoreRadar,
  InfraConfidenceGauge,
  InfraTimelineChart
} from './hooks/decision-infrastructure-charts.js';
import KernelHooks from './kernel-hooks.js';
import MCPHooks from './mcp-hooks.js';
import SocietyChatHooks from './hooks/society_chat.js';
import CzechCrawlerCharts from './hooks/czech_crawler_charts.js';
import StreamingChatHooks from './hooks/streaming-chat.js';
// HAWKEYE Charts - Visitor Intelligence visualization hooks
import HawkeyeCharts, {
  LineChart as HawkeyeLineChart,
  PieChart as HawkeyePieChart,
  DoughnutChart as HawkeyeDoughnutChart,
  IntentGauge,
  SessionTimelineChart
} from './hooks/hawkeye-charts.js';
// Advanced Table System for Labs
import {
  AdvancedTable,
  DataChart,
  DataGrid,
  TableExport,
  TableCollaboration
} from './hooks/advanced_table_hooks.js';
import VisitorTimelineChart from './hooks/visitor_timeline_chart.js';
import {
  FitnessEvolutionChart,
  PopulationDiversityChart,
  PopulationScatterChart,
  ParetoFrontierChart,
  ConvergenceDiagnosticsChart,
  AIADPerformanceChart,
  EvoStatsStatus
} from './hooks/evo-stats-charts.js';
// Generation 18 Safety Proofs Dashboard Charts
import {
  SafetyTrendChart,
  ConsensusChart,
  EvolutionFitnessChart,
  SafetyGauge,
  TheoremTimelineChart
} from './hooks/safety-proofs-charts.js';
// Git Commit Browser hooks (marked.js markdown + clipboard)
import {
  CommitMarkdownRenderer,
  CopyToClipboardHook
} from './hooks/commit-browser.js';
// Landing page hooks — Three.js hero, P5.js decision flow, Chart.js dense metrics.
import { LandingHero3D } from './hooks/landing-hero-3d.js';
import { LandingDecisionFlow } from './hooks/landing-decision-flow.js';
import { LandingChart } from './hooks/landing-chart.js';
import { LandingArchitecture3D } from './hooks/landing-architecture-3d.js';
import { LandingPlatformGraph } from './hooks/landing-platform-graph.js';

const {
  ChatInterface,
  AutoExpandTextarea,
  SearchFilter,
  SyntaxHighlighter,
  StreamingContent,
  LLMHubInterface,
} = LLMHooks;

import { MonacoEditor } from './hooks/monaco_editor.js';
import { IdeWorkspace } from './ide/workspace';
import { PlatformHealthChart } from './hooks/platform-health-chart.js';
// Academy P5.js visualization hooks
import AcademyP5HooksModule from './hooks/academy_p5_hooks.js';

const {
  AcademySignalSynthesisHook,
  AcademyNetworkAnalysisHook,
  AcademyDataFlowHook,
  AcademyLearningProgressHook,
  AcademyP5GenericHook,
  AcademyP5ManagerHook
} = AcademyP5HooksModule;

const Hooks = {
  LandingHero3D,
  LandingDecisionFlow,
  LandingChart,
  LandingArchitecture3D,
  LandingPlatformGraph,
  DDChart,
  DecisionInfraGraph,
  InfraPipelineChart,
  InfraScoreRadar,
  InfraConfidenceGauge,
  InfraTimelineChart,
  MonacoEditor,
  IdeWorkspace,
  PlatformHealthChart,
  // Academy P5.js Visualization Hooks
  AcademySignalSynthesisHook,
  AcademyNetworkAnalysisHook,
  AcademyDataFlowHook,
  AcademyLearningProgressHook,
  AcademyP5GenericHook,
  AcademyP5ManagerHook,
  ContextMenuTrigger: {
    mounted() {
      this.el.addEventListener("contextmenu", (e) => {
        e.preventDefault();
        e.stopPropagation();
        this.pushEvent("open_context_menu", {
          x: e.clientX,
          y: e.clientY,
          type: this.el.dataset.type,
          id: this.el.dataset.id
        });
      });
    }
  },
  // DdChart: generic Chart.js renderer used by the DD dashboards.
  // Accepts a full Chart.js config via `data-chart-config` (JSON string)
  // and re-renders when the attribute updates. Supports any chart type
  // Chart.js knows about (line, bar, radar, doughnut, ...).
  //
  // Usage:
  //   <canvas
  //     id="my-chart"
  //     phx-hook="DdChart"
  //     phx-update="ignore"
  //     data-chart-config={Jason.encode!(%{type: "line", data: %{...}, options: %{...}})}
  //   />
  DdChart: {
    mounted() {
      this.renderChart();
    },
    updated() {
      if (this.chart) {
        this.chart.destroy();
      }
      this.renderChart();
    },
    destroyed() {
      if (this.chart) {
        this.chart.destroy();
        this.chart = null;
      }
    },
    renderChart() {
      if (typeof Chart === 'undefined') {
        console.warn('DdChart: Chart.js not loaded yet');
        return;
      }
      let config;
      try {
        config = JSON.parse(this.el.dataset.chartConfig);
      } catch (e) {
        console.error('DdChart: invalid chart config', e);
        return;
      }
      const ctx = this.el.getContext('2d');
      this.chart = new Chart(ctx, config);
    },
  },
  Chart: {
    mounted() {
      // Dead-render of LV with deferred data may emit `data-chart-data="undefined"`.
      // Skip silently; connected LV will repaint via push_event once data lands.
      const rawData = this.el.dataset.chartData;
      if (!rawData || rawData === 'undefined' || rawData === 'null') {
        return;
      }
      let chartData;
      try {
        chartData = JSON.parse(rawData);
      } catch (_parseError) {
        return;
      }
      const ctx = this.el.querySelector('canvas').getContext('2d');
      this.chart = new Chart(ctx, {
        type: 'bar',
        data: {
          labels: Object.keys(chartData),
          datasets: [
            {
              label: 'Platform Stats',
              data: Object.values(chartData),
              backgroundColor: [
                'rgba(54, 162, 235, 0.2)',
                'rgba(255, 99, 132, 0.2)',
                'rgba(75, 192, 192, 0.2)',
                'rgba(255, 206, 86, 0.2)',
              ],
              borderColor: [
                'rgba(54, 162, 235, 1)',
                'rgba(255, 99, 132, 1)',
                'rgba(75, 192, 192, 1)',
                'rgba(255, 206, 86, 1)',
              ],
              borderWidth: 1,
            },
          ],
        },
        options: {
          scales: {
            y: {
              beginAtZero: true,
            },
          },
        },
      });
    },
    destroyed() {
      if (this.chart) {
        this.chart.destroy();
      }
    },
  },
  // NAVIGATION DROPDOWN OPTIMIZATION HOOK
  // Provides performance optimization and cleanup for navigation dropdowns
  // Works IN COOPERATION with LiveView phx-click events (not replacement)
  NavigationDropdownOptimizer: {
    mounted() {
      // Close all dropdowns when clicking outside (event delegation pattern)
      this.handleOutsideClick = (e) => {
        const dropdowns = document.querySelectorAll('[data-dropdown-container]');
        dropdowns.forEach(container => {
          const button = container.querySelector('button');
          const menu = container.querySelector('[id$="-menu"]');
          const arrow = container.querySelector('[id$="-arrow"]');

          if (menu && !container.contains(e.target)) {
            menu.classList.add('hidden');
            if (arrow) {
              arrow.classList.remove('rotate-180');
            }
            if (button) {
              button.setAttribute('aria-expanded', 'false');
            }
          }
        });
      };

      // Close other dropdowns when one opens (prevent multiple open dropdowns)
      this.handleDropdownToggle = (e) => {
        // Document-level capture can deliver Text nodes whose proto chain has no
        // `closest` — guard before calling it.
        if (!(e.target instanceof Element)) return;
        const clickedButton = e.target.closest('button[aria-controls]');
        if (!clickedButton) return;

        const targetMenuId = clickedButton.getAttribute('aria-controls');
        const dropdowns = document.querySelectorAll('[id$="-menu"]');

        dropdowns.forEach(menu => {
          if (menu.id !== targetMenuId && !menu.classList.contains('hidden')) {
            menu.classList.add('hidden');
            const arrow = document.getElementById(menu.id.replace('-menu', '-arrow'));
            if (arrow) {
              arrow.classList.remove('rotate-180');
            }
            const button = document.querySelector(`[aria-controls="${menu.id}"]`);
            if (button) {
              button.setAttribute('aria-expanded', 'false');
            }
          }
        });
      };

      // Attach optimized event listeners (single document listener vs 136 individual listeners)
      document.addEventListener('click', this.handleOutsideClick);
      document.addEventListener('click', this.handleDropdownToggle);

    },

    destroyed() {
      // Critical cleanup to prevent memory leaks
      document.removeEventListener('click', this.handleOutsideClick);
      document.removeEventListener('click', this.handleDropdownToggle);
    }
  },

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
      // Guard for dead-render path emitting `data-graph="undefined"`.
      const rawGraph = this.el.dataset.graph;
      if (!rawGraph || rawGraph === 'undefined' || rawGraph === 'null') {
        return;
      }
      let graphData;
      try {
        graphData = JSON.parse(rawGraph);
      } catch (_parseError) {
        return;
      }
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

  // OSINT Graph Visualization Hook (Cytoscape.js) - lazy loaded
  OSINTGraph: {
    mounted() {
      this.el.textContent = 'Loading graph...';

      loadOSINTGraph().then(() => {
        this.el.textContent = '';

        // Parse data from LiveView
        const nodes = JSON.parse(this.el.dataset.nodes || '[]');
        const edges = JSON.parse(this.el.dataset.edges || '[]');
        const layout = this.el.dataset.layout || 'cola';
        const performanceMode = this.el.dataset.performanceMode === 'true';
        const accessibilityMode = this.el.dataset.accessibilityMode === 'true';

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
        this.pushEvent('node_selected', {
          node_id: nodeId,
          position: { x: position.x, y: position.y }
        });
      });

      this.graph.on('nodeDeselect', ({ nodeId }) => {
        this.pushEvent('node_deselected', { node_id: nodeId });
      });

      this.graph.on('graphUpdate', ({ loadTime }) => {
        this.pushEvent('graph_updated', { load_time: loadTime });
      });

      this.graph.on('layoutComplete', ({ layoutTime }) => {
        this.pushEvent('layout_completed', { layout_time: layoutTime });
      });

      // Handle LiveView events
      this.handleEvent('update_graph', ({ nodes, edges }) => {
        this.graph.loadData(nodes, edges);
      });

      this.handleEvent('change_layout', ({ layout, options }) => {
        this.graph.applyLayout(layout, options || {});
      });

      this.handleEvent('toggle_performance_mode', ({ enabled }) => {
        this.graph.setPerformanceMode(enabled);
      });

      this.handleEvent('toggle_accessibility_mode', ({ enabled }) => {
        this.graph.setAccessibilityMode(enabled);
      });

      this.handleEvent('fit_graph', () => {
        this.graph.fitGraph();
      });

      this.handleEvent('select_all_nodes', () => {
        this.graph.selectAllNodes();
      });

      this.handleEvent('clear_selection', () => {
        this.graph.clearSelection();
      });

      }).catch(() => {
        this.el.textContent = 'Graph visualization unavailable';
        this.el.className = 'text-center p-4 text-gray-400';
      });
    },

    updated() {

      // Re-read data attributes in case they changed
      const nodes = JSON.parse(this.el.dataset.nodes || '[]');
      const edges = JSON.parse(this.el.dataset.edges || '[]');
      const layout = this.el.dataset.layout || 'cola';

      if (this.graph) {
        // Update graph data
        this.graph.loadData(nodes, edges);

        // Apply layout if it changed
        const cytoscapeLayout = this.graph.cytoscape && this.graph.cytoscape.layout();
        const currentLayout = cytoscapeLayout && cytoscapeLayout.options && cytoscapeLayout.options.name;
        if (currentLayout !== layout) {
          this.graph.applyLayout(layout);
        }
      }
    },

    destroyed() {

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

  // Demo Performance Chart Hook - One-Click Demo Run Chart.js integration
  DemoPerformanceChart,

  // Demo Correlation Chart Hook - Multi-metric correlation analysis with Chart.js
  DemoCorrelationChart,

  // Academy Confidence Chart Hook - Real-time evidence confidence evolution with engagement tracking
  AcademyConfidenceChart,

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
                  callback: function (value) {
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
                  label: function (context) {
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
                  callback: function (value) {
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

  // Security - Countdown Timer for rate limiting and account lockout
  CountdownTimer: {
    mounted() {
      this.startCountdown();
    },

    updated() {
      this.startCountdown();
    },

    destroyed() {
      if (this.timer) {
        clearInterval(this.timer);
      }
    },

    startCountdown() {
      // Clear existing timer
      if (this.timer) {
        clearInterval(this.timer);
      }

      const unlockTimeStr = this.el.dataset.unlockTime;
      if (!unlockTimeStr) {
        this.el.textContent = "Error: No unlock time";
        return;
      }

      const unlockTime = new Date(unlockTimeStr);

      this.timer = setInterval(() => {
        const now = new Date();
        const diff = unlockTime - now;

        if (diff <= 0) {
          this.el.textContent = "Unlocked! Refreshing...";
          clearInterval(this.timer);

          // Refresh page after brief delay
          setTimeout(() => {
            window.location.reload();
          }, 1000);
        } else {
          const hours = Math.floor(diff / 3600000);
          const minutes = Math.floor((diff % 3600000) / 60000);
          const seconds = Math.floor((diff % 60000) / 1000);

          if (hours > 0) {
            this.el.textContent = `${hours}h ${minutes}m ${seconds}s`;
          } else if (minutes > 0) {
            this.el.textContent = `${minutes}m ${seconds}s`;
          } else {
            this.el.textContent = `${seconds}s`;
          }
        }
      }, 1000);
    }
  },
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
  MarkdownRenderer,
  VoiceIO,
  VoiceTest: VoiceTestHook,
  LiveTranscription: LiveTranscriptionHook,
});

// Import and assign operations hooks
if (typeof window.OperationsHooks !== 'undefined') {
  Object.assign(Hooks, window.OperationsHooks);
}

// Import and assign kernel hooks
Object.assign(Hooks, KernelHooks);

Object.assign(Hooks, ThemeManagementHooks);

// Import and assign EvoStats chart hooks
Object.assign(Hooks, {
  FitnessEvolutionChart,
  PopulationDiversityChart,
  PopulationScatterChart,
  ParetoFrontierChart,
  ConvergenceDiagnosticsChart,
  AIADPerformanceChart,
  EvoStatsStatus,
  VisitorTimelineChart
});

// Import and assign Generation 18 Safety Proofs chart hooks
Object.assign(Hooks, {
  SafetyTrendChart,
  ConsensusChart,
  EvolutionFitnessChart,
  SafetyGauge,
  TheoremTimelineChart
});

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
                label: function (context) {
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
    const systemTypeElement = this.el.closest('[data-system-type]');
    const systemType = (systemTypeElement && systemTypeElement.dataset.systemType) || 'cpu';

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
              label: function (context) {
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
              callback: function (value) {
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

// ============================================================================
// PROMPT IDE HOOKS
// ============================================================================

// PromptEditor Hook - Advanced code editor for prompt engineering
Hooks.PromptEditor = {
  mounted() {
    try {
      this.initializeEditor();
      this.setupEventHandlers();
    } catch (error) {
      this.handleError(error);
    }
  },

  updated() {
    try {
      this.refreshEditor();
    } catch (error) {
      this.handleError(error);
    }
  },

  initializeEditor() {
    // Validate element type first
    if (!this.isValidElement()) {
      return;
    }

    // Initialize the prompt editor with syntax highlighting and auto-completion
    this.editor = {
      element: this.el,
      content: this.getElementContent(),
      language: this.el.dataset.language || 'markdown',
      isValid: true
    };

    // Add editor styling and functionality
    this.el.classList.add('prompt-editor');
    this.el.style.fontFamily = 'Monaco, Menlo, "Ubuntu Mono", monospace';
    this.el.style.fontSize = '14px';
    this.el.style.lineHeight = '1.5';

    // Auto-resize functionality (only for textareas)
    this.setupAutoResize();

    // Syntax highlighting for prompt templates
    this.setupSyntaxHighlighting();

    // Auto-completion for variables
    this.setupAutoCompletion();
  },

  // Helper method to validate element type
  isValidElement() {
    return this.isTextInput() || this.isTextArea() || this.isContentEditable();
  },

  // Helper method to check if element is a text input
  isTextInput() {
    return this.el &&
      this.el.tagName === 'INPUT' &&
      ['text', 'search', 'url', 'email'].includes(this.el.type);
  },

  // Helper method to check if element is a textarea
  isTextArea() {
    return this.el && this.el.tagName === 'TEXTAREA';
  },

  // Helper method to check if element is content editable
  isContentEditable() {
    return this.el && this.el.contentEditable === 'true';
  },

  // Helper method to safely get element content
  getElementContent() {
    if (!this.el) {
      return '';
    }

    try {
      let content = '';

      if (this.isTextInput() || this.isTextArea()) {
        content = this.el.value;
      } else if (this.isContentEditable()) {
        content = this.el.textContent || this.el.innerText;
      } else {
        // Fallback for other element types
        content = this.el.textContent || this.el.innerText || this.el.innerHTML;
      }

      // Ensure we always return a string
      return typeof content === 'string' ? content : '';
    } catch (error) {
      return '';
    }
  },

  // Helper method to safely set element content
  setElementContent(content) {
    if (!this.el || !this.isValidElement()) return;

    try {
      if (this.isTextInput() || this.isTextArea()) {
        this.el.value = content;
      } else if (this.isContentEditable()) {
        this.el.textContent = content;
      }
    } catch (error) {
    }
  },

  // Error handling method
  handleError(error) {
    // Log error details
    if (window.telemetryHooks && window.telemetryHooks.reportError) {
      window.telemetryHooks.reportError('javascript_error', {
        error: error.message,
        stack: error.stack,
        element: this.el,
        elementType: this.el && this.el.tagName,
        elementId: this.el && this.el.id,
        elementClass: this.el && this.el.className
      });
    }

    // Mark editor as invalid
    if (this.editor) {
      this.editor.isValid = false;
    }

    // Add error styling
    if (this.el) {
      this.el.classList.add('prompt-editor-error');
    }
  },

  setupEventHandlers() {
    if (!this.isValidElement()) return;

    // Store event handlers for cleanup
    this.eventHandlers = {};

    // Handle content changes
    this.eventHandlers.input = (e) => {
      try {
        this.handleContentChange(e);
      } catch (error) {
      }
    };
    this.el.addEventListener('input', this.eventHandlers.input);

    // Handle keyboard shortcuts
    this.eventHandlers.keydown = (e) => {
      try {
        this.handleKeyboardShortcuts(e);
      } catch (error) {
      }
    };
    this.el.addEventListener('keydown', this.eventHandlers.keydown);

    // Handle focus events
    this.eventHandlers.focus = () => {
      try {
        this.el.classList.add('editor-focused');
      } catch (error) {
      }
    };
    this.el.addEventListener('focus', this.eventHandlers.focus);

    this.eventHandlers.blur = () => {
      try {
        this.el.classList.remove('editor-focused');
      } catch (error) {
      }
    };
    this.el.addEventListener('blur', this.eventHandlers.blur);
  },

  setupAutoResize() {
    // Only apply auto-resize to textareas
    if (!this.isTextArea()) {
      return;
    }

    try {
      const resize = () => {
        if (!this.el || !this.isTextArea()) return;

        try {
          this.el.style.height = 'auto';
          this.el.style.height = `${Math.max(this.el.scrollHeight, 100)}px`;
        } catch (error) {
        }
      };

      // Store resize handler for cleanup
      this.resizeHandler = resize;
      this.el.addEventListener('input', this.resizeHandler);

      // Initial resize
      resize();
    } catch (error) {
    }
  },

  setupSyntaxHighlighting() {
    if (!this.isValidElement()) {
      return;
    }

    try {
      // Basic syntax highlighting for prompt templates
      const highlightSyntax = () => {
        if (!this.el || !this.isValidElement()) {
          return;
        }

        try {
          const content = this.getElementContent();

          // Ensure content is a string and not null/undefined
          if (!content || typeof content !== 'string') {
            if (window.telemetryHooks && window.telemetryHooks.reportError) {
              window.telemetryHooks.reportError('content_validation_failed', {
                type: typeof content,
                value: content,
                element: this.el.tagName,
                elementId: this.el.id
              });
            }
            return;
          }

          // Highlight variables like {{variable_name}} - ensure content is a string
          const safeContent = content || '';
          const highlighted = safeContent.replace(
            /\{\{([^}]+)\}\}/g,
            '<span class="prompt-variable">{{$1}}</span>'
          );

          // Store cursor position (only for input/textarea elements)
          let cursorPos = 0;
          if (this.isTextInput() || this.isTextArea()) {
            try {
              cursorPos = this.el.selectionStart || 0;
            } catch (e) {
            }
          }

          // Update content (for display purposes)
          if (this.el.dataset.highlighted !== highlighted) {
            this.el.dataset.highlighted = highlighted;
          }

          // Restore cursor position (only for input/textarea elements)
          if ((this.isTextInput() || this.isTextArea()) && this.el.setSelectionRange) {
            try {
              this.el.setSelectionRange(cursorPos, cursorPos);
            } catch (e) {
            }
          }
        } catch (error) {
          if (window.telemetryHooks && window.telemetryHooks.reportError) {
            window.telemetryHooks.reportError('syntax_highlighting_error', {
              element: this.el,
              elementType: this.el && this.el.tagName,
              elementId: this.el && this.el.id
            });
          }
        }
      };

      // Store syntax handler for cleanup
      this.syntaxHandler = highlightSyntax;
      this.el.addEventListener('input', this.syntaxHandler);

      // Initial highlighting with delay to ensure element is ready
      setTimeout(() => {
        try {
          highlightSyntax();
        } catch (error) {
        }
      }, 100);
    } catch (error) {
    }
  },

  setupAutoCompletion() {
    // Only setup auto-completion for text inputs and textareas
    if (!this.isTextInput() && !this.isTextArea()) {
      return;
    }

    try {
      // Auto-completion for common prompt variables
      const commonVariables = [
        'user_input', 'context', 'system_prompt', 'temperature',
        'max_tokens', 'model', 'timestamp', 'user_id'
      ];

      const keyupHandler = (e) => {
        if (!this.el || !this.isValidElement()) return;

        try {
          const cursorPos = this.el.selectionStart;
          const content = this.getElementContent();
          const textBeforeCursor = content.substring(0, cursorPos);

          // Check if user is typing a variable
          const match = textBeforeCursor.match(/\{\{([^}]*)$/);
          if (match) {
            const partial = match[1];
            const suggestions = commonVariables.filter(v =>
              v.toLowerCase().includes(partial.toLowerCase())
            );

            if (suggestions.length > 0) {
              this.showAutoCompleteSuggestions(suggestions, cursorPos);
            }
          }
        } catch (error) {
        }
      };

      // Store keyup handler for cleanup
      this.keyupHandler = keyupHandler;
      this.el.addEventListener('keyup', this.keyupHandler);
    } catch (error) {
    }
  },

  showAutoCompleteSuggestions(suggestions, cursorPos) {
    if (!this.el || !suggestions || suggestions.length === 0) return;

    try {
      // Create or update autocomplete dropdown
      let dropdown = document.getElementById('prompt-autocomplete');
      if (!dropdown) {
        dropdown = document.createElement('div');
        dropdown.id = 'prompt-autocomplete';
        dropdown.className = 'absolute bg-white dark:bg-gray-800 border border-gray-300 dark:border-gray-600 rounded-md shadow-lg z-50 max-h-40 overflow-y-auto';
        document.body.appendChild(dropdown);
      }

      // Position dropdown
      const rect = this.el.getBoundingClientRect();
      dropdown.style.left = `${rect.left}px`;
      dropdown.style.top = `${rect.bottom + 5}px`;
      dropdown.style.minWidth = '200px';

      // Populate suggestions
      dropdown.innerHTML = suggestions.map(suggestion =>
        `<div class="px-3 py-2 hover:bg-gray-100 dark:hover:bg-gray-700 cursor-pointer text-sm" data-suggestion="${suggestion}">
          {{${suggestion}}}
        </div>`
      ).join('');

      // Handle suggestion clicks
      const clickHandler = (e) => {
        const suggestion = e.target.dataset.suggestion;
        if (suggestion) {
          this.insertSuggestion(suggestion, cursorPos);
          dropdown.remove();
        }
      };
      dropdown.addEventListener('click', clickHandler);

      // Hide dropdown on outside click
      setTimeout(() => {
        const outsideClickHandler = (e) => {
          if (!dropdown.contains(e.target) && e.target !== this.el) {
            dropdown.remove();
          }
        };
        document.addEventListener('click', outsideClickHandler, { once: true });
      }, 100);
    } catch (error) {
    }
  },

  insertSuggestion(suggestion, cursorPos) {
    if (!this.el || !this.isValidElement() || !suggestion) return;

    try {
      const content = this.getElementContent();
      const textBeforeCursor = content.substring(0, cursorPos);
      const textAfterCursor = content.substring(cursorPos);

      // Find the start of the current variable being typed
      const match = textBeforeCursor.match(/\{\{([^}]*)$/);
      if (match) {
        const startPos = cursorPos - match[0].length;
        const newText = textBeforeCursor.substring(0, startPos) +
          `{{${suggestion}}}` + textAfterCursor;

        this.setElementContent(newText);

        // Set cursor position (only for input/textarea)
        if ((this.isTextInput() || this.isTextArea()) && this.el.setSelectionRange) {
          const newCursorPos = startPos + suggestion.length + 4;
          this.el.setSelectionRange(newCursorPos, newCursorPos);
        }

        // Trigger input event to notify LiveView
        this.el.dispatchEvent(new Event('input', { bubbles: true }));
      }
    } catch (error) {
    }
  },

  handleContentChange(e) {
    if (!this.el || !this.isValidElement()) return;

    try {
      const content = this.getElementContent();
      const cursorPosition = (this.isTextInput() || this.isTextArea()) ? this.el.selectionStart : 0;

      // Notify LiveView of content changes
      this.pushEvent('prompt_content_changed', {
        content: content,
        cursor_position: cursorPosition
      });
    } catch (error) {
    }
  },

  handleKeyboardShortcuts(e) {
    if (!this.el || !this.isValidElement()) return;

    try {
      const content = this.getElementContent();

      // Ctrl/Cmd + S: Save prompt
      if ((e.ctrlKey || e.metaKey) && e.key === 's') {
        e.preventDefault();
        this.pushEvent('save_prompt', { content: content });
      }

      // Ctrl/Cmd + Enter: Execute prompt
      if ((e.ctrlKey || e.metaKey) && e.key === 'Enter') {
        e.preventDefault();
        this.pushEvent('execute_prompt', { content: content });
      }

      // Tab: Insert spaces instead of changing focus (only for input/textarea)
      if (e.key === 'Tab' && (this.isTextInput() || this.isTextArea())) {
        e.preventDefault();
        const start = this.el.selectionStart;
        const end = this.el.selectionEnd;
        const spaces = '  '; // 2 spaces

        const newContent = content.substring(0, start) + spaces + content.substring(end);
        this.setElementContent(newContent);
        this.el.setSelectionRange(start + spaces.length, start + spaces.length);
      }
    } catch (error) {
    }
  },

  refreshEditor() {
    if (!this.editor || !this.editor.isValid) return;

    try {
      // Refresh editor state after LiveView updates
      const currentContent = this.getElementContent();
      if (currentContent !== this.editor.content) {
        this.editor.content = currentContent;
        this.setupSyntaxHighlighting();
      }
    } catch (error) {
    }
  },

  destroyed() {

    try {
      // Clean up event handlers
      if (this.eventHandlers && this.el) {
        Object.entries(this.eventHandlers).forEach(([event, handler]) => {
          try {
            this.el.removeEventListener(event, handler);
          } catch (error) {
          }
        });
        this.eventHandlers = null;
      }

      // Clean up specific handlers
      if (this.resizeHandler && this.el) {
        try {
          this.el.removeEventListener('input', this.resizeHandler);
        } catch (error) {
        }
        this.resizeHandler = null;
      }

      if (this.syntaxHandler && this.el) {
        try {
          this.el.removeEventListener('input', this.syntaxHandler);
        } catch (error) {
        }
        this.syntaxHandler = null;
      }

      if (this.keyupHandler && this.el) {
        try {
          this.el.removeEventListener('keyup', this.keyupHandler);
        } catch (error) {
        }
        this.keyupHandler = null;
      }

      // Clean up autocomplete dropdown if it exists
      const dropdown = document.getElementById('prompt-autocomplete');
      if (dropdown) {
        try {
          dropdown.remove();
        } catch (error) {
        }
      }

      // Clean up editor reference
      this.editor = null;
    } catch (error) {
    }
  }
};

// EventsAutoScroll Hook - Auto-scroll for event streams and logs
Hooks.EventsAutoScroll = {
  mounted() {
    this.initializeAutoScroll();
    this.setupScrollBehavior();
  },

  updated() {
    this.handleContentUpdate();
  },

  initializeAutoScroll() {
    // Configuration
    this.config = {
      autoScroll: this.el.dataset.autoScroll !== 'false',
      scrollThreshold: parseInt(this.el.dataset.scrollThreshold) || 100,
      maxItems: parseInt(this.el.dataset.maxItems) || 1000,
      smoothScroll: this.el.dataset.smoothScroll !== 'false'
    };

    // State tracking
    this.state = {
      isAtBottom: true,
      userScrolled: false,
      lastScrollTop: 0,
      itemCount: 0
    };

    // Add CSS classes for styling
    this.el.classList.add('events-auto-scroll');

    // Set initial scroll position
    this.scrollToBottom(false);
  },

  setupScrollBehavior() {
    // Track scroll position and user interaction
    this.el.addEventListener('scroll', (e) => {
      this.handleScroll(e);
    });

    // Track mouse wheel events to detect user scrolling
    this.el.addEventListener('wheel', (e) => {
      this.state.userScrolled = true;
      this.checkScrollPosition();
    });

    // Track touch events for mobile
    this.el.addEventListener('touchstart', () => {
      this.state.userScrolled = true;
    });

    this.el.addEventListener('touchmove', () => {
      this.checkScrollPosition();
    });

    // Add scroll-to-bottom button
    this.createScrollButton();
  },

  createScrollButton() {
    // Create floating scroll-to-bottom button
    this.scrollButton = document.createElement('button');
    this.scrollButton.className = 'fixed bottom-4 right-4 bg-blue-600 hover:bg-blue-700 text-white rounded-full p-3 shadow-lg transition-all duration-200 z-50 opacity-0 pointer-events-none';
    this.scrollButton.innerHTML = `
      <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
        <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 14l-7 7m0 0l-7-7m7 7V3"></path>
      </svg>
    `;
    this.scrollButton.title = 'Scroll to bottom';

    // Position relative to the scroll container
    this.el.style.position = 'relative';
    this.el.appendChild(this.scrollButton);

    // Handle button click
    this.scrollButton.addEventListener('click', () => {
      this.scrollToBottom(true);
      this.state.userScrolled = false;
      this.updateScrollButton();
    });
  },

  handleScroll(e) {
    const { scrollTop, scrollHeight, clientHeight } = this.el;

    // Update scroll state
    this.state.lastScrollTop = scrollTop;
    this.state.isAtBottom = (scrollHeight - scrollTop - clientHeight) < this.config.scrollThreshold;

    // Update UI
    this.updateScrollButton();

    // Emit scroll events to LiveView
    this.pushEvent('scroll_position_changed', {
      scroll_top: scrollTop,
      scroll_height: scrollHeight,
      client_height: clientHeight,
      is_at_bottom: this.state.isAtBottom
    });
  },

  checkScrollPosition() {
    const { scrollTop, scrollHeight, clientHeight } = this.el;
    this.state.isAtBottom = (scrollHeight - scrollTop - clientHeight) < this.config.scrollThreshold;
    this.updateScrollButton();
  },

  updateScrollButton() {
    if (!this.scrollButton) return;

    if (this.state.isAtBottom || !this.state.userScrolled) {
      // Hide button when at bottom or auto-scrolling
      this.scrollButton.style.opacity = '0';
      this.scrollButton.style.pointerEvents = 'none';
    } else {
      // Show button when user has scrolled up
      this.scrollButton.style.opacity = '1';
      this.scrollButton.style.pointerEvents = 'auto';
    }
  },

  handleContentUpdate() {
    // Count current items
    const items = this.el.children;
    const newItemCount = items.length;

    // Check if new items were added
    const itemsAdded = newItemCount > this.state.itemCount;
    this.state.itemCount = newItemCount;

    // Limit items if configured
    if (this.config.maxItems && newItemCount > this.config.maxItems) {
      this.limitItems();
    }

    // Auto-scroll if enabled and conditions are met
    if (this.config.autoScroll && itemsAdded && (this.state.isAtBottom || !this.state.userScrolled)) {
      this.scrollToBottom(this.config.smoothScroll);
    }

    // Update button visibility
    this.updateScrollButton();
  },

  limitItems() {
    // Remove oldest items to stay within limit
    const items = Array.from(this.el.children);
    const itemsToRemove = items.length - this.config.maxItems;

    for (let i = 0; i < itemsToRemove; i++) {
      if (items[i]) {
        items[i].remove();
      }
    }

    this.state.itemCount = this.config.maxItems;
  },

  scrollToBottom(smooth = true) {
    if (smooth && this.config.smoothScroll) {
      this.el.scrollTo({
        top: this.el.scrollHeight,
        behavior: 'smooth'
      });
    } else {
      this.el.scrollTop = this.el.scrollHeight;
    }

    // Update state
    this.state.isAtBottom = true;
    this.state.userScrolled = false;
    this.updateScrollButton();
  },

  // Public methods that can be called from LiveView
  handleEvent(event, payload) {
    switch (event) {
      case 'scroll_to_bottom':
        this.scrollToBottom(payload.smooth !== false);
        break;
      case 'toggle_auto_scroll':
        this.config.autoScroll = payload.enabled;
        break;
      case 'clear_events':
        this.el.innerHTML = '';
        this.state.itemCount = 0;
        this.scrollToBottom(false);
        break;
    }
  },

  destroyed() {

    // Clean up scroll button
    if (this.scrollButton) {
      this.scrollButton.remove();
    }
  }
};

// Resilience Score Chart Hook for Chaos Engineering Dashboard
Hooks.ResilienceChart = {
  mounted() {
    this.initChart();
    this.handleEvent('update-charts', (data) => {
      this.updateChart(data.scores);
    });
  },

  updated() {
    if (this.chart && this.el.dataset.scores) {
      const scores = JSON.parse(this.el.dataset.scores);
      this.updateChart(scores);
    }
  },

  initChart() {
    const ctx = this.el.getContext('2d');
    const scores = JSON.parse(this.el.dataset.scores || '[]');

    // Create labels (index numbers or time-based)
    const labels = scores.map((_, i) => i + 1);

    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: labels,
        datasets: [{
          label: 'ResilienceScore',
          data: scores,
          borderColor: 'rgb(59, 130, 246)',
          backgroundColor: 'rgba(59, 130, 246, 0.1)',
          borderWidth: 2,
          tension: 0.4,
          fill: true,
          pointRadius: 3,
          pointHoverRadius: 5
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          legend: {
            display: true,
            position: 'top'
          },
          tooltip: {
            mode: 'index',
            intersect: false,
            callbacks: {
              label: (context) => {
                const score = context.parsed.y;
                const grade = this.scoreToGrade(score);
                return `Score: ${score.toFixed(2)} (${grade})`;
              }
            }
          }
        },
        scales: {
          y: {
            beginAtZero: true,
            max: 100,
            title: {
              display: true,
              text: 'Score (0-100)'
            },
            grid: {
              color: 'rgba(0, 0, 0, 0.1)'
            },
            ticks: {
              callback: (value) => {
                // Add grade indicators
                if (value === 90) return '90 (Excellent)';
                if (value === 75) return '75 (Good)';
                if (value === 60) return '60 (Acceptable)';
                if (value === 40) return '40 (Poor)';
                return value;
              }
            }
          },
          x: {
            title: {
              display: true,
              text: 'Injection #'
            },
            grid: {
              color: 'rgba(0, 0, 0, 0.05)'
            }
          }
        },
        interaction: {
          mode: 'nearest',
          axis: 'x',
          intersect: false
        }
      }
    });
  },

  updateChart(newScores) {
    if (!this.chart || !newScores || newScores.length === 0) return;

    const labels = newScores.map((_, i) => i + 1);
    this.chart.data.labels = labels;
    this.chart.data.datasets[0].data = newScores;

    // Color code based on latest score
    const latestScore = newScores[newScores.length - 1];
    const color = this.getScoreColor(latestScore);
    this.chart.data.datasets[0].borderColor = color;
    this.chart.data.datasets[0].backgroundColor = color.replace('rgb', 'rgba').replace(')', ', 0.1)');

    this.chart.update('none'); // Update without animation for real-time feel
  },

  getScoreColor(score) {
    if (score >= 90) return 'rgb(34, 197, 94)';  // green-500
    if (score >= 75) return 'rgb(59, 130, 246)';  // blue-500
    if (score >= 60) return 'rgb(234, 179, 8)';   // yellow-500
    if (score >= 40) return 'rgb(249, 115, 22)';  // orange-500
    return 'rgb(239, 68, 68)';                    // red-500
  },

  scoreToGrade(score) {
    if (score >= 90) return 'Excellent';
    if (score >= 75) return 'Good';
    if (score >= 60) return 'Acceptable';
    if (score >= 40) return 'Poor';
    return 'Critical';
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  }
};

// Copy to clipboard functionality
window.addEventListener('prismatic:copy-text', (e) => {
  const text = e.detail.text;
  if (navigator.clipboard && navigator.clipboard.writeText) {
    navigator.clipboard.writeText(text).then(() => {
    }).catch(err => {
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
    } catch (err) {
    }
    document.body.removeChild(textarea);
  }
});

// ============================================================================
// REAL-TIME CHART.JS HOOKS FOR DASHBOARD ANALYTICS
// ============================================================================

// Operations Chart Hook - Real-time operations per second visualization
Hooks.OperationsChart = {
  mounted() {
    this.initializeChart();

    // Listen for real-time updates from LiveView
    this.handleEvent('update_operations', (data) => {
      this.updateOperationsData(data.operations);
    });
  },

  initializeChart() {
    const ctx = this.el.querySelector('canvas') || this.createCanvas();

    // Configure Chart.js for real-time operations display
    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: this.generateTimeLabels(),
        datasets: [{
          label: 'Operations/sec',
          data: new Array(30).fill(0), // Start with 30 data points
          borderColor: '#3B82F6',
          backgroundColor: 'rgba(59, 130, 246, 0.1)',
          borderWidth: 3,
          fill: true,
          tension: 0.4,
          pointRadius: 0,
          pointHoverRadius: 6,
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
            display: false
          },
          tooltip: {
            backgroundColor: 'rgba(0, 0, 0, 0.8)',
            titleColor: '#fff',
            bodyColor: '#fff',
            borderColor: '#3B82F6',
            borderWidth: 1,
            cornerRadius: 8,
            displayColors: false,
            callbacks: {
              label: function (context) {
                return `${context.parsed.y.toLocaleString()} ops/sec`;
              }
            }
          }
        },
        scales: {
          x: {
            display: false,
            grid: { display: false }
          },
          y: {
            beginAtZero: true,
            display: false,
            grid: { display: false }
          }
        },
        elements: {
          point: {
            hoverRadius: 8
          }
        },
        animation: {
          duration: 750,
          easing: 'easeInOutQuart'
        }
      }
    });
  },

  createCanvas() {
    const canvas = document.createElement('canvas');
    canvas.style.width = '100%';
    canvas.style.height = '100%';
    this.el.appendChild(canvas);
    return canvas;
  },

  generateTimeLabels() {
    const labels = [];
    const now = new Date();
    for (let i = 29; i >= 0; i--) {
      const time = new Date(now.getTime() - i * 2000); // 2-second intervals
      labels.push(time.toLocaleTimeString());
    }
    return labels;
  },

  updateOperationsData(newValue) {
    if (!this.chart) return;

    const data = this.chart.data.datasets[0].data;
    const labels = this.chart.data.labels;

    // Shift data and add new value
    data.shift();
    data.push(newValue);

    // Update time labels
    labels.shift();
    labels.push(new Date().toLocaleTimeString());

    // Update the chart
    this.chart.update('none'); // Smooth update without animation

  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  }
};

// Latency Chart Hook - Real-time latency visualization
Hooks.LatencyChart = {
  mounted() {
    this.initializeChart();

    // Listen for real-time updates from LiveView
    this.handleEvent('update_latency', (data) => {
      this.updateLatencyData(data.latency);
    });
  },

  initializeChart() {
    const ctx = this.el.querySelector('canvas') || this.createCanvas();

    // Configure Chart.js for real-time latency display
    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: this.generateTimeLabels(),
        datasets: [{
          label: 'Latency (ms)',
          data: new Array(30).fill(20), // Start with baseline 20ms
          borderColor: '#10B981',
          backgroundColor: 'rgba(16, 185, 129, 0.1)',
          borderWidth: 3,
          fill: true,
          tension: 0.4,
          pointRadius: 0,
          pointHoverRadius: 6,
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
            display: false
          },
          tooltip: {
            backgroundColor: 'rgba(0, 0, 0, 0.8)',
            titleColor: '#fff',
            bodyColor: '#fff',
            borderColor: '#10B981',
            borderWidth: 1,
            cornerRadius: 8,
            displayColors: false,
            callbacks: {
              label: function (context) {
                return `${context.parsed.y}ms latency`;
              }
            }
          }
        },
        scales: {
          x: {
            display: false,
            grid: { display: false }
          },
          y: {
            beginAtZero: true,
            display: false,
            grid: { display: false },
            suggestedMax: 100
          }
        },
        elements: {
          point: {
            hoverRadius: 8
          }
        },
        animation: {
          duration: 750,
          easing: 'easeInOutQuart'
        }
      }
    });
  },

  createCanvas() {
    const canvas = document.createElement('canvas');
    canvas.style.width = '100%';
    canvas.style.height = '100%';
    this.el.appendChild(canvas);
    return canvas;
  },

  generateTimeLabels() {
    const labels = [];
    const now = new Date();
    for (let i = 29; i >= 0; i--) {
      const time = new Date(now.getTime() - i * 2000); // 2-second intervals
      labels.push(time.toLocaleTimeString());
    }
    return labels;
  },

  updateLatencyData(newValue) {
    if (!this.chart) return;

    const data = this.chart.data.datasets[0].data;
    const labels = this.chart.data.labels;

    // Shift data and add new value
    data.shift();
    data.push(newValue);

    // Update time labels
    labels.shift();
    labels.push(new Date().toLocaleTimeString());

    // Update chart colors based on latency level
    const dataset = this.chart.data.datasets[0];
    if (newValue > 80) {
      dataset.borderColor = '#EF4444'; // Red for high latency
      dataset.backgroundColor = 'rgba(239, 68, 68, 0.1)';
    } else if (newValue > 40) {
      dataset.borderColor = '#F59E0B'; // Yellow for medium latency
      dataset.backgroundColor = 'rgba(245, 158, 11, 0.1)';
    } else {
      dataset.borderColor = '#10B981'; // Green for good latency
      dataset.backgroundColor = 'rgba(16, 185, 129, 0.1)';
    }

    // Update the chart
    this.chart.update('none'); // Smooth update without animation

  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  }
};

// Merge MCP Hooks into main Hooks object
Object.assign(Hooks, MCPHooks);

// Add OSINT Intelligence Dashboard hooks
Object.assign(Hooks, {
  IntelligenceActivityChart,
  EntityDistributionChart,
  MiniTrendChart,
  CSVDownload,
  ChartThemeToggle,
  ChartPerformanceMonitor
});

// Add System Command Center hooks
Object.assign(Hooks, {
  SystemResourcesChart,
  PerformanceTrendsChart,
  CommandTerminal,
  HealthGauges,
  AlertNotifications
});

// Add Agent Coordination Visualizer hooks
Object.assign(Hooks, {
  AgentNetworkVisualization
});


// Add Investigation Intelligence Platform hooks
Object.assign(Hooks, {
  InvestigationTimelineChart,
  EvidenceStatusChart
});

// Add Prompt Queue Dashboard hooks (A3: Export + Visualization)
Object.assign(Hooks, {
  DashboardQueueActivityChart,
  DashboardScoreTrendingChart
});

// Add A/B Results Sparkline hook (Mycelial Finish Pass #1)
Object.assign(Hooks, {
  Sparkline
});

// Dashboard sparkline (P1.3) — Chart.js mini, theme-token-driven.
// Distinct from legacy `Sparkline` (SVG, A/B test, hardcoded blue).
Object.assign(Hooks, {
  DashboardSparkline
});

// ChartVisualizer — Generic Chart.js hook (Dashboard POC, scales to 7 remaining hooks).
Object.assign(Hooks, {
  VisualizationChartJs: ChartVisualizer
});

// CytoscapeVisualizer — Generic Cytoscape.js graph hook (Dashboard Phase 2).
Object.assign(Hooks, {
  VisualizationCytoscape: CytoscapeVisualizer
});

// VisualizationP5 — Generic p5.js sketch hook (Dashboard Phase 2).
// Without this registration the merged Visualizations.P5Canvas component renders
// a phx-hook nothing answers, so the canvas stays empty.
Object.assign(Hooks, {
  VisualizationP5
});

// Add Mycelial Dashboard Heartbeat Chart hook (100% integration complete)
Object.assign(Hooks, {
  MycelialHeartbeatChart,
  Download
});

// Intelligence Dashboard chart hooks (Quality, Debt, Integration, Healing)
Object.assign(Hooks, {
  QualityPredictionChart,
  DebtVelocityChart,
  DebtTrendChart,
  IntegrationMapChart,
  LatencyHeatmapChart,
  HealingTimelineChart
});

// Generic Chart Hook for Flowbite Chart Container Component
Hooks.Chart = {
  mounted() {
    this.initChart();

    // Listen for chart updates from LiveView
    this.handleEvent("update_chart", ({ data, labels }) => {
      this.updateChart(data, labels);
    });
  },

  initChart() {
    const canvas = this.el.querySelector('canvas');
    if (!canvas) {
      return;
    }

    // Dead-render path may emit `data-chart-config="undefined"` when the LV
    // mount defers data loading to connected mount (e.g. enterprise/risk).
    // Skip silently on missing/invalid config; the connected LV will push
    // `update_chart` once real data lands.
    const rawConfig = this.el.dataset.chartConfig;
    if (!rawConfig || rawConfig === 'undefined' || rawConfig === 'null') {
      return;
    }

    let config;
    try {
      config = JSON.parse(rawConfig);
    } catch (_parseError) {
      return;
    }

    const ctx = canvas.getContext('2d');
    try {
      this.chart = new Chart(ctx, config);
    } catch (_chartError) {
      // Chart constructor failed (e.g. malformed config) — non-fatal.
    }
  },

  updateChart(data, labels) {
    if (!this.chart) {
      return;
    }

    try {
      if (labels && this.chart.data) {
        this.chart.data.labels = labels;
      }

      if (data && this.chart.data && this.chart.data.datasets) {
        this.chart.data.datasets[0].data = data;
      }

      this.chart.update();
    } catch (error) {
    }
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
      this.chart = null;
    }
  }
};

// Telemetry Metrics Hooks

Hooks.ViolationChart = {
  mounted() {
    this.initChart();

    // Listen for real-time chart updates from LiveView
    this.handleEvent('update-violation-chart', ({ data }) => {
      this.updateChart(data);
    });
  },

  initChart() {
    const canvas = this.el;
    if (!canvas) {
      return;
    }

    const ctx = canvas.getContext('2d');
    const trendData = JSON.parse(this.el.dataset.trend || '{"labels": [], "data": []}');

    try {
      this.chart = new Chart(ctx, {
        type: 'line',
        data: {
          labels: trendData.labels || [],
          datasets: [{
            label: 'Violations per Minute',
            data: trendData.data || [],
            borderColor: 'rgb(239, 68, 68)',
            backgroundColor: 'rgba(239, 68, 68, 0.1)',
            tension: 0.4,
            fill: true
          }]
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
            }
          },
          scales: {
            y: {
              beginAtZero: true,
              ticks: {
                stepSize: 1
              }
            }
          },
          interaction: {
            mode: 'nearest',
            axis: 'x',
            intersect: false
          }
        }
      });
    } catch (error) {
    }
  },

  updateChart(data) {
    if (!this.chart) {
      return;
    }

    try {
      if (data.labels) {
        this.chart.data.labels = data.labels;
      }
      if (data.data) {
        this.chart.data.datasets[0].data = data.data;
      }
      this.chart.update('none'); // Update without animation for real-time feel
    } catch (error) {
    }
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
      this.chart = null;
    }
  }
};

// Heartbeat Indicator Hook - The System Pulse
const HeartbeatIndicator = {
  mounted() {
    this.dot = this.el.querySelector(`#${this.el.id}-dot`);
    this.ring = this.el.querySelector(`#${this.el.id}-ring`);
    this.status = this.el.querySelector(`#${this.el.id}-status`);
    this.details = this.el.querySelector(`#${this.el.id}-details`);
    this.activeCount = this.el.querySelector(`#${this.el.id}-active-count`);
    this.latency = this.el.querySelector(`#${this.el.id}-latency`);

    this.society = this.el.dataset.society;
    this.lastHeartbeat = null;
    this.isAlive = false;

    // Initialize as inactive
    this.setSystemState('inactive', 'Waiting for system pulse...');

    // Monitor heartbeat timeout
    this.heartbeatTimeout = setInterval(() => {
      this.checkHeartbeatTimeout();
    }, 2000); // Check every 2 seconds

  },

  // Handle heartbeat events from Phoenix
  handleEvent(event, payload) {
    if (event === 'heartbeat') {
      this.updateFromHeartbeat(payload);
    } else if (event === 'step_started' || event === 'step_finished' || event === 'run_started') {
      this.animatePulse();
    }
  },

  updateFromHeartbeat(payload) {
    const timestamp = payload.ts || payload.timestamp;
    const agents = payload.agents || {};

    this.lastHeartbeat = new Date(timestamp);
    this.isAlive = true;

    // Filter agents by society if specified
    const relevantAgents = this.society ?
      Object.entries(agents).filter(([_, agentData]) =>
        agentData.society === this.society
      ) : Object.entries(agents);

    const activeCount = relevantAgents.filter(([_, agentData]) =>
      agentData.status === 'active' || agentData.status === 'active'
    ).length;

    const totalAgents = relevantAgents.length;

    // Calculate average latency if available
    const latencies = relevantAgents
      .map(([_, agentData]) => agentData.avg_latency_ms)
      .filter(lat => lat && lat > 0);
    const avgLatency = latencies.length > 0 ?
      Math.round(latencies.reduce((sum, lat) => sum + lat, 0) / latencies.length) : 0;

    // Update UI based on activity
    if (activeCount > 0) {
      this.setSystemState('active', `${activeCount} agent${activeCount === 1 ? '' : 's'} working`);
      this.animatePulse();
    } else if (totalAgents > 0) {
      this.setSystemState('idle', `${totalAgents} agent${totalAgents === 1 ? '' : 's'} ready`);
    } else {
      this.setSystemState('idle', 'System ready');
    }

    // Update details
    const timeStr = this.lastHeartbeat.toLocaleTimeString();
    if (this.details) {
      this.details.textContent = `Last pulse: ${timeStr}`;
    }

    // Update metrics if detailed view
    if (this.activeCount) {
      this.activeCount.textContent = activeCount.toString();
    }
    if (this.latency && avgLatency > 0) {
      this.latency.textContent = `${avgLatency}ms`;
    }
  },

  setSystemState(state, statusText) {
    const colors = {
      active: '#10b981',    // green-500
      idle: '#6b7280',      // gray-500
      inactive: '#ef4444',  // red-500
      error: '#f59e0b'      // amber-500
    };

    if (this.dot) {
      this.dot.style.backgroundColor = colors[state] || colors.inactive;
    }

    if (this.status) {
      this.status.textContent = statusText;
    }

    // Add pulsing class for active state
    if (state === 'active') {
      if (this.dot && this.dot.classList) {
        this.dot.classList.add('animate-pulse');
      }
    } else {
      if (this.dot && this.dot.classList) {
        this.dot.classList.remove('animate-pulse');
      }
    }
  },

  animatePulse() {
    if (!this.ring) return;

    // Reset animation
    this.ring.style.animation = 'none';
    this.ring.offsetHeight; // Trigger reflow

    // Start pulse animation
    this.ring.style.animation = 'heartbeat-pulse 0.6s ease-out';

    // Clear animation after completion
    setTimeout(() => {
      if (this.ring) {
        this.ring.style.animation = 'none';
      }
    }, 600);
  },

  checkHeartbeatTimeout() {
    const now = new Date();
    const timeoutThreshold = 3000; // 3 seconds without heartbeat = timeout

    if (this.lastHeartbeat && (now - this.lastHeartbeat) > timeoutThreshold) {
      if (this.isAlive) {
        this.isAlive = false;
        this.setSystemState('error', 'Heartbeat lost');
        if (this.details) {
          this.details.textContent = 'System may be unresponsive';
        }
      }
    } else if (!this.lastHeartbeat && this.isAlive === false) {
      // Still waiting for first heartbeat - this is normal on startup
      this.setSystemState('inactive', 'Initializing system...');
    }
  },

  destroyed() {
    if (this.heartbeatTimeout) {
      clearInterval(this.heartbeatTimeout);
    }
  }
};

// Add CSS for pulse animation
const style = document.createElement('style');
style.textContent = `
  @keyframes heartbeat-pulse {
    0% {
      transform: scale(1);
      opacity: 1;
    }
    50% {
      transform: scale(1.8);
      opacity: 0.3;
    }
    100% {
      transform: scale(2.2);
      opacity: 0;
    }
  }

  .heartbeat-ring {
    pointer-events: none;
  }

  .heartbeat-dot {
    box-shadow: 0 0 0 rgba(16, 185, 129, 0.4);
    transition: box-shadow 0.3s ease;
  }

  .heartbeat-dot.animate-pulse {
    box-shadow: 0 0 8px rgba(16, 185, 129, 0.6);
  }
`;
document.head.appendChild(style);

// Add to hooks
Hooks.HeartbeatIndicator = HeartbeatIndicator;

// Add Society Chat hooks
Hooks.AutoScroll = SocietyChatHooks.AutoScroll;
Hooks.CommandInput = SocietyChatHooks.CommandInput;
Hooks.MessageNotifications = SocietyChatHooks.MessageNotifications;
Hooks.ProgressVisualization = SocietyChatHooks.ProgressVisualization;
Hooks.AgentStatusIndicator = SocietyChatHooks.AgentStatus;

// Add Czech Crawler Chart hooks
Hooks.EntityTimelineChart = CzechCrawlerCharts.EntityTimelineChart;
Hooks.SourceActivityChart = CzechCrawlerCharts.SourceActivityChart;
Hooks.RateLimitGaugeChart = CzechCrawlerCharts.RateLimitGaugeChart;
Hooks.ProcessingPerformanceChart = CzechCrawlerCharts.ProcessingPerformanceChart;

// Add Streaming Chat hooks for real-time LLM streaming
Hooks.StreamingResponse = StreamingChatHooks.StreamingResponse;
Hooks.StreamingIndicator = StreamingChatHooks.StreamingIndicator;
Hooks.StreamingStopButton = StreamingChatHooks.StreamingStopButton;
Hooks.ChatStreamingContainer = StreamingChatHooks.ChatStreamingContainer;
Hooks.TypewriterEffect = StreamingChatHooks.TypewriterEffect;

// HAWKEYE Chart Hooks - Visitor Intelligence visualization
Hooks.HawkeyeLineChart = HawkeyeLineChart;
Hooks.HawkeyePieChart = HawkeyePieChart;
Hooks.HawkeyeDoughnutChart = HawkeyeDoughnutChart;
Hooks.IntentGauge = IntentGauge;
Hooks.SessionTimelineChart = SessionTimelineChart;

// Advanced Table System Hooks - Labs Data Analysis with enhanced features
Hooks.AdvancedTable = AdvancedTable;
Hooks.DataChart = DataChart;
Hooks.DataGrid = DataGrid;
Hooks.TableExport = TableExport;
Hooks.TableCollaboration = TableCollaboration;

// Billing Usage Chart Hook - Real-time billing metrics visualization
Hooks.UsageChart = {
  mounted() {
    this.initializeChart();

    // Listen for real-time updates from LiveView
    this.handleEvent('update_usage_chart', (data) => {
      this.updateUsageData(data);
    });
  },

  initializeChart() {
    const ctx = this.el.getContext('2d');

    // Configure Chart.js for real-time usage display
    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: this.generateTimeLabels(),
        datasets: [
          {
            label: 'API Calls',
            data: new Array(24).fill(0), // 24 hours of data
            borderColor: '#3B82F6',
            backgroundColor: 'rgba(59, 130, 246, 0.1)',
            borderWidth: 2,
            fill: true,
            tension: 0.4,
            pointRadius: 3,
            pointHoverRadius: 6,
          },
          {
            label: 'Storage (GB)',
            data: new Array(24).fill(0),
            borderColor: '#10B981',
            backgroundColor: 'rgba(16, 185, 129, 0.1)',
            borderWidth: 2,
            fill: true,
            tension: 0.4,
            pointRadius: 3,
            pointHoverRadius: 6,
          },
          {
            label: 'Investigations',
            data: new Array(24).fill(0),
            borderColor: '#8B5CF6',
            backgroundColor: 'rgba(139, 92, 246, 0.1)',
            borderWidth: 2,
            fill: true,
            tension: 0.4,
            pointRadius: 3,
            pointHoverRadius: 6,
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
        plugins: {
          legend: {
            display: true,
            position: 'top',
            labels: {
              color: 'rgb(107, 114, 128)',
              font: { family: 'Inter, sans-serif', size: 12 },
              usePointStyle: true
            }
          },
          tooltip: {
            backgroundColor: 'rgba(17, 24, 39, 0.9)',
            titleColor: 'rgb(243, 244, 246)',
            bodyColor: 'rgb(209, 213, 219)',
            borderColor: 'rgba(75, 85, 99, 0.5)',
            borderWidth: 1,
            cornerRadius: 8,
            mode: 'index',
            intersect: false,
            callbacks: {
              label: function (context) {
                const label = context.dataset.label;
                const value = context.parsed.y;

                if (label === 'Storage (GB)') {
                  return `${label}: ${value.toFixed(2)} GB`;
                } else if (label === 'API Calls') {
                  return `${label}: ${value.toLocaleString()}`;
                } else {
                  return `${label}: ${value}`;
                }
              }
            }
          }
        },
        scales: {
          x: {
            display: true,
            grid: {
              color: 'rgba(75, 85, 99, 0.1)',
              drawBorder: false
            },
            ticks: {
              color: 'rgb(107, 114, 128)',
              font: { size: 11 }
            }
          },
          y: {
            beginAtZero: true,
            display: true,
            grid: {
              color: 'rgba(75, 85, 99, 0.1)',
              drawBorder: false
            },
            ticks: {
              color: 'rgb(107, 114, 128)',
              font: { size: 11 },
              callback: function (value, index, values) {
                // Format Y-axis labels based on scale
                if (value >= 1000000) {
                  return (value / 1000000).toFixed(1) + 'M';
                } else if (value >= 1000) {
                  return (value / 1000).toFixed(1) + 'k';
                } else {
                  return value.toString();
                }
              }
            }
          }
        },
        elements: {
          point: {
            hoverRadius: 8
          }
        },
        animation: {
          duration: 750,
          easing: 'easeInOutQuart'
        }
      }
    });

    // Initialize with current usage data from the LiveView assigns
    this.loadInitialData();
  },

  generateTimeLabels() {
    const labels = [];
    const now = new Date();
    for (let i = 23; i >= 0; i--) {
      const time = new Date(now.getTime() - i * 3600000); // 1-hour intervals
      labels.push(time.getHours().toString().padStart(2, '0') + ':00');
    }
    return labels;
  },

  loadInitialData() {
    // Generate realistic mock data for the past 24 hours
    // In real implementation, this would come from the server
    const apiCalls = this.generateMockUsageData(50, 500, 24);
    const storage = this.generateMockUsageData(2.0, 2.5, 24);
    const investigations = this.generateMockUsageData(1, 5, 24);

    this.chart.data.datasets[0].data = apiCalls;
    this.chart.data.datasets[1].data = storage;
    this.chart.data.datasets[2].data = investigations;
    this.chart.update('none');
  },

  generateMockUsageData(min, max, hours) {
    const data = [];
    const now = Date.now();

    for (let i = 0; i < hours; i++) {
      // Create realistic usage patterns with daily cycles
      const hourOfDay = new Date(now - (hours - i - 1) * 3600000).getHours();
      const activityMultiplier = this.getDailyActivityMultiplier(hourOfDay);

      const baseValue = min + Math.random() * (max - min);
      const value = baseValue * activityMultiplier;
      data.push(Math.round(value * 100) / 100);
    }

    return data;
  },

  getDailyActivityMultiplier(hour) {
    // Simulate realistic daily usage patterns
    // Lower activity during night hours, higher during business hours
    if (hour >= 1 && hour <= 6) {
      return 0.2; // Low activity at night
    } else if (hour >= 7 && hour <= 9) {
      return 0.7; // Morning ramp up
    } else if (hour >= 10 && hour <= 16) {
      return 1.0; // Peak business hours
    } else if (hour >= 17 && hour <= 19) {
      return 0.8; // Evening wind down
    } else {
      return 0.4; // Night activity
    }
  },

  updateUsageData(data) {
    if (!this.chart) return;

    // Update with real-time data from LiveView
    const { api_calls, storage_gb, investigations, timestamp } = data;

    // Get current hour label
    const now = new Date(timestamp || Date.now());
    const hourLabel = now.getHours().toString().padStart(2, '0') + ':00';

    // Shift data and add new values
    const datasets = this.chart.data.datasets;
    const labels = this.chart.data.labels;

    // Add new data points
    datasets[0].data.shift(); // API calls
    datasets[0].data.push(api_calls || 0);

    datasets[1].data.shift(); // Storage
    datasets[1].data.push(storage_gb || 0);

    datasets[2].data.shift(); // Investigations
    datasets[2].data.push(investigations || 0);

    // Update time labels
    labels.shift();
    labels.push(hourLabel);

    // Update the chart
    this.chart.update('none'); // Smooth update without animation

  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  }
};

// File Download Hook - Triggers browser download of file content
Hooks.FileDownload = {
  mounted() {
    this.handleEvent("download_file", ({ content, filename, mime_type }) => {
      // Create blob from content
      const blob = new Blob([content], { type: mime_type });

      // Create download link
      const url = window.URL.createObjectURL(blob);
      const a = document.createElement('a');
      a.style.display = 'none';
      a.href = url;
      a.download = filename;

      // Trigger download
      document.body.appendChild(a);
      a.click();

      // Cleanup
      window.URL.revokeObjectURL(url);
      document.body.removeChild(a);

    });
  }
};

// Print Report Hook - Opens print dialog for PDF export
Hooks.PrintReport = {
  mounted() {
    this.handleEvent("print_report", () => {
      // Add print-specific styles temporarily
      const style = document.createElement('style');
      style.id = 'print-styles';
      style.textContent = `
        @media print {
          /* Hide navigation and non-essential elements */
          nav, header, footer, .no-print, [data-dropdown-container] { display: none !important; }
          /* Ensure main content fills the page */
          main, .print-content { width: 100% !important; margin: 0 !important; padding: 0 !important; }
          /* Force white background for print */
          body { background: white !important; }
          .dark\\:bg-gray-800, .dark\\:bg-gray-900 { background: white !important; }
          .dark\\:text-white, .dark\\:text-gray-300 { color: black !important; }
        }
      `;
      document.head.appendChild(style);

      // Trigger print dialog
      window.print();

      // Remove print styles after printing
      setTimeout(() => {
        const printStyle = document.getElementById('print-styles');
        if (printStyle) {
          printStyle.remove();
        }
      }, 1000);

    });
  }
};

// ============================================================================
// VISITOR INTELLIGENCE TRACKER HOOK - ARCHER SUPREME HARDENED
// ============================================================================
//
// Production-grade hook with:
// - Race condition protection (multiple retry strategies)
// - Reconnection resilience (automatic data resync)
// - Graceful degradation (fallback mechanisms)
// - Comprehensive error handling
// - Event deduplication
// - Memory leak prevention
// ============================================================================

Hooks.VisitorTrackerHook = {
  // Track internal state
  _initialized: false,
  _dataSent: false,
  _retryCount: 0,
  _maxRetries: 8,
  _retryIntervals: [100, 250, 500, 750, 1000, 1500, 2000, 3000], // Progressive backoff - extended for comprehensive fingerprinting
  _eventListeners: [],
  _timeouts: [],

  mounted() {
    try {
      // Store reference for external access
      this.el._phxHook = this;
      this._initialized = true;
      this._dataSent = false;
      this._retryCount = 0;

      // Setup event listener with cleanup tracking
      this._trackerReadyHandler = (e) => {
        if (e && e.detail) {
          this.trackerReady(e.detail.visitorId, e.detail.fingerprint);
        }
      };
      this.el.addEventListener('tracker-ready', this._trackerReadyHandler);
      this._eventListeners.push(['tracker-ready', this._trackerReadyHandler]);

      // Setup global event listener for late-loading tracker scripts
      this._globalTrackerHandler = (e) => {
        if (e && e.detail && this._initialized && !this._dataSent) {
          this.trackerReady(e.detail.visitorId, e.detail.fingerprint);
        }
      };
      window.addEventListener('prismatic-tracker-ready', this._globalTrackerHandler);
      this._eventListeners.push(['prismatic-tracker-ready', this._globalTrackerHandler, window]);

      // Start progressive data check with backoff
      this.startDataCheckSequence();

    } catch (error) {
      // Attempt recovery
      this.attemptRecovery();
    }
  },

  // Handle LiveView reconnection - critical for SPA navigation
  reconnected() {
    this._dataSent = false; // Allow resend on reconnect
    this._retryCount = 0;
    this.startDataCheckSequence();
  },

  // Progressive data check with exponential backoff
  startDataCheckSequence() {
    this.clearPendingTimeouts();
    this._retryCount = 0;
    this.scheduleDataCheck();
  },

  scheduleDataCheck() {
    if (!this._initialized || this._dataSent) return;
    if (this._retryCount >= this._maxRetries) {
      return;
    }

    const delay = this._retryIntervals[Math.min(this._retryCount, this._retryIntervals.length - 1)];
    const timeoutId = setTimeout(() => {
      this.checkAndSendData();
    }, delay);
    this._timeouts.push(timeoutId);
    this._retryCount++;
  },

  // Clear all pending timeouts to prevent memory leaks
  clearPendingTimeouts() {
    this._timeouts.forEach(id => clearTimeout(id));
    this._timeouts = [];
  },

  // Check for visitor data and send to LiveView
  checkAndSendData() {
    if (!this._initialized || this._dataSent) return;

    try {
      // Check multiple data sources (redundancy)
      const visitorData = this.getVisitorData();

      if (visitorData && visitorData.visitorId) {
        this.trackerReady(visitorData.visitorId, visitorData.fingerprint);
      } else {
        // Schedule next retry
        this.scheduleDataCheck();
      }
    } catch (error) {
      this.scheduleDataCheck();
    }
  },

  // Get visitor data from multiple sources (resilient)
  getVisitorData() {
    // Priority 1: Global __visitorData object
    if (window.__visitorData && window.__visitorData.visitorId) {
      return window.__visitorData;
    }

    // Priority 2: PrismaticVisitorTracker global
    if (window.PrismaticVisitorTracker && typeof window.PrismaticVisitorTracker.getVisitorId === 'function') {
      try {
        const visitorId = window.PrismaticVisitorTracker.getVisitorId();
        const fingerprint = typeof window.PrismaticVisitorTracker.getFingerprint === 'function'
          ? window.PrismaticVisitorTracker.getFingerprint()
          : null;
        if (visitorId) {
          const sessionId = typeof window.PrismaticVisitorTracker.getSessionId === 'function'
            ? window.PrismaticVisitorTracker.getSessionId()
            : null;
          return { visitorId, fingerprint, sessionId };
        }
      } catch (e) {
        // Silently continue to next source
      }
    }

    // Priority 3: LocalStorage fallback
    try {
      const storedVisitorId = localStorage.getItem('pvi_visitor_id');
      if (storedVisitorId) {
        return {
          visitorId: storedVisitorId,
          fingerprint: null,
          sessionId: sessionStorage.getItem('pvi_session_id')
        };
      }
    } catch (e) {
      // Storage access blocked
    }

    // Priority 4: Data attributes on element
    const dataVisitorId = this.el.dataset && this.el.dataset.visitorId;
    if (dataVisitorId) {
      return { visitorId: dataVisitorId, fingerprint: null };
    }

    return null;
  },

  // Called when tracker is ready with data (deduplicated)
  trackerReady(visitorId, fingerprint) {
    if (!this._initialized) {
      return;
    }

    if (!visitorId) {
      return;
    }

    // Prevent duplicate sends
    if (this._dataSent && this._lastVisitorId === visitorId) {
      return;
    }

    try {
      this.pushEvent('tracker_ready', {
        visitor_id: visitorId,
        fingerprint: this.sanitizeFingerprint(fingerprint)
      });

      this._dataSent = true;
      this._lastVisitorId = visitorId;
      this.clearPendingTimeouts();

    } catch (error) {
      this._dataSent = false; // Allow retry
    }
  },

  // Sanitize fingerprint data before sending
  sanitizeFingerprint(fingerprint) {
    if (!fingerprint) return null;

    try {
      // Ensure it's a plain object and remove any circular references
      const sanitized = JSON.parse(JSON.stringify(fingerprint));

      // Validate expected structure
      return {
        hash: sanitized.hash || null,
        entropy: typeof sanitized.entropy === 'number' ? sanitized.entropy : 0,
        components: typeof sanitized.components === 'object' ? sanitized.components : {}
      };
    } catch (e) {
      return null;
    }
  },

  // Send test event with error handling
  sendTestEvent() {
    const visitorData = this.getVisitorData();
    if (!visitorData || !visitorData.visitorId) {
      return Promise.resolve(false);
    }

    const event = {
      visitor_id: visitorData.visitorId,
      session_id: visitorData.sessionId || 'unknown',
      event_type: 'test_click',
      timestamp: new Date().toISOString()
    };

    return fetch('/api/v1/visitor-intelligence/beacon', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(event)
    })
      .then(response => {
        if (!response.ok) {
          throw new Error(`HTTP ${response.status}`);
        }
        return response.json();
      })
      .then(data => {
        if (this._initialized) {
          this.pushEvent('event_sent', {});
        }
        return true;
      })
      .catch(error => {
        return false;
      });
  },

  // Attempt recovery from errors
  attemptRecovery() {
    this._initialized = true;
    this._dataSent = false;
    this._retryCount = 0;

    // Delay recovery to allow DOM to stabilize
    setTimeout(() => {
      if (this.el && this.el._phxHook === this) {
        this.startDataCheckSequence();
      }
    }, 100);
  },

  // Cleanup on destroy - prevent memory leaks
  destroyed() {
    this._initialized = false;

    // Clear all timeouts
    this.clearPendingTimeouts();

    // Remove all event listeners
    this._eventListeners.forEach(([event, handler, target]) => {
      const el = target || this.el;
      if (el && typeof el.removeEventListener === 'function') {
        try {
          el.removeEventListener(event, handler);
        } catch (e) {
          // Ignore cleanup errors
        }
      }
    });
    this._eventListeners = [];

    // Clear hook reference
    if (this.el && this.el._phxHook === this) {
      this.el._phxHook = null;
    }
  }
};

// ============================================================================
// Universal Chart.js Hook for Analytics Dashboard
// Implements PLAT-STEROID5-026: Chart.js hook [priority:high]
// ============================================================================

const ChartJS = {
  mounted() {
    this.initChart();
  },

  updated() {
    this.destroyChart();
    this.initChart();
  },

  destroyed() {
    this.destroyChart();
  },

  initChart() {
    try {
      const chartType = this.el.dataset.chartType;
      const chartData = JSON.parse(this.el.dataset.chartData || '{}');
      const chartOptions = JSON.parse(this.el.dataset.chartOptions || '{}');

      // Default options for responsive design and dark mode
      const defaultOptions = {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          legend: {
            position: 'top',
            labels: {
              color: document.documentElement.classList.contains('dark') ? '#E5E7EB' : '#374151'
            }
          },
          title: {
            display: !!(chartOptions.title && chartOptions.title.text),
            text: (chartOptions.title && chartOptions.title.text) || '',
            color: document.documentElement.classList.contains('dark') ? '#F9FAFB' : '#1F2937'
          }
        },
        scales: this.getScaleConfig(chartType)
      };

      // Merge options
      const finalOptions = this.deepMerge(defaultOptions, chartOptions);

      // Create chart
      this.chart = new Chart(this.el, {
        type: chartType,
        data: chartData,
        options: finalOptions
      });

    } catch (error) {
    }
  },

  destroyChart() {
    if (this.chart) {
      try {
        this.chart.destroy();
        this.chart = null;
      } catch (error) {
      }
    }
  },

  getScaleConfig(chartType) {
    const isDark = document.documentElement.classList.contains('dark');
    const gridColor = isDark ? '#374151' : '#E5E7EB';
    const tickColor = isDark ? '#9CA3AF' : '#6B7280';

    // Return appropriate scale config based on chart type
    if (['pie', 'doughnut', 'polarArea'].includes(chartType)) {
      return {}; // No scales for radial charts
    }

    return {
      x: {
        grid: {
          color: gridColor,
          borderColor: gridColor
        },
        ticks: {
          color: tickColor
        }
      },
      y: {
        grid: {
          color: gridColor,
          borderColor: gridColor
        },
        ticks: {
          color: tickColor
        }
      }
    };
  },

  deepMerge(target, source) {
    const output = Object.assign({}, target);
    if (this.isObject(target) && this.isObject(source)) {
      Object.keys(source).forEach(key => {
        if (this.isObject(source[key])) {
          if (!(key in target))
            Object.assign(output, { [key]: source[key] });
          else
            output[key] = this.deepMerge(target[key], source[key]);
        } else {
          Object.assign(output, { [key]: source[key] });
        }
      });
    }
    return output;
  },

  isObject(item) {
    return (item && typeof item === 'object' && !Array.isArray(item));
  }
};

// Add ChartJS hook to exports
Hooks.ChartJS = ChartJS;

// ============================================================================
// D3.js Heatmap Hook for Analytics Visualization
// Implements PLAT-STEROID5-028: D3.js heatmap [priority:medium]
// ============================================================================

const D3Heatmap = {
  mounted() {
    this.renderHeatmap();
  },

  updated() {
    this.clearHeatmap();
    this.renderHeatmap();
  },

  destroyed() {
    this.clearHeatmap();
  },

  renderHeatmap() {
    // d3 loaded dynamically by app.js - resolve from window at call time
    const d3 = window.d3;
    if (!d3) {
      this.renderFallback();
      return;
    }

    try {
      const data = JSON.parse(this.el.dataset.heatmapData || '[]');
      const config = JSON.parse(this.el.dataset.heatmapConfig || '{}');

      const margin = { top: 50, right: 50, bottom: 50, left: 50 };
      const width = (config.width || 600) - margin.left - margin.right;
      const height = (config.height || 400) - margin.top - margin.bottom;

      // Clear existing content
      d3.select(this.el).selectAll("*").remove();

      // Create SVG
      const svg = d3.select(this.el)
        .append("svg")
        .attr("width", width + margin.left + margin.right)
        .attr("height", height + margin.top + margin.bottom);

      const g = svg.append("g")
        .attr("transform", `translate(${margin.left},${margin.top})`);

      // Process data
      const { processedData, xDomain, yDomain, colorDomain } = this.processHeatmapData(data);

      // Create scales
      const xScale = d3.scaleBand()
        .domain(xDomain)
        .range([0, width])
        .padding(0.1);

      const yScale = d3.scaleBand()
        .domain(yDomain)
        .range([height, 0])
        .padding(0.1);

      const colorScale = d3.scaleSequential(d3.interpolateViridis)
        .domain(colorDomain);

      // Create cells
      g.selectAll(".heatmap-cell")
        .data(processedData)
        .enter().append("rect")
        .attr("class", "heatmap-cell")
        .attr("x", d => xScale(d.x))
        .attr("y", d => yScale(d.y))
        .attr("width", xScale.bandwidth())
        .attr("height", yScale.bandwidth())
        .attr("fill", d => colorScale(d.value))
        .attr("opacity", 0)
        .on("mouseover", (event, d) => {
          // Tooltip on hover
          const tooltip = d3.select("body").append("div")
            .attr("class", "heatmap-tooltip")
            .style("opacity", 0)
            .style("position", "absolute")
            .style("background", "rgba(0,0,0,0.8)")
            .style("color", "white")
            .style("padding", "10px")
            .style("border-radius", "5px")
            .style("pointer-events", "none");

          tooltip.transition()
            .duration(200)
            .style("opacity", 0.9);

          tooltip.html(`X: ${d.x}<br/>Y: ${d.y}<br/>Value: ${d.value}`)
            .style("left", (event.pageX + 10) + "px")
            .style("top", (event.pageY - 28) + "px");
        })
        .on("mouseout", () => {
          d3.selectAll(".heatmap-tooltip").remove();
        })
        .transition()
        .duration(1000)
        .attr("opacity", 1);

      // Add axes
      g.append("g")
        .attr("transform", `translate(0,${height})`)
        .call(d3.axisBottom(xScale));

      g.append("g")
        .call(d3.axisLeft(yScale));

    } catch (error) {
      this.renderFallback();
    }
  },

  processHeatmapData(data) {
    if (!Array.isArray(data) || data.length === 0) {
      // Generate sample data if none provided
      data = this.generateSampleData();
    }

    const xDomain = [...new Set(data.map(d => d.x))].sort();
    const yDomain = [...new Set(data.map(d => d.y))].sort();
    const values = data.map(d => d.value);
    const colorDomain = [Math.min(...values), Math.max(...values)];

    return {
      processedData: data,
      xDomain,
      yDomain,
      colorDomain
    };
  },

  generateSampleData() {
    const data = [];
    const hours = ['00', '06', '12', '18'];
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

    hours.forEach(hour => {
      days.forEach(day => {
        data.push({
          x: hour,
          y: day,
          value: Math.floor(Math.random() * 100)
        });
      });
    });

    return data;
  },

  renderFallback() {
    // Simple CSS grid fallback when D3.js is not available
    this.el.innerHTML = `
      <div class="grid grid-cols-4 gap-1 p-4">
        ${Array.from({ length: 28 }, (_, i) =>
      `<div class="w-8 h-8 bg-blue-${200 + (i % 4) * 100} rounded opacity-${70 + (i % 3) * 10}"></div>`
    ).join('')}
      </div>
      <div class="text-center text-sm text-gray-500 mt-2">
        Heatmap visualization (D3.js fallback)
      </div>
    `;
  },

  clearHeatmap() {
    const d3 = window.d3;
    if (d3) {
      d3.select(this.el).selectAll("*").remove();
    } else {
      this.el.innerHTML = '';
    }
  }
};

// Add D3Heatmap hook to exports
Hooks.D3Heatmap = D3Heatmap;

// DD Entity Graph - Interactive Cytoscape.js visualization (lazy loaded)
//
// The lazy-load wrapper proxies the lifecycle callbacks AND copies every
// custom helper method (renderGraph, removeTooltip, showTooltip, runLayout,
// setupInteractions, ...) onto the wrapper hook instance. Without this copy,
// `this.removeTooltip()` etc. throw `TypeError: ... is not a function` because
// Phoenix LiveView's ViewHook only carries the instance properties the wrapper
// declared, not the methods on the lazily-imported module.
Hooks.DDEntityGraph = {
  mounted() {
    this.el.textContent = 'Loading graph...';
    loadDDEntityGraph().then(() => {
      if (!DDEntityGraph) return;
      // Copy every method (lifecycle + helpers) from the user hook onto this
      // wrapper instance. After this, `this.renderGraph`, `this.removeTooltip`,
      // `this.runLayout`, etc. all resolve to the real implementations, and
      // subsequent updated()/destroyed() invocations from Phoenix go straight
      // to the user implementations (replacing the proxy bodies below).
      for (const key in DDEntityGraph) {
        if (Object.prototype.hasOwnProperty.call(DDEntityGraph, key)
            && typeof DDEntityGraph[key] === 'function') {
          this[key] = DDEntityGraph[key];
        }
      }
      this.mounted();
    }).catch(() => {
      this.el.textContent = 'Graph unavailable';
      this.el.className = 'text-center p-4 text-gray-400';
    });
  },
  updated() {
    // Reached only if the lazy load has not completed yet; once mounted's
    // .then runs, this.updated is replaced with the user implementation.
    if (DDEntityGraph && DDEntityGraph.updated) {
      DDEntityGraph.updated.call(this);
    }
  },
  destroyed() {
    // Same fallback as updated() — guards the pre-load destroy edge case.
    if (DDEntityGraph && DDEntityGraph.destroyed) {
      DDEntityGraph.destroyed.call(this);
    }
  }
};

// DD Markdown Content - Mermaid diagrams + syntax highlighting
import { DDMarkdownContent } from './hooks/dd-markdown.js';
Hooks.DDMarkdownContent = DDMarkdownContent;

// Git Commit Browser hooks
Hooks.CommitMarkdownRenderer = CommitMarkdownRenderer;
Hooks.CopyToClipboardHook = CopyToClipboardHook;

// Enterprise Dashboard hooks
Hooks.EnterpriseChart = EnterpriseHooks.EnterpriseChart;

// Enhanced ChartJs hook with real-time streaming and smooth animations
Hooks.ChartJs = {
  mounted() {
    const chartType = this.el.dataset.chartType || 'line';
    const chartData = JSON.parse(this.el.dataset.chartData || '{"labels": [], "datasets": []}');
    const isDark = document.documentElement && document.documentElement.classList.contains('dark');
    const streaming = this.el.dataset.streaming === 'true';
    const animationMode = this.el.dataset.animationMode || 'smooth'; // 'smooth', 'fast', 'none'
    const maxDataPoints = parseInt(this.el.dataset.maxDataPoints) || 50;
    const updateInterval = parseInt(this.el.dataset.updateInterval) || 1000;

    // Real-time streaming configuration
    this.streaming = streaming;
    this.maxDataPoints = maxDataPoints;
    this.updateInterval = updateInterval;
    this.animationConfig = this.getAnimationConfig(animationMode);

    // Create Chart.js instance with enhanced options
    this.chart = new Chart(this.el, {
      type: chartType,
      data: chartData,
      options: {
        responsive: true,
        maintainAspectRatio: false,
        interaction: {
          mode: 'nearest',
          intersect: false,
        },
        animation: this.animationConfig,
        plugins: {
          legend: {
            labels: {
              color: isDark ? '#D1D5DB' : '#374151',
              usePointStyle: true,
              padding: 20
            }
          },
          tooltip: {
            backgroundColor: isDark ? '#1F2937' : '#FFFFFF',
            titleColor: isDark ? '#F9FAFB' : '#111827',
            bodyColor: isDark ? '#D1D5DB' : '#374151',
            borderColor: isDark ? '#374151' : '#D1D5DB',
            borderWidth: 1,
            cornerRadius: 8,
            displayColors: true,
            callbacks: {
              // Enhanced tooltip formatting
              title: (context) => {
                const title = context[0].label;
                const timestamp = new Date().toLocaleTimeString();
                return `${title} (${timestamp})`;
              },
              label: (context) => {
                const label = context.dataset.label || '';
                const value = typeof context.parsed.y === 'number'
                  ? context.parsed.y.toLocaleString()
                  : context.parsed.y;
                return `${label}: ${value}`;
              }
            }
          }
        },
        scales: this.getScalesConfig(chartType, isDark),
        // Real-time streaming options
        ...(streaming && {
          onHover: (event, activeElements) => {
            if (activeElements.length > 0) {
              this.pauseStreaming();
            } else {
              this.resumeStreaming();
            }
          }
        })
      }
    });

    // Initialize real-time streaming if enabled
    if (streaming) {
      this.initializeStreaming();
    }

    // Listen for theme changes
    this.themeObserver = new MutationObserver(() => {
      this.updateTheme();
    });
    this.themeObserver.observe(document.documentElement, {
      attributes: true,
      attributeFilter: ['class']
    });
  },

  updated() {
    if (this.chart) {
      const newChartData = JSON.parse(this.el.dataset.chartData || '{"labels": [], "datasets": []}');
      const animationMode = this.el.dataset.animationMode || 'smooth';

      // Update animation configuration if changed
      this.animationConfig = this.getAnimationConfig(animationMode);
      this.chart.options.animation = this.animationConfig;

      // Smart data update - only animate if data actually changed
      const dataChanged = JSON.stringify(this.chart.data) !== JSON.stringify(newChartData);

      if (dataChanged) {
        if (this.streaming) {
          // For streaming charts, add new data points smoothly
          this.addDataPoint(newChartData);
        } else {
          // For static charts, replace data with animation
          this.chart.data = newChartData;
          this.chart.update(animationMode === 'none' ? 'none' : 'resize');
        }
      }
    }
  },

  destroyed() {
    // Clean up resources
    if (this.streamingTimer) {
      clearInterval(this.streamingTimer);
      this.streamingTimer = null;
    }

    if (this.themeObserver) {
      this.themeObserver.disconnect();
      this.themeObserver = null;
    }

    if (this.chart) {
      this.chart.destroy();
      this.chart = null;
    }
  },

  // Helper methods for enhanced functionality
  getAnimationConfig(mode) {
    const configs = {
      smooth: {
        duration: 750,
        easing: 'easeInOutCubic',
        tension: {
          duration: 1000,
          easing: 'linear',
          from: 1,
          to: 0,
          loop: true
        }
      },
      fast: {
        duration: 200,
        easing: 'easeOutQuart'
      },
      none: false
    };
    return configs[mode] || configs.smooth;
  },

  getScalesConfig(chartType, isDark) {
    const baseConfig = {
      x: {
        ticks: {
          color: isDark ? '#9CA3AF' : '#6B7280',
          maxTicksLimit: 12
        },
        grid: {
          color: isDark ? '#374151' : '#F3F4F6',
          borderColor: isDark ? '#6B7280' : '#D1D5DB'
        }
      },
      y: {
        ticks: {
          color: isDark ? '#9CA3AF' : '#6B7280',
          callback: function(value) {
            return typeof value === 'number' ? value.toLocaleString() : value;
          }
        },
        grid: {
          color: isDark ? '#374151' : '#F3F4F6',
          borderColor: isDark ? '#6B7280' : '#D1D5DB'
        }
      }
    };

    // Add time scale for streaming charts
    if (this.streaming && chartType === 'line') {
      baseConfig.x.type = 'time';
      baseConfig.x.time = {
        displayFormats: {
          millisecond: 'HH:mm:ss.SSS',
          second: 'HH:mm:ss',
          minute: 'HH:mm',
          hour: 'HH:mm'
        }
      };
      baseConfig.x.realtime = {
        duration: 20000,
        refresh: 1000,
        delay: 2000,
        onRefresh: (chart) => this.onStreamingRefresh(chart)
      };
    }

    return baseConfig;
  },

  initializeStreaming() {
    this.streamingPaused = false;

    // Start streaming timer
    this.streamingTimer = setInterval(() => {
      if (!this.streamingPaused) {
        this.generateStreamingData();
      }
    }, this.updateInterval);
  },

  addDataPoint(newData) {
    if (!this.chart || !newData.datasets) return;

    newData.datasets.forEach((newDataset, datasetIndex) => {
      const existingDataset = this.chart.data.datasets[datasetIndex];
      if (existingDataset && newDataset.data) {
        // Add new data points
        newDataset.data.forEach((point, pointIndex) => {
          if (pointIndex < newData.labels.length) {
            existingDataset.data.push(point);

            // Add corresponding label if available
            if (pointIndex === 0 && newData.labels[pointIndex]) {
              this.chart.data.labels.push(newData.labels[pointIndex]);
            }
          }
        });

        // Maintain maximum data points for performance
        while (existingDataset.data.length > this.maxDataPoints) {
          existingDataset.data.shift();
          if (this.chart.data.labels.length > 0) {
            this.chart.data.labels.shift();
          }
        }
      }
    });

    this.chart.update('resize');
  },

  generateStreamingData() {
    // This would be called by LiveView with real data
    // For now, just trigger a chart update
    const event = new CustomEvent('streaming-update', {
      detail: { chartId: this.el.id, timestamp: new Date() }
    });
    this.el.dispatchEvent(event);
  },

  onStreamingRefresh(chart) {
    // Called when streaming chart refreshes
    // Emit event to LiveView for new data
    this.pushEvent('chart-refresh', {
      chart_id: this.el.id,
      timestamp: new Date().toISOString()
    });
  },

  pauseStreaming() {
    this.streamingPaused = true;
  },

  resumeStreaming() {
    this.streamingPaused = false;
  },

  updateTheme() {
    if (!this.chart) return;

    const isDark = document.documentElement && document.documentElement.classList.contains('dark');

    // Update legend colors
    this.chart.options.plugins.legend.labels.color = isDark ? '#D1D5DB' : '#374151';

    // Update tooltip colors
    const tooltip = this.chart.options.plugins.tooltip;
    tooltip.backgroundColor = isDark ? '#1F2937' : '#FFFFFF';
    tooltip.titleColor = isDark ? '#F9FAFB' : '#111827';
    tooltip.bodyColor = isDark ? '#D1D5DB' : '#374151';
    tooltip.borderColor = isDark ? '#374151' : '#D1D5DB';

    // Update scale colors
    ['x', 'y'].forEach(axis => {
      if (this.chart.options.scales[axis]) {
        this.chart.options.scales[axis].ticks.color = isDark ? '#9CA3AF' : '#6B7280';
        this.chart.options.scales[axis].grid.color = isDark ? '#374151' : '#F3F4F6';
        this.chart.options.scales[axis].grid.borderColor = isDark ? '#6B7280' : '#D1D5DB';
      }
    });

    this.chart.update('none');
  }
};

export { ChartUtils };
export default Hooks;
