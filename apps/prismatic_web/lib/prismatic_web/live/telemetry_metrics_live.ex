# TACH:PROPERTY_OK - LiveView module
# TACH:INTEGRATION_OK
defmodule PrismaticWeb.TelemetryMetricsLive do
  @moduledoc """
  Real-time telemetry metrics dashboard - Mycelial Coordinator Node.

  ## Mycelial Architecture Pattern

  This LiveView acts as the **central coordinator** in the telemetry mycelial network:

  - **Nutrient Source**: Fetches metrics from Telemetry.Metrics GenServer
  - **Distribution Hub**: Broadcasts updates via PubSub to all connected nodes
  - **Component Orchestration**: Delegates rendering to specialized components
  - **Real-time Sync**: Maintains live connection with telemetry system

  ## Network Structure

  ```
  TelemetryMetricsLive (Coordinator)
       ├── ViolationMetricsComponent (Display Node)
       ├── StoragePerformanceComponent (Display Node)
       └── AbStatisticsComponent (Display Node)
  ```

  Components are mycelial nodes that:
  - Receive nutrients (metrics data) from the coordinator
  - Process and render independently
  - Evolve without affecting siblings

  Displays live metrics for:
  - Guardrails violations (IRC, MCP)
  - Storage operation performance
  - A/B test result statistics
  """
  use PrismaticWeb, :live_view

  require Logger

  # Note: PrismaticClaude.Telemetry.Metrics is called dynamically via apply/3
  # to avoid compile-time dependency warnings (cross-app compilation order)
  alias PrismaticClaude.Telemetry.Metrics
  alias PrismaticWeb.Components.Telemetry.AbStatisticsComponent
  alias PrismaticWeb.Components.Telemetry.ConnectionHeartbeatComponent
  alias PrismaticWeb.Components.Telemetry.RefreshControlComponent
  alias PrismaticWeb.Components.Telemetry.StoragePerformanceComponent
  alias PrismaticWeb.Components.Telemetry.ViolationMetricsComponent

  @impl true
  @spec mount(term(), term(), term()) :: term()
  # ZERO:RESCUE_OK - Intentional defensive rescue for production resilience
  def mount(_params, _session, socket) do
    try do
      if connected?(socket) do
        # Subscribe to telemetry metrics updates
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "telemetry:metrics")
      end

      # Load initial metrics (nutrient acquisition)
      # Using apply/3 to avoid compile-time dependency warnings
      violation_summary = safe_get_violation_summary()
      storage_performance = safe_get_storage_performance()
      ab_statistics = safe_get_ab_statistics()

      socket =
        socket
        |> assign(:page_title, "Telemetry Metrics")
        |> assign(:violation_summary, violation_summary)
        |> assign(:storage_performance, storage_performance)
        |> assign(:ab_statistics, ab_statistics)
        |> assign(:last_updated, DateTime.truncate(DateTime.utc_now(), :second))
        |> assign(:connected, connected?(socket))
        # Default: 10 seconds
        |> assign(:refresh_interval, 10_000)
        |> assign(:refresh_timer_ref, nil)

      # Schedule initial auto-refresh if connected
      socket =
        if connected?(socket) do
          schedule_refresh(socket)
        else
          socket
        end

      {:ok, socket}
    rescue
      e ->
        Logger.warning("#{__MODULE__} mount failed: #{inspect(e)}")
        {:ok, assign(socket, :error, true)}
    end
  end

  # PubSub Event Handlers - Nutrient Distribution

  @impl true
  def handle_info({:violation_recorded, _entry}, socket) do
    violation_summary = safe_get_violation_summary()

    socket =
      socket
      |> assign(:violation_summary, violation_summary)
      |> assign(:last_updated, DateTime.truncate(DateTime.utc_now(), :second))
      |> assign(:connected, connected?(socket))
      |> push_event("update-violation-chart", %{data: format_violation_trend(violation_summary)})

    {:noreply, socket}
  end

  def handle_info({:storage_op_recorded, _entry}, socket) do
    storage_performance = safe_get_storage_performance()

    socket =
      socket
      |> assign(:storage_performance, storage_performance)
      |> assign(:last_updated, DateTime.truncate(DateTime.utc_now(), :second))
      |> assign(:connected, connected?(socket))

    {:noreply, socket}
  end

  def handle_info({:ab_result_recorded, _entry}, socket) do
    ab_statistics = safe_get_ab_statistics()

    socket =
      socket
      |> assign(:ab_statistics, ab_statistics)
      |> assign(:last_updated, DateTime.truncate(DateTime.utc_now(), :second))
      |> assign(:connected, connected?(socket))

    {:noreply, socket}
  end

  # Auto-Refresh Handler
  def handle_info(:auto_refresh, socket) do
    # Refresh all metrics
    violation_summary = safe_get_violation_summary()
    storage_performance = safe_get_storage_performance()
    ab_statistics = safe_get_ab_statistics()

    socket =
      socket
      |> assign(:violation_summary, violation_summary)
      |> assign(:storage_performance, storage_performance)
      |> assign(:ab_statistics, ab_statistics)
      |> assign(:last_updated, DateTime.truncate(DateTime.utc_now(), :second))
      |> assign(:connected, connected?(socket))
      |> push_event("update-violation-chart", %{data: format_violation_trend(violation_summary)})
      # Schedule next refresh
      |> schedule_refresh()

    {:noreply, socket}
  end

  # User Actions

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export_json", _params, socket) do
    case safe_export_json() do
      {:ok, json} ->
        socket =
          push_event(socket, "phx:download", %{
            filename:
              "telemetry-metrics-#{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()}.json",
            content: json,
            mime_type: "application/json"
          })

        {:noreply, socket}

      {:error, _reason} ->
        {:noreply, put_flash(socket, :error, "Failed to export metrics")}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export_markdown", _params, socket) do
    case safe_export_markdown() do
      {:ok, markdown} ->
        socket =
          push_event(socket, "phx:download", %{
            filename: "telemetry-metrics-#{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()}.md",
            content: markdown,
            mime_type: "text/markdown"
          })

        {:noreply, socket}

      {:error, _reason} ->
        {:noreply, put_flash(socket, :error, "Failed to export metrics")}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("reset_metrics", _params, socket) do
    case safe_reset_metrics() do
      :ok ->
        violation_summary = safe_get_violation_summary()
        storage_performance = safe_get_storage_performance()
        ab_statistics = safe_get_ab_statistics()

        socket =
          socket
          |> assign(:violation_summary, violation_summary)
          |> assign(:storage_performance, storage_performance)
          |> assign(:ab_statistics, ab_statistics)
          |> assign(:last_updated, DateTime.truncate(DateTime.utc_now(), :second))
          |> put_flash(:info, "Metrics reset successfully")

        {:noreply, socket}

      {:error, _reason} ->
        {:noreply, put_flash(socket, :error, "Failed to reset metrics")}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("set_refresh_interval", %{"interval" => interval_str}, socket) do
    interval = String.to_integer(interval_str)

    # Cancel existing timer if present
    socket = cancel_refresh(socket)

    # Update interval and reschedule (if interval > 0)
    socket =
      socket
      |> assign(:refresh_interval, interval)
      |> schedule_refresh()

    {:noreply, socket}
  end

  # Template - Mycelial Coordination Layer

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-gray-950 min-h-screen">
      <.dashboard_header last_updated={@last_updated} connected={@connected} />
      <.action_toolbar refresh_interval={@refresh_interval} />

      <ViolationMetricsComponent.violation_metrics violation_summary={@violation_summary} />
      <StoragePerformanceComponent.storage_performance storage_performance={@storage_performance} />
      <AbStatisticsComponent.ab_statistics ab_statistics={@ab_statistics} />
    </div>
    """
  end

  # Private Components

  attr :last_updated, DateTime, required: true
  attr :connected, :boolean, required: true

  defp dashboard_header(assigns) do
    ~H"""
    <div class="mb-6">
      <div class="flex items-center justify-between">
        <div>
          <h1 class="text-3xl font-bold text-white mb-2">
            Telemetry Metrics Dashboard
          </h1>
          <p class="text-gray-400">
            Real-time monitoring of guardrails violations, storage performance, and A/B test results
          </p>
        </div>
        
    <!-- Connection Heartbeat Monitor -->
        <ConnectionHeartbeatComponent.connection_heartbeat
          connected={@connected}
          last_heartbeat={@last_updated}
          class="px-4 py-2 bg-white/[0.03] rounded-lg shadow-sm border border-white/5"
        />
      </div>

      <p class="text-sm text-gray-500 text-gray-500 mt-3">
        Last updated: {format_datetime(@last_updated)}
      </p>
    </div>
    """
  end

  attr :refresh_interval, :integer, required: true

  defp action_toolbar(assigns) do
    ~H"""
    <div class="mb-6 flex flex-col sm:flex-row gap-4 items-start sm:items-center justify-between">
      <!-- Action Buttons -->
      <div class="flex gap-2">
        <button
          phx-click="export_json"
          class="text-white bg-blue-700 hover:bg-blue-800 focus:ring-4 focus:ring-blue-500/50 font-medium rounded-lg text-sm px-5 py-2.5 bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-blue-500/30"
        >
          <.icon name="hero-arrow-down-tray" class="w-4 h-4 inline mr-1" /> Export JSON
        </button>
        <button
          phx-click="export_markdown"
          class="text-white bg-green-700 hover:bg-green-800 focus:ring-4 focus:ring-green-500/50 font-medium rounded-lg text-sm px-5 py-2.5 bg-green-600 hover:bg-green-700 focus:outline-none focus:ring-green-800"
        >
          <.icon name="hero-document-text" class="w-4 h-4 inline mr-1" /> Export Markdown
        </button>
        <button
          phx-click="reset_metrics"
          data-confirm="Are you sure you want to reset all metrics? This cannot be undone."
          class="text-white bg-red-700 hover:bg-red-800 focus:ring-4 focus:ring-red-500/50 font-medium rounded-lg text-sm px-5 py-2.5 bg-red-600 hover:bg-red-700 focus:outline-none focus:ring-red-800"
        >
          <.icon name="hero-arrow-path" class="w-4 h-4 inline mr-1" /> Reset Metrics
        </button>
      </div>
      
    <!-- Auto-Refresh Control Panel -->
      <RefreshControlComponent.refresh_control
        current_interval={@refresh_interval}
        class="px-4 py-2 bg-white/[0.03] rounded-lg shadow-sm border border-white/5"
      />
    </div>
    """
  end

  # Helper Functions

  defp format_datetime(datetime) do
    Calendar.strftime(datetime, "%Y-%m-%d %H:%M:%S UTC")
  end

  defp format_violation_trend(violation_summary) do
    trend_data = violation_summary.trend || []

    %{
      labels: Enum.map(0..(length(trend_data) - 1), fn i -> "T-#{length(trend_data) - i - 1}" end),
      data: trend_data
    }
  end

  # Auto-Refresh Scheduling

  defp schedule_refresh(%{assigns: %{refresh_interval: interval}} = socket) when interval > 0 do
    # Schedule next refresh
    timer_ref = Process.send_after(self(), :auto_refresh, interval)
    assign(socket, :refresh_timer_ref, timer_ref)
  end

  defp schedule_refresh(socket) do
    # Interval is 0 (off) - don't schedule
    assign(socket, :refresh_timer_ref, nil)
  end

  defp cancel_refresh(%{assigns: %{refresh_timer_ref: timer_ref}} = socket) when is_reference(timer_ref) do
    # Cancel existing timer
    Process.cancel_timer(timer_ref)
    assign(socket, :refresh_timer_ref, nil)
  end

  defp cancel_refresh(socket) do
    # No timer to cancel
    socket
  end

  # Safe Telemetry.Metrics Calls - Cross-App Defensive Pattern
  #
  # Using apply/3 to avoid compile-time dependency warnings between
  # prismatic_web and prismatic_claude apps (compilation order issue).
  #
  # Pattern: Check if module is loaded, call dynamically, provide safe defaults.

  defp safe_get_violation_summary do
    if Code.ensure_loaded?(Metrics) do
      apply(Metrics, :get_violation_summary, [])
    else
      # Safe default structure
      %{
        violations: [],
        total_count: 0,
        by_type: %{},
        trend: [],
        recent: []
      }
    end
  end

  defp safe_get_storage_performance do
    if Code.ensure_loaded?(Metrics) do
      apply(Metrics, :get_storage_performance, [])
    else
      # Safe default structure
      %{
        total_operations: 0,
        average_latency_ms: 0,
        success_rate: 100.0,
        by_adapter: %{},
        recent_operations: []
      }
    end
  end

  defp safe_get_ab_statistics do
    if Code.ensure_loaded?(Metrics) do
      apply(Metrics, :get_ab_statistics, [])
    else
      # Safe default structure
      %{
        total_tests: 0,
        total_evaluations: 0,
        average_score: 0.0,
        by_test: %{},
        recent_results: []
      }
    end
  end

  defp safe_export_json do
    if Code.ensure_loaded?(Metrics) do
      apply(Metrics, :export_json, [])
    else
      {:error, :module_not_available}
    end
  end

  defp safe_export_markdown do
    if Code.ensure_loaded?(Metrics) do
      apply(Metrics, :export_markdown, [])
    else
      {:error, :module_not_available}
    end
  end

  defp safe_reset_metrics do
    if Code.ensure_loaded?(Metrics) do
      apply(Metrics, :reset, [])
    else
      # Idempotent - return success even if module not available
      :ok
    end
  end
end
