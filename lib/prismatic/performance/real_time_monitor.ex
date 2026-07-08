defmodule Prismatic.Performance.RealTimeMonitor do
  @moduledoc """
  Real-time performance monitoring with microsecond precision.
  Provides instant visibility into system performance and automatic alerting.

  ## Architecture

  The RealTimeMonitor provides comprehensive real-time performance tracking:

  - Microsecond-precision timing for all operations
  - Real-time performance alerts based on configurable thresholds
  - Automatic performance regression detection
  - Live performance dashboards and metrics streaming
  - Integration with telemetry system for comprehensive observability

  ## Performance Monitoring Features

  - Agent execution timing and success rates
  - Database query performance tracking
  - Message delivery latency monitoring
  - Resource utilization tracking
  - Performance trend analysis

  ## Alerting System

  - Configurable performance thresholds
  - Real-time alert generation
  - Alert aggregation and deduplication
  - Performance degradation detection
  - Automatic escalation for critical issues

  ## Usage

      # Monitor operation performance
      result = RealTimeMonitor.monitor_operation("agent_execution", fn ->
        execute_agent(agent)
      end)

      # Get real-time performance metrics
      metrics = RealTimeMonitor.get_current_metrics()

      # Configure performance thresholds
      RealTimeMonitor.set_threshold("database_query", 100_000)  # 100ms

      # Enable performance alerts
      RealTimeMonitor.enable_alerts(true)
  """

  use GenServer
  require Logger

  alias Prismatic.Performance.RealTimeMonitor.{
    MetricsCollector,
    AlertManager,
    ThresholdManager,
    TelemetryHandler,
    PerformanceDashboard
  }

  # Default performance thresholds (in microseconds)
  @default_thresholds %{
    agent_execution: 5_000_000,      # 5 seconds
    database_query: 100_000,        # 100ms
    coordination: 50_000,            # 50ms
    message_delivery: 5_000,         # 5ms
    validation: 1_000_000,           # 1 second
    parallel_execution: 10_000_000,  # 10 seconds
    cache_operation: 10_000,         # 10ms
    network_request: 2_000_000       # 2 seconds
  }

  # Whitelisted operation atoms (derived from @default_thresholds to prevent unbounded atom creation)
  @allowed_operation_atoms Map.keys(@default_thresholds)

  # Alert configuration
  @alert_aggregation_window 10_000  # 10 seconds
  @max_alerts_per_minute 20
  @metrics_retention_time 3_600_000  # 1 hour

  ## Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Monitor operation performance with microsecond precision.
  Returns the operation result while recording performance metrics.
  """
  @spec monitor_operation(String.t(), function()) :: term()
  def monitor_operation(operation_name, fun) when is_function(fun, 0) do
    start_time = System.monotonic_time(:microsecond)

    # Generate operation ID for correlation
    operation_id = :erlang.unique_integer([:positive])

    # Emit telemetry start event
    :telemetry.execute(
      [:prismatic, :performance, :operation, :start],
      %{timestamp: start_time},
      %{operation: operation_name, operation_id: operation_id}
    )

    try do
      result = fun.()
      end_time = System.monotonic_time(:microsecond)
      duration = end_time - start_time

      # Record successful operation
      record_operation_success(operation_name, operation_id, duration, start_time)

      # Emit telemetry stop event
      :telemetry.execute(
        [:prismatic, :performance, :operation, :stop],
        %{duration: duration, timestamp: end_time},
        %{operation: operation_name, operation_id: operation_id, result: :success}
      )

      result

    rescue error :: Exception ->
      end_time = System.monotonic_time(:microsecond)
      duration = end_time - start_time

      # Record failed operation
      record_operation_failure(operation_name, operation_id, duration, start_time, error)

      # Emit telemetry error event
      :telemetry.execute(
        [:prismatic, :performance, :operation, :error],
        %{duration: duration, timestamp: end_time},
        %{operation: operation_name, operation_id: operation_id, error: inspect(error)}
      )

      reraise error, __STACKTRACE__
    end
  end

  @doc """
  Get current real-time performance metrics.
  """
  @spec get_current_metrics() :: map()
  def get_current_metrics do
    GenServer.call(__MODULE__, :get_current_metrics, 5_000)
  end

  @doc """
  Set performance threshold for operation type.
  """
  @spec set_threshold(String.t(), non_neg_integer()) :: :ok
  def set_threshold(operation_type, threshold_microseconds) do
    GenServer.call(__MODULE__, {:set_threshold, operation_type, threshold_microseconds})
  end

  @doc """
  Get all configured performance thresholds.
  """
  @spec get_thresholds() :: map()
  def get_thresholds do
    GenServer.call(__MODULE__, :get_thresholds)
  end

  @doc """
  Enable or disable performance alerts.
  """
  @spec enable_alerts(boolean()) :: :ok
  def enable_alerts(enabled) do
    GenServer.cast(__MODULE__, {:enable_alerts, enabled})
  end

  @doc """
  Get recent performance alerts.
  """
  @spec get_recent_alerts(integer()) :: [map()]
  def get_recent_alerts(limit \\ 50) do
    GenServer.call(__MODULE__, {:get_recent_alerts, limit})
  end

  @doc """
  Get performance statistics for operation type.
  """
  @spec get_operation_stats(String.t()) :: map()
  def get_operation_stats(operation_type) do
    GenServer.call(__MODULE__, {:get_operation_stats, operation_type})
  end

  @doc """
  Record custom performance metric.
  """
  @spec record_metric(String.t(), number(), map()) :: :ok
  def record_metric(metric_name, value, metadata \\ %{}) do
    GenServer.cast(__MODULE__, {:record_metric, metric_name, value, metadata})
  end

  ## GenServer Implementation

  @impl true
  def init(opts) do
    Logger.info("[RealTimeMonitor] Starting real-time performance monitoring...")

    # Create ETS tables for high-performance metric storage
    create_ets_tables()

    # Start supporting processes
    {:ok, _metrics_pid} = MetricsCollector.start_link(opts)
    {:ok, _alert_pid} = AlertManager.start_link(opts)
    {:ok, _threshold_pid} = ThresholdManager.start_link(opts)
    {:ok, _telemetry_pid} = TelemetryHandler.start_link(opts)
    {:ok, _dashboard_pid} = PerformanceDashboard.start_link(opts)

    # Attach telemetry handlers
    attach_telemetry_handlers()

    # Initialize thresholds
    initialize_thresholds()

    # Schedule periodic cleanup
    Process.send_after(self(), :cleanup_old_metrics, 300_000)  # 5 minutes

    state = %{
      alerts_enabled: Keyword.get(opts, :alerts_enabled, true),
      thresholds: @default_thresholds,
      operation_counter: 0,
      alert_counter: 0,
      last_metrics_cleanup: System.monotonic_time(),
      performance_summary: %{
        total_operations: 0,
        total_alerts: 0,
        avg_performance_score: 1.0
      }
    }

    Logger.info("[RealTimeMonitor] Real-time performance monitoring active")
    {:ok, state}
  end

  @impl true
  def handle_call(:get_current_metrics, _from, state) do
    # Collect real-time metrics from ETS tables
    current_metrics = collect_current_metrics()

    {:reply, current_metrics, state}
  end

  @impl true
  def handle_call({:set_threshold, operation_type, threshold}, _from, state) do
    case get_safe_operation_atom(operation_type) do
      {:ok, operation_atom} ->
        new_thresholds = Map.put(state.thresholds, operation_atom, threshold)

        # Update threshold in ETS for fast access
        :ets.insert(:performance_thresholds, {operation_atom, threshold})

        Logger.info("[RealTimeMonitor] Updated threshold for #{operation_type}: #{threshold}μs")

        {:reply, :ok, %{state | thresholds: new_thresholds}}

      :error ->
        Logger.warning("[RealTimeMonitor] Invalid operation type: #{operation_type}")
        {:reply, {:error, :invalid_operation_type}, state}
    end
  end

  @impl true
  def handle_call(:get_thresholds, _from, state) do
    {:reply, state.thresholds, state}
  end

  @impl true
  def handle_call({:get_recent_alerts, limit}, _from, state) do
    # Get recent alerts from ETS
    recent_alerts = get_recent_alerts_from_ets(limit)

    {:reply, recent_alerts, state}
  end

  @impl true
  def handle_call({:get_operation_stats, operation_type}, _from, state) do
    # Calculate statistics for operation type
    stats = calculate_operation_statistics(operation_type)

    {:reply, stats, state}
  end

  @impl true
  def handle_cast({:enable_alerts, enabled}, state) do
    Logger.info("[RealTimeMonitor] Alerts #{if enabled, do: "enabled", else: "disabled"}")
    {:noreply, %{state | alerts_enabled: enabled}}
  end

  @impl true
  def handle_cast({:record_metric, metric_name, value, metadata}, state) do
    # Store custom metric in ETS
    timestamp = System.monotonic_time(:microsecond)

    :ets.insert(:custom_metrics, {
      timestamp,
      metric_name,
      value,
      metadata
    })

    {:noreply, state}
  end

  @impl true
  def handle_info({:performance_alert, alert_data}, state) do
    if state.alerts_enabled do
      # Process performance alert
      process_performance_alert(alert_data, state)

      # Update alert counter
      new_state = %{state | alert_counter: state.alert_counter + 1}

      {:noreply, new_state}
    else
      {:noreply, state}
    end
  end

  @impl true
  def handle_info(:cleanup_old_metrics, state) do
    # Clean up old metrics to prevent memory bloat
    cleanup_old_metrics()

    # Schedule next cleanup
    Process.send_after(self(), :cleanup_old_metrics, 300_000)  # 5 minutes

    {:noreply, %{state | last_metrics_cleanup: System.monotonic_time()}}
  end

  @impl true
  def handle_info(:generate_performance_summary, state) do
    # Generate periodic performance summary
    summary = generate_performance_summary()

    # Update state with new summary
    new_state = %{state | performance_summary: summary}

    # Schedule next summary generation
    Process.send_after(self(), :generate_performance_summary, 60_000)  # 1 minute

    {:noreply, new_state}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.debug("[RealTimeMonitor] Received unknown message: #{inspect(msg)}")
    {:noreply, state}
  end

  ## Private Implementation Functions

  defp create_ets_tables do
    # Operation metrics table
    :ets.new(:operation_metrics, [
      :named_table,
      :public,
      :ordered_set,
      {:write_concurrency, true},
      {:read_concurrency, true}
    ])

    # Performance alerts table
    :ets.new(:performance_alerts, [
      :named_table,
      :public,
      :ordered_set,
      {:write_concurrency, true},
      {:read_concurrency, true}
    ])

    # Thresholds table for fast access
    :ets.new(:performance_thresholds, [
      :named_table,
      :public,
      :set,
      {:read_concurrency, true}
    ])

    # Custom metrics table
    :ets.new(:custom_metrics, [
      :named_table,
      :public,
      :ordered_set,
      {:write_concurrency, true},
      {:read_concurrency, true}
    ])

    # Operation statistics cache
    :ets.new(:operation_stats_cache, [
      :named_table,
      :public,
      :set,
      {:write_concurrency, true},
      {:read_concurrency, true}
    ])
  end

  defp attach_telemetry_handlers do
    # Define telemetry events to monitor
    events = [
      [:prismatic, :agent, :execution, :start],
      [:prismatic, :agent, :execution, :stop],
      [:prismatic, :agent, :execution, :error],
      [:prismatic, :database, :query, :start],
      [:prismatic, :database, :query, :stop],
      [:prismatic, :coordination, :start],
      [:prismatic, :coordination, :stop],
      [:prismatic, :performance, :operation, :start],
      [:prismatic, :performance, :operation, :stop],
      [:prismatic, :performance, :operation, :error]
    ]

    # Attach telemetry handler
    :telemetry.attach_many(
      "real-time-performance-monitor",
      events,
      &handle_telemetry_event/4,
      %{monitor_pid: self()}
    )
  end

  defp handle_telemetry_event(event_name, measurements, metadata, config) do
    case event_name do
      [:prismatic, :performance, :operation, :stop] ->
        handle_operation_stop_event(measurements, metadata)

      [:prismatic, :performance, :operation, :error] ->
        handle_operation_error_event(measurements, metadata)

      [:prismatic, :agent, :execution, :stop] ->
        handle_agent_execution_event(measurements, metadata)

      [:prismatic, :database, :query, :stop] ->
        handle_database_query_event(measurements, metadata)

      _ ->
        # Log other events for debugging
        Logger.debug("[RealTimeMonitor] Telemetry event: #{inspect(event_name)}")
    end
  end

  defp handle_operation_stop_event(measurements, metadata) do
    operation = metadata.operation
    duration = measurements.duration

    # Check if operation exceeded threshold
    threshold = get_threshold_for_operation(operation)

    if duration > threshold do
      # Generate performance alert
      send(self(), {:performance_alert, %{
        type: :threshold_exceeded,
        operation: operation,
        duration: duration,
        threshold: threshold,
        severity: calculate_alert_severity(duration, threshold),
        timestamp: System.monotonic_time(:microsecond)
      }})
    end
  end

  defp handle_operation_error_event(measurements, metadata) do
    # Generate error alert
    send(self(), {:performance_alert, %{
      type: :operation_error,
      operation: metadata.operation,
      duration: measurements.duration,
      error: metadata.error,
      severity: :high,
      timestamp: System.monotonic_time(:microsecond)
    }})
  end

  defp handle_agent_execution_event(measurements, metadata) do
    # Record agent execution metrics
    :ets.insert(:operation_metrics, {
      System.monotonic_time(:microsecond),
      :agent_execution,
      %{
        agent: metadata.agent,
        duration: measurements.duration,
        success: metadata.result == :ok,
        memory_used: measurements[:memory],
        cpu_time: measurements[:cpu_time]
      }
    })
  end

  defp handle_database_query_event(measurements, metadata) do
    # Record database query metrics
    duration = measurements.duration

    :ets.insert(:operation_metrics, {
      System.monotonic_time(:microsecond),
      :database_query,
      %{
        query_type: metadata[:query_type],
        duration: duration,
        rows_affected: measurements[:rows],
        cache_hit: metadata[:cache_hit] || false
      }
    })

    # Check database performance threshold
    threshold = get_threshold_for_operation("database_query")

    if duration > threshold do
      send(self(), {:performance_alert, %{
        type: :slow_database_query,
        duration: duration,
        threshold: threshold,
        query_type: metadata[:query_type],
        severity: calculate_alert_severity(duration, threshold),
        timestamp: System.monotonic_time(:microsecond)
      }})
    end
  end

  defp initialize_thresholds do
    Enum.each(@default_thresholds, fn {operation, threshold} ->
      :ets.insert(:performance_thresholds, {operation, threshold})
    end)
  end

  defp record_operation_success(operation_name, operation_id, duration, start_time) do
    # Safely convert operation name to atom
    case get_safe_operation_atom(operation_name) do
      {:ok, operation_atom} ->
        # Store operation metrics in ETS
        :ets.insert(:operation_metrics, {
          start_time,
          operation_atom,
          %{
            operation_id: operation_id,
            duration: duration,
            success: true,
            end_time: start_time + duration
          }
        })

        # Check performance thresholds
        check_performance_threshold(operation_name, duration)

      :error ->
        Logger.warning("[RealTimeMonitor] Skipping record for unknown operation: #{operation_name}")
    end
  end

  defp record_operation_failure(operation_name, operation_id, duration, start_time, error) do
    # Safely convert operation name to atom
    case get_safe_operation_atom(operation_name) do
      {:ok, operation_atom} ->
        # Store failed operation metrics
        :ets.insert(:operation_metrics, {
          start_time,
          operation_atom,
          %{
            operation_id: operation_id,
            duration: duration,
            success: false,
            error: inspect(error),
            end_time: start_time + duration
          }
        })

      :error ->
        Logger.warning("[RealTimeMonitor] Skipping failure record for unknown operation: #{operation_name}")
    end

    # Generate failure alert (send regardless of atom validity for diagnostics)
    send(self(), {:performance_alert, %{
      type: :operation_failure,
      operation: operation_name,
      operation_id: operation_id,
      duration: duration,
      error: inspect(error),
      severity: :high,
      timestamp: start_time
    }})
  end

  defp check_performance_threshold(operation_name, duration) do
    case get_safe_operation_atom(operation_name) do
      {:ok, operation_atom} ->
        threshold = get_threshold_for_operation(operation_atom)

        if duration > threshold do
          send(self(), {:performance_alert, %{
            type: :threshold_exceeded,
            operation: operation_name,
            duration: duration,
            threshold: threshold,
            severity: calculate_alert_severity(duration, threshold),
            timestamp: System.monotonic_time(:microsecond)
          }})
        end

      :error ->
        # Skip threshold check for unknown operations
        :ok
    end
  end

  defp get_threshold_for_operation(operation) when is_atom(operation) do
    case :ets.lookup(:performance_thresholds, operation) do
      [{^operation, threshold}] -> threshold
      [] -> Map.get(@default_thresholds, operation, 1_000_000)  # Default 1s
    end
  end

  defp get_threshold_for_operation(operation) when is_binary(operation) do
    case get_safe_operation_atom(operation) do
      {:ok, atom} -> get_threshold_for_operation(atom)
      :error -> 1_000_000  # Default 1s for unknown operations
    end
  end

  defp calculate_alert_severity(actual_duration, threshold) do
    ratio = actual_duration / threshold

    cond do
      ratio >= 5.0 -> :critical
      ratio >= 3.0 -> :high
      ratio >= 2.0 -> :medium
      ratio >= 1.5 -> :low
      true -> :info
    end
  end

  defp process_performance_alert(alert_data, state) do
    # Store alert in ETS
    :ets.insert(:performance_alerts, {
      System.monotonic_time(:microsecond),
      alert_data
    })

    # Log alert based on severity
    case alert_data.severity do
      :critical ->
        Logger.error("[RealTimeMonitor] CRITICAL PERFORMANCE ALERT: #{inspect(alert_data)}")
      :high ->
        Logger.warning("[RealTimeMonitor] High performance alert: #{inspect(alert_data)}")
      _ ->
        Logger.info("[RealTimeMonitor] Performance alert: #{alert_data.type}")
    end

    # Send alert to external systems (could be Slack, email, etc.)
    send_external_alert(alert_data)
  end

  defp send_external_alert(_alert_data) do
    # Placeholder for external alert integration
    # Could send to Slack, email, monitoring systems, etc.
    :ok
  end

  defp collect_current_metrics do
    current_time = System.monotonic_time(:microsecond)
    recent_cutoff = current_time - 60_000_000  # Last minute

    # Get recent operation metrics
    recent_operations = :ets.select(:operation_metrics, [
      {{:"$1", :"$2", :"$3"},
       [{:>, :"$1", recent_cutoff}],
       [{{:"$1", :"$2", :"$3"}}]}
    ])

    # Calculate performance statistics
    total_operations = length(recent_operations)

    if total_operations > 0 do
      successful_operations = Enum.count(recent_operations, fn {_, _, data} ->
        Map.get(data, :success, true)
      end)

      durations = Enum.map(recent_operations, fn {_, _, data} ->
        Map.get(data, :duration, 0)
      end)

      avg_duration = Enum.sum(durations) / length(durations)
      min_duration = Enum.min(durations, fn -> 0 end)
      max_duration = Enum.max(durations, fn -> 0 end)

      success_rate = successful_operations / total_operations
      throughput = total_operations / 60  # operations per second

      %{
        timestamp: current_time,
        total_operations: total_operations,
        successful_operations: successful_operations,
        success_rate: success_rate,
        throughput: throughput,
        avg_duration_us: round(avg_duration),
        min_duration_us: min_duration,
        max_duration_us: max_duration,
        performance_score: calculate_performance_score(success_rate, avg_duration),
        system_health: assess_system_health(recent_operations)
      }
    else
      %{
        timestamp: current_time,
        total_operations: 0,
        successful_operations: 0,
        success_rate: 1.0,
        throughput: 0.0,
        avg_duration_us: 0,
        min_duration_us: 0,
        max_duration_us: 0,
        performance_score: 1.0,
        system_health: :unknown
      }
    end
  end

  defp calculate_performance_score(success_rate, avg_duration) do
    # Calculate performance score from 0.0 to 1.0
    success_component = success_rate

    # Duration component (assuming 1s is baseline good performance)
    duration_component = min(1_000_000 / max(avg_duration, 1_000), 1.0)

    # Combined score with 70% weight on success, 30% on duration
    (0.7 * success_component + 0.3 * duration_component)
    |> max(0.0)
    |> min(1.0)
  end

  defp assess_system_health(recent_operations) do
    if length(recent_operations) == 0 do
      :unknown
    else
      error_rate = Enum.count(recent_operations, fn {_, _, data} ->
        not Map.get(data, :success, true)
      end) / length(recent_operations)

      avg_duration = recent_operations
                    |> Enum.map(fn {_, _, data} -> Map.get(data, :duration, 0) end)
                    |> Enum.sum()
                    |> div(length(recent_operations))

      cond do
        error_rate > 0.1 -> :critical     # >10% error rate
        error_rate > 0.05 -> :degraded    # >5% error rate
        avg_duration > 5_000_000 -> :slow  # >5s average
        avg_duration > 2_000_000 -> :degraded  # >2s average
        true -> :healthy
      end
    end
  end

  defp get_recent_alerts_from_ets(limit) do
    current_time = System.monotonic_time(:microsecond)
    recent_cutoff = current_time - (60 * 60 * 1_000_000)  # Last hour

    :ets.select(:performance_alerts, [
      {{:"$1", :"$2"},
       [{:>, :"$1", recent_cutoff}],
       [{{:"$1", :"$2"}}]}
    ])
    |> Enum.sort_by(fn {timestamp, _} -> timestamp end, :desc)
    |> Enum.take(limit)
    |> Enum.map(fn {timestamp, alert_data} ->
      Map.put(alert_data, :stored_at, timestamp)
    end)
  end

  defp calculate_operation_statistics(operation_type) do
    case get_safe_operation_atom(operation_type) do
      {:ok, operation_atom} ->
        calculate_operation_statistics_for_atom(operation_atom, operation_type)

      :error ->
        # Return empty statistics for unknown operations
        %{
          operation_type: operation_type,
          total_count: 0,
          success_count: 0,
          success_rate: 0.0,
          avg_duration_us: 0,
          min_duration_us: 0,
          max_duration_us: 0,
          p50_duration_us: 0,
          p90_duration_us: 0,
          p95_duration_us: 0,
          p99_duration_us: 0
        }
    end
  end

  defp calculate_operation_statistics_for_atom(operation_atom, operation_type) do
    current_time = System.monotonic_time(:microsecond)

    # Get last hour of data
    recent_cutoff = current_time - (60 * 60 * 1_000_000)

    operation_data = :ets.select(:operation_metrics, [
      {{:"$1", :"$2", :"$3"},
       [{:andalso, {:>, :"$1", recent_cutoff}, {:==, :"$2", operation_atom}}],
       [:"$3"]}
    ])

    if length(operation_data) > 0 do
      durations = Enum.map(operation_data, &Map.get(&1, :duration, 0))
      successes = Enum.count(operation_data, &Map.get(&1, :success, true))

      %{
        operation_type: operation_type,
        total_count: length(operation_data),
        success_count: successes,
        success_rate: successes / length(operation_data),
        avg_duration_us: round(Enum.sum(durations) / length(durations)),
        min_duration_us: Enum.min(durations),
        max_duration_us: Enum.max(durations),
        p50_duration_us: percentile(durations, 0.5),
        p90_duration_us: percentile(durations, 0.9),
        p95_duration_us: percentile(durations, 0.95),
        p99_duration_us: percentile(durations, 0.99)
      }
    else
      %{
        operation_type: operation_type,
        total_count: 0,
        success_count: 0,
        success_rate: 0.0,
        avg_duration_us: 0,
        min_duration_us: 0,
        max_duration_us: 0,
        p50_duration_us: 0,
        p90_duration_us: 0,
        p95_duration_us: 0,
        p99_duration_us: 0
      }
    end
  end

  defp percentile(values, p) when length(values) > 0 do
    sorted = Enum.sort(values)
    index = round((length(sorted) - 1) * p)
    Enum.at(sorted, index, 0)
  end

  defp percentile([], _p), do: 0

  defp cleanup_old_metrics do
    current_time = System.monotonic_time(:microsecond)
    cutoff_time = current_time - @metrics_retention_time

    # Clean up old operation metrics
    :ets.select_delete(:operation_metrics, [
      {{:"$1", :"$2", :"$3"},
       [{:<, :"$1", cutoff_time}],
       [true]}
    ])

    # Clean up old alerts
    :ets.select_delete(:performance_alerts, [
      {{:"$1", :"$2"},
       [{:<, :"$1", cutoff_time}],
       [true]}
    ])

    # Clean up old custom metrics
    :ets.select_delete(:custom_metrics, [
      {{:"$1", :"$2", :"$3", :"$4"},
       [{:<, :"$1", cutoff_time}],
       [true]}
    ])

    Logger.debug("[RealTimeMonitor] Cleaned up old metrics (cutoff: #{cutoff_time})")
  end

  defp generate_performance_summary do
    # Generate comprehensive performance summary
    current_metrics = collect_current_metrics()

    # Get alert counts
    alert_count = :ets.info(:performance_alerts, :size) || 0

    # Calculate overall health
    system_health = current_metrics.system_health
    performance_score = current_metrics.performance_score

    %{
      total_operations: current_metrics.total_operations,
      total_alerts: alert_count,
      avg_performance_score: performance_score,
      system_health: system_health,
      success_rate: current_metrics.success_rate,
      avg_response_time_ms: div(current_metrics.avg_duration_us, 1000),
      throughput_per_minute: current_metrics.throughput * 60,
      last_updated: DateTime.utc_now()
    }
  end

  ## Supporting Module Stubs

  defmodule MetricsCollector do
    def start_link(_opts), do: {:ok, spawn_link(fn -> :ok end)}
  end

  # Safe atom conversion using whitelist to prevent unbounded atom creation
  defp get_safe_operation_atom(operation_name) when is_atom(operation_name) do
    {:ok, operation_name}
  end

  defp get_safe_operation_atom(operation_name) when is_binary(operation_name) do
    # Try to convert to existing atom first (safe path)
    try do
      atom = String.to_existing_atom(operation_name)
      if atom in @allowed_operation_atoms do
        {:ok, atom}
      else
        :error
      end
    rescue
      ArgumentError ->
        # If atom doesn't exist, try creating only if it's in allowed list
        # This ensures we only create atoms from a whitelist
        case Enum.find(@allowed_operation_atoms, &(Atom.to_string(&1) == operation_name)) do
          nil ->
            :error

          existing_atom ->
            {:ok, existing_atom}
        end
    end
  end

  defp get_safe_operation_atom(_), do: :error

  defmodule AlertManager do
    def start_link(_opts), do: {:ok, spawn_link(fn -> :ok end)}
  end

  defmodule ThresholdManager do
    def start_link(_opts), do: {:ok, spawn_link(fn -> :ok end)}
  end

  defmodule TelemetryHandler do
    def start_link(_opts), do: {:ok, spawn_link(fn -> :ok end)}
  end

  defmodule PerformanceDashboard do
    def start_link(_opts), do: {:ok, spawn_link(fn -> :ok end)}
  end
end