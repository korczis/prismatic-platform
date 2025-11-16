defmodule PrismaticWeb.Components.Admin.SystemDashboards do
  @moduledoc """
  ARCHER SUPREME System Dashboard Components

  Specialized dashboard components for each major Prismatic subsystem:
  - Overview Dashboard (system-wide metrics)
  - Agents Management (agent ecosystem)
  - Reasoning Visualization (epistemic graph + IR)
  - Blackboard Introspection (shared context)
  - Storage Management (unified storage)
  - Quality Monitoring (compliance & testing)

  Each component provides real-time data visualization, interactive controls,
  and contextual navigation to related subsystems.
  """

  use Phoenix.Component

  import PrismaticWeb.CoreComponents

  # ============================================================================
  # OVERVIEW DASHBOARD
  # ============================================================================

  attr :system_metrics, :map, required: true
  attr :system_health, :map, required: true
  attr :recent_activity, :list, required: true

  @spec overview_dashboard(term()) :: term()
  def overview_dashboard(assigns) do
    ~H"""
    <div class="p-8 space-y-8">
      <!-- Page Header -->
      <div class="flex items-center justify-between">
        <div>
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
            System Overview
          </h1>
          <p class="text-gray-600 dark:text-gray-400 mt-1">
            Real-time platform health and performance metrics
          </p>
        </div>

        <div class="flex items-center space-x-4">
          <div class="flex items-center space-x-2">
            <div class="h-3 w-3 bg-green-400 rounded-full animate-pulse"></div>
            <span class="text-sm text-gray-600 dark:text-gray-400">
              All Systems Operational
            </span>
          </div>
          <button class="px-4 py-2 bg-indigo-600 text-white rounded-lg hover:bg-indigo-700">
            Export Report
          </button>
        </div>
      </div>
      
    <!-- Key Metrics Grid -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
        <.metric_card
          title="System Health"
          value="98.7%"
          trend="+0.3%"
          icon="hero-heart"
          color="green"
          subtitle="Overall platform health"
        />

        <.metric_card
          title="Active Agents"
          value={@system_metrics.active_processes || "0"}
          trend="+12"
          icon="hero-users"
          color="blue"
          subtitle="Running agent processes"
        />

        <.metric_card
          title="CPU Usage"
          value={"#{@system_metrics.cpu_usage || 0}%"}
          trend="-2.1%"
          icon="hero-cpu-chip"
          color="orange"
          subtitle="Current CPU utilization"
        />

        <.metric_card
          title="Memory Usage"
          value={"#{@system_metrics.memory_usage || 0}%"}
          trend="+0.8%"
          icon="hero-circle-stack"
          color="purple"
          subtitle="System memory consumption"
        />
      </div>
      
    <!-- System Health Components -->
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-8">
        <!-- Component Health Status -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
          <div class="p-6">
            <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
              Component Health
            </h2>
            <div class="space-y-4">
              <%= for {component, status} <- @system_health.components do %>
                <.component_health_row
                  component={component}
                  status={status}
                />
              <% end %>
            </div>
          </div>
        </div>
        
    <!-- Recent Activity -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
          <div class="p-6">
            <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
              Recent Activity
            </h2>
            <div class="space-y-3">
              <%= for activity <- Enum.take(@recent_activity, 8) do %>
                <.activity_item activity={activity} />
              <% end %>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Performance Charts -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
        <div class="p-6">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
            Performance Trends
          </h2>
          <div class="h-64 bg-gray-50 dark:bg-gray-700 rounded-lg flex items-center justify-center">
            <p class="text-gray-500 dark:text-gray-400">
              Real-time performance charts will be rendered here
            </p>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # ============================================================================
  # AGENTS MANAGEMENT DASHBOARD
  # ============================================================================

  attr :agents, :list, required: true
  attr :societies, :list, required: true
  attr :coordination_status, :map, required: true

  @spec agents_management(term()) :: term()
  def agents_management(assigns) do
    ~H"""
    <div class="p-8 space-y-8">
      <!-- Page Header -->
      <div class="flex items-center justify-between">
        <div>
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
            Agent Ecosystem
          </h1>
          <p class="text-gray-600 dark:text-gray-400 mt-1">
            Monitor and manage the 187+ agent coordination system
          </p>
        </div>

        <div class="flex items-center space-x-4">
          <button class="px-4 py-2 bg-green-600 text-white rounded-lg hover:bg-green-700">
            Deploy Agent
          </button>
          <button class="px-4 py-2 border border-gray-300 dark:border-gray-600 text-gray-700 dark:text-gray-300 rounded-lg hover:bg-gray-50 dark:hover:bg-gray-700">
            Coordination Report
          </button>
        </div>
      </div>
      
    <!-- Agent Overview -->
      <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
        <.agent_category_card
          title="Supreme Command"
          count="12"
          description="Ultimate authority agents"
          color="red"
          agents={[]}
        />

        <.agent_category_card
          title="Strategic Command"
          count="28"
          description="Multi-domain coordinators"
          color="orange"
          agents={[]}
        />

        <.agent_category_card
          title="Domain Specialists"
          count="147+"
          description="Specialized execution agents"
          color="blue"
          agents={[]}
        />
      </div>
      
    <!-- Active Societies -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
        <div class="p-6">
          <div class="flex items-center justify-between mb-4">
            <h2 class="text-xl font-semibold text-gray-900 dark:text-white">
              Active Societies
            </h2>
            <button class="text-indigo-600 dark:text-indigo-400 hover:text-indigo-700">
              View All →
            </button>
          </div>

          <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
            <!-- Society cards will be rendered here -->
            <div class="p-4 border border-gray-200 dark:border-gray-600 rounded-lg">
              <h3 class="font-medium text-gray-900 dark:text-white">OSINT Society</h3>
              <p class="text-sm text-gray-600 dark:text-gray-400 mt-1">
                15 active agents • Processing investigations
              </p>
              <div class="mt-2 flex items-center space-x-2">
                <div class="h-2 w-2 bg-green-400 rounded-full"></div>
                <span class="text-xs text-green-600 dark:text-green-400">Active</span>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # ============================================================================
  # REASONING VISUALIZATION DASHBOARD
  # ============================================================================

  attr :epistemic_graph, :map, required: true
  attr :inference_activity, :list, required: true
  attr :coherence_metrics, :map, required: true

  @spec reasoning_visualization(term()) :: term()
  def reasoning_visualization(assigns) do
    ~H"""
    <div class="p-8 space-y-8">
      <!-- Page Header -->
      <div class="flex items-center justify-between">
        <div>
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
            Reasoning & Epistemic Graph
          </h1>
          <p class="text-gray-600 dark:text-gray-400 mt-1">
            Visualize belief propagation, contradictions, and inference activity
          </p>
        </div>

        <div class="flex items-center space-x-4">
          <div class="flex items-center space-x-2">
            <div class="h-3 w-3 bg-blue-400 rounded-full animate-pulse"></div>
            <span class="text-sm text-gray-600 dark:text-gray-400">
              Coherence: 92.4%
            </span>
          </div>
          <button class="px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700">
            Export Graph
          </button>
        </div>
      </div>
      
    <!-- Coherence Metrics -->
      <div class="grid grid-cols-1 md:grid-cols-4 gap-6">
        <.metric_card
          title="Coherence Index"
          value="92.4%"
          trend="+1.2%"
          icon="hero-share"
          color="blue"
          subtitle="Overall belief consistency"
        />

        <.metric_card
          title="Active Beliefs"
          value="1,247"
          trend="+23"
          icon="hero-brain"
          color="green"
          subtitle="Current knowledge nodes"
        />

        <.metric_card
          title="Contradictions"
          value="8"
          trend="-2"
          icon="hero-x-circle"
          color="red"
          subtitle="Conflicting beliefs"
        />

        <.metric_card
          title="Inference Rate"
          value="45/min"
          trend="+12%"
          icon="hero-bolt"
          color="orange"
          subtitle="New inferences per minute"
        />
      </div>
      
    <!-- Graph Visualization -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
        <div class="p-6">
          <div class="flex items-center justify-between mb-4">
            <h2 class="text-xl font-semibold text-gray-900 dark:text-white">
              Epistemic Graph Visualization
            </h2>
            <div class="flex items-center space-x-2">
              <button class="px-3 py-1 text-sm bg-gray-100 dark:bg-gray-700 text-gray-700 dark:text-gray-300 rounded">
                Beliefs
              </button>
              <button class="px-3 py-1 text-sm bg-gray-100 dark:bg-gray-700 text-gray-700 dark:text-gray-300 rounded">
                Contradictions
              </button>
              <button class="px-3 py-1 text-sm bg-gray-100 dark:bg-gray-700 text-gray-700 dark:text-gray-300 rounded">
                Relations
              </button>
            </div>
          </div>

          <div class="h-96 bg-gray-50 dark:bg-gray-700 rounded-lg flex items-center justify-center">
            <p class="text-gray-500 dark:text-gray-400">
              Interactive epistemic graph will be rendered here with CytoscapeJS
            </p>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # ============================================================================
  # BLACKBOARD INTROSPECTION DASHBOARD
  # ============================================================================

  attr :frames, :list, required: true
  attr :topics, :list, required: true
  attr :recent_activity, :list, required: true

  @spec blackboard_introspection(term()) :: term()
  def blackboard_introspection(assigns) do
    ~H"""
    <div class="p-8 space-y-8">
      <!-- Page Header -->
      <div class="flex items-center justify-between">
        <div>
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
            Blackboard System
          </h1>
          <p class="text-gray-600 dark:text-gray-400 mt-1">
            Monitor shared context, agent coordination, and distributed state
          </p>
        </div>

        <div class="flex items-center space-x-4">
          <button class="px-4 py-2 bg-purple-600 text-white rounded-lg hover:bg-purple-700">
            Clear Frame
          </button>
          <button class="px-4 py-2 border border-gray-300 dark:border-gray-600 text-gray-700 dark:text-gray-300 rounded-lg hover:bg-gray-50 dark:hover:bg-gray-700">
            Export State
          </button>
        </div>
      </div>
      
    <!-- Blackboard Statistics -->
      <div class="grid grid-cols-1 md:grid-cols-4 gap-6">
        <.metric_card
          title="Active Frames"
          value="47"
          trend="+5"
          icon="hero-clipboard"
          color="purple"
          subtitle="Current blackboard frames"
        />

        <.metric_card
          title="Total Entries"
          value="1,892"
          trend="+127"
          icon="hero-document-text"
          color="blue"
          subtitle="Data entries across frames"
        />

        <.metric_card
          title="Frame Activity"
          value="23/min"
          trend="+8%"
          icon="hero-chart-bar"
          color="green"
          subtitle="Updates per minute"
        />

        <.metric_card
          title="Memory Usage"
          value="45.2 MB"
          trend="-2.1 MB"
          icon="hero-server-stack"
          color="orange"
          subtitle="Blackboard memory footprint"
        />
      </div>
      
    <!-- Active Topics and Frames -->
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-8">
        <!-- Active Topics -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
          <div class="p-6">
            <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
              Active Topics
            </h2>
            <div class="space-y-3">
              <.topic_item
                topic="shared_knowledge"
                count="15"
                activity="high"
                description="Cross-agent knowledge sharing"
              />
              <.topic_item
                topic="reasoning"
                count="8"
                activity="medium"
                description="Inference coordination"
              />
              <.topic_item
                topic="conflicts"
                count="3"
                activity="low"
                description="Contradiction resolution"
              />
              <.topic_item
                topic="mcp:tools"
                count="12"
                activity="high"
                description="Tool coordination state"
              />
            </div>
          </div>
        </div>
        
    <!-- Recent Activity -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
          <div class="p-6">
            <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
              Recent Frame Activity
            </h2>
            <div class="space-y-3 max-h-64 overflow-y-auto">
              <%= for activity <- Enum.take(@recent_activity, 10) do %>
                <.blackboard_activity_item activity={activity} />
              <% end %>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # ============================================================================
  # SEARCH RESULTS COMPONENT
  # ============================================================================

  attr :results, :list, required: true
  attr :query, :string, required: true

  @spec search_results(term()) :: term()
  def search_results(assigns) do
    ~H"""
    <div class="p-8">
      <div class="mb-6">
        <h1 class="text-2xl font-bold text-gray-900 dark:text-white">
          Search Results
        </h1>
        <p class="text-gray-600 dark:text-gray-400 mt-1">
          Found {length(@results)} results for "{@query}"
        </p>
      </div>

      <div class="space-y-4">
        <%= for result <- @results do %>
          <.search_result_item result={result} />
        <% end %>

        <%= if length(@results) == 0 do %>
          <div class="text-center py-12">
            <.icon name="hero-magnifying-glass" class="h-12 w-12 text-gray-400 mx-auto mb-4" />
            <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-2">
              No results found
            </h3>
            <p class="text-gray-600 dark:text-gray-400">
              Try adjusting your search terms or explore different subsystems
            </p>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  # ============================================================================
  # STORAGE VISUALIZATION DASHBOARD
  # ============================================================================

  attr :storage_adapters, :list, required: true
  attr :migration_status, :map, required: true
  attr :performance_metrics, :map, required: true

  @spec storage_visualization(term()) :: term()
  def storage_visualization(assigns) do
    ~H"""
    <div class="p-8 space-y-8">
      <!-- Page Header -->
      <div class="flex items-center justify-between">
        <div>
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
            Storage & Data Systems
          </h1>
          <p class="text-gray-600 dark:text-gray-400 mt-1">
            Multi-adapter storage status, migrations, and performance analytics
          </p>
        </div>

        <button class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-lg shadow-sm text-white bg-indigo-600 hover:bg-indigo-700">
          <.icon name="hero-arrow-path" class="h-5 w-5 mr-2" /> Start Migration
        </button>
      </div>
      
    <!-- Storage Adapter Status Grid -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
        <.storage_adapter_card
          name="ETS Cache"
          status="healthy"
          operations={@performance_metrics.ets_ops_per_sec}
          latency={@performance_metrics.ets_avg_latency}
          color="green"
        />
        <.storage_adapter_card
          name="PostgreSQL"
          status="healthy"
          operations={@performance_metrics.postgres_ops_per_sec}
          latency={@performance_metrics.postgres_avg_latency}
          color="blue"
        />
        <.storage_adapter_card
          name="Meilisearch"
          status="healthy"
          operations={@performance_metrics.meilisearch_ops_per_sec}
          latency={@performance_metrics.meilisearch_avg_latency}
          color="purple"
        />
        <.storage_adapter_card
          name="KuzuDB"
          status="healthy"
          operations={@performance_metrics.kuzudb_ops_per_sec}
          latency={@performance_metrics.kuzudb_avg_latency}
          color="orange"
        />
      </div>
      
    <!-- Active Migrations -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
        <div class="p-6">
          <div class="flex items-center justify-between mb-4">
            <h2 class="text-xl font-semibold text-gray-900 dark:text-white">
              Active Migrations
            </h2>
            <span class="text-sm text-gray-500 dark:text-gray-400">
              {@migration_status.active_count} in progress
            </span>
          </div>

          <%= if @migration_status.active_count > 0 do %>
            <div class="space-y-4">
              <%= for migration <- @migration_status.active_migrations do %>
                <div class="p-4 border border-gray-200 dark:border-gray-600 rounded-lg">
                  <div class="flex items-center justify-between mb-2">
                    <span class="font-medium text-gray-900 dark:text-white">
                      {migration.name}
                    </span>
                    <span class="text-sm text-gray-600 dark:text-gray-400">
                      {migration.progress}%
                    </span>
                  </div>
                  <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
                    <div
                      class="bg-indigo-600 h-2 rounded-full"
                      style={"width: #{migration.progress}%"}
                    >
                    </div>
                  </div>
                  <div class="mt-2 text-sm text-gray-600 dark:text-gray-400">
                    {migration.source} → {migration.destination} • {migration.records_migrated} records
                  </div>
                </div>
              <% end %>
            </div>
          <% else %>
            <div class="text-center py-8">
              <.icon name="hero-check-circle" class="h-12 w-12 text-green-500 mx-auto mb-3" />
              <p class="text-gray-600 dark:text-gray-400">
                No active migrations. All storage systems synchronized.
              </p>
            </div>
          <% end %>
        </div>
      </div>
      
    <!-- Data Flow Visualization -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
        <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
          Data Flow Analytics
        </h2>
        <div class="h-64 flex items-center justify-center text-gray-500 dark:text-gray-400">
          <div class="text-center">
            <.icon name="hero-chart-bar" class="h-16 w-16 mx-auto mb-3 text-gray-400" />
            <p>Chart.js visualization: Real-time data flow across adapters</p>
            <p class="text-sm mt-1">(Integration with Chart.js hooks)</p>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # ============================================================================
  # QUALITY & OPERATIONS DASHBOARD
  # ============================================================================

  attr :compilation_status, :map, required: true
  attr :static_analysis, :map, required: true
  attr :todo_metrics, :map, required: true
  attr :performance_profiles, :list, required: true

  @spec quality_operations(term()) :: term()
  def quality_operations(assigns) do
    ~H"""
    <div class="p-8 space-y-8">
      <!-- Page Header -->
      <div class="flex items-center justify-between">
        <div>
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
            Quality & Operations
          </h1>
          <p class="text-gray-600 dark:text-gray-400 mt-1">
            Code quality gates, static analysis, and operational metrics
          </p>
        </div>

        <div class="flex items-center space-x-4">
          <button class="inline-flex items-center px-4 py-2 border border-gray-300 dark:border-gray-600 text-sm font-medium rounded-lg shadow-sm text-gray-700 dark:text-gray-200 bg-white dark:bg-gray-800 hover:bg-gray-50 dark:hover:bg-gray-700">
            <.icon name="hero-arrow-path" class="h-5 w-5 mr-2" /> Run Quality Gates
          </button>
          <button class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-lg shadow-sm text-white bg-indigo-600 hover:bg-indigo-700">
            <.icon name="hero-beaker" class="h-5 w-5 mr-2" /> Run Tests
          </button>
        </div>
      </div>
      
    <!-- Quality Metrics Grid -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
        <.metric_card
          title="Compilation"
          value={@compilation_status.warnings_count}
          icon="hero-code-bracket"
          color={if @compilation_status.warnings_count == 0, do: "green", else: "red"}
          subtitle={
            if @compilation_status.warnings_count == 0,
              do: "Zero warnings",
              else: "#{@compilation_status.warnings_count} warnings"
          }
          trend="stable"
        />
        <.metric_card
          title="Credo Score"
          value="#{@static_analysis.credo_score}%"
          icon="hero-shield-check"
          color={if @static_analysis.credo_score >= 95, do: "green", else: "orange"}
          subtitle={@static_analysis.credo_violations <> " violations"}
          trend="up"
        />
        <.metric_card
          title="Test Coverage"
          value="#{@static_analysis.test_coverage}%"
          icon="hero-beaker"
          color={if @static_analysis.test_coverage >= 80, do: "green", else: "orange"}
          subtitle={@static_analysis.tests_passing <> " tests passing"}
          trend="up"
        />
        <.metric_card
          title="TODO Count"
          value={@todo_metrics.total_todos}
          icon="hero-clipboard-document-check"
          color={if @todo_metrics.total_todos < 50, do: "green", else: "orange"}
          subtitle="#{@todo_metrics.tickets_referenced} with tickets"
          trend="down"
        />
      </div>
      
    <!-- Static Analysis Gates -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
        <div class="p-6">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
            Static Analysis Gates
          </h2>

          <div class="space-y-3">
            <.quality_gate_status
              name="Memory Safety"
              status={@static_analysis.memory_safety_status}
              violations={@static_analysis.memory_safety_violations}
              description="String.to_atom, dynamic atom creation"
            />
            <.quality_gate_status
              name="Timing Patterns"
              status={@static_analysis.timing_patterns_status}
              violations={@static_analysis.timing_violations}
              description="Process.sleep in lib/ directories"
            />
            <.quality_gate_status
              name="Guard Functions"
              status={@static_analysis.guard_functions_status}
              violations={@static_analysis.guard_violations}
              description="Non-BIF function calls in guards"
            />
            <.quality_gate_status
              name="TODO Management"
              status={@static_analysis.todo_status}
              violations={@static_analysis.todo_violations}
              description="TODOs without ticket references"
            />
            <.quality_gate_status
              name="Regression Prevention"
              status={@static_analysis.regression_status}
              violations={@static_analysis.regression_violations}
              description="Historical bad patterns detected"
            />
          </div>
        </div>
      </div>
      
    <!-- Performance Profiling -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
        <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
          Performance Profiles
        </h2>
        <div class="h-64 flex items-center justify-center text-gray-500 dark:text-gray-400">
          <div class="text-center">
            <.icon name="hero-chart-bar" class="h-16 w-16 mx-auto mb-3 text-gray-400" />
            <p>Chart.js visualization: Response times and throughput</p>
            <p class="text-sm mt-1">(Integration with Chart.js hooks)</p>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # ============================================================================
  # CONFIGURATION MANAGEMENT DASHBOARD
  # ============================================================================

  attr :mcp_servers, :list, required: true
  attr :feature_flags, :map, required: true
  attr :environment_vars, :map, required: true

  @spec configuration_management(term()) :: term()
  def configuration_management(assigns) do
    ~H"""
    <div class="p-8 space-y-8">
      <!-- Page Header -->
      <div class="flex items-center justify-between">
        <div>
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
            Configuration Management
          </h1>
          <p class="text-gray-600 dark:text-gray-400 mt-1">
            MCP servers, feature flags, and environment settings
          </p>
        </div>

        <button class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-lg shadow-sm text-white bg-indigo-600 hover:bg-indigo-700">
          <.icon name="hero-arrow-path" class="h-5 w-5 mr-2" /> Reload Config
        </button>
      </div>
      
    <!-- MCP Server Status -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
        <div class="p-6">
          <div class="flex items-center justify-between mb-4">
            <h2 class="text-xl font-semibold text-gray-900 dark:text-white">
              MCP Servers
            </h2>
            <span class="text-sm text-gray-500 dark:text-gray-400">
              {length(@mcp_servers)} configured
            </span>
          </div>

          <div class="space-y-3">
            <%= for server <- @mcp_servers do %>
              <div class="flex items-center justify-between p-4 border border-gray-200 dark:border-gray-600 rounded-lg">
                <div class="flex items-center space-x-3">
                  <div class={[
                    "h-3 w-3 rounded-full",
                    case server.status do
                      "healthy" -> "bg-green-400"
                      "degraded" -> "bg-yellow-400"
                      "unhealthy" -> "bg-red-400"
                      _ -> "bg-gray-400"
                    end
                  ]}>
                  </div>
                  <div>
                    <h3 class="font-medium text-gray-900 dark:text-white">
                      {server.name}
                    </h3>
                    <p class="text-sm text-gray-600 dark:text-gray-400">
                      Priority {server.priority} • {server.tool_count} tools
                    </p>
                  </div>
                </div>

                <div class="flex items-center space-x-2">
                  <button class="px-3 py-1 text-sm text-indigo-600 dark:text-indigo-400 hover:bg-indigo-50 dark:hover:bg-indigo-900/20 rounded">
                    Configure
                  </button>
                  <button class="px-3 py-1 text-sm text-gray-600 dark:text-gray-400 hover:bg-gray-50 dark:hover:bg-gray-700 rounded">
                    {if server.enabled, do: "Disable", else: "Enable"}
                  </button>
                </div>
              </div>
            <% end %>
          </div>
        </div>
      </div>
      
    <!-- Feature Flags -->
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
            Feature Flags
          </h2>
          <div class="space-y-3">
            <%= for {flag_name, flag_enabled} <- @feature_flags do %>
              <div class="flex items-center justify-between p-3 border border-gray-200 dark:border-gray-600 rounded">
                <span class="text-sm font-medium text-gray-900 dark:text-white">
                  {flag_name}
                </span>
                <div class={[
                  "px-2 py-1 text-xs font-medium rounded",
                  if flag_enabled do
                    "bg-green-100 dark:bg-green-900/20 text-green-800 dark:text-green-400"
                  else
                    "bg-gray-100 dark:bg-gray-700 text-gray-800 dark:text-gray-400"
                  end
                ]}>
                  {if flag_enabled, do: "Enabled", else: "Disabled"}
                </div>
              </div>
            <% end %>
          </div>
        </div>
        
    <!-- Environment Variables -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
            Environment Variables
          </h2>
          <div class="space-y-2 text-sm font-mono">
            <%= for {key, value} <- @environment_vars do %>
              <div class="flex items-center justify-between p-2 bg-gray-50 dark:bg-gray-900 rounded">
                <span class="text-gray-700 dark:text-gray-300">{key}</span>
                <span class="text-gray-600 dark:text-gray-400 truncate max-w-xs">
                  {value}
                </span>
              </div>
            <% end %>
          </div>
        </div>
      </div>
      
    <!-- System Settings -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
        <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
          System Settings
        </h2>
        <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
          <div>
            <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
              Log Level
            </label>
            <select class="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-800 text-gray-900 dark:text-white">
              <option>debug</option>
              <option selected>info</option>
              <option>warn</option>
              <option>error</option>
            </select>
          </div>

          <div>
            <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
              Telemetry Interval
            </label>
            <select class="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-800 text-gray-900 dark:text-white">
              <option>1s</option>
              <option selected>5s</option>
              <option>10s</option>
              <option>30s</option>
            </select>
          </div>

          <div>
            <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
              Cache TTL
            </label>
            <select class="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-800 text-gray-900 dark:text-white">
              <option>1h</option>
              <option selected>6h</option>
              <option>12h</option>
              <option>24h</option>
            </select>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # ============================================================================
  # HELPER COMPONENTS
  # ============================================================================

  attr :title, :string, required: true
  attr :value, :string, required: true
  attr :trend, :string, required: true
  attr :icon, :string, required: true
  attr :color, :string, required: true
  attr :subtitle, :string, required: true

  defp metric_card(assigns) do
    icon_class =
      "h-6 w-6 " <>
        case assigns.color do
          "green" -> "text-green-600 dark:text-green-400"
          "blue" -> "text-blue-600 dark:text-blue-400"
          "orange" -> "text-orange-600 dark:text-orange-400"
          "purple" -> "text-purple-600 dark:text-purple-400"
          "red" -> "text-red-600 dark:text-red-400"
          _ -> "text-gray-600 dark:text-gray-400"
        end

    assigns = assign(assigns, :icon_class, icon_class)

    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
      <div class="flex items-center justify-between">
        <div class="flex items-center space-x-3">
          <div class={[
            "p-3 rounded-lg",
            case @color do
              "green" -> "bg-green-100 dark:bg-green-900/20"
              "blue" -> "bg-blue-100 dark:bg-blue-900/20"
              "orange" -> "bg-orange-100 dark:bg-orange-900/20"
              "purple" -> "bg-purple-100 dark:bg-purple-900/20"
              "red" -> "bg-red-100 dark:bg-red-900/20"
              _ -> "bg-gray-100 dark:bg-gray-900/20"
            end
          ]}>
            <.icon
              name={@icon}
              class={@icon_class}
            />
          </div>
          <div>
            <p class="text-sm font-medium text-gray-600 dark:text-gray-400">
              {@title}
            </p>
            <p class="text-2xl font-bold text-gray-900 dark:text-white">
              {@value}
            </p>
          </div>
        </div>

        <div class="text-right">
          <span class={[
            "text-sm font-medium",
            if(String.starts_with?(@trend, "+"),
              do: "text-green-600 dark:text-green-400",
              else: "text-red-600 dark:text-red-400"
            )
          ]}>
            {@trend}
          </span>
          <p class="text-xs text-gray-500 dark:text-gray-400 mt-1">
            {@subtitle}
          </p>
        </div>
      </div>
    </div>
    """
  end

  attr :component, :atom, required: true
  attr :status, :atom, required: true

  defp component_health_row(assigns) do
    ~H"""
    <div class="flex items-center justify-between py-2">
      <div class="flex items-center space-x-3">
        <div class={[
          "h-3 w-3 rounded-full",
          case @status do
            :healthy -> "bg-green-400"
            :degraded -> "bg-yellow-400"
            :unhealthy -> "bg-red-400"
            _ -> "bg-gray-400"
          end
        ]}>
        </div>
        <span class="text-sm font-medium text-gray-900 dark:text-white capitalize">
          {@component |> Atom.to_string() |> String.replace("_", " ")}
        </span>
      </div>

      <span class={[
        "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
        case @status do
          :healthy -> "bg-green-100 text-green-800 dark:bg-green-900/20 dark:text-green-400"
          :degraded -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900/20 dark:text-yellow-400"
          :unhealthy -> "bg-red-100 text-red-800 dark:bg-red-900/20 dark:text-red-400"
          _ -> "bg-gray-100 text-gray-800 dark:bg-gray-900/20 dark:text-gray-400"
        end
      ]}>
        {@status |> Atom.to_string() |> String.capitalize()}
      </span>
    </div>
    """
  end

  attr :activity, :map, required: true

  defp activity_item(assigns) do
    ~H"""
    <div class="flex items-start space-x-3">
      <div class="h-2 w-2 bg-indigo-400 rounded-full mt-2"></div>
      <div class="flex-1">
        <p class="text-sm text-gray-900 dark:text-white">
          {Map.get(@activity, :description, "System activity")}
        </p>
        <p class="text-xs text-gray-500 dark:text-gray-400">
          {Map.get(@activity, :timestamp, "Just now")}
        </p>
      </div>
    </div>
    """
  end

  attr :title, :string, required: true
  attr :count, :string, required: true
  attr :description, :string, required: true
  attr :color, :string, required: true
  attr :agents, :list, required: true

  defp agent_category_card(assigns) do
    icon_class =
      "h-6 w-6 " <>
        case assigns.color do
          "red" -> "text-red-600 dark:text-red-400"
          "orange" -> "text-orange-600 dark:text-orange-400"
          "blue" -> "text-blue-600 dark:text-blue-400"
          _ -> "text-gray-600 dark:text-gray-400"
        end

    assigns = assign(assigns, :icon_class, icon_class)

    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
      <div class="text-center">
        <div class={[
          "inline-flex items-center justify-center h-12 w-12 rounded-full mb-4",
          case @color do
            "red" -> "bg-red-100 dark:bg-red-900/20"
            "orange" -> "bg-orange-100 dark:bg-orange-900/20"
            "blue" -> "bg-blue-100 dark:bg-blue-900/20"
            _ -> "bg-gray-100 dark:bg-gray-900/20"
          end
        ]}>
          <.icon
            name="hero-users"
            class={@icon_class}
          />
        </div>
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
          {@title}
        </h3>
        <p class="text-3xl font-bold text-gray-900 dark:text-white mt-2">
          {@count}
        </p>
        <p class="text-sm text-gray-600 dark:text-gray-400 mt-1">
          {@description}
        </p>
      </div>
    </div>
    """
  end

  attr :topic, :string, required: true
  attr :count, :string, required: true
  attr :activity, :string, required: true
  attr :description, :string, required: true

  defp topic_item(assigns) do
    ~H"""
    <div class="flex items-center justify-between p-3 bg-gray-50 dark:bg-gray-700 rounded-lg">
      <div class="flex items-center space-x-3">
        <div class={[
          "h-3 w-3 rounded-full",
          case @activity do
            "high" -> "bg-red-400 animate-pulse"
            "medium" -> "bg-yellow-400"
            "low" -> "bg-green-400"
            _ -> "bg-gray-400"
          end
        ]}>
        </div>
        <div>
          <p class="text-sm font-medium text-gray-900 dark:text-white">
            {@topic}
          </p>
          <p class="text-xs text-gray-600 dark:text-gray-400">
            {@description}
          </p>
        </div>
      </div>
      <span class="text-sm font-medium text-gray-600 dark:text-gray-400">
        {@count} entries
      </span>
    </div>
    """
  end

  attr :activity, :map, required: true

  defp blackboard_activity_item(assigns) do
    ~H"""
    <div class="flex items-start space-x-3">
      <div class="h-2 w-2 bg-purple-400 rounded-full mt-2"></div>
      <div class="flex-1">
        <p class="text-sm text-gray-900 dark:text-white">
          {Map.get(@activity, :action, "Frame updated")} in
          <span class="font-medium">{Map.get(@activity, :frame, "unknown")}</span>
        </p>
        <p class="text-xs text-gray-500 dark:text-gray-400">
          {Map.get(@activity, :timestamp, "Just now")}
        </p>
      </div>
    </div>
    """
  end

  attr :result, :map, required: true

  defp search_result_item(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-4">
      <div class="flex items-start space-x-4">
        <div class={[
          "p-2 rounded-lg flex-shrink-0",
          case Map.get(@result, :type, :unknown) do
            :agent -> "bg-blue-100 dark:bg-blue-900/20"
            :log -> "bg-yellow-100 dark:bg-yellow-900/20"
            :metric -> "bg-green-100 dark:bg-green-900/20"
            :blackboard -> "bg-purple-100 dark:bg-purple-900/20"
            _ -> "bg-gray-100 dark:bg-gray-900/20"
          end
        ]}>
          <.icon
            name={
              case Map.get(@result, :type, :unknown) do
                :agent -> "hero-users"
                :log -> "hero-document-text"
                :metric -> "hero-chart-bar"
                :blackboard -> "hero-clipboard"
                _ -> "hero-question-mark-circle"
              end
            }
            class="h-5 w-5 text-gray-600 dark:text-gray-400"
          />
        </div>

        <div class="flex-1">
          <h3 class="text-lg font-medium text-gray-900 dark:text-white">
            {Map.get(@result, :title, "Unknown Result")}
          </h3>
          <p class="text-gray-600 dark:text-gray-400 mt-1">
            {Map.get(@result, :description, "No description available")}
          </p>
          <div class="flex items-center space-x-4 mt-2">
            <span class="text-sm text-gray-500 dark:text-gray-400">
              Type: {Map.get(@result, :type, :unknown) |> Atom.to_string() |> String.capitalize()}
            </span>
            <span class="text-sm text-gray-500 dark:text-gray-400">
              Relevance: {Map.get(@result, :relevance, 0)}%
            </span>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # ============================================================================
  # STORAGE ADAPTER CARD COMPONENT
  # ============================================================================

  attr :name, :string, required: true
  attr :status, :string, required: true
  attr :operations, :string, required: true
  attr :latency, :string, required: true
  attr :color, :string, required: true

  defp storage_adapter_card(assigns) do
    status_color =
      case assigns.status do
        "healthy" -> "text-green-600 dark:text-green-400"
        "degraded" -> "text-yellow-600 dark:text-yellow-400"
        "unhealthy" -> "text-red-600 dark:text-red-400"
        _ -> "text-gray-600 dark:text-gray-400"
      end

    assigns = assign(assigns, :status_color, status_color)

    bg_color =
      case assigns.color do
        "green" -> "bg-green-100 dark:bg-green-900/20"
        "blue" -> "bg-blue-100 dark:bg-blue-900/20"
        "purple" -> "bg-purple-100 dark:bg-purple-900/20"
        "orange" -> "bg-orange-100 dark:bg-orange-900/20"
        _ -> "bg-gray-100 dark:bg-gray-900/20"
      end

    assigns = assign(assigns, :bg_color, bg_color)

    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
      <div class="flex items-center justify-between mb-4">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
          {@name}
        </h3>
        <div class={[
          "px-2 py-1 text-xs font-medium rounded",
          @status_color
        ]}>
          {String.capitalize(@status)}
        </div>
      </div>

      <div class="space-y-3">
        <div>
          <p class="text-sm text-gray-600 dark:text-gray-400">Operations/sec</p>
          <p class="text-2xl font-bold text-gray-900 dark:text-white">
            {@operations}
          </p>
        </div>

        <div>
          <p class="text-sm text-gray-600 dark:text-gray-400">Avg Latency</p>
          <p class="text-xl font-semibold text-gray-900 dark:text-white">
            {@latency}
          </p>
        </div>
      </div>

      <div class={["mt-4 p-3 rounded-lg", @bg_color]}>
        <div class="flex items-center justify-between text-sm">
          <span class="font-medium">Status</span>
          <span class="text-gray-700 dark:text-gray-300">Operational</span>
        </div>
      </div>
    </div>
    """
  end

  # ============================================================================
  # QUALITY GATE STATUS COMPONENT
  # ============================================================================

  attr :name, :string, required: true
  attr :status, :string, required: true
  attr :violations, :integer, required: true
  attr :description, :string, required: true

  defp quality_gate_status(assigns) do
    status_icon =
      case assigns.status do
        "passing" -> "hero-check-circle"
        "warning" -> "hero-exclamation-triangle"
        "failing" -> "hero-x-circle"
        _ -> "hero-question-mark-circle"
      end

    assigns = assign(assigns, :status_icon, status_icon)

    status_color =
      case assigns.status do
        "passing" -> "text-green-600 dark:text-green-400"
        "warning" -> "text-yellow-600 dark:text-yellow-400"
        "failing" -> "text-red-600 dark:text-red-400"
        _ -> "text-gray-600 dark:text-gray-400"
      end

    icon_class = "h-6 w-6 " <> status_color
    assigns = assign(assigns, :icon_class, icon_class)
    assigns = assign(assigns, :status_color, status_color)

    bg_color =
      case assigns.status do
        "passing" -> "bg-green-50 dark:bg-green-900/10"
        "warning" -> "bg-yellow-50 dark:bg-yellow-900/10"
        "failing" -> "bg-red-50 dark:bg-red-900/10"
        _ -> "bg-gray-50 dark:bg-gray-900/10"
      end

    assigns = assign(assigns, :bg_color, bg_color)

    ~H"""
    <div class={["flex items-center justify-between p-4 rounded-lg border", @bg_color]}>
      <div class="flex items-center space-x-3">
        <.icon name={@status_icon} class={@icon_class} />
        <div>
          <h3 class="font-medium text-gray-900 dark:text-white">
            {@name}
          </h3>
          <p class="text-sm text-gray-600 dark:text-gray-400">
            {@description}
          </p>
        </div>
      </div>

      <div class="text-right">
        <p class={["text-2xl font-bold", @status_color]}>
          {@violations}
        </p>
        <p class="text-xs text-gray-600 dark:text-gray-400">
          violations
        </p>
      </div>
    </div>
    """
  end
end
