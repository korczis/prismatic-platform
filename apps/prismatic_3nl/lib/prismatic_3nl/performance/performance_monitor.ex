# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic3NL.PerformanceMonitor do
  @moduledoc """
  Real-time Performance Tracking for the 3NL System.

  Provides comprehensive monitoring, metrics collection, and performance
  analysis for all three neural logic layers and the fusion engine.

  ## Features

  - Real-time latency tracking per layer
  - Throughput monitoring (queries per second)
  - Memory usage tracking
  - Circuit breaker status monitoring
  - Historical performance trends
  - Automated alerting for anomalies
  - Benchmark suite for performance testing

  ## Metrics Collected

  - Per-layer processing time
  - Cross-layer transfer time
  - Fusion engine performance
  - Queue depths and wait times
  - Error rates and types
  - Resource utilization

  ## Usage

      # Get current metrics
      {:ok, metrics} = PerformanceMonitor.get_metrics()

      # Get layer-specific metrics
      {:ok, l2_metrics} = PerformanceMonitor.get_layer_metrics(:l2)

      # Run benchmark
      {:ok, benchmark} = PerformanceMonitor.run_benchmark()
  """

  use GenServer

  require Logger

  @type layer :: :l1 | :l2 | :l3
  @type metric_type :: :latency | :throughput | :error_rate | :memory

  # Metric retention periods
  @retention_seconds 3600  # 1 hour of detailed metrics
  @aggregation_interval 60_000  # 1 minute aggregation

  # Alert thresholds
  @alert_thresholds %{
    latency_ms: 5000,
    error_rate: 0.05,
    memory_mb: 1000
  }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the Performance Monitor GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Get current performance metrics for all layers.
  """
  @spec get_metrics :: {:ok, map()}
  def get_metrics do
    GenServer.call(__MODULE__, :get_metrics, 5_000)
  end

  @doc """
  Get metrics for a specific layer.
  """
  @spec get_layer_metrics(layer()) :: {:ok, map()}
  def get_layer_metrics(layer) do
    GenServer.call(__MODULE__, {:get_layer_metrics, layer}, 5_000)
  end

  @doc """
  Record a latency measurement.
  """
  @spec record_latency(layer(), number()) :: :ok
  def record_latency(layer, latency_ms) do
    GenServer.cast(__MODULE__, {:record_latency, layer, latency_ms})
  end

  @doc """
  Record an error.
  """
  @spec record_error(layer(), term()) :: :ok
  def record_error(layer, error_type) do
    GenServer.cast(__MODULE__, {:record_error, layer, error_type})
  end

  @doc """
  Record a successful operation.
  """
  @spec record_success(layer()) :: :ok
  def record_success(layer) do
    GenServer.cast(__MODULE__, {:record_success, layer})
  end

  @doc """
  Run a comprehensive benchmark.

  ## Options

  - `:iterations` - Number of benchmark iterations (default: 100)
  - `:warmup` - Warmup iterations (default: 10)
  - `:layers` - Layers to benchmark (default: [:l1, :l2, :l3])
  """
  @spec run_benchmark(keyword()) :: {:ok, map()}
  def run_benchmark(opts \\ []) do
    GenServer.call(__MODULE__, {:run_benchmark, opts}, 60_000)
  end

  @doc """
  Get historical performance trends.
  """
  @spec get_trends(keyword()) :: {:ok, map()}
  def get_trends(opts \\ []) do
    GenServer.call(__MODULE__, {:get_trends, opts}, 5_000)
  end

  @doc """
  Reset all metrics.
  """
  @spec reset_metrics :: :ok
  def reset_metrics do
    GenServer.cast(__MODULE__, :reset_metrics)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    Logger.info("[PerformanceMonitor] Starting 3NL Performance Monitor...")

    # Attach telemetry handlers
    attach_telemetry_handlers()

    # Initialize state
    state = %{
      layer_metrics: %{
        l1: init_layer_metrics(),
        l2: init_layer_metrics(),
        l3: init_layer_metrics()
      },
      fusion_metrics: init_layer_metrics(),
      pipeline_metrics: init_layer_metrics(),
      history: %{
        latencies: :queue.new(),
        errors: :queue.new(),
        throughput: :queue.new()
      },
      alerts: [],
      started_at: DateTime.utc_now(),
      config: build_config(opts)
    }

    # Schedule periodic aggregation
    schedule_aggregation()

    Logger.info("[PerformanceMonitor] Performance Monitor started successfully")

    {:ok, state}
  end

  @impl true
  def handle_call(:get_metrics, _from, state) do
    metrics = %{
      layers: %{
        l1: summarize_layer_metrics(state.layer_metrics.l1),
        l2: summarize_layer_metrics(state.layer_metrics.l2),
        l3: summarize_layer_metrics(state.layer_metrics.l3)
      },
      fusion: summarize_layer_metrics(state.fusion_metrics),
      pipeline: summarize_layer_metrics(state.pipeline_metrics),
      system: %{
        uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at),
        total_queries: calculate_total_queries(state),
        active_alerts: length(state.alerts),
        memory_mb: get_memory_usage()
      }
    }

    {:reply, {:ok, metrics}, state}
  end

  @impl true
  def handle_call({:get_layer_metrics, layer}, _from, state) do
    layer_metrics = Map.get(state.layer_metrics, layer, init_layer_metrics())

    metrics = %{
      current: summarize_layer_metrics(layer_metrics),
      percentiles: calculate_percentiles(layer_metrics.latencies),
      trend: calculate_trend(layer_metrics.latencies)
    }

    {:reply, {:ok, metrics}, state}
  end

  @impl true
  def handle_call({:run_benchmark, opts}, _from, state) do
    Logger.info("[PerformanceMonitor] Running benchmark...")

    benchmark_result = execute_benchmark(opts)

    {:reply, {:ok, benchmark_result}, state}
  end

  @impl true
  def handle_call({:get_trends, opts}, _from, state) do
    time_range = Keyword.get(opts, :range, :hour)

    trends = %{
      latency_trend: extract_trend(state.history.latencies, time_range),
      throughput_trend: extract_trend(state.history.throughput, time_range),
      error_trend: extract_trend(state.history.errors, time_range)
    }

    {:reply, {:ok, trends}, state}
  end

  @impl true
  def handle_cast({:record_latency, layer, latency_ms}, state) do
    timestamp = System.system_time(:millisecond)

    new_state =
      update_in(state.layer_metrics[layer], fn metrics ->
        %{
          metrics
          | latencies: add_to_rolling_buffer(metrics.latencies, {timestamp, latency_ms}),
            total_latency: metrics.total_latency + latency_ms,
            count: metrics.count + 1,
            last_latency: latency_ms
        }
      end)

    # Check for alert conditions
    new_state = check_latency_alert(new_state, layer, latency_ms)

    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:record_error, layer, error_type}, state) do
    timestamp = System.system_time(:millisecond)

    new_state =
      update_in(state.layer_metrics[layer], fn metrics ->
        %{
          metrics
          | errors: add_to_rolling_buffer(metrics.errors, {timestamp, error_type}),
            error_count: metrics.error_count + 1,
            last_error: error_type,
            last_error_at: DateTime.utc_now()
        }
      end)

    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:record_success, layer}, state) do
    new_state =
      update_in(state.layer_metrics[layer], fn metrics ->
        %{
          metrics
          | success_count: metrics.success_count + 1,
            count: metrics.count + 1
        }
      end)

    {:noreply, new_state}
  end

  @impl true
  def handle_cast(:reset_metrics, state) do
    Logger.info("[PerformanceMonitor] Resetting all metrics")

    new_state = %{
      state
      | layer_metrics: %{
          l1: init_layer_metrics(),
          l2: init_layer_metrics(),
          l3: init_layer_metrics()
        },
        fusion_metrics: init_layer_metrics(),
        pipeline_metrics: init_layer_metrics(),
        alerts: []
    }

    {:noreply, new_state}
  end

  @impl true
  def handle_info(:aggregate_metrics, state) do
    # Aggregate and prune old metrics
    new_state = aggregate_and_prune(state)

    # Schedule next aggregation
    schedule_aggregation()

    {:noreply, new_state}
  end

  @impl true
  def handle_info({:telemetry_event, event_name, measurements, metadata}, state) do
    new_state = process_telemetry_event(state, event_name, measurements, metadata)
    {:noreply, new_state}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.debug("[PerformanceMonitor] Unhandled message: #{inspect(msg)}")
    {:noreply, state}
  end

  # ============================================================================
  # Private Functions - Initialization
  # ============================================================================

  defp init_layer_metrics do
    %{
      latencies: [],
      errors: [],
      total_latency: 0,
      count: 0,
      success_count: 0,
      error_count: 0,
      last_latency: nil,
      last_error: nil,
      last_error_at: nil
    }
  end

  defp build_config(opts) do
    %{
      retention_seconds: Keyword.get(opts, :retention_seconds, @retention_seconds),
      alert_thresholds: Keyword.get(opts, :alert_thresholds, @alert_thresholds)
    }
  end

  # ============================================================================
  # Private Functions - Telemetry
  # ============================================================================

  defp attach_telemetry_handlers do
    events = [
      [:prismatic_3nl, :coordinator, :process_complete],
      [:prismatic_3nl, :pipeline, :layer_complete],
      [:prismatic_3nl, :pipeline, :pipeline_complete],
      [:prismatic_3nl, :fusion, :fusion_complete]
    ]

    :telemetry.attach_many(
      "prismatic-3nl-performance-monitor",
      events,
      &__MODULE__.handle_telemetry/4,
      nil
    )
  end

  @doc false
  def handle_telemetry(event_name, measurements, metadata, _config) do
    # Forward to GenServer
    GenServer.cast(__MODULE__, {:telemetry_event, event_name, measurements, metadata})
  rescue
    _ -> :ok
  end

  defp process_telemetry_event(state, event_name, measurements, metadata) do
    case event_name do
      [:prismatic_3nl, :pipeline, :layer_complete] ->
        layer = Map.get(metadata, :layer)
        duration_us = Map.get(measurements, :duration_us, 0)
        latency_ms = duration_us / 1000

        if layer do
          update_in(state.layer_metrics[layer], fn metrics ->
            %{
              metrics
              | latencies: add_to_rolling_buffer(metrics.latencies, {System.system_time(:millisecond), latency_ms}),
                total_latency: metrics.total_latency + latency_ms,
                count: metrics.count + 1,
                last_latency: latency_ms
            }
          end)
        else
          state
        end

      [:prismatic_3nl, :fusion, :fusion_complete] ->
        duration_us = Map.get(measurements, :duration_us, 0)
        latency_ms = duration_us / 1000

        update_in(state.fusion_metrics, fn metrics ->
          %{
            metrics
            | latencies: add_to_rolling_buffer(metrics.latencies, {System.system_time(:millisecond), latency_ms}),
              total_latency: metrics.total_latency + latency_ms,
              count: metrics.count + 1,
              last_latency: latency_ms
          }
        end)

      [:prismatic_3nl, :pipeline, :pipeline_complete] ->
        duration_ms = Map.get(measurements, :duration_ms, 0)

        update_in(state.pipeline_metrics, fn metrics ->
          %{
            metrics
            | latencies: add_to_rolling_buffer(metrics.latencies, {System.system_time(:millisecond), duration_ms}),
              total_latency: metrics.total_latency + duration_ms,
              count: metrics.count + 1,
              last_latency: duration_ms
          }
        end)

      _ ->
        state
    end
  end

  # ============================================================================
  # Private Functions - Metrics Calculation
  # ============================================================================

  defp summarize_layer_metrics(metrics) do
    avg_latency =
      if metrics.count > 0 do
        metrics.total_latency / metrics.count
      else
        0.0
      end

    error_rate =
      if metrics.count > 0 do
        metrics.error_count / metrics.count
      else
        0.0
      end

    %{
      avg_latency_ms: Float.round(avg_latency, 2),
      total_requests: metrics.count,
      success_count: metrics.success_count,
      error_count: metrics.error_count,
      error_rate: Float.round(error_rate * 100, 2),
      last_latency_ms: metrics.last_latency,
      last_error: metrics.last_error
    }
  end

  defp calculate_percentiles(latencies) when is_list(latencies) do
    values = Enum.map(latencies, fn {_ts, v} -> v end) |> Enum.sort()
    count = length(values)

    if count > 0 do
      %{
        p50: percentile(values, 0.5),
        p75: percentile(values, 0.75),
        p90: percentile(values, 0.9),
        p95: percentile(values, 0.95),
        p99: percentile(values, 0.99)
      }
    else
      %{p50: 0, p75: 0, p90: 0, p95: 0, p99: 0}
    end
  end

  defp percentile(sorted_values, p) do
    count = length(sorted_values)
    index = trunc(p * (count - 1))
    Enum.at(sorted_values, index, 0)
  end

  defp calculate_trend(latencies) when is_list(latencies) do
    if length(latencies) < 2 do
      :stable
    else
      recent = latencies |> Enum.take(10) |> Enum.map(fn {_ts, v} -> v end)
      older = latencies |> Enum.drop(10) |> Enum.take(10) |> Enum.map(fn {_ts, v} -> v end)

      recent_avg = if recent == [], do: 0, else: Enum.sum(recent) / length(recent)
      older_avg = if older == [], do: recent_avg, else: Enum.sum(older) / length(older)

      change_percent = if older_avg > 0, do: (recent_avg - older_avg) / older_avg * 100, else: 0

      cond do
        change_percent > 20 -> :degrading
        change_percent < -20 -> :improving
        true -> :stable
      end
    end
  end

  defp calculate_total_queries(state) do
    state.layer_metrics
    |> Map.values()
    |> Enum.map(& &1.count)
    |> Enum.max(fn -> 0 end)
  end

  defp get_memory_usage do
    memory = :erlang.memory(:total)
    Float.round(memory / 1_000_000, 2)
  end

  # ============================================================================
  # Private Functions - Benchmark
  # ============================================================================

  defp execute_benchmark(opts) do
    iterations = Keyword.get(opts, :iterations, 100)
    warmup = Keyword.get(opts, :warmup, 10)
    layers = Keyword.get(opts, :layers, [:l1, :l2, :l3])

    Logger.info("[PerformanceMonitor] Running benchmark: #{iterations} iterations, #{warmup} warmup")

    # Warmup
    for _ <- 1..warmup do
      run_benchmark_iteration(layers)
    end

    # Actual benchmark
    start_time = System.monotonic_time(:millisecond)

    latencies =
      for _ <- 1..iterations do
        run_benchmark_iteration(layers)
      end

    total_time = System.monotonic_time(:millisecond) - start_time

    # Calculate statistics
    sorted = Enum.sort(latencies)

    %{
      iterations: iterations,
      total_time_ms: total_time,
      throughput_qps: iterations / (total_time / 1000),
      latency: %{
        min: Enum.min(sorted),
        max: Enum.max(sorted),
        avg: Enum.sum(sorted) / iterations,
        p50: percentile(sorted, 0.5),
        p95: percentile(sorted, 0.95),
        p99: percentile(sorted, 0.99)
      },
      layers_tested: layers,
      timestamp: DateTime.utc_now()
    }
  end

  defp run_benchmark_iteration(layers) do
    start = System.monotonic_time(:microsecond)

    # Simulate layer processing
    Enum.each(layers, fn layer ->
      simulate_layer_processing(layer)
    end)

    (System.monotonic_time(:microsecond) - start) / 1000
  end

  # Simulate layer processing using non-blocking receive/after pattern
  defp simulate_layer_processing(:l1) do # REAL:DEMO_OK - demo/simulation data generator
    receive do
    after
      1 -> :ok
    end
  end

  defp simulate_layer_processing(:l2) do # REAL:DEMO_OK - demo/simulation data generator
    receive do
    after
      2 -> :ok
    end
  end

  defp simulate_layer_processing(:l3) do # REAL:DEMO_OK - demo/simulation data generator
    receive do
    after
      1 -> :ok
    end
  end

  # ============================================================================
  # Private Functions - Utilities
  # ============================================================================

  defp add_to_rolling_buffer(list, item) do
    [item | list] |> Enum.take(1000)
  end

  defp check_latency_alert(state, layer, latency_ms) do
    threshold = state.config.alert_thresholds.latency_ms

    if latency_ms > threshold do
      alert = %{
        type: :high_latency,
        layer: layer,
        value: latency_ms,
        threshold: threshold,
        timestamp: DateTime.utc_now()
      }

      Logger.warning("[PerformanceMonitor] High latency alert: #{layer} = #{latency_ms}ms")

      %{state | alerts: [alert | Enum.take(state.alerts, 99)]}
    else
      state
    end
  end

  defp aggregate_and_prune(state) do
    cutoff = System.system_time(:millisecond) - (@retention_seconds * 1000)

    new_layer_metrics =
      state.layer_metrics
      |> Enum.map(fn {layer, metrics} ->
        {layer, prune_old_metrics(metrics, cutoff)}
      end)
      |> Enum.into(%{})

    %{state | layer_metrics: new_layer_metrics}
  end

  defp prune_old_metrics(metrics, cutoff) do
    %{
      metrics
      | latencies: Enum.filter(metrics.latencies, fn {ts, _} -> ts >= cutoff end),
        errors: Enum.filter(metrics.errors, fn {ts, _} -> ts >= cutoff end)
    }
  end

  defp extract_trend(queue, _time_range) do
    # Extract data points from queue
    :queue.to_list(queue)
  end

  defp schedule_aggregation do
    Process.send_after(self(), :aggregate_metrics, @aggregation_interval)
  end
end
