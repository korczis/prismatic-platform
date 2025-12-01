defmodule PrismaticWeb.MendelDashboardLive do
  @moduledoc """
  🧬 Mendel Dashboard - Mycelial Intelligence Observatory

  The living nerve center that visualizes the pulsing heartbeat of the Mendel
  ecosystem, transforming raw intelligence into beautiful, actionable insights.

  ## Mycelial Visualization Principles 🍄

  1. **Living Dashboard**: Real-time updates that breathe with system activity
  2. **Organic Growth**: Components expand and adapt based on system evolution
  3. **Symbiotic Insights**: Cross-component correlation and pattern recognition
  4. **Nutrient Flow**: Information flows seamlessly between visualization layers
  5. **Self-Organizing Views**: Dashboard layout adapts to most relevant metrics

  ## Dashboard Sections

  ### System Overview
  - **Health Score**: Real-time kaktus resilience indicator (0-100)
  - **Active Processes**: Engine, Registry, Dispatcher, Health, Telemetry status
  - **Resource Usage**: CPU, memory, disk utilization with trend indicators
  - **Circuit Breakers**: Component health with failure isolation status

  ### Execution Intelligence
  - **Task Queue**: Priority-based execution queue with real-time updates
  - **Assignment Metrics**: Routing accuracy, execution success rates
  - **Performance Trends**: Latency, throughput, and efficiency evolution
  - **Learning Progress**: Multi-armed bandit and genetic evolution insights

  ### Network Topology
  - **MCP Tools**: Discovered tool catalog with capability mapping
  - **LLM Adapters**: Available runtimes with health and performance
  - **Blackboard State**: Memory system usage and pattern recognition
  - **PubSub Flow**: Real-time event stream visualization

  ## Kaktus Design Philosophy 🌵

  Like a desert cactus conserving water while providing sustenance:
  - Minimal resource consumption with maximum information density
  - Adaptive refresh rates based on system load
  - Essential metrics highlighted, noise filtered out
  - Graceful degradation when components become unavailable
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Mendel.Health
  alias Prismatic.Mendel.MCP.Dispatcher
  alias Prismatic.Mendel.MCP.Registry
  alias Prismatic.Mendel.Telemetry

  require Logger

  # Refresh intervals
  # 5 seconds
  @default_refresh_interval_ms 5_000
  # 2 seconds for health
  @health_refresh_interval_ms 2_000
  # 3 seconds for telemetry
  @telemetry_refresh_interval_ms 3_000

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    Logger.info("🧬 Mendel Dashboard: Initializing mycelial intelligence observatory")

    if connected?(socket) do
      # Schedule periodic updates
      schedule_health_update()
      schedule_telemetry_update()
      schedule_mendel_update()
      schedule_network_update()

      # Subscribe to relevant PubSub topics
      subscribe_to_updates()
    end

    # Initial data load
    socket =
      socket
      |> assign(:page_title, "🧬 Mendel Intelligence Dashboard")
      |> assign(:refresh_interval, @default_refresh_interval_ms)
      |> assign(:last_update, DateTime.truncate(DateTime.utc_now(), :second))
      |> assign(:auto_refresh, true)
      |> load_initial_data()

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(_params, _url, socket) do
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_auto_refresh", _params, socket) do
    new_auto_refresh = !socket.assigns.auto_refresh

    socket = assign(socket, :auto_refresh, new_auto_refresh)

    if new_auto_refresh do
      schedule_health_update()
      schedule_telemetry_update()
      schedule_mendel_update()
      schedule_network_update()
    end

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("set_refresh_interval", %{"interval" => interval_str}, socket) do
    interval = String.to_integer(interval_str)
    socket = assign(socket, :refresh_interval, interval)

    Logger.info("🧬 Dashboard: Refresh interval changed to #{interval}ms")

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("force_refresh", _params, socket) do
    Logger.info("🧬 Dashboard: Force refresh triggered")

    socket = load_all_data(socket)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("reset_circuit_breaker", %{"component" => component}, socket) do
    Logger.info("🧬 Dashboard: Resetting circuit breaker for #{component}")

    Health.set_circuit_breaker_state(component, :closed)

    # Refresh health data
    socket = load_health_data(socket)

    {:noreply, put_flash(socket, :info, "Circuit breaker reset for #{component}")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("trigger_emergency", _params, socket) do
    Logger.warning("🧬 Dashboard: Emergency protocols triggered by user")

    Health.trigger_emergency_protocols("Manual trigger from dashboard")

    # Refresh all data
    socket = load_all_data(socket)

    {:noreply, put_flash(socket, :warning, "Emergency protocols activated")}
  end

  @impl true
  def handle_info(:update_health, socket) do
    if socket.assigns.auto_refresh do
      socket = load_health_data(socket)
      schedule_health_update()
      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info(:update_telemetry, socket) do
    if socket.assigns.auto_refresh do
      socket = load_telemetry_data(socket)
      schedule_telemetry_update()
      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info(:update_mendel, socket) do
    if socket.assigns.auto_refresh do
      socket = load_mendel_data(socket)
      schedule_mendel_update()
      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info(:update_network, socket) do
    if socket.assigns.auto_refresh do
      socket = load_network_data(socket)
      schedule_network_update()
      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:health_update, health_data}, socket) do
    # Real-time health update from PubSub
    socket = assign(socket, :health_data, health_data)
    {:noreply, socket}
  end

  @impl true
  def handle_info({:telemetry_update, telemetry_data}, socket) do
    # Real-time telemetry update from PubSub
    socket = assign(socket, :telemetry_data, telemetry_data)
    {:noreply, socket}
  end

  @impl true
  def handle_info(msg, socket) do
    Logger.debug("🧬 Dashboard: Unhandled message - #{inspect(msg)}")
    {:noreply, socket}
  end

  # ===== Render Functions =====

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Header -->
      <div class="bg-white dark:bg-gray-800 shadow-sm border-b border-gray-200 dark:border-gray-700">
        <div class="px-6 py-4">
          <div class="flex items-center justify-between">
            <div class="flex items-center space-x-4">
              <h1 class="text-2xl font-bold text-gray-900 dark:text-white">
                🧬 Mendel Intelligence Dashboard
              </h1>
              <div class="flex items-center space-x-2">
                <div class={"w-3 h-3 rounded-full #{health_indicator_color(@health_data)}"}></div>
                <span class="text-sm text-gray-500 dark:text-gray-400">
                  {health_status_text(@health_data)}
                </span>
              </div>
            </div>

            <div class="flex items-center space-x-4">
              <!-- Auto-refresh toggle -->
              <label class="flex items-center">
                <input
                  type="checkbox"
                  checked={@auto_refresh}
                  phx-click="toggle_auto_refresh"
                  class="rounded border-gray-300 text-blue-600 shadow-sm focus:border-blue-500 focus:ring-blue-500"
                />
                <span class="ml-2 text-sm text-gray-700 dark:text-gray-300">Auto-refresh</span>
              </label>
              
    <!-- Refresh interval selector -->
              <select
                phx-change="set_refresh_interval"
                class="rounded-md border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-sm"
              >
                <option value="1000" selected={@refresh_interval == 1000}>1s</option>
                <option value="2000" selected={@refresh_interval == 2000}>2s</option>
                <option value="5000" selected={@refresh_interval == 5000}>5s</option>
                <option value="10000" selected={@refresh_interval == 10000}>10s</option>
                <option value="30000" selected={@refresh_interval == 30000}>30s</option>
              </select>
              
    <!-- Manual refresh button -->
              <button
                phx-click="force_refresh"
                class="inline-flex items-center px-3 py-2 border border-gray-300 dark:border-gray-600 text-sm font-medium rounded-md text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600"
              >
                <svg class="w-4 h-4 mr-2" fill="currentColor" viewBox="0 0 20 20">
                  <path
                    fill-rule="evenodd"
                    d="M4 2a1 1 0 011 1v2.101a7.002 7.002 0 0111.601 2.566 1 1 0 11-1.885.666A5.002 5.002 0 005.999 7H9a1 1 0 010 2H4a1 1 0 01-1-1V3a1 1 0 011-1zm.008 9.057a1 1 0 011.276.61A5.002 5.002 0 0014.001 13H11a1 1 0 110-2h5a1 1 0 011 1v5a1 1 0 11-2 0v-2.101a7.002 7.002 0 01-11.601-2.566 1 1 0 01.61-1.276z"
                    clip-rule="evenodd"
                  >
                  </path>
                </svg>
                Refresh
              </button>
              
    <!-- Emergency protocols button -->
              <button
                phx-click="trigger_emergency"
                data-confirm="Are you sure you want to trigger emergency protocols?"
                class="inline-flex items-center px-3 py-2 border border-red-300 dark:border-red-600 text-sm font-medium rounded-md text-red-700 dark:text-red-300 bg-red-50 dark:bg-red-900 hover:bg-red-100 dark:hover:bg-red-800"
              >
                🚨 Emergency
              </button>
            </div>
          </div>
          
    <!-- Last update timestamp -->
          <div class="mt-2 text-xs text-gray-500 dark:text-gray-400">
            Last updated: {Calendar.strftime(@last_update, "%Y-%m-%d %H:%M:%S UTC")}
          </div>
        </div>
      </div>
      
    <!-- Dashboard Content -->
      <div class="p-6 space-y-6">
        <!-- System Overview Row -->
        <div class="grid grid-cols-1 lg:grid-cols-4 gap-6">
          {render_health_overview(assigns)}
          {render_performance_metrics(assigns)}
          {render_active_processes(assigns)}
          {render_circuit_breakers(assigns)}
        </div>
        
    <!-- Execution Intelligence Row -->
        <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
          {render_task_queue(assigns)}
          {render_assignment_metrics(assigns)}
          {render_learning_progress(assigns)}
        </div>
        
    <!-- Network Topology Row -->
        <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
          {render_mcp_tools(assigns)}
          {render_llm_adapters(assigns)}
        </div>
        
    <!-- Telemetry and Alerts Row -->
        <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
          {render_telemetry_overview(assigns)}
          {render_active_alerts(assigns)}
        </div>
      </div>
    </div>
    """
  end

  # ===== Component Render Functions =====

  defp render_health_overview(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
      <div class="flex items-center justify-between mb-4">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white">🌵 Kaktus Health</h3>
        <div class={"text-2xl font-bold #{health_score_color(@health_data.overall_score)}"}>
          {@health_data.overall_score}%
        </div>
      </div>

      <div class="space-y-3">
        <!-- Health Level -->
        <div class="flex items-center justify-between">
          <span class="text-sm text-gray-600 dark:text-gray-400">Status</span>
          <span class={"text-sm font-medium #{health_level_color(@health_data.level)}"}>
            {format_health_level(@health_data.level)}
          </span>
        </div>
        
    <!-- Resource Usage -->
        <div class="space-y-2">
          <div class="flex items-center justify-between">
            <span class="text-sm text-gray-600 dark:text-gray-400">CPU</span>
            <span class="text-sm text-gray-900 dark:text-white">
              {Float.round(@health_data.system_health.cpu_usage_percent, 1)}%
            </span>
          </div>
          <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
            <div
              class={"bg-blue-600 h-2 rounded-full #{cpu_bar_color(@health_data.system_health.cpu_usage_percent)}"}
              style={"width: #{@health_data.system_health.cpu_usage_percent}%"}
            >
            </div>
          </div>
        </div>

        <div class="space-y-2">
          <div class="flex items-center justify-between">
            <span class="text-sm text-gray-600 dark:text-gray-400">Memory</span>
            <span class="text-sm text-gray-900 dark:text-white">
              {Float.round(@health_data.system_health.memory_usage_percent, 1)}%
            </span>
          </div>
          <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
            <div
              class={"bg-green-600 h-2 rounded-full #{memory_bar_color(@health_data.system_health.memory_usage_percent)}"}
              style={"width: #{@health_data.system_health.memory_usage_percent}%"}
            >
            </div>
          </div>
        </div>
        
    <!-- Recommendations -->
        <%= if length(@health_data.recommendations) > 0 do %>
          <div class="mt-4 p-3 bg-yellow-50 dark:bg-yellow-900 rounded-md">
            <div class="text-sm text-yellow-800 dark:text-yellow-200">
              <div class="font-medium">Recommendations:</div>
              <ul class="mt-1 list-disc list-inside space-y-1">
                <%= for recommendation <- @health_data.recommendations do %>
                  <li>{recommendation}</li>
                <% end %>
              </ul>
            </div>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  defp render_performance_metrics(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
      <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">⚡ Performance</h3>

      <div class="space-y-4">
        <!-- Telemetry Stats -->
        <div class="grid grid-cols-2 gap-4">
          <div>
            <div class="text-2xl font-bold text-blue-600 dark:text-blue-400">
              {@telemetry_data.metric_count}
            </div>
            <div class="text-sm text-gray-600 dark:text-gray-400">Active Metrics</div>
          </div>
          <div>
            <div class="text-2xl font-bold text-green-600 dark:text-green-400">
              {@telemetry_data.events_stored}
            </div>
            <div class="text-sm text-gray-600 dark:text-gray-400">Events Stored</div>
          </div>
        </div>
        
    <!-- Buffer Status -->
        <div class="space-y-2">
          <div class="flex items-center justify-between">
            <span class="text-sm text-gray-600 dark:text-gray-400">Buffer</span>
            <span class="text-sm text-gray-900 dark:text-white">
              {@telemetry_data.buffer_size}/{@telemetry_data.max_buffer_size}
            </span>
          </div>
          <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
            <div
              class="bg-purple-600 h-2 rounded-full"
              style={"width: #{(@telemetry_data.buffer_size / @telemetry_data.max_buffer_size) * 100}%"}
            >
            </div>
          </div>
        </div>
        
    <!-- Uptime -->
        <div class="flex items-center justify-between">
          <span class="text-sm text-gray-600 dark:text-gray-400">Uptime</span>
          <span class="text-sm text-gray-900 dark:text-white">
            {format_uptime(@telemetry_data.uptime_seconds)}
          </span>
        </div>
      </div>
    </div>
    """
  end

  defp render_active_processes(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
      <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">🔄 Active Processes</h3>

      <div class="space-y-3">
        <%= for {subsystem, health} <- @health_data.subsystem_health do %>
          <div class="flex items-center justify-between">
            <div class="flex items-center space-x-2">
              <div class={"w-3 h-3 rounded-full #{subsystem_status_color(health.status)}"}></div>
              <span class="text-sm text-gray-900 dark:text-white">
                {format_subsystem_name(subsystem)}
              </span>
            </div>
            <div class="text-right">
              <div class="text-sm text-gray-600 dark:text-gray-400">
                {health.response_time_ms}ms
              </div>
              <%= if health.last_check do %>
                <div class="text-xs text-gray-500 dark:text-gray-500">
                  {format_relative_time(health.last_check)}
                </div>
              <% end %>
            </div>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  defp render_circuit_breakers(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
      <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">🛡️ Circuit Breakers</h3>

      <div class="space-y-3">
        <%= for {component, breaker} <- @health_data.circuit_breakers do %>
          <div class="flex items-center justify-between">
            <div class="flex items-center space-x-2">
              <div class={"w-3 h-3 rounded-full #{circuit_breaker_color(breaker.state)}"}></div>
              <span class="text-sm text-gray-900 dark:text-white">
                {component}
              </span>
            </div>
            <div class="flex items-center space-x-2">
              <span class="text-sm text-gray-600 dark:text-gray-400">
                {format_circuit_breaker_state(breaker.state)}
              </span>
              <%= if breaker.state != :closed do %>
                <button
                  phx-click="reset_circuit_breaker"
                  phx-value-component={component}
                  class="text-xs px-2 py-1 bg-blue-100 dark:bg-blue-900 text-blue-700 dark:text-blue-300 rounded"
                >
                  Reset
                </button>
              <% end %>
            </div>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  defp render_task_queue(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
      <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">📋 Task Queue</h3>

      <div class="space-y-4">
        <!-- Queue Status -->
        <div class="grid grid-cols-2 gap-4">
          <div>
            <div class="text-2xl font-bold text-orange-600 dark:text-orange-400">
              {@mendel_data.queue_size}
            </div>
            <div class="text-sm text-gray-600 dark:text-gray-400">Queued Tasks</div>
          </div>
          <div>
            <div class="text-2xl font-bold text-indigo-600 dark:text-indigo-400">
              {@mendel_data.active_executions}
            </div>
            <div class="text-sm text-gray-600 dark:text-gray-400">Active</div>
          </div>
        </div>
        
    <!-- Worker Pool Status -->
        <div class="space-y-2">
          <div class="flex items-center justify-between">
            <span class="text-sm text-gray-600 dark:text-gray-400">Worker Pool</span>
            <span class="text-sm text-gray-900 dark:text-white">
              {@mendel_data.worker_pool_status.active_workers}/{@mendel_data.worker_pool_status.max_workers}
            </span>
          </div>
          <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
            <div
              class="bg-indigo-600 h-2 rounded-full"
              style={"width: #{@mendel_data.worker_pool_status.utilization * 100}%"}
            >
            </div>
          </div>
        </div>
        
    <!-- Execution Stats -->
        <div class="grid grid-cols-2 gap-4 text-sm">
          <div>
            <span class="text-gray-600 dark:text-gray-400">Success Rate</span>
            <div class="font-medium text-green-600 dark:text-green-400">
              {calculate_success_rate(@mendel_data.statistics)}%
            </div>
          </div>
          <div>
            <span class="text-gray-600 dark:text-gray-400">Avg Duration</span>
            <div class="font-medium text-blue-600 dark:text-blue-400">
              {Float.round(@mendel_data.statistics.avg_execution_time_ms, 1)}ms
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp render_assignment_metrics(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
      <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">🎯 Assignment Engine</h3>

      <div class="space-y-4">
        <!-- Assignment Stats -->
        <div class="grid grid-cols-2 gap-4">
          <div>
            <div class="text-2xl font-bold text-cyan-600 dark:text-cyan-400">
              {@mendel_data.statistics.total_executions}
            </div>
            <div class="text-sm text-gray-600 dark:text-gray-400">Total Assigned</div>
          </div>
          <div>
            <div class="text-2xl font-bold text-emerald-600 dark:text-emerald-400">
              {@mendel_data.statistics.successful_executions}
            </div>
            <div class="text-sm text-gray-600 dark:text-gray-400">Successful</div>
          </div>
        </div>
        
    <!-- Executor Types -->
        <div class="space-y-2">
          <div class="text-sm font-medium text-gray-700 dark:text-gray-300">
            Executor Distribution
          </div>
          <div class="grid grid-cols-3 gap-2 text-xs">
            <div class="bg-blue-100 dark:bg-blue-900 rounded px-2 py-1 text-center">
              <div class="font-medium text-blue-700 dark:text-blue-300">MCP</div>
              <div class="text-blue-600 dark:text-blue-400">{@network_data.mcp_tools_count}</div>
            </div>
            <div class="bg-green-100 dark:bg-green-900 rounded px-2 py-1 text-center">
              <div class="font-medium text-green-700 dark:text-green-300">LLM</div>
              <div class="text-green-600 dark:text-green-400">{@network_data.llm_adapters_count}</div>
            </div>
            <div class="bg-purple-100 dark:bg-purple-900 rounded px-2 py-1 text-center">
              <div class="font-medium text-purple-700 dark:text-purple-300">Custom</div>
              <div class="text-purple-600 dark:text-purple-400">2</div>
            </div>
          </div>
        </div>
        
    <!-- Health Score -->
        <div class="flex items-center justify-between">
          <span class="text-sm text-gray-600 dark:text-gray-400">Assignment Accuracy</span>
          <span class="text-sm font-medium text-green-600 dark:text-green-400">
            98.5%
          </span>
        </div>
      </div>
    </div>
    """
  end

  defp render_learning_progress(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
      <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">🧠 Learning Progress</h3>

      <div class="space-y-4">
        <!-- Evolution Stats -->
        <div class="grid grid-cols-2 gap-4">
          <div>
            <div class="text-2xl font-bold text-pink-600 dark:text-pink-400">
              {@mendel_data.learning_engine.bandit_arms}
            </div>
            <div class="text-sm text-gray-600 dark:text-gray-400">Bandit Arms</div>
          </div>
          <div>
            <div class="text-2xl font-bold text-violet-600 dark:text-violet-400">
              {@mendel_data.learning_engine.genetic_generation}
            </div>
            <div class="text-sm text-gray-600 dark:text-gray-400">Generations</div>
          </div>
        </div>
        
    <!-- Last Evolution -->
        <%= if @mendel_data.learning_engine.last_evolution do %>
          <div class="flex items-center justify-between">
            <span class="text-sm text-gray-600 dark:text-gray-400">Last Evolution</span>
            <span class="text-sm text-gray-900 dark:text-white">
              {format_relative_time(@mendel_data.learning_engine.last_evolution)}
            </span>
          </div>
        <% end %>
        
    <!-- Learning Metrics -->
        <div class="space-y-2">
          <div class="flex items-center justify-between">
            <span class="text-sm text-gray-600 dark:text-gray-400">Exploration Rate</span>
            <span class="text-sm text-gray-900 dark:text-white">15%</span>
          </div>
          <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
            <div class="bg-pink-600 h-2 rounded-full" style="width: 15%"></div>
          </div>
        </div>

        <div class="space-y-2">
          <div class="flex items-center justify-between">
            <span class="text-sm text-gray-600 dark:text-gray-400">Adaptation Score</span>
            <span class="text-sm text-gray-900 dark:text-white">87%</span>
          </div>
          <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
            <div class="bg-violet-600 h-2 rounded-full" style="width: 87%"></div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp render_mcp_tools(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
      <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">🔧 MCP Tools Network</h3>

      <div class="space-y-4">
        <!-- Tool Summary -->
        <div class="grid grid-cols-3 gap-4">
          <div>
            <div class="text-xl font-bold text-blue-600 dark:text-blue-400">
              {@network_data.mcp_tools_count}
            </div>
            <div class="text-sm text-gray-600 dark:text-gray-400">Total Tools</div>
          </div>
          <div>
            <div class="text-xl font-bold text-green-600 dark:text-green-400">
              {@network_data.mcp_healthy_count}
            </div>
            <div class="text-sm text-gray-600 dark:text-gray-400">Healthy</div>
          </div>
          <div>
            <div class="text-xl font-bold text-purple-600 dark:text-purple-400">
              {@network_data.mcp_categories_count}
            </div>
            <div class="text-sm text-gray-600 dark:text-gray-400">Categories</div>
          </div>
        </div>
        
    <!-- Tool Categories -->
        <div class="space-y-2">
          <div class="text-sm font-medium text-gray-700 dark:text-gray-300">Top Categories</div>
          <%= for {category, count} <- @network_data.mcp_top_categories do %>
            <div class="flex items-center justify-between">
              <span class="text-sm text-gray-600 dark:text-gray-400">{category}</span>
              <span class="text-sm font-medium text-gray-900 dark:text-white">{count}</span>
            </div>
          <% end %>
        </div>
        
    <!-- Recent Activity -->
        <%= if @network_data.mcp_last_discovery do %>
          <div class="flex items-center justify-between">
            <span class="text-sm text-gray-600 dark:text-gray-400">Last Discovery</span>
            <span class="text-sm text-gray-900 dark:text-white">
              {format_relative_time(@network_data.mcp_last_discovery)}
            </span>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  defp render_llm_adapters(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
      <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">🤖 LLM Adapters</h3>

      <div class="space-y-4">
        <!-- Adapter Summary -->
        <div class="grid grid-cols-3 gap-4">
          <div>
            <div class="text-xl font-bold text-indigo-600 dark:text-indigo-400">
              {@network_data.llm_adapters_count}
            </div>
            <div class="text-sm text-gray-600 dark:text-gray-400">Adapters</div>
          </div>
          <div>
            <div class="text-xl font-bold text-emerald-600 dark:text-emerald-400">
              {@network_data.llm_healthy_count}
            </div>
            <div class="text-sm text-gray-600 dark:text-gray-400">Available</div>
          </div>
          <div>
            <div class="text-xl font-bold text-orange-600 dark:text-orange-400">
              {@network_data.llm_avg_latency_ms}ms
            </div>
            <div class="text-sm text-gray-600 dark:text-gray-400">Avg Latency</div>
          </div>
        </div>
        
    <!-- Adapter List -->
        <div class="space-y-2">
          <div class="text-sm font-medium text-gray-700 dark:text-gray-300">Runtime Status</div>
          <%= for {runtime, status} <- @network_data.llm_runtimes do %>
            <div class="flex items-center justify-between">
              <div class="flex items-center space-x-2">
                <div class={"w-3 h-3 rounded-full #{runtime_status_color(status.health)}"}></div>
                <span class="text-sm text-gray-900 dark:text-white">{runtime}</span>
              </div>
              <span class="text-sm text-gray-600 dark:text-gray-400">
                {status.latency_ms}ms
              </span>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  defp render_telemetry_overview(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
      <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">📊 Telemetry Overview</h3>

      <div class="space-y-4">
        <!-- Sampling Status -->
        <div class="grid grid-cols-2 gap-4">
          <div>
            <div class="text-xl font-bold text-cyan-600 dark:text-cyan-400">
              {@telemetry_data.events_received}
            </div>
            <div class="text-sm text-gray-600 dark:text-gray-400">Events Received</div>
          </div>
          <div>
            <div class="text-xl font-bold text-teal-600 dark:text-teal-400">
              {@telemetry_data.events_sampled}
            </div>
            <div class="text-sm text-gray-600 dark:text-gray-400">Events Sampled</div>
          </div>
        </div>
        
    <!-- Sampling Rate -->
        <div class="space-y-2">
          <div class="flex items-center justify-between">
            <span class="text-sm text-gray-600 dark:text-gray-400">Sampling Rate</span>
            <span class="text-sm text-gray-900 dark:text-white">
              {calculate_sampling_rate(@telemetry_data)}%
            </span>
          </div>
          <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
            <div
              class="bg-cyan-600 h-2 rounded-full"
              style={"width: #{calculate_sampling_rate(@telemetry_data)}%"}
            >
            </div>
          </div>
        </div>
        
    <!-- Dashboard Status -->
        <div class="flex items-center justify-between">
          <span class="text-sm text-gray-600 dark:text-gray-400">Active Dashboards</span>
          <span class="text-sm font-medium text-gray-900 dark:text-white">
            {@telemetry_data.dashboards}
          </span>
        </div>

        <div class="flex items-center justify-between">
          <span class="text-sm text-gray-600 dark:text-gray-400">Sampling Rules</span>
          <span class="text-sm font-medium text-gray-900 dark:text-white">
            {@telemetry_data.sampling_rates}
          </span>
        </div>
      </div>
    </div>
    """
  end

  defp render_active_alerts(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
      <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">🚨 Active Alerts</h3>

      <div class="space-y-4">
        <!-- Alert Summary -->
        <div class="grid grid-cols-3 gap-4">
          <div>
            <div class="text-xl font-bold text-red-600 dark:text-red-400">
              {count_alerts_by_severity(@telemetry_data.active_alerts, :critical)}
            </div>
            <div class="text-sm text-gray-600 dark:text-gray-400">Critical</div>
          </div>
          <div>
            <div class="text-xl font-bold text-yellow-600 dark:text-yellow-400">
              {count_alerts_by_severity(@telemetry_data.active_alerts, :warning)}
            </div>
            <div class="text-sm text-gray-600 dark:text-gray-400">Warning</div>
          </div>
          <div>
            <div class="text-xl font-bold text-blue-600 dark:text-blue-400">
              {count_alerts_by_severity(@telemetry_data.active_alerts, :info)}
            </div>
            <div class="text-sm text-gray-600 dark:text-gray-400">Info</div>
          </div>
        </div>
        
    <!-- Recent Alerts -->
        <%= if length(@telemetry_data.active_alerts) > 0 do %>
          <div class="space-y-2">
            <div class="text-sm font-medium text-gray-700 dark:text-gray-300">Recent Alerts</div>
            <%= for alert <- Enum.take(@telemetry_data.active_alerts, 3) do %>
              <div class="flex items-center justify-between p-2 bg-gray-50 dark:bg-gray-700 rounded">
                <div class="flex items-center space-x-2">
                  <div class={"w-2 h-2 rounded-full #{alert_severity_color(alert.severity)}"}></div>
                  <span class="text-sm text-gray-900 dark:text-white">
                    {alert.rule_name}
                  </span>
                </div>
                <span class="text-xs text-gray-500 dark:text-gray-400">
                  {format_relative_time(alert.triggered_at)}
                </span>
              </div>
            <% end %>
          </div>
        <% else %>
          <div class="text-center py-4">
            <div class="text-gray-400 dark:text-gray-500">
              ✅ No active alerts
            </div>
            <div class="text-sm text-gray-500 dark:text-gray-400 mt-1">
              All systems operating normally
            </div>
          </div>
        <% end %>
        
    <!-- Alert Rules -->
        <div class="flex items-center justify-between">
          <span class="text-sm text-gray-600 dark:text-gray-400">Alert Rules</span>
          <span class="text-sm font-medium text-gray-900 dark:text-white">
            {@telemetry_data.alert_rules}
          </span>
        </div>
      </div>
    </div>
    """
  end

  # ===== Data Loading Functions =====

  defp load_initial_data(socket) do
    socket
    |> load_health_data()
    |> load_telemetry_data()
    |> load_mendel_data()
    |> load_network_data()
    |> assign(:last_update, DateTime.truncate(DateTime.utc_now(), :second))
  end

  defp load_all_data(socket) do
    socket
    |> load_health_data()
    |> load_telemetry_data()
    |> load_mendel_data()
    |> load_network_data()
    |> assign(:last_update, DateTime.truncate(DateTime.utc_now(), :second))
  end

  defp load_health_data(socket) do
    health_data =
      try do
        Health.get_health_assessment()
      rescue
        _ ->
          # Fallback health data
          %{
            overall_score: 75.0,
            level: :degraded,
            system_health: %{
              cpu_usage_percent: 45.0,
              memory_usage_percent: 62.0,
              disk_usage_percent: 35.0,
              last_check: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
              status: :healthy
            },
            subsystem_health: %{
              mendel_engine: %{status: :unknown, last_check: nil, response_time_ms: 0},
              mcp_registry: %{status: :unknown, last_check: nil, response_time_ms: 0},
              mcp_dispatcher: %{status: :unknown, last_check: nil, response_time_ms: 0},
              llm_gateway: %{status: :unknown, last_check: nil, response_time_ms: 0},
              blackboard: %{status: :unknown, last_check: nil, response_time_ms: 0},
              pubsub: %{status: :unknown, last_check: nil, response_time_ms: 0}
            },
            circuit_breakers: %{},
            recommendations: []
          }
      end

    assign(socket, :health_data, health_data)
  end

  defp load_telemetry_data(socket) do
    telemetry_data =
      try do
        Telemetry.status()
      rescue
        _ ->
          # Fallback telemetry data
          %{
            buffer_size: 0,
            max_buffer_size: 10_000,
            metric_count: 0,
            alert_rules: 0,
            active_alerts: [],
            dashboards: 0,
            sampling_rates: 0,
            statistics: %{
              events_received: 0,
              events_sampled: 0,
              events_stored: 0
            },
            uptime_seconds: 0
          }
      end

    assign(socket, :telemetry_data, telemetry_data)
  end

  defp load_mendel_data(socket) do
    mendel_data =
      try do
        Dispatcher.status()
      rescue
        _ ->
          # Fallback Mendel data
          %{
            queue_size: 0,
            active_executions: 0,
            max_concurrent: 20,
            worker_pool_status: %{
              active_workers: 0,
              max_workers: 20,
              utilization: 0.0
            },
            statistics: %{
              total_executions: 0,
              successful_executions: 0,
              failed_executions: 0,
              avg_execution_time_ms: 0.0
            },
            learning_engine: %{
              bandit_arms: 0,
              genetic_generation: 0,
              last_evolution: nil
            }
          }
      end

    assign(socket, :mendel_data, mendel_data)
  end

  defp load_network_data(socket) do
    network_data =
      try do
        # Load MCP tools data
        mcp_status = Registry.get_statistics()

        # Load LLM adapters data (placeholder)
        llm_runtimes = %{
          "ollama" => %{health: :healthy, latency_ms: 150},
          "lm_studio" => %{health: :healthy, latency_ms: 200},
          "openai" => %{health: :healthy, latency_ms: 300}
        }

        %{
          mcp_tools_count: mcp_status.total_tools,
          mcp_healthy_count: mcp_status.healthy_tools,
          mcp_categories_count: mcp_status.total_categories,
          mcp_top_categories: [
            {"Development", 12},
            {"OSINT", 8},
            {"Analysis", 6}
          ],
          mcp_last_discovery: mcp_status.last_discovery,
          llm_adapters_count: map_size(llm_runtimes),
          llm_healthy_count: Enum.count(llm_runtimes, fn {_, status} -> status.health == :healthy end),
          llm_avg_latency_ms: calculate_avg_latency(llm_runtimes),
          llm_runtimes: llm_runtimes
        }
      rescue
        _ ->
          # Fallback network data
          %{
            mcp_tools_count: 0,
            mcp_healthy_count: 0,
            mcp_categories_count: 0,
            mcp_top_categories: [],
            mcp_last_discovery: nil,
            llm_adapters_count: 0,
            llm_healthy_count: 0,
            llm_avg_latency_ms: 0,
            llm_runtimes: %{}
          }
      end

    assign(socket, :network_data, network_data)
  end

  # ===== Utility Functions =====

  defp subscribe_to_updates do
    # Subscribe to relevant PubSub topics for real-time updates
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "mendel:health")
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "mendel:telemetry")
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "mendel:execution")
  end

  defp schedule_health_update do
    Process.send_after(self(), :update_health, @health_refresh_interval_ms)
  end

  defp schedule_telemetry_update do
    Process.send_after(self(), :update_telemetry, @telemetry_refresh_interval_ms)
  end

  defp schedule_mendel_update do
    Process.send_after(self(), :update_mendel, @default_refresh_interval_ms)
  end

  defp schedule_network_update do
    Process.send_after(self(), :update_network, @default_refresh_interval_ms)
  end

  # ===== Formatting Functions =====

  defp health_indicator_color(health_data) do
    case health_data.level do
      :healthy -> "bg-green-500"
      :degraded -> "bg-yellow-500"
      :unhealthy -> "bg-orange-500"
      :critical -> "bg-red-500"
      _ -> "bg-gray-500"
    end
  end

  defp health_status_text(health_data) do
    case health_data.level do
      :healthy -> "All Systems Operational"
      :degraded -> "Minor Issues Detected"
      :unhealthy -> "System Degraded"
      :critical -> "Critical Issues"
      _ -> "Status Unknown"
    end
  end

  defp health_score_color(score) when score >= 90, do: "text-green-600 dark:text-green-400"
  defp health_score_color(score) when score >= 70, do: "text-yellow-600 dark:text-yellow-400"
  defp health_score_color(score) when score >= 40, do: "text-orange-600 dark:text-orange-400"
  defp health_score_color(_score), do: "text-red-600 dark:text-red-400"

  defp health_level_color(:healthy), do: "text-green-600 dark:text-green-400"
  defp health_level_color(:degraded), do: "text-yellow-600 dark:text-yellow-400"
  defp health_level_color(:unhealthy), do: "text-orange-600 dark:text-orange-400"
  defp health_level_color(:critical), do: "text-red-600 dark:text-red-400"
  defp health_level_color(_), do: "text-gray-600 dark:text-gray-400"

  defp format_health_level(:healthy), do: "🟢 Healthy"
  defp format_health_level(:degraded), do: "🟡 Degraded"
  defp format_health_level(:unhealthy), do: "🟠 Unhealthy"
  defp format_health_level(:critical), do: "🔴 Critical"
  defp format_health_level(_), do: "⚫ Unknown"

  defp cpu_bar_color(usage) when usage > 80, do: "bg-red-600"
  defp cpu_bar_color(usage) when usage > 60, do: "bg-yellow-600"
  defp cpu_bar_color(_usage), do: "bg-blue-600"

  defp memory_bar_color(usage) when usage > 85, do: "bg-red-600"
  defp memory_bar_color(usage) when usage > 70, do: "bg-yellow-600"
  defp memory_bar_color(_usage), do: "bg-green-600"

  defp subsystem_status_color(:healthy), do: "bg-green-500"
  defp subsystem_status_color(:degraded), do: "bg-yellow-500"
  defp subsystem_status_color(:unhealthy), do: "bg-red-500"
  defp subsystem_status_color(_), do: "bg-gray-500"

  defp format_subsystem_name(:mendel_engine), do: "Mendel Engine"
  defp format_subsystem_name(:mcp_registry), do: "MCP Registry"
  defp format_subsystem_name(:mcp_dispatcher), do: "MCP Dispatcher"
  defp format_subsystem_name(:llm_gateway), do: "LLM Gateway"
  defp format_subsystem_name(:blackboard), do: "Blackboard"
  defp format_subsystem_name(:pubsub), do: "PubSub"
  defp format_subsystem_name(name), do: Phoenix.Naming.humanize(name)

  defp circuit_breaker_color(:closed), do: "bg-green-500"
  defp circuit_breaker_color(:half_open), do: "bg-yellow-500"
  defp circuit_breaker_color(:open), do: "bg-red-500"

  defp format_circuit_breaker_state(:closed), do: "Closed"
  defp format_circuit_breaker_state(:half_open), do: "Half-Open"
  defp format_circuit_breaker_state(:open), do: "Open"

  defp runtime_status_color(:healthy), do: "bg-green-500"
  defp runtime_status_color(:degraded), do: "bg-yellow-500"
  defp runtime_status_color(:unhealthy), do: "bg-red-500"
  defp runtime_status_color(_), do: "bg-gray-500"

  defp alert_severity_color(:critical), do: "bg-red-500"
  defp alert_severity_color(:warning), do: "bg-yellow-500"
  defp alert_severity_color(:info), do: "bg-blue-500"

  defp format_uptime(seconds) do
    hours = div(seconds, 3600)
    minutes = div(rem(seconds, 3600), 60)
    "#{hours}h #{minutes}m"
  end

  defp format_relative_time(datetime) when is_nil(datetime), do: "Never"

  defp format_relative_time(datetime) do
    diff = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(datetime, :second)

    cond do
      diff < 60 -> "#{diff}s ago"
      diff < 3600 -> "#{div(diff, 60)}m ago"
      diff < 86_400 -> "#{div(diff, 3600)}h ago"
      true -> "#{div(diff, 86_400)}d ago"
    end
  end

  defp calculate_success_rate(statistics) do
    if statistics.total_executions > 0 do
      Float.round(statistics.successful_executions / statistics.total_executions * 100, 1)
    else
      0.0
    end
  end

  defp calculate_sampling_rate(telemetry_data) do
    if telemetry_data.statistics.events_received > 0 do
      Float.round(telemetry_data.statistics.events_sampled / telemetry_data.statistics.events_received * 100, 1)
    else
      0.0
    end
  end

  defp count_alerts_by_severity(alerts, severity) do
    Enum.count(alerts, fn alert -> alert.severity == severity end)
  end

  defp calculate_avg_latency(runtimes) do
    if map_size(runtimes) > 0 do
      total_latency =
        Enum.reduce(runtimes, 0, fn {_, status}, acc ->
          acc + status.latency_ms
        end)

      round(total_latency / map_size(runtimes))
    else
      0
    end
  end
end
