defmodule PrismaticWeb.TelemetryDashboardLive do
  @moduledoc """
  Real-Time Telemetry Dashboard - Comprehensive System Monitoring

  Integrates data from all telemetry systems:
  - Phase 2 (HEARTBEAT): System health and operation metrics
  - Phase 3 (MCP_HEALTH): MCP instance health monitoring
  - Phase 4 (STORAGE_FALLBACK): Storage adapter status
  - Phase 5 (CRAWLER_PATH): Crawler ingestion pipeline

  PubSub Topics:
  - "telemetry:heartbeat" - System heartbeat every 5s
  - "mcp:health" - MCP health checks every 30s
  - "storage:adapter_status" - Storage adapter health events
  - "crawler:ingestion" - Crawler pipeline events

  Updates dashboard in real-time via LiveView and Chart.js integration.
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.Components.SystemStatusComponent

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to all telemetry PubSub topics
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "telemetry:heartbeat")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:health")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "storage:adapter_status")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "crawler:ingestion")

      # Start periodic refresh for chart updates every 5 seconds
      :timer.send_interval(5000, self(), :refresh_dashboard)
    end

    socket =
      socket
      |> assign(:page_title, "System Telemetry Dashboard")
      |> assign(:current_page, :telemetry)
      |> assign(:last_update, DateTime.truncate(DateTime.utc_now(), :second))
      |> assign_system_health()
      |> assign_mcp_status()
      |> assign_storage_adapters()
      |> assign_crawler_pipeline()
      |> assign_chart_data()

    {:ok, socket}
  end

  @impl true
  def handle_info({:heartbeat, metadata}, socket) do
    # Update system health from heartbeat
    socket =
      socket
      |> assign(:system_health, %{
        status: metadata.system_health,
        uptime_seconds: metadata.uptime_seconds,
        active_processes: metadata.active_processes,
        memory_mb: metadata.memory_mb,
        timestamp: metadata.timestamp,
        node: metadata.node
      })
      |> assign(:last_update, DateTime.truncate(DateTime.utc_now(), :second))
      |> update_chart_data(:heartbeat, metadata)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:mcp_health_event, event_type, data}, socket) do
    # Update MCP status from health events
    socket = update_mcp_status(socket, event_type, data)
    {:noreply, socket}
  end

  @impl true
  def handle_info({:storage_adapter_status, adapter, status}, socket) do
    # Update storage adapter status
    socket = update_storage_adapter(socket, adapter, status)
    {:noreply, socket}
  end

  @impl true
  def handle_info({:crawler_event, event_type, data}, socket) do
    # Update crawler pipeline metrics
    socket = update_crawler_metrics(socket, event_type, data)
    {:noreply, socket}
  end

  @impl true
  def handle_info(:refresh_dashboard, socket) do
    # Periodic refresh to update UI and push chart data
    socket =
      socket
      |> assign(:last_update, DateTime.truncate(DateTime.utc_now(), :second))
      |> push_chart_updates()

    {:noreply, socket}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        {# Header #}
        <div class="mb-8">
          <div class="flex items-center justify-between">
            <div>
              <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
                📊 Real-Time System Telemetry
              </h1>
              <p class="mt-2 text-gray-600 dark:text-gray-400">
                Comprehensive monitoring of all platform systems
              </p>
            </div>
            <div class="text-right">
              <div class="text-sm text-gray-500 dark:text-gray-400">Last Update</div>
              <div class="text-lg font-semibold text-gray-900 dark:text-white">
                {Calendar.strftime(@last_update, "%H:%M:%S")}
              </div>
            </div>
          </div>
        </div>

        {# System Health Section #}
        <section class="mb-8">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4 flex items-center">
            <span class="mr-2">💚</span> System Health
          </h2>

          <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4 mb-4">
            <SystemStatusComponent.metric_card
              label="System Status"
              value={format_status(@system_health.status)}
              color={status_color(@system_health.status)}
            />
            <SystemStatusComponent.metric_card
              label="Uptime"
              value={format_uptime(@system_health.uptime_seconds)}
              color={:blue}
            />
            <SystemStatusComponent.metric_card
              label="Active Processes"
              value={@system_health.active_processes}
              color={:purple}
            />
            <SystemStatusComponent.metric_card
              label="Memory Usage"
              value={@system_health.memory_mb}
              unit="MB"
              color={:orange}
            />
          </div>

          <SystemStatusComponent.status_indicator
            status={@system_health.status}
            label="Overall System Health"
            timestamp={@system_health.timestamp}
            details={"Node: #{@system_health.node}"}
          />
        </section>

        {# MCP Status Section #}
        <section class="mb-8">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4 flex items-center">
            <span class="mr-2">🔌</span> MCP Instance Health
          </h2>

          <div class="grid grid-cols-1 md:grid-cols-2 gap-4 mb-4">
            <SystemStatusComponent.metric_card
              label="Total Instances"
              value={@mcp_status.total_instances}
              color={:blue}
            />
            <SystemStatusComponent.metric_card
              label="Online Instances"
              value={@mcp_status.online_instances}
              color={:green}
            />
          </div>

          <div class="space-y-2">
            <SystemStatusComponent.status_indicator
              :for={instance <- @mcp_status.instances}
              status={instance.status}
              label={instance.name}
              timestamp={instance.last_check}
              details={instance.url}
            />
          </div>
        </section>

        {# Storage Adapters Section #}
        <section class="mb-8">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4 flex items-center">
            <span class="mr-2">💾</span> Storage Adapters
          </h2>

          <div class="grid grid-cols-1 md:grid-cols-3 lg:grid-cols-5 gap-4">
            <div
              :for={adapter <- @storage_adapters}
              class="bg-white dark:bg-gray-800 rounded-lg shadow p-4"
            >
              <div class="flex items-center justify-between mb-2">
                <div class={["w-3 h-3 rounded-full", adapter_dot_class(adapter.status)]} />
                <span class="text-xs font-medium text-gray-500 dark:text-gray-400">
                  {adapter_badge(adapter.status)}
                </span>
              </div>
              <div class="font-semibold text-gray-900 dark:text-white">{adapter.name}</div>
              <div class="text-sm text-gray-500 dark:text-gray-400 mt-1">
                {adapter.type}
              </div>
              <div
                :if={adapter.fallback_count > 0}
                class="text-xs text-orange-600 dark:text-orange-400 mt-2"
              >
                Fallbacks: {adapter.fallback_count}
              </div>
            </div>
          </div>
        </section>

        {# Crawler Pipeline Section #}
        <section class="mb-8">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4 flex items-center">
            <span class="mr-2">🕷️</span> Crawler Ingestion Pipeline
          </h2>

          <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4 mb-4">
            <SystemStatusComponent.metric_card
              label="Active Jobs"
              value={@crawler_pipeline.active_jobs}
              color={:blue}
            />
            <SystemStatusComponent.metric_card
              label="Completed Today"
              value={@crawler_pipeline.completed_jobs}
              color={:green}
            />
            <SystemStatusComponent.metric_card
              label="Success Rate"
              value={@crawler_pipeline.success_rate}
              unit="%"
              color={:purple}
            />
            <SystemStatusComponent.metric_card
              label="Avg Duration"
              value={@crawler_pipeline.avg_duration_ms}
              unit="ms"
              color={:orange}
            />
          </div>

          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
            <h3 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-3">
              Recent Completions
            </h3>
            <div class="space-y-2">
              <div
                :for={job <- @crawler_pipeline.recent_jobs}
                class="flex items-center justify-between text-sm py-2 border-b border-gray-200 dark:border-gray-700 last:border-0"
              >
                <div class="flex items-center space-x-2">
                  <div class={["w-2 h-2 rounded-full", job_status_dot(job.status)]} />
                  <span class="text-gray-600 dark:text-gray-300 truncate max-w-md">{job.url}</span>
                </div>
                <span class="text-xs text-gray-400">{format_duration(job.duration_ms)}ms</span>
              </div>
            </div>
            <div
              :if={length(@crawler_pipeline.recent_jobs) == 0}
              class="text-center text-gray-400 py-4"
            >
              No recent jobs
            </div>
          </div>
        </section>

        {# Real-time Charts Section #}
        <section class="mb-8">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4 flex items-center">
            <span class="mr-2">📈</span> Real-Time Metrics
          </h2>

          <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
            {# System Health Timeline #}
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
              <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
                System Health Timeline
              </h3>
              <div class="h-64">
                <canvas
                  id="health-timeline-chart"
                  phx-hook="TelemetryOperationsChart"
                  phx-update="ignore"
                  class="w-full h-full"
                />
              </div>
            </div>

            {# Memory Usage #}
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
              <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
                Memory Usage
              </h3>
              <div class="h-64">
                <canvas
                  id="memory-chart"
                  phx-hook="TelemetryLatencyChart"
                  phx-update="ignore"
                  class="w-full h-full"
                />
              </div>
            </div>

            {# Adapter Availability #}
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
              <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
                Storage Adapter Availability
              </h3>
              <div class="h-64">
                <canvas
                  id="adapter-availability-chart"
                  phx-hook="TelemetryCircuitBreakerChart"
                  phx-update="ignore"
                  class="w-full h-full"
                />
              </div>
            </div>

            {# Crawler Throughput #}
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
              <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
                Crawler Throughput
              </h3>
              <div class="h-64">
                <canvas
                  id="crawler-throughput-chart"
                  phx-hook="TelemetryGenStageChart"
                  phx-update="ignore"
                  class="w-full h-full"
                />
              </div>
            </div>
          </div>
        </section>
      </div>
    </div>
    """
  end

  # Private Functions - Initial Assignments

  defp assign_system_health(socket) do
    assign(socket, :system_health, %{
      status: :healthy,
      uptime_seconds: 0,
      active_processes: 0,
      memory_mb: 0.0,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      node: node()
    })
  end

  defp assign_mcp_status(socket) do
    assign(socket, :mcp_status, %{
      total_instances: 0,
      online_instances: 0,
      instances: []
    })
  end

  defp assign_storage_adapters(socket) do
    adapters = [
      %{name: "ETS", type: "In-Memory", status: :healthy, fallback_count: 0},
      %{name: "PostgreSQL", type: "Relational", status: :healthy, fallback_count: 0},
      %{name: "Meilisearch", type: "Search", status: :healthy, fallback_count: 0},
      %{name: "KuzuDB", type: "Graph", status: :healthy, fallback_count: 0},
      %{name: "Redis", type: "Cache", status: :healthy, fallback_count: 0}
    ]

    assign(socket, :storage_adapters, adapters)
  end

  defp assign_crawler_pipeline(socket) do
    assign(socket, :crawler_pipeline, %{
      active_jobs: 0,
      completed_jobs: 0,
      success_rate: 100.0,
      avg_duration_ms: 0,
      recent_jobs: []
    })
  end

  defp assign_chart_data(socket) do
    assign(socket, :chart_data, %{
      health_timeline: [],
      memory_usage: [],
      adapter_availability: [],
      crawler_throughput: []
    })
  end

  # Private Functions - PubSub Event Handlers

  defp update_mcp_status(socket, :instance_healthy, data) do
    update(socket, :mcp_status, fn status ->
      instances = update_instance_list(status.instances, data.instance_id, :online, data.timestamp)
      online_count = Enum.count(instances, &(&1.status == :online))

      %{status | instances: instances, online_instances: online_count, total_instances: length(instances)}
    end)
  end

  defp update_mcp_status(socket, :instance_unhealthy, data) do
    update(socket, :mcp_status, fn status ->
      instances = update_instance_list(status.instances, data.instance_id, :offline, data.timestamp)
      online_count = Enum.count(instances, &(&1.status == :online))

      %{status | instances: instances, online_instances: online_count, total_instances: length(instances)}
    end)
  end

  defp update_mcp_status(socket, _event_type, _data), do: socket

  defp update_instance_list(instances, instance_id, new_status, timestamp) do
    case Enum.find_index(instances, &(&1.id == instance_id)) do
      nil ->
        # Add new instance
        instances ++
          [
            %{
              id: instance_id,
              name: "MCP Instance #{instance_id}",
              url: "http://localhost:4000",
              status: new_status,
              last_check: timestamp
            }
          ]

      index ->
        # Update existing instance
        List.update_at(instances, index, fn instance ->
          %{instance | status: new_status, last_check: timestamp}
        end)
    end
  end

  defp update_storage_adapter(socket, adapter_name, new_status) do
    update(socket, :storage_adapters, fn adapters ->
      Enum.map(adapters, fn adapter ->
        if matches_adapter?(adapter.name, adapter_name) do
          %{adapter | status: new_status}
        else
          adapter
        end
      end)
    end)
  end

  defp matches_adapter?("ETS", :ets), do: true
  defp matches_adapter?("PostgreSQL", :ecto), do: true
  defp matches_adapter?("Meilisearch", :meilisearch), do: true
  defp matches_adapter?("KuzuDB", :kuzudb), do: true
  defp matches_adapter?("Redis", :redis), do: true
  defp matches_adapter?(_, _), do: false

  defp update_crawler_metrics(socket, :job_completed, data) do
    update(socket, :crawler_pipeline, fn pipeline ->
      recent_jobs = [
        %{url: data.url, status: :completed, duration_ms: data.duration_ms}
        | Enum.take(pipeline.recent_jobs, 9)
      ]

      %{
        pipeline
        | completed_jobs: pipeline.completed_jobs + 1,
          recent_jobs: recent_jobs
      }
    end)
  end

  defp update_crawler_metrics(socket, :job_started, _data) do
    update(socket, :crawler_pipeline, fn pipeline ->
      %{pipeline | active_jobs: pipeline.active_jobs + 1}
    end)
  end

  defp update_crawler_metrics(socket, _event, _data), do: socket

  defp update_chart_data(socket, :heartbeat, metadata) do
    update(socket, :chart_data, fn chart_data ->
      %{
        chart_data
        | health_timeline: append_chart_point(chart_data.health_timeline, health_score(metadata.system_health)),
          memory_usage: append_chart_point(chart_data.memory_usage, metadata.memory_mb)
      }
    end)
  end

  defp append_chart_point(list, value) do
    Enum.take(list ++ [value], -20)
  end

  defp health_score(:healthy), do: 100
  defp health_score(:warning), do: 75
  defp health_score(:degraded), do: 50
  defp health_score(:offline), do: 0
  defp health_score(_), do: 50

  defp push_chart_updates(socket) do
    push_event(socket, "update_telemetry_charts", %{
      health_timeline: socket.assigns.chart_data.health_timeline,
      memory_usage: socket.assigns.chart_data.memory_usage,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix(:millisecond)
    })
  end

  # Private Functions - Formatting Helpers

  defp format_status(status) when is_atom(status) do
    status |> to_string() |> String.upcase()
  end

  defp format_uptime(seconds) when is_integer(seconds) do
    cond do
      seconds >= 86_400 -> "#{div(seconds, 86_400)}d"
      seconds >= 3600 -> "#{div(seconds, 3600)}h"
      seconds >= 60 -> "#{div(seconds, 60)}m"
      true -> "#{seconds}s"
    end
  end

  defp format_duration(ms) when is_number(ms), do: round(ms)
  defp format_duration(_), do: 0

  defp status_color(:healthy), do: :green
  defp status_color(:warning), do: :orange
  defp status_color(:degraded), do: :orange
  defp status_color(:offline), do: :red
  defp status_color(_), do: :blue

  defp adapter_dot_class(:healthy), do: "bg-green-500 animate-pulse"
  defp adapter_dot_class(:degraded), do: "bg-yellow-500"
  defp adapter_dot_class(:offline), do: "bg-red-500"
  defp adapter_dot_class(_), do: "bg-gray-400"

  defp adapter_badge(:healthy), do: "ONLINE"
  defp adapter_badge(:degraded), do: "DEGRADED"
  defp adapter_badge(:offline), do: "OFFLINE"
  defp adapter_badge(_), do: "UNKNOWN"

  defp job_status_dot(:completed), do: "bg-green-500"
  defp job_status_dot(:failed), do: "bg-red-500"
  defp job_status_dot(:processing), do: "bg-blue-500"
  defp job_status_dot(_), do: "bg-gray-400"
end
