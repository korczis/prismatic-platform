defmodule PrismaticUiComponents.ComponentRegistry do
  @moduledoc """
  Registry for managing UI component definitions across different frameworks.

  Stores component specifications, props, events, and code templates for
  generating React, Vue.js, and Web Components.
  """

  use GenServer

  @table_name :prismatic_ui_components_registry

  # Client API

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, [], name: __MODULE__)
  end

  @doc """
  List all registered components.
  """
  def list_all do
    :ets.tab2list(@table_name)
    |> Enum.map(fn {name, component} -> Map.put(component, :name, name) end)
  end

  @doc """
  Get a specific component by name.
  """
  def get(name) do
    case :ets.lookup(@table_name, name) do
      [{^name, component}] -> {:ok, Map.put(component, :name, name)}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  List components by framework.
  """
  def list_by_framework(framework) do
    components =
      :ets.tab2list(@table_name)
      |> Enum.filter(fn {_name, component} ->
        framework in component.frameworks_supported
      end)
      |> Enum.map(fn {name, component} -> Map.put(component, :name, name) end)

    {:ok, components}
  end

  @doc """
  Register a new component.
  """
  def register_component(name, component) do
    GenServer.call(__MODULE__, {:register, name, component})
  end

  # Server Implementation

  @impl true
  def init([]) do
    table = :ets.new(@table_name, [:named_table, :public, :set])
    load_default_components()
    {:ok, %{table: table}}
  end

  @impl true
  def handle_call({:register, name, component}, _from, state) do
    :ets.insert(@table_name, {name, component})
    {:reply, :ok, state}
  end

  # Private Functions

  defp load_default_components do
    components = [
      security_rating_card(),
      intelligence_grid(),
      risk_heatmap(),
      network_graph(),
      threat_timeline(),
      vulnerability_chart(),
      domain_analysis_panel(),
      compliance_scorecard(),
      risk_meter(),
      threat_feed_list(),
      entity_graph(),
      relationship_map(),
      attack_path_visualizer()
    ]

    Enum.each(components, fn {name, component} ->
      :ets.insert(@table_name, {name, component})
    end)
  end

  defp security_rating_card do
    {"SecurityRatingCard", %{
      description: "Display security assessments with visual grade indicators and drill-down capabilities",
      category: "security_ratings",
      frameworks_supported: ["react", "vue", "web"],
      props: %{
        domain: %{type: "string", required: true, description: "Domain to analyze"},
        rating: %{type: "SecurityRating", required: false, description: "Security rating data"},
        loading: %{type: "boolean", default: false, description: "Loading state"},
        showDetails: %{type: "boolean", default: true, description: "Show detailed factors"},
        theme: %{type: "string", enum: ["light", "dark", "auto"], default: "auto"},
        size: %{type: "string", enum: ["small", "medium", "large"], default: "medium"},
        onDrillDown: %{type: "function", description: "Callback when drilling down into factors"},
        onExport: %{type: "function", description: "Callback for export functionality"}
      },
      events: [
        %{name: "drill-down", description: "Emitted when user clicks on a risk factor"},
        %{name: "export", description: "Emitted when user exports the report"},
        %{name: "rescan", description: "Emitted when user schedules a rescan"}
      ],
      types: %{
        SecurityRating: %{
          grade: "string",
          score: "number",
          confidence: "number",
          factors: "RiskFactor[]",
          last_updated: "string"
        },
        RiskFactor: %{
          id: "string",
          category: "string",
          severity: "string",
          impact: "number",
          description: "string",
          recommendation: "string?"
        }
      },
      css_classes: [
        "security-rating-card",
        "security-rating-grade",
        "security-factor",
        "severity-low",
        "severity-medium",
        "severity-high",
        "severity-critical"
      ]
    }}
  end

  defp intelligence_grid do
    {"IntelligenceGrid", %{
      description: "Sortable, filterable grid for displaying threat intelligence data",
      category: "osint_grids",
      frameworks_supported: ["react", "vue", "web"],
      props: %{
        data: %{type: "ThreatIndicator[]", required: true, description: "Intelligence data array"},
        columns: %{type: "GridColumn[]", required: true, description: "Column definitions"},
        loading: %{type: "boolean", default: false, description: "Loading state"},
        pagination: %{type: "PaginationConfig", description: "Pagination configuration"},
        filters: %{type: "FilterConfig", description: "Filter configuration"},
        virtualScrolling: %{type: "boolean", default: false, description: "Enable virtual scrolling"},
        stickyHeader: %{type: "boolean", default: true, description: "Sticky table header"},
        exportFormats: %{type: "string[]", default: ["csv", "json"], description: "Export formats"},
        onRowClick: %{type: "function", description: "Row click callback"},
        onFiltersChange: %{type: "function", description: "Filter change callback"}
      },
      events: [
        %{name: "row-click", description: "Emitted when user clicks a row"},
        %{name: "export", description: "Emitted when user exports data"},
        %{name: "filter-change", description: "Emitted when filters change"},
        %{name: "sort-change", description: "Emitted when sorting changes"}
      ],
      types: %{
        ThreatIndicator: %{
          id: "string",
          indicator: "string",
          type: "string",
          threat_score: "number",
          confidence: "number",
          first_seen: "string",
          last_seen: "string",
          status: "string",
          tags: "string[]"
        },
        GridColumn: %{
          key: "string",
          title: "string",
          sortable: "boolean",
          filterable: "boolean",
          render: "function?"
        }
      },
      css_classes: [
        "intelligence-grid",
        "intelligence-row",
        "intelligence-indicator",
        "intelligence-type",
        "threat-score-bar",
        "confidence-bar"
      ]
    }}
  end

  defp risk_heatmap do
    {"RiskHeatmap", %{
      description: "Interactive heatmap for risk visualization across categories",
      category: "risk_charts",
      frameworks_supported: ["react", "vue", "web"],
      props: %{
        data: %{type: "HeatmapData[]", required: true, description: "Heatmap data"},
        xAxis: %{type: "string", required: true, description: "X-axis field name"},
        yAxis: %{type: "string", required: true, description: "Y-axis field name"},
        colorBy: %{type: "string", required: true, description: "Color intensity field"},
        interactive: %{type: "boolean", default: true, description: "Enable interactions"},
        colorScheme: %{type: "string", default: "red-gradient", description: "Color scheme"},
        onCellClick: %{type: "function", description: "Cell click callback"},
        onCellHover: %{type: "function", description: "Cell hover callback"}
      },
      events: [
        %{name: "cell-click", description: "Emitted when user clicks a cell"},
        %{name: "cell-hover", description: "Emitted when user hovers over a cell"}
      ],
      types: %{
        HeatmapData: %{
          x: "string",
          y: "string",
          value: "number",
          count: "number",
          metadata: "object?"
        }
      },
      css_classes: [
        "risk-heatmap",
        "risk-heatmap-grid",
        "risk-cell",
        "risk-cell-tooltip"
      ]
    }}
  end

  defp network_graph do
    {"NetworkGraph", %{
      description: "D3.js-powered network visualization for entity relationships",
      category: "network_graphs",
      frameworks_supported: ["react", "vue", "web"],
      props: %{
        data: %{type: "GraphData", required: true, description: "Graph nodes and links"},
        width: %{type: "number", default: 800, description: "Graph width"},
        height: %{type: "number", default: 600, description: "Graph height"},
        layout: %{type: "LayoutConfig", description: "Layout configuration"},
        interactive: %{type: "boolean", default: true, description: "Enable interactions"},
        zoom: %{type: "boolean", default: true, description: "Enable zoom"},
        pan: %{type: "boolean", default: true, description: "Enable pan"},
        onNodeClick: %{type: "function", description: "Node click callback"},
        onLinkClick: %{type: "function", description: "Link click callback"}
      },
      events: [
        %{name: "node-click", description: "Emitted when user clicks a node"},
        %{name: "link-click", description: "Emitted when user clicks a link"},
        %{name: "zoom", description: "Emitted when zoom changes"},
        %{name: "pan", description: "Emitted when pan changes"}
      ],
      types: %{
        GraphData: %{
          nodes: "GraphNode[]",
          links: "GraphLink[]"
        },
        GraphNode: %{
          id: "string",
          label: "string",
          type: "string",
          size: "number?",
          color: "string?",
          metadata: "object?"
        },
        GraphLink: %{
          source: "string",
          target: "string",
          weight: "number?",
          type: "string?",
          metadata: "object?"
        }
      },
      css_classes: [
        "network-graph",
        "network-graph-container",
        "network-node",
        "network-edge",
        "network-controls"
      ]
    }}
  end

  defp threat_timeline do
    {"ThreatTimeline", %{
      description: "Timeline visualization for threat events and activity",
      category: "risk_charts",
      frameworks_supported: ["react", "vue", "web"],
      props: %{
        data: %{type: "TimelineEvent[]", required: true, description: "Timeline events"},
        timeRange: %{type: "string", default: "30d", description: "Time range to display"},
        groupBy: %{type: "string", description: "Field to group events by"},
        showEvents: %{type: "boolean", default: true, description: "Show individual events"},
        brush: %{type: "boolean", default: false, description: "Enable brush selection"},
        zoom: %{type: "boolean", default: false, description: "Enable zoom"}
      },
      events: [
        %{name: "event-click", description: "Emitted when user clicks an event"},
        %{name: "range-select", description: "Emitted when time range is selected"}
      ],
      css_classes: ["threat-timeline", "timeline-event", "timeline-brush"]
    }}
  end

  defp vulnerability_chart do
    {"VulnerabilityChart", %{
      description: "Chart component for vulnerability distribution analysis",
      category: "risk_charts",
      frameworks_supported: ["react", "vue", "web"],
      props: %{
        data: %{type: "VulnerabilityData[]", required: true, description: "Vulnerability data"},
        chartType: %{type: "string", enum: ["bar", "pie", "donut"], default: "bar"},
        groupBy: %{type: "string", default: "severity", description: "Grouping field"}
      },
      css_classes: ["vulnerability-chart", "chart-segment"]
    }}
  end

  defp domain_analysis_panel do
    {"DomainAnalysisPanel", %{
      description: "Panel for displaying comprehensive domain analysis results",
      category: "osint_grids",
      frameworks_supported: ["react", "vue", "web"],
      css_classes: ["domain-analysis-panel", "analysis-section"]
    }}
  end

  defp compliance_scorecard do
    {"ComplianceScorecard", %{
      description: "Scorecard for compliance status and requirements",
      category: "security_ratings",
      frameworks_supported: ["react", "vue", "web"],
      css_classes: ["compliance-scorecard", "compliance-item"]
    }}
  end

  defp risk_meter do
    {"RiskMeter", %{
      description: "Gauge-style meter for displaying risk levels",
      category: "security_ratings",
      frameworks_supported: ["react", "vue", "web"],
      css_classes: ["risk-meter", "meter-gauge", "meter-needle"]
    }}
  end

  defp threat_feed_list do
    {"ThreatFeedList", %{
      description: "List component for displaying threat feed items",
      category: "osint_grids",
      frameworks_supported: ["react", "vue", "web"],
      css_classes: ["threat-feed-list", "threat-item"]
    }}
  end

  defp entity_graph do
    {"EntityGraph", %{
      description: "Graph visualization for entity relationships and connections",
      category: "network_graphs",
      frameworks_supported: ["react", "vue", "web"],
      css_classes: ["entity-graph", "entity-node", "entity-connection"]
    }}
  end

  defp relationship_map do
    {"RelationshipMap", %{
      description: "Map visualization for entity relationships",
      category: "network_graphs",
      frameworks_supported: ["react", "vue", "web"],
      css_classes: ["relationship-map", "relationship-link"]
    }}
  end

  defp attack_path_visualizer do
    {"AttackPathVisualizer", %{
      description: "Visualization for attack paths and progression",
      category: "network_graphs",
      frameworks_supported: ["react", "vue", "web"],
      css_classes: ["attack-path-visualizer", "attack-node", "attack-edge"]
    }}
  end
end