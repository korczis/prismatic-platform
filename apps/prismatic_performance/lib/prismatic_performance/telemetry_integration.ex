defmodule PrismaticPerformance.TelemetryIntegration do
  @moduledoc """
  Real-time Performance Monitoring and Telemetry Integration.

  Provides comprehensive performance monitoring for Mission Golf:
  - Sub-50ms database query enforcement
  - <250ms page load monitoring
  - <150ms LiveView mount tracking
  - Real-time violation alerting

  Integration with PrismaticQualityIntelligence.PerformanceTelemetry.
  """

  use GenServer
  require Logger

  @compile {:no_warn_undefined, :telemetry}

  @performance_thresholds %{
    page_load_ms: 250,
    liveview_mount_ms: 150,
    api_response_ms: 100,
    database_query_ms: 50,
    osint_execution_ms: 5000,
    ets_access_ms: 1.0
  }

  @violation_tracking_window 300_000  # 5 minutes
  @max_violations_per_window 10

  ## Public API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Setup comprehensive performance monitoring.
  """
  def setup_monitoring do
    GenServer.call(__MODULE__, :setup_monitoring)
  end

  @doc """
  Record a performance measurement and check for violations.
  """
  def record_measurement(metric_type, value, metadata \\ %{}) do
    GenServer.cast(__MODULE__, {:record_measurement, metric_type, value, metadata})
  end

  @doc """
  Get current performance status.
  """
  def get_performance_status do
    GenServer.call(__MODULE__, :get_performance_status)
  end

  @doc """
  Get violations within the tracking window.
  """
  def get_recent_violations do
    GenServer.call(__MODULE__, :get_recent_violations)
  end

  @doc """
  Force performance optimization sweep.
  """
  def trigger_optimization_sweep do
    GenServer.cast(__MODULE__, :trigger_optimization_sweep)
  end

  ## GenServer Implementation

  @impl true
  def init(_opts) do
    state = %{
      violations: [],
      measurements: %{},
      monitoring_enabled: false,
      last_optimization: nil,
      violation_counts: %{}
    }

    {:ok, state}
  end

  @impl true
  def handle_call(:setup_monitoring, _from, state) do
    # Attach telemetry handlers
    telemetry_events = [
      # Phoenix/LiveView performance
      [:phoenix, :endpoint, :stop],
      [:phoenix, :router_dispatch, :stop],
      [:phoenix, :live_view, :mount],
      [:phoenix, :live_view, :handle_event],

      # Database performance
      [:prismatic, :repo, :query],
      [:ecto, :repo, :query],

      # OSINT tool performance
      [:prismatic_osint_core, :tool, :execution],

      # API performance
      [:prismatic_api, :request, :stop],

      # Custom performance events
      [:prismatic_performance, :measurement],
      [:prismatic_performance, :violation],
      [:prismatic_performance, :optimization]
    ]

    # Attach handlers with unique reference
    :telemetry.attach_many(
      "prismatic_performance_monitoring",
      telemetry_events,
      &__MODULE__.handle_telemetry_event/4,
      %{pid: self()}
    )

    Logger.info("📊 Performance monitoring enabled - #{length(telemetry_events)} event types")

    state = %{state | monitoring_enabled: true}
    {:reply, {:ok, :monitoring_enabled}, state}
  end

  @impl true
  def handle_call(:get_performance_status, _from, state) do
    now = System.system_time(:millisecond)
    recent_violations = filter_recent_violations(state.violations, now)

    status = %{
      monitoring_enabled: state.monitoring_enabled,
      total_violations: length(state.violations),
      recent_violations: length(recent_violations),
      violation_rate: calculate_violation_rate(recent_violations, now),
      performance_score: calculate_performance_score(recent_violations),
      last_optimization: state.last_optimization,
      thresholds: @performance_thresholds
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call(:get_recent_violations, _from, state) do
    now = System.system_time(:millisecond)
    recent_violations = filter_recent_violations(state.violations, now)
    {:reply, recent_violations, state}
  end

  @impl true
  def handle_cast({:record_measurement, metric_type, value, metadata}, state) do
    # Check for violations
    threshold = Map.get(@performance_thresholds, metric_type)

    state = if threshold && value > threshold do
      violation = %{
        metric_type: metric_type,
        value: value,
        threshold: threshold,
        metadata: metadata,
        timestamp: System.system_time(:millisecond),
        severity: calculate_severity(value, threshold)
      }

      Logger.warning("Performance violation: #{metric_type} = #{value}ms > #{threshold}ms")

      # Emit violation telemetry event
      :telemetry.execute(
        [:prismatic_performance, :violation],
        %{value: value, threshold: threshold},
        Map.merge(metadata, %{metric_type: metric_type})
      )

      # Add to violations list
      violations = [violation | state.violations]
      %{state | violations: violations}
    else
      state
    end

    # Update measurement tracking
    measurements = Map.update(
      state.measurements,
      metric_type,
      [value],
      fn existing -> [value | Enum.take(existing, 99)] end
    )

    state = %{state | measurements: measurements}

    # Check if we need emergency optimization
    state = check_emergency_optimization(state)

    {:noreply, state}
  end

  @impl true
  def handle_cast(:trigger_optimization_sweep, state) do
    Logger.info("🔧 Triggering performance optimization sweep")

    # Run database optimizer
    optimization_result = PrismaticPerformance.DatabaseOptimizer.optimize_database_configuration()

    # Record optimization
    optimization = %{
      triggered_at: System.system_time(:millisecond),
      type: :manual_sweep,
      result: optimization_result
    }

    # Emit optimization telemetry
    :telemetry.execute(
      [:prismatic_performance, :optimization],
      %{violations_resolved: length(optimization_result.violations_resolved)},
      %{type: :manual_sweep}
    )

    state = %{state | last_optimization: optimization}
    {:noreply, state}
  end

  ## Telemetry Event Handler

  @doc false
  def handle_telemetry_event(event, measurements, metadata, _config) do
    case event do
      # Phoenix endpoint performance
      [:phoenix, :endpoint, :stop] ->
        duration_ms = measurements.duration / 1_000_000
        record_measurement(:page_load_ms, duration_ms, %{route: metadata[:route]})

      # LiveView mount performance
      [:phoenix, :live_view, :mount] ->
        duration_ms = measurements.duration / 1_000_000
        record_measurement(:liveview_mount_ms, duration_ms, %{view: metadata[:view]})

      # Database query performance
      [:ecto, :repo, :query] ->
        duration_ms = measurements.total_time / 1_000_000
        record_measurement(:database_query_ms, duration_ms, %{query: metadata[:query]})

      # OSINT tool execution
      [:prismatic_osint_core, :tool, :execution] ->
        duration_ms = measurements.duration / 1_000_000
        record_measurement(:osint_execution_ms, duration_ms, %{tool: metadata[:tool]})

      # API request performance
      [:prismatic_api, :request, :stop] ->
        duration_ms = measurements.duration / 1_000_000
        record_measurement(:api_response_ms, duration_ms, %{endpoint: metadata[:endpoint]})

      _ ->
        :ok
    end
  end

  ## Private Functions

  defp filter_recent_violations(violations, now) do
    cutoff = now - @violation_tracking_window
    Enum.filter(violations, &(&1.timestamp > cutoff))
  end

  defp calculate_violation_rate(violations, _now) do
    if Enum.empty?(violations) do
      0.0
    else
      window_minutes = @violation_tracking_window / 60_000
      length(violations) / window_minutes
    end
  end

  defp calculate_performance_score(recent_violations) do
    violation_count = length(recent_violations)
    base_score = 100

    # Deduct points based on violations
    penalty = case violation_count do
      0 -> 0
      n when n <= 2 -> 5
      n when n <= 5 -> 15
      n when n <= 10 -> 30
      _ -> 50
    end

    max(0, base_score - penalty)
  end

  defp calculate_severity(value, threshold) do
    ratio = value / threshold
    cond do
      ratio <= 1.2 -> :low
      ratio <= 1.5 -> :medium
      ratio <= 2.0 -> :high
      true -> :critical
    end
  end

  defp check_emergency_optimization(state) do
    now = System.system_time(:millisecond)
    recent_violations = filter_recent_violations(state.violations, now)

    # Trigger emergency optimization if too many violations
    if length(recent_violations) > @max_violations_per_window do
      Logger.error("🚨 EMERGENCY: #{length(recent_violations)} violations in #{@violation_tracking_window / 1000}s")
      Logger.error("🔧 Triggering emergency performance optimization")

      # Trigger emergency optimization
      spawn(fn ->
        PrismaticPerformance.DatabaseOptimizer.optimize_database_configuration()
      end)

      %{state | last_optimization: %{
        triggered_at: now,
        type: :emergency,
        reason: :excessive_violations
      }}
    else
      state
    end
  end
end