defmodule PrismaticOsintCore.Testing.PerformanceMonitor do
  @moduledoc """
  Performance monitoring and SLA validation for OSINT tools.

  This module provides comprehensive performance monitoring capabilities for the OSINT
  testing framework, including latency measurement, SLA validation, and performance
  reporting.

  ## Features

  - **Real-time latency tracking** - Microsecond precision measurement
  - **SLA compliance validation** - Automated threshold checking
  - **Performance trend analysis** - Historical data tracking
  - **Circuit breaker integration** - Automatic degradation detection
  - **Comprehensive reporting** - Detailed performance analytics

  ## Performance SLAs

  - **P99 latency**: <500ms for individual tool execution
  - **P95 latency**: <250ms for typical operations
  - **P50 latency**: <100ms for optimal user experience
  - **Success rate**: >95% minimum across all tools
  - **Concurrent execution**: Support for parallel tool runs

  ## Usage

      # Start performance monitoring
      {:ok, monitor} = PerformanceMonitor.start_link()

      # Track tool execution
      result = PerformanceMonitor.track_execution(monitor, "czech-ares", fn ->
        # Tool execution logic
        execute_tool()
      end)

      # Get performance metrics
      metrics = PerformanceMonitor.get_metrics(monitor)

      # Validate SLA compliance
      compliance = PerformanceMonitor.validate_sla_compliance(monitor)

  ## Integration

  This module integrates with:
  - OSINT Tool Executor for automatic tracking
  - Telemetry system for metrics emission
  - Circuit breaker for fault tolerance
  - Test reporting framework
  """

  use GenServer
  require Logger

  alias PrismaticOsintCore.Testing.PerformanceMetrics

  # Performance SLA thresholds
  @sla_thresholds %{
    p99_latency_ms: 500,
    p95_latency_ms: 250,
    p50_latency_ms: 100,
    min_success_rate: 0.95
  }

  # Cap retained measurements to bound memory over long-running test suites.
  # Aggregate counters (total/successful/failed) are tracked separately and
  # stay exact; only the rolling latency window is bounded.
  @max_measurements 10_000

  # State structure
  defstruct [
    :measurements,
    :violations,
    :start_time,
    :total_executions,
    :successful_executions,
    :failed_executions,
    :timeout_executions,
    :sla_violations
  ]

  # =============================================================================
  # Public API
  # =============================================================================

  @doc """
  Starts the performance monitor.

  Accepts a `:name` option (defaults to `#{inspect(__MODULE__)}`). Pass `name: nil`
  to start an unnamed instance — useful in tests so concurrent or back-to-back
  cases never collide on the registered name (`{:error, {:already_started, pid}}`).
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    {name, opts} = Keyword.pop(opts, :name, __MODULE__)
    gen_opts = if name, do: [name: name], else: []
    GenServer.start_link(__MODULE__, opts, gen_opts)
  end

  @doc """
  Tracks the execution of a function and records performance metrics.

  Returns the result of the function along with performance data.
  """
  @spec track_execution(GenServer.server(), String.t(), function()) ::
          {:ok, any(), PerformanceMetrics.t()} | {:error, any(), PerformanceMetrics.t()}
  def track_execution(monitor \\ __MODULE__, tool_slug, fun) when is_function(fun, 0) do
    start_time = System.monotonic_time(:microsecond)

    try do
      result = fun.()
      end_time = System.monotonic_time(:microsecond)
      latency = end_time - start_time

      metrics = %PerformanceMetrics{
        tool_slug: tool_slug,
        start_time: start_time,
        end_time: end_time,
        latency_us: latency,
        latency_ms: div(latency, 1000),
        status: :success,
        error: nil,
        timestamp: DateTime.utc_now()
      }

      GenServer.call(monitor, {:record_measurement, metrics})

      {:ok, result, metrics}
    rescue
      # ZERO:RESCUE_OK - measurement boundary around arbitrary caller code
      # Generic measurement wrapper: the tracked function is arbitrary caller
      # code, so any exception it raises is intentionally captured, recorded as
      # an :error measurement, logged with its stacktrace for diagnostics, and
      # surfaced back to the caller in the {:error, exception, metrics} contract.
      # The failure is never swallowed — callers receive the exception struct.
      exception ->
        stacktrace = __STACKTRACE__
        end_time = System.monotonic_time(:microsecond)
        latency = end_time - start_time

        Logger.warning(
          "PerformanceMonitor: tracked execution of #{inspect(tool_slug)} raised " <>
            "#{Exception.format(:error, exception, stacktrace)}"
        )

        metrics = %PerformanceMetrics{
          tool_slug: tool_slug,
          start_time: start_time,
          end_time: end_time,
          latency_us: latency,
          latency_ms: div(latency, 1000),
          status: :error,
          error: Exception.message(exception),
          timestamp: DateTime.utc_now()
        }

        GenServer.call(monitor, {:record_measurement, metrics})

        {:error, exception, metrics}
    end
  end

  @doc """
  Gets current performance metrics and statistics.
  """
  @spec get_metrics(GenServer.server()) :: map()
  def get_metrics(monitor \\ __MODULE__) do
    GenServer.call(monitor, :get_metrics)
  end

  @doc """
  Validates SLA compliance against defined thresholds.
  """
  @spec validate_sla_compliance(GenServer.server()) :: map()
  def validate_sla_compliance(monitor \\ __MODULE__) do
    GenServer.call(monitor, :validate_sla_compliance)
  end

  @doc """
  Gets performance statistics for a specific tool.
  """
  @spec get_tool_stats(GenServer.server(), String.t()) :: map()
  def get_tool_stats(monitor \\ __MODULE__, tool_slug) do
    GenServer.call(monitor, {:get_tool_stats, tool_slug})
  end

  @doc """
  Generates a performance report with detailed analytics.
  """
  @spec generate_report(GenServer.server()) :: map()
  def generate_report(monitor \\ __MODULE__) do
    GenServer.call(monitor, :generate_report)
  end

  @doc """
  Resets all performance data (useful for testing).
  """
  @spec reset(GenServer.server()) :: :ok
  def reset(monitor \\ __MODULE__) do
    GenServer.call(monitor, :reset)
  end

  @doc """
  Gets the current SLA thresholds.
  """
  @spec sla_thresholds() :: map()
  def sla_thresholds, do: @sla_thresholds

  # =============================================================================
  # GenServer Implementation
  # =============================================================================

  @impl GenServer
  def init(_opts) do
    state = %__MODULE__{
      measurements: [],
      violations: [],
      start_time: DateTime.utc_now(),
      total_executions: 0,
      successful_executions: 0,
      failed_executions: 0,
      timeout_executions: 0,
      sla_violations: 0
    }

    Logger.info("Performance monitor started")
    {:ok, state}
  end

  @impl GenServer
  def handle_call({:record_measurement, metrics}, _from, state) do
    # Update counters (measurements window bounded; counters stay exact)
    new_state = %{
      state
      | measurements: Enum.take([metrics | state.measurements], @max_measurements),
        total_executions: state.total_executions + 1
    }

    # Update status counters
    new_state =
      case metrics.status do
        :success ->
          %{new_state | successful_executions: new_state.successful_executions + 1}

        :error ->
          %{new_state | failed_executions: new_state.failed_executions + 1}

        :timeout ->
          %{new_state | timeout_executions: new_state.timeout_executions + 1}
      end

    # Check for SLA violations
    new_state = check_sla_violation(new_state, metrics)

    # Emit telemetry
    emit_telemetry(metrics)

    {:reply, :ok, new_state}
  end

  @impl GenServer
  def handle_call(:reset, _from, _state) do
    new_state = %__MODULE__{
      measurements: [],
      violations: [],
      start_time: DateTime.utc_now(),
      total_executions: 0,
      successful_executions: 0,
      failed_executions: 0,
      timeout_executions: 0,
      sla_violations: 0
    }

    Logger.info("Performance monitor reset")
    {:reply, :ok, new_state}
  end

  @impl GenServer
  def handle_call(:get_metrics, _from, state) do
    metrics = calculate_metrics(state)
    {:reply, metrics, state}
  end

  @impl GenServer
  def handle_call(:validate_sla_compliance, _from, state) do
    compliance = validate_compliance(state)
    {:reply, compliance, state}
  end

  @impl GenServer
  def handle_call({:get_tool_stats, tool_slug}, _from, state) do
    stats = calculate_tool_stats(state, tool_slug)
    {:reply, stats, state}
  end

  @impl GenServer
  def handle_call(:generate_report, _from, state) do
    report = generate_comprehensive_report(state)
    {:reply, report, state}
  end

  # =============================================================================
  # Private Functions
  # =============================================================================

  defp check_sla_violation(state, metrics) do
    # Track latency violations against P99 threshold. Timeout is handled separately
    # via async abort/Task timeout, not via latency measurement.
    violation =
      if metrics.latency_ms > @sla_thresholds.p99_latency_ms do
        build_violation(:latency_violation, metrics, @sla_thresholds.p99_latency_ms)
      else
        nil
      end

    case violation do
      nil ->
        state

      violation ->
        %{
          state
          | violations: [violation | state.violations],
            sla_violations: state.sla_violations + 1
        }
    end
  end

  defp build_violation(type, metrics, threshold) do
    %{
      type: type,
      tool_slug: metrics.tool_slug,
      actual_latency: metrics.latency_ms,
      threshold: threshold,
      timestamp: metrics.timestamp
    }
  end

  defp calculate_metrics(state) do
    latencies = Enum.map(state.measurements, & &1.latency_ms)

    %{
      total_executions: state.total_executions,
      successful_executions: state.successful_executions,
      failed_executions: state.failed_executions,
      timeout_executions: state.timeout_executions,
      success_rate: calculate_success_rate(state),
      sla_violations: state.sla_violations,
      latency_stats: calculate_latency_stats(latencies),
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.start_time),
      measurement_count: length(state.measurements)
    }
  end

  defp calculate_success_rate(state) do
    if state.total_executions > 0 do
      state.successful_executions / state.total_executions
    else
      1.0
    end
  end

  defp calculate_latency_stats([]), do: %{p50: 0, p95: 0, p99: 0, min: 0, max: 0, avg: 0}

  defp calculate_latency_stats(latencies) do
    sorted = Enum.sort(latencies)
    count = length(sorted)

    %{
      # Delegate to PerformanceMetrics.percentile/2 (single source of truth, CDUP).
      p50: PerformanceMetrics.percentile(sorted, 0.50),
      p95: PerformanceMetrics.percentile(sorted, 0.95),
      p99: PerformanceMetrics.percentile(sorted, 0.99),
      min: List.first(sorted),
      max: List.last(sorted),
      avg: Float.round(Enum.sum(latencies) / count, 2)
    }
  end

  defp validate_compliance(state) do
    metrics = calculate_metrics(state)
    latency_stats = metrics.latency_stats

    %{
      p99_latency_compliant: latency_stats.p99 <= @sla_thresholds.p99_latency_ms,
      p95_latency_compliant: latency_stats.p95 <= @sla_thresholds.p95_latency_ms,
      p50_latency_compliant: latency_stats.p50 <= @sla_thresholds.p50_latency_ms,
      success_rate_compliant: metrics.success_rate >= @sla_thresholds.min_success_rate,
      overall_compliant:
        latency_stats.p99 <= @sla_thresholds.p99_latency_ms and
          metrics.success_rate >= @sla_thresholds.min_success_rate,
      violations: state.violations,
      violation_count: state.sla_violations
    }
  end

  defp calculate_tool_stats(state, tool_slug) do
    tool_measurements = Enum.filter(state.measurements, &(&1.tool_slug == tool_slug))

    if length(tool_measurements) > 0 do
      latencies = Enum.map(tool_measurements, & &1.latency_ms)
      successful = Enum.count(tool_measurements, &(&1.status == :success))
      total = length(tool_measurements)

      %{
        tool_slug: tool_slug,
        executions: total,
        successful: successful,
        failed: total - successful,
        success_rate: successful / total,
        latency_stats: calculate_latency_stats(latencies),
        last_execution: List.first(tool_measurements).timestamp
      }
    else
      %{
        tool_slug: tool_slug,
        executions: 0,
        successful: 0,
        failed: 0,
        success_rate: 0.0,
        latency_stats: %{},
        last_execution: nil
      }
    end
  end

  defp generate_comprehensive_report(state) do
    metrics = calculate_metrics(state)
    compliance = validate_compliance(state)

    # Calculate tool-specific stats
    tool_slugs = state.measurements |> Enum.map(& &1.tool_slug) |> Enum.uniq()
    tool_stats = Enum.map(tool_slugs, &calculate_tool_stats(state, &1))

    # Find performance leaders and laggards
    {fastest_tools, slowest_tools} = analyze_tool_performance(tool_stats)

    %{
      generated_at: DateTime.utc_now(),
      monitoring_period: %{
        start_time: state.start_time,
        duration_seconds: DateTime.diff(DateTime.utc_now(), state.start_time)
      },
      overall_metrics: metrics,
      sla_compliance: compliance,
      tool_performance: %{
        total_tools_tested: length(tool_slugs),
        fastest_tools: fastest_tools,
        slowest_tools: slowest_tools,
        detailed_stats: tool_stats
      },
      violations: %{
        total_violations: state.sla_violations,
        recent_violations: Enum.take(state.violations, 10),
        violation_types: group_violations_by_type(state.violations)
      },
      recommendations: generate_recommendations(compliance, metrics)
    }
  end

  defp analyze_tool_performance(tool_stats) do
    sorted_by_avg = Enum.sort_by(tool_stats, &get_avg_latency/1)

    fastest = Enum.take(sorted_by_avg, 5)
    slowest = Enum.take(Enum.reverse(sorted_by_avg), 5)

    {fastest, slowest}
  end

  defp get_avg_latency(%{latency_stats: %{avg: avg}}), do: avg
  defp get_avg_latency(_), do: 999_999

  defp group_violations_by_type(violations) do
    violations
    |> Enum.group_by(& &1.type)
    |> Enum.map(fn {type, type_violations} ->
      {type, length(type_violations)}
    end)
    |> Map.new()
  end

  defp generate_recommendations(compliance, metrics) do
    recommendations = []

    # Performance recommendations
    recommendations =
      if not compliance.p99_latency_compliant do
        [
          "P99 latency exceeds 500ms - consider optimizing slow tools or implementing caching"
          | recommendations
        ]
      else
        recommendations
      end

    # Success rate recommendations
    recommendations =
      if not compliance.success_rate_compliant do
        [
          "Success rate below 95% - review error logs and improve error handling"
          | recommendations
        ]
      else
        recommendations
      end

    # Volume recommendations
    recommendations =
      if metrics.total_executions > 10_000 do
        [
          "High execution volume - consider implementing rate limiting or load balancing"
          | recommendations
        ]
      else
        recommendations
      end

    recommendations
  end

  defp emit_telemetry(metrics) do
    measurements = %{
      latency: metrics.latency_ms,
      status: if(metrics.status == :success, do: 1, else: 0)
    }

    metadata = %{
      tool_slug: metrics.tool_slug,
      status: metrics.status
    }

    :telemetry.execute([:prismatic_osint, :tool, :executed], measurements, metadata)
  rescue
    # ZERO:RESCUE_OK - telemetry boundary; handler faults must not kill monitor
    # Telemetry handlers are arbitrary user code; a raising handler must never
    # crash the monitor GenServer that called us. Isolate, log, and continue.
    exception ->
      Logger.warning(
        "PerformanceMonitor: telemetry emit failed: " <>
          Exception.format(:error, exception, __STACKTRACE__)
      )

      :ok
  end
end
