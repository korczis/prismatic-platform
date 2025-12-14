defmodule PrismaticWeb.KnowledgePerformanceLive do
  @moduledoc """
  Real-time performance monitoring dashboard for DuckDB knowledge management.

  Features:
  - Real-time query performance metrics
  - Connection pool health monitoring
  - API endpoint latency tracking
  - Error rate and availability monitoring
  - Historical performance data visualization
  - Resource consumption tracking
  - Automated alerting for degraded performance

  Refresh interval: 5 seconds
  """

  use PrismaticWeb, :live_view

  alias PrismaticStorage.DuckDB.ConnectionPool
  alias PrismaticStorage.DuckDB.Telemetry

  require Logger

  @refresh_interval 5_000

  # ----------------------------------------------------------------------------
  # Mount & Setup
  # ----------------------------------------------------------------------------

  @impl true
  def mount(_params, _session, socket) do
    # Subscribe to telemetry events
    if connected?(socket) do
      :telemetry.attach_many(
        "knowledge-performance-dashboard",
        [
          [:prismatic_storage_duckdb, :query, :stop],
          [:prismatic_storage_duckdb, :health, :check],
          [:prismatic_storage_duckdb, :performance, :degraded],
          [:prismatic_storage_duckdb, :error, :threshold_exceeded]
        ],
        &handle_telemetry_event/4,
        socket.assigns
      )

      # Schedule periodic refresh
      schedule_refresh()
    end

    socket =
      socket
      |> assign(:page_title, "Knowledge Performance")
      |> assign(:current_user, nil)
      |> assign(:loading, true)
      |> assign(:metrics, nil)
      |> assign(:health_status, :unknown)
      |> assign(:recent_queries, [])
      |> assign(:alerts, [])
      |> assign(:query_history, initialize_query_history())
      |> load_initial_metrics()

    {:ok, socket}
  end

  @impl true
  def terminate(_reason, _socket) do
    :telemetry.detach("knowledge-performance-dashboard")
    :ok
  end

  # ----------------------------------------------------------------------------
  # Event Handlers
  # ----------------------------------------------------------------------------

  @impl true
  def handle_event("refresh_metrics", _params, socket) do
    {:noreply, load_initial_metrics(socket)}
  end

  @impl true
  def handle_event("clear_alerts", _params, socket) do
    {:noreply, assign(socket, :alerts, [])}
  end

  @impl true
  def handle_event("run_health_check", _params, socket) do
    case ConnectionPool.health_check() do
      %{status: status, details: _details} ->
        socket =
          socket
          |> assign(:health_status, status)
          |> put_flash(:info, "Health check completed: #{status}")

        {:noreply, socket}

      _ ->
        {:noreply, put_flash(socket, :error, "Health check failed")}
    end
  end

  # ----------------------------------------------------------------------------
  # Info Handlers
  # ----------------------------------------------------------------------------

  @impl true
  def handle_info(:refresh, socket) do
    schedule_refresh()

    socket = load_initial_metrics(socket)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:telemetry_query, query_data}, socket) do
    # Update recent queries list
    recent_queries = Enum.take([query_data | socket.assigns.recent_queries], 10)

    # Update query history for chart
    query_history = update_query_history(socket.assigns.query_history, query_data)

    {:noreply,
     socket
     |> assign(:recent_queries, recent_queries)
     |> assign(:query_history, query_history)}
  end

  @impl true
  def handle_info({:telemetry_health, health_data}, socket) do
    {:noreply, assign(socket, :health_status, health_data.status)}
  end

  @impl true
  def handle_info({:telemetry_alert, alert}, socket) do
    alerts = Enum.take([alert | socket.assigns.alerts], 5)
    {:noreply, assign(socket, :alerts, alerts)}
  end

  # ----------------------------------------------------------------------------
  # Render
  # ----------------------------------------------------------------------------

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gradient-to-br from-gray-50 via-white to-gray-50 dark:from-gray-900 dark:via-gray-800 dark:to-gray-900">
      <!-- Navigation -->
      <.main_navbar current_page={:knowledge_performance} current_user={@current_user} />
      
    <!-- Main Content -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <!-- Header -->
        <div class="mb-8">
          <div class="flex items-center justify-between">
            <div>
              <h1 class="text-4xl font-bold text-transparent bg-clip-text bg-gradient-to-r from-indigo-600 via-purple-600 to-blue-600 dark:from-indigo-400 dark:via-purple-400 dark:to-blue-400 mb-2">
                Knowledge Performance
              </h1>
              <p class="text-gray-600 dark:text-gray-400">
                Real-time monitoring for DuckDB knowledge management system
              </p>
            </div>
            <div class="flex gap-2">
              <button
                phx-click="refresh_metrics"
                class="inline-flex items-center px-4 py-2 bg-white dark:bg-gray-800 text-gray-700 dark:text-gray-300 rounded-lg shadow-sm hover:bg-gray-50 dark:hover:bg-gray-700 transition-all"
              >
                <svg
                  class="w-5 h-5 mr-2"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15"
                  />
                </svg>
                Refresh
              </button>
              <button
                phx-click="run_health_check"
                class="inline-flex items-center px-4 py-2 bg-indigo-600 text-white rounded-lg shadow-sm hover:bg-indigo-700 transition-all"
              >
                <svg class="w-5 h-5 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M9 5H7a2 2 0 00-2 2v12a2 2 0 002 2h10a2 2 0 002-2V7a2 2 0 00-2-2h-2M9 5a2 2 0 002 2h2a2 2 0 002-2M9 5a2 2 0 012-2h2a2 2 0 012 2"
                  />
                </svg>
                Health Check
              </button>
            </div>
          </div>
        </div>
        
    <!-- Alerts -->
        <%= if @alerts != [] do %>
          <div class="mb-6">
            <div class="bg-red-50 dark:bg-red-900/20 border-l-4 border-red-500 p-4 rounded-lg">
              <div class="flex items-start justify-between">
                <div class="flex items-start">
                  <svg
                    class="w-5 h-5 text-red-500 mr-3 mt-0.5"
                    fill="currentColor"
                    viewBox="0 0 20 20"
                  >
                    <path
                      fill-rule="evenodd"
                      d="M8.257 3.099c.765-1.36 2.722-1.36 3.486 0l5.58 9.92c.75 1.334-.213 2.98-1.742 2.98H4.42c-1.53 0-2.493-1.646-1.743-2.98l5.58-9.92zM11 13a1 1 0 11-2 0 1 1 0 012 0zm-1-8a1 1 0 00-1 1v3a1 1 0 002 0V6a1 1 0 00-1-1z"
                      clip-rule="evenodd"
                    />
                  </svg>
                  <div>
                    <h3 class="text-sm font-medium text-red-800 dark:text-red-200 mb-2">
                      Active Alerts
                    </h3>
                    <%= for alert <- @alerts do %>
                      <p class="text-sm text-red-700 dark:text-red-300 mb-1">
                        {format_alert(alert)}
                      </p>
                    <% end %>
                  </div>
                </div>
                <button
                  phx-click="clear_alerts"
                  class="text-red-500 hover:text-red-700 dark:hover:text-red-300"
                >
                  <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M4.293 4.293a1 1 0 011.414 0L10 8.586l4.293-4.293a1 1 0 111.414 1.414L11.414 10l4.293 4.293a1 1 0 01-1.414 1.414L10 11.414l-4.293 4.293a1 1 0 01-1.414-1.414L8.586 10 4.293 5.707a1 1 0 010-1.414z"
                      clip-rule="evenodd"
                    />
                  </svg>
                </button>
              </div>
            </div>
          </div>
        <% end %>
        
    <!-- Loading State -->
        <%= if @loading do %>
          <div class="flex items-center justify-center py-12">
            <div class="animate-spin rounded-full h-12 w-12 border-b-2 border-indigo-600"></div>
          </div>
        <% end %>
        
    <!-- Metrics Grid -->
        <%= if !@loading and @metrics do %>
          <!-- Health Status Card -->
          <div class="mb-6">
            <.health_status_card status={@health_status} metrics={@metrics} />
          </div>
          
    <!-- Key Metrics Cards -->
          <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6 mb-8">
            <.metric_card
              title="Total Queries"
              value={@metrics.query_count}
              icon="chart"
              color="blue"
            />
            <.metric_card
              title="Queries/Second"
              value={Float.round(@metrics.queries_per_second, 2)}
              icon="zap"
              color="green"
            />
            <.metric_card
              title="Uptime"
              value={format_uptime(@metrics.uptime_seconds)}
              icon="clock"
              color="purple"
            />
            <.metric_card
              title="Total Records"
              value={@metrics.total_records}
              icon="database"
              color="indigo"
            />
          </div>
          
    <!-- Database Composition -->
          <div class="grid grid-cols-1 lg:grid-cols-2 gap-6 mb-8">
            <.database_composition_card metrics={@metrics} />
            <.performance_stats_card metrics={@metrics} />
          </div>
          
    <!-- Recent Queries -->
          <%= if @recent_queries != [] do %>
            <div class="bg-white dark:bg-gray-800 rounded-2xl shadow-lg border border-gray-200 dark:border-gray-700 p-6 mb-8">
              <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4 flex items-center">
                <svg
                  class="w-5 h-5 mr-2 text-indigo-500"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M13 10V3L4 14h7v7l9-11h-7z"
                  />
                </svg>
                Recent Queries
              </h3>
              <div class="space-y-2">
                <%= for query <- Enum.take(@recent_queries, 5) do %>
                  <.query_row query={query} />
                <% end %>
              </div>
            </div>
          <% end %>
          
    <!-- System Information -->
          <div class="bg-white dark:bg-gray-800 rounded-2xl shadow-lg border border-gray-200 dark:border-gray-700 p-6">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
              System Information
            </h3>
            <dl class="grid grid-cols-1 md:grid-cols-2 gap-4">
              <div>
                <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">
                  Database Path
                </dt>
                <dd class="mt-1 text-sm text-gray-900 dark:text-white font-mono">
                  {@metrics.db_path}
                </dd>
              </div>
              <div>
                <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">
                  Last Updated
                </dt>
                <dd class="mt-1 text-sm text-gray-900 dark:text-white">
                  {Calendar.strftime(@metrics.timestamp, "%Y-%m-%d %H:%M:%S UTC")}
                </dd>
              </div>
            </dl>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  # ----------------------------------------------------------------------------
  # Components
  # ----------------------------------------------------------------------------

  defp health_status_card(assigns) do
    {color, icon, message} =
      case assigns.status do
        :healthy ->
          {"green", "check-circle", "All systems operational"}

        :degraded ->
          {"yellow", "exclamation", "Performance degraded"}

        :unhealthy ->
          {"red", "x-circle", "System unhealthy"}

        _ ->
          {"gray", "question", "Status unknown"}
      end

    assigns = assign(assigns, color: color, icon: icon, message: message)

    ~H"""
    <div class={"bg-#{@color}-50 dark:bg-#{@color}-900/20 border-l-4 border-#{@color}-500 rounded-lg p-6"}>
      <div class="flex items-center">
        <div class={"flex-shrink-0 w-12 h-12 bg-#{@color}-100 dark:bg-#{@color}-900/40 rounded-full flex items-center justify-center"}>
          <%= if @icon == "check-circle" do %>
            <svg
              class={"w-6 h-6 text-#{@color}-600 dark:text-#{@color}-400"}
              fill="currentColor"
              viewBox="0 0 20 20"
            >
              <path
                fill-rule="evenodd"
                d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                clip-rule="evenodd"
              />
            </svg>
          <% end %>
        </div>
        <div class="ml-4">
          <h3 class={"text-lg font-semibold text-#{@color}-900 dark:text-#{@color}-100"}>
            {@message}
          </h3>
          <p class={"text-sm text-#{@color}-700 dark:text-#{@color}-300"}>
            Status: {@status}
          </p>
        </div>
      </div>
    </div>
    """
  end

  defp metric_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-xl shadow-lg border border-gray-200 dark:border-gray-700 p-6 hover:shadow-xl transition-shadow">
      <div class="flex items-center justify-between">
        <div>
          <p class="text-sm font-medium text-gray-500 dark:text-gray-400 mb-1">
            {@title}
          </p>
          <p class="text-3xl font-bold text-gray-900 dark:text-white">
            {@value}
          </p>
        </div>
        <div class={"w-12 h-12 bg-#{@color}-100 dark:bg-#{@color}-900/30 rounded-lg flex items-center justify-center"}>
          <svg
            class={"w-6 h-6 text-#{@color}-600 dark:text-#{@color}-400"}
            fill="none"
            stroke="currentColor"
            viewBox="0 0 24 24"
          >
            <%= if @icon == "chart" do %>
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z"
              />
            <% end %>
            <%= if @icon == "zap" do %>
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M13 10V3L4 14h7v7l9-11h-7z"
              />
            <% end %>
            <%= if @icon == "clock" do %>
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M12 8v4l3 3m6-3a9 9 0 11-18 0 9 9 0 0118 0z"
              />
            <% end %>
            <%= if @icon == "database" do %>
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M4 7v10c0 2.21 3.582 4 8 4s8-1.79 8-4V7M4 7c0 2.21 3.582 4 8 4s8-1.79 8-4M4 7c0-2.21 3.582-4 8-4s8 1.79 8 4m0 5c0 2.21-3.582 4-8 4s-8-1.79-8-4"
              />
            <% end %>
          </svg>
        </div>
      </div>
    </div>
    """
  end

  defp database_composition_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-2xl shadow-lg border border-gray-200 dark:border-gray-700 p-6">
      <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
        Database Composition
      </h3>
      <div class="space-y-3">
        <.composition_row label="Agents" value={@metrics.agents} total={@metrics.total_records} />
        <.composition_row
          label="Commands"
          value={@metrics.commands}
          total={@metrics.total_records}
        />
        <.composition_row
          label="Workflows"
          value={@metrics.workflows}
          total={@metrics.total_records}
        />
        <.composition_row
          label="Documentation"
          value={@metrics.documentation}
          total={@metrics.total_records}
        />
        <.composition_row
          label="Sessions"
          value={@metrics.sessions}
          total={@metrics.total_records}
        />
      </div>
    </div>
    """
  end

  defp composition_row(assigns) do
    percentage = if assigns.total > 0, do: assigns.value / assigns.total * 100, else: 0
    assigns = assign(assigns, :percentage, percentage)

    ~H"""
    <div>
      <div class="flex items-center justify-between mb-1">
        <span class="text-sm font-medium text-gray-700 dark:text-gray-300">{@label}</span>
        <span class="text-sm font-semibold text-gray-900 dark:text-white">
          {@value} ({Float.round(@percentage, 1)}%)
        </span>
      </div>
      <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
        <div
          class="bg-gradient-to-r from-indigo-500 to-purple-600 h-2 rounded-full transition-all duration-300"
          style={"width: #{@percentage}%"}
        >
        </div>
      </div>
    </div>
    """
  end

  defp performance_stats_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-2xl shadow-lg border border-gray-200 dark:border-gray-700 p-6">
      <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
        Performance Statistics
      </h3>
      <dl class="space-y-3">
        <div class="flex items-center justify-between">
          <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Query Count</dt>
          <dd class="text-sm font-semibold text-gray-900 dark:text-white">
            {Number.Delimit.number_to_delimited(@metrics.query_count)}
          </dd>
        </div>
        <div class="flex items-center justify-between">
          <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Throughput</dt>
          <dd class="text-sm font-semibold text-gray-900 dark:text-white">
            {Float.round(@metrics.queries_per_second, 2)} queries/sec
          </dd>
        </div>
        <div class="flex items-center justify-between">
          <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Uptime</dt>
          <dd class="text-sm font-semibold text-gray-900 dark:text-white">
            {format_uptime(@metrics.uptime_seconds)}
          </dd>
        </div>
        <div class="flex items-center justify-between">
          <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Health</dt>
          <dd class="text-sm font-semibold text-green-600 dark:text-green-400">
            {if @metrics.healthy, do: "Healthy", else: "Degraded"}
          </dd>
        </div>
      </dl>
    </div>
    """
  end

  defp query_row(assigns) do
    ~H"""
    <div class="flex items-center justify-between p-3 bg-gray-50 dark:bg-gray-700/50 rounded-lg">
      <div class="flex-1 min-w-0">
        <p class="text-sm font-medium text-gray-900 dark:text-white truncate">
          {Map.get(@query, :sql, "Unknown query")}
        </p>
        <p class="text-xs text-gray-500 dark:text-gray-400">
          {Map.get(@query, :query_type, :unknown)}
        </p>
      </div>
      <div class="ml-4 flex-shrink-0">
        <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-green-100 dark:bg-green-900/30 text-green-800 dark:text-green-200">
          {Float.round(Map.get(@query, :duration_ms, 0), 2)}ms
        </span>
      </div>
    </div>
    """
  end

  # ----------------------------------------------------------------------------
  # Private Helpers
  # ----------------------------------------------------------------------------

  defp load_initial_metrics(socket) do
    case Telemetry.collect_performance_metrics() do
      {:ok, metrics} ->
        socket
        |> assign(:metrics, metrics)
        |> assign(:health_status, if(metrics.healthy, do: :healthy, else: :degraded))
        |> assign(:loading, false)

      {:error, reason} ->
        Logger.error("Failed to load metrics: #{inspect(reason)}")

        socket
        |> assign(:loading, false)
        |> put_flash(:error, "Failed to load performance metrics")
    end
  end

  defp schedule_refresh do
    Process.send_after(self(), :refresh, @refresh_interval)
  end

  defp format_uptime(seconds) when seconds < 60, do: "#{round(seconds)}s"
  defp format_uptime(seconds) when seconds < 3600, do: "#{round(seconds / 60)}m"

  defp format_uptime(seconds) when seconds < 86_400, do: "#{Float.round(seconds / 3600, 1)}h"

  defp format_uptime(seconds), do: "#{Float.round(seconds / 86_400, 1)}d"

  defp format_alert(alert) do
    case alert.type do
      :slow_query -> "Slow query detected: #{alert.details.sql} (#{alert.details.duration_ms}ms)"
      :high_latency -> "High average latency: #{alert.details.avg_latency_ms}ms"
      :high_error_rate -> "Error rate threshold exceeded: #{alert.details.error_rate * 100}%"
      _ -> "Alert: #{inspect(alert)}"
    end
  end

  defp initialize_query_history do
    # Initialize with empty data points for the last 60 seconds
    Enum.map(0..59, fn i -> %{timestamp: i, duration_ms: 0} end)
  end

  defp update_query_history(history, query_data) do
    # Add new query data point and keep last 60 entries
    Enum.take([query_data | history], 60)
  end

  # Telemetry event handler
  @doc false
  def handle_telemetry_event([:prismatic_storage_duckdb, :query, :stop], measurements, metadata, _config) do
    query_data = %{
      sql: metadata.sql,
      query_type: metadata.query_type,
      duration_ms: measurements.duration_ms,
      timestamp: System.monotonic_time(:millisecond)
    }

    send(self(), {:telemetry_query, query_data})
  end

  def handle_telemetry_event([:prismatic_storage_duckdb, :health, :check], _measurements, metadata, _config) do
    send(self(), {:telemetry_health, metadata})
  end

  def handle_telemetry_event([:prismatic_storage_duckdb, :performance, :degraded], _measurements, metadata, _config) do
    send(self(), {:telemetry_alert, metadata})
  end

  def handle_telemetry_event(
         [:prismatic_storage_duckdb, :error, :threshold_exceeded],
         _measurements,
         metadata,
         _config
       ) do
    send(self(), {:telemetry_alert, metadata})
  end

  def handle_telemetry_event(_event, _measurements, _metadata, _config) do
    :ok
  end
end
