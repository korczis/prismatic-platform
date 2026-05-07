defmodule Sparkline.Perimeter.Risk.Performance do
  @moduledoc """
  Performance monitoring and telemetry for risk calculation system.

  Features:
  - Real-time performance tracking
  - Memory usage monitoring
  - Bottleneck detection
  - Performance regression alerts
  - Detailed metrics collection
  """

  use GenServer
  require Logger

  @telemetry_prefix [:sparkline, :perimeter, :risk]
  @memory_threshold_mb 100
  @latency_threshold_ms 2_000
  @batch_latency_threshold_ms 60_000
  @metrics_retention_minutes 60

  defstruct [
    :metrics,
    :memory_baseline,
    :start_time,
    :alerts,
    :thresholds
  ]

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Track a performance metric with timing and memory usage.

  ## Examples

      Performance.track(:risk_calculation, fn ->
        # Perform risk calculation
        {:ok, result}
      end)

      Performance.track(:batch_processing, %{count: 100}, fn ->
        # Process batch
        results
      end)
  """
  def track(metric_name, metadata \\ %{}, fun) when is_function(fun, 0) do
    start_time = System.monotonic_time(:microsecond)
    start_memory = Process.info(self(), :memory)

    # Execute telemetry start event
    :telemetry.execute(
      @telemetry_prefix ++ [metric_name, :start],
      %{system_time: System.system_time()},
      metadata
    )

    try do
      result = fun.()

      end_time = System.monotonic_time(:microsecond)
      duration_us = end_time - start_time
      duration_ms = duration_us / 1_000

      end_memory = Process.info(self(), :memory)
      memory_delta = elem(end_memory, 1) - elem(start_memory, 1)
      memory_delta_mb = memory_delta / 1_048_576

      # Execute telemetry stop event
      :telemetry.execute(
        @telemetry_prefix ++ [metric_name, :stop],
        %{
          duration: duration_us,
          duration_ms: duration_ms,
          memory_delta_bytes: memory_delta,
          memory_delta_mb: memory_delta_mb
        },
        metadata
      )

      # Record metric
      GenServer.cast(__MODULE__, {
        :record_metric,
        metric_name,
        %{
          duration_ms: duration_ms,
          memory_mb: memory_delta_mb,
          metadata: metadata,
          timestamp: DateTime.utc_now()
        }
      })

      # Check thresholds and alert if needed
      check_thresholds(metric_name, duration_ms, memory_delta_mb, metadata)

      result
    rescue
      e ->
        # Execute telemetry exception event
        :telemetry.execute(
          @telemetry_prefix ++ [metric_name, :exception],
          %{duration: System.monotonic_time(:microsecond) - start_time},
          Map.put(metadata, :error, e)
        )

        reraise e, __STACKTRACE__
    end
  end

  @doc """
  Get performance metrics summary.
  """
  def get_metrics do
    GenServer.call(__MODULE__, :get_metrics, 5_000)
  end

  @doc """
  Get metrics for a specific operation.
  """
  def get_metrics(metric_name) do
    GenServer.call(__MODULE__, {:get_metrics, metric_name}, 5_000)
  end

  @doc """
  Get the last recorded metrics.
  """
  def get_last_metrics do
    GenServer.call(__MODULE__, :get_last_metrics, 5_000)
  end

  @doc """
  Get pool-specific metrics.
  """
  def get_pool_metrics do
    GenServer.call(__MODULE__, :get_pool_metrics, 5_000)
  end

  @doc """
  Run performance benchmark comparing different strategies.
  """
  def benchmark(domain_count \\ 100) do
    domains = for i <- 1..domain_count, do: "example#{i}.com"

    Logger.info("Starting performance benchmark with #{domain_count} domains...")

    results = %{
      sequential: benchmark_sequential(domains),
      parallel: benchmark_parallel(domains),
      worker_pool: benchmark_worker_pool(domains),
      cached: benchmark_cached(domains)
    }

    Logger.info("Benchmark complete. Generating report...")
    generate_benchmark_report(results, domain_count)
  end

  @doc """
  Profile memory usage for risk calculations.
  """
  def memory_profile(domain) do
    :erlang.garbage_collect()
    initial_memory = :erlang.memory()

    result =
      track(:memory_profile, %{domain: domain}, fn ->
        Sparkline.Perimeter.Risk.UnifiedScorer.calculate_risk(domain, use_cache: false)
      end)

    :erlang.garbage_collect()
    final_memory = :erlang.memory()

    memory_diff =
      Enum.map(initial_memory, fn {key, initial_value} ->
        final_value = Keyword.get(final_memory, key, 0)
        {key, final_value - initial_value}
      end)

    %{
      result: result,
      memory_usage: memory_diff,
      total_allocated: Keyword.get(memory_diff, :total, 0) / 1_048_576,
      process_memory: Process.info(self(), :memory) |> elem(1) |> Kernel./(1_048_576)
    }
  end

  @doc """
  Stress test the system with concurrent requests.
  """
  def stress_test(concurrent_users \\ 50, requests_per_user \\ 10) do
    Logger.info(
      "Starting stress test: #{concurrent_users} users, #{requests_per_user} requests each"
    )

    start_time = System.monotonic_time(:millisecond)

    results =
      1..concurrent_users
      |> Task.async_stream(
        fn user_id ->
          user_results =
            for request_id <- 1..requests_per_user do
              domain = "stress-test-#{user_id}-#{request_id}.com"

              track(:stress_test_request, %{user: user_id, request: request_id}, fn ->
                case Sparkline.Perimeter.Risk.UnifiedScorer.calculate_risk(domain) do
                  {:ok, _} -> :success
                  {:error, reason} -> {:error, reason}
                end
              end)
            end

          %{
            user_id: user_id,
            successes: Enum.count(user_results, &(&1 == :success)),
            failures: requests_per_user - Enum.count(user_results, &(&1 == :success)),
            results: user_results
          }
        end,
        max_concurrency: concurrent_users,
        timeout: :timer.minutes(5)
      )
      |> Enum.map(fn {:ok, result} -> result end)

    end_time = System.monotonic_time(:millisecond)
    total_time = end_time - start_time

    total_requests = concurrent_users * requests_per_user
    total_successes = Enum.sum(Enum.map(results, & &1.successes))
    success_rate = total_successes / total_requests * 100

    %{
      concurrent_users: concurrent_users,
      requests_per_user: requests_per_user,
      total_requests: total_requests,
      total_successes: total_successes,
      success_rate: success_rate,
      total_time_ms: total_time,
      requests_per_second: total_requests / (total_time / 1000),
      avg_latency_ms: total_time / total_requests,
      results: results
    }
  end

  # Server callbacks

  @impl true
  def init(opts) do
    state = %__MODULE__{
      metrics: %{},
      memory_baseline: :erlang.memory(:total) / 1_048_576,
      start_time: DateTime.utc_now(),
      alerts: [],
      thresholds: init_thresholds(opts)
    }

    # Schedule periodic cleanup
    Process.send_after(self(), :cleanup_old_metrics, :timer.minutes(5))

    # Attach telemetry handlers
    attach_telemetry_handlers()

    {:ok, state}
  end

  @impl true
  def handle_call(:get_metrics, _from, state) do
    summary = generate_metrics_summary(state.metrics)
    {:reply, summary, state}
  end

  @impl true
  def handle_call({:get_metrics, metric_name}, _from, state) do
    metrics = Map.get(state.metrics, metric_name, [])
    summary = summarize_metric_data(metrics)
    {:reply, summary, state}
  end

  @impl true
  def handle_call(:get_last_metrics, _from, state) do
    last_metrics =
      state.metrics
      |> Enum.map(fn {name, data} ->
        {name, List.last(data)}
      end)
      |> Enum.reject(fn {_, data} -> is_nil(data) end)
      |> Enum.into(%{})

    {:reply, last_metrics, state}
  end

  @impl true
  def handle_call(:get_pool_metrics, _from, state) do
    pool_metrics = %{
      worker_executions: get_metric_count(state.metrics, :worker_pool_execute),
      parallel_executions: get_metric_count(state.metrics, :parallel_execute),
      map_reduce_operations: get_metric_count(state.metrics, :map_reduce),
      avg_worker_latency: get_avg_latency(state.metrics, :worker_pool_execute),
      avg_parallel_latency: get_avg_latency(state.metrics, :parallel_execute)
    }

    {:reply, pool_metrics, state}
  end

  @impl true
  def handle_cast({:record_metric, metric_name, data}, state) do
    updated_metrics =
      Map.update(state.metrics, metric_name, [data], fn existing ->
        # Keep last 1000 entries
        [data | existing] |> Enum.take(1000)
      end)

    {:noreply, %{state | metrics: updated_metrics}}
  end

  @impl true
  def handle_cast({:record_alert, alert}, state) do
    updated_alerts = [alert | state.alerts] |> Enum.take(100)
    {:noreply, %{state | alerts: updated_alerts}}
  end

  @impl true
  def handle_info(:cleanup_old_metrics, state) do
    cutoff_time = DateTime.add(DateTime.utc_now(), -@metrics_retention_minutes, :minute)

    cleaned_metrics =
      state.metrics
      |> Enum.map(fn {name, data} ->
        filtered_data =
          Enum.filter(data, fn entry ->
            DateTime.compare(entry.timestamp, cutoff_time) == :gt
          end)

        {name, filtered_data}
      end)
      |> Enum.into(%{})

    # Schedule next cleanup
    Process.send_after(self(), :cleanup_old_metrics, :timer.minutes(5))

    {:noreply, %{state | metrics: cleaned_metrics}}
  end

  # Private functions

  defp init_thresholds(opts) do
    %{
      single_calculation_ms: Keyword.get(opts, :single_threshold, @latency_threshold_ms),
      batch_calculation_ms: Keyword.get(opts, :batch_threshold, @batch_latency_threshold_ms),
      memory_mb: Keyword.get(opts, :memory_threshold, @memory_threshold_mb)
    }
  end

  defp attach_telemetry_handlers do
    events = [
      @telemetry_prefix ++ [:single_risk_calculation, :start],
      @telemetry_prefix ++ [:single_risk_calculation, :stop],
      @telemetry_prefix ++ [:batch_risk_calculation, :start],
      @telemetry_prefix ++ [:batch_risk_calculation, :stop],
      @telemetry_prefix ++ [:worker_pool_execute, :start],
      @telemetry_prefix ++ [:worker_pool_execute, :stop]
    ]

    :telemetry.attach_many(
      "sparkline-risk-performance",
      events,
      &__MODULE__.handle_telemetry_event/4,
      nil
    )
  end

  # Public to avoid telemetry performance warnings when using function capture
  @doc false
  def handle_telemetry_event(_event_name, measurements, metadata, _config) do
    # Log telemetry events for debugging
    if Map.get(metadata, :debug) do
      Logger.debug("Telemetry event: #{inspect(measurements)}, metadata: #{inspect(metadata)}")
    end
  end

  defp check_thresholds(:single_risk_calculation, duration_ms, memory_mb, _metadata) do
    if duration_ms > @latency_threshold_ms do
      alert = %{
        type: :latency,
        metric: :single_risk_calculation,
        value: duration_ms,
        threshold: @latency_threshold_ms,
        timestamp: DateTime.utc_now()
      }

      Logger.warning(
        "Performance alert: Single calculation took #{duration_ms}ms (threshold: #{@latency_threshold_ms}ms)"
      )

      GenServer.cast(__MODULE__, {:record_alert, alert})
    end

    if memory_mb > @memory_threshold_mb do
      alert = %{
        type: :memory,
        metric: :single_risk_calculation,
        value: memory_mb,
        threshold: @memory_threshold_mb,
        timestamp: DateTime.utc_now()
      }

      Logger.warning(
        "Memory alert: Single calculation used #{memory_mb}MB (threshold: #{@memory_threshold_mb}MB)"
      )

      GenServer.cast(__MODULE__, {:record_alert, alert})
    end
  end

  defp check_thresholds(:batch_risk_calculation, duration_ms, _memory_mb, %{count: count}) do
    if duration_ms > @batch_latency_threshold_ms do
      alert = %{
        type: :latency,
        metric: :batch_risk_calculation,
        value: duration_ms,
        threshold: @batch_latency_threshold_ms,
        count: count,
        timestamp: DateTime.utc_now()
      }

      Logger.warning(
        "Performance alert: Batch calculation (#{count} items) took #{duration_ms}ms"
      )

      GenServer.cast(__MODULE__, {:record_alert, alert})
    end
  end

  defp check_thresholds(_, _, _, _), do: :ok

  defp generate_metrics_summary(metrics) do
    Enum.map(metrics, fn {name, data} ->
      {name, summarize_metric_data(data)}
    end)
    |> Enum.into(%{})
  end

  defp summarize_metric_data([]), do: %{count: 0}

  defp summarize_metric_data(data) do
    durations = Enum.map(data, & &1.duration_ms)
    memory_usage = Enum.map(data, & &1.memory_mb)

    %{
      count: length(data),
      avg_duration_ms: Enum.sum(durations) / length(durations),
      min_duration_ms: Enum.min(durations),
      max_duration_ms: Enum.max(durations),
      p50_duration_ms: percentile(durations, 50),
      p95_duration_ms: percentile(durations, 95),
      p99_duration_ms: percentile(durations, 99),
      avg_memory_mb: Enum.sum(memory_usage) / length(memory_usage),
      max_memory_mb: Enum.max(memory_usage)
    }
  end

  defp percentile([], _), do: 0

  defp percentile(values, p) do
    sorted = Enum.sort(values)
    index = round(length(sorted) * p / 100) - 1
    Enum.at(sorted, max(0, index))
  end

  defp get_metric_count(metrics, metric_name) do
    metrics
    |> Map.get(metric_name, [])
    |> length()
  end

  defp get_avg_latency(metrics, metric_name) do
    data = Map.get(metrics, metric_name, [])

    case data do
      [] ->
        0

      data ->
        total = Enum.sum(Enum.map(data, & &1.duration_ms))
        total / length(data)
    end
  end

  defp benchmark_sequential(domains) do
    {time_us, results} =
      :timer.tc(fn ->
        Enum.map(domains, fn domain ->
          Sparkline.Perimeter.Risk.UnifiedScorer.calculate_risk(domain, parallel: false)
        end)
      end)

    %{
      strategy: :sequential,
      time_ms: time_us / 1_000,
      success_count: Enum.count(results, fn r -> match?({:ok, _}, r) end),
      domains_per_second: length(domains) / (time_us / 1_000_000)
    }
  end

  defp benchmark_parallel(domains) do
    {time_us, results} =
      :timer.tc(fn ->
        Sparkline.Perimeter.Risk.UnifiedScorer.batch_calculate_risk(domains, parallel: true)
      end)

    %{
      strategy: :parallel,
      time_ms: time_us / 1_000,
      success_count:
        case results do
          {:ok, %{successes: s}} -> length(s)
          _ -> 0
        end,
      domains_per_second: length(domains) / (time_us / 1_000_000)
    }
  end

  defp benchmark_worker_pool(domains) do
    {time_us, results} =
      :timer.tc(fn ->
        tasks =
          Enum.map(domains, fn domain ->
            fn -> Sparkline.Perimeter.Risk.UnifiedScorer.calculate_risk(domain) end
          end)

        Sparkline.Perimeter.Risk.WorkerPool.parallel_execute(tasks)
      end)

    %{
      strategy: :worker_pool,
      time_ms: time_us / 1_000,
      success_count: Enum.count(results, fn r -> match?({:ok, _}, r) end),
      domains_per_second: length(domains) / (time_us / 1_000_000)
    }
  end

  defp benchmark_cached(domains) do
    # Warm up cache
    Enum.each(domains, fn domain ->
      Sparkline.Perimeter.Risk.UnifiedScorer.calculate_risk(domain, use_cache: true)
    end)

    # Benchmark cached access
    {time_us, results} =
      :timer.tc(fn ->
        Enum.map(domains, fn domain ->
          Sparkline.Perimeter.Risk.UnifiedScorer.calculate_risk(domain, use_cache: true)
        end)
      end)

    %{
      strategy: :cached,
      time_ms: time_us / 1_000,
      success_count: Enum.count(results, fn r -> match?({:ok, _}, r) end),
      domains_per_second: length(domains) / (time_us / 1_000_000)
    }
  end

  defp generate_benchmark_report(results, domain_count) do
    IO.puts("""

    ================================================================================
    Performance Benchmark Report - #{domain_count} Domains
    ================================================================================

    #{format_strategy_results(results)}

    Performance Comparison:
    --------------------------------------------------------------------------------
    Best Strategy: #{find_best_strategy(results)}
    Speedup vs Sequential: #{calculate_speedup(results)}

    Recommendations:
    - Use cached strategy when possible for best performance
    - Use worker pool for large batches with CPU-bound operations
    - Use parallel strategy for I/O-bound operations
    - Sequential only for small sets or when order matters

    ================================================================================
    """)

    results
  end

  defp format_strategy_results(results) do
    results
    |> Enum.map(fn {_, result} ->
      """
      Strategy: #{result.strategy}
        Time: #{Float.round(result.time_ms, 2)} ms
        Success Rate: #{result.success_count / max(result.success_count, 1) * 100}%
        Throughput: #{Float.round(result.domains_per_second, 2)} domains/second
      """
    end)
    |> Enum.join("\n")
  end

  defp find_best_strategy(results) do
    results
    |> Enum.min_by(fn {_, r} -> r.time_ms end)
    |> elem(1)
    |> Map.get(:strategy)
  end

  defp calculate_speedup(results) do
    sequential_time = results.sequential.time_ms

    results
    |> Enum.map(fn {strategy, result} ->
      speedup = sequential_time / result.time_ms
      "#{strategy}: #{Float.round(speedup, 2)}x"
    end)
    |> Enum.join(", ")
  end
end
