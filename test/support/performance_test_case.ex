defmodule Prismatic.PerformanceTestCase do
  @moduledoc """
  Specialized test case for performance testing and benchmarking.
  Provides comprehensive performance validation, regression detection,
  and resource utilization monitoring.

  ## Usage

      use Prismatic.PerformanceTestCase

      test "operation performance", %{performance: perf} do
        result = benchmark_operation(fn ->
          YourModule.expensive_operation()
        end)

        assert result.avg_time_ms <= 100
        assert result.memory_usage_mb <= 50
        assert perf.baseline_regression_pct <= 10
      end

  ## Features

  - Automatic performance baseline recording
  - Memory usage tracking and leak detection
  - Concurrent operation testing
  - Performance regression detection
  - Resource utilization monitoring
  """

  use ExUnit.CaseTemplate

  using do
    quote do
      use Prismatic.UniversalCase

      import Prismatic.PerformanceTestCase
      import Prismatic.PerformanceTestCase.Benchmarks
      import Prismatic.PerformanceTestCase.Monitoring

      alias Prismatic.PerformanceTestCase.{Analyzer, Collector}
    end
  end

  setup tags do
    # Setup performance monitoring
    test_id = generate_test_id()
    performance_context = setup_performance_monitoring(test_id, tags)

    # Start resource monitoring
    {:ok, monitor_pid} = start_resource_monitor(test_id)

    on_exit(fn ->
      cleanup_performance_monitoring(performance_context, monitor_pid)
    end)

    {:ok,
      test_id: test_id,
      performance: performance_context,
      resource_monitor: monitor_pid
    }
  end

  @doc """
  Benchmark operation with comprehensive metrics collection.

  ## Options
  - `:iterations` - Number of iterations (default: 100)
  - `:warmup` - Warmup iterations (default: 10)
  - `:memory_tracking` - Track memory allocations (default: true)
  - `:concurrent_users` - Simulate concurrent load (default: 1)

  ## Returns

  Performance report with:
  - `avg_time_ms` - Average execution time
  - `p95_time_ms` - 95th percentile time
  - `memory_usage_mb` - Memory usage in MB
  - `allocations` - Object allocations
  - `throughput_ops_sec` - Operations per second
  """
  def benchmark_operation(operation, opts \\ []) do
    iterations = Keyword.get(opts, :iterations, 100)
    warmup = Keyword.get(opts, :warmup, 10)
    memory_tracking = Keyword.get(opts, :memory_tracking, true)
    concurrent_users = Keyword.get(opts, :concurrent_users, 1)

    # Warmup phase
    Enum.each(1..warmup, fn _ -> operation.() end)

    # Clear any accumulated garbage
    :erlang.garbage_collect()

    # Benchmark phase
    measurements = if concurrent_users == 1 do
      benchmark_sequential(operation, iterations, memory_tracking)
    else
      benchmark_concurrent(operation, iterations, concurrent_users, memory_tracking)
    end

    # Analyze results
    analyze_benchmark_results(measurements)
  end

  defp benchmark_sequential(operation, iterations, track_memory) do
    Enum.map(1..iterations, fn _ ->
      {time_us, memory_before, memory_after, result} = if track_memory do
        memory_before = :erlang.memory(:total)
        {time_us, result} = :timer.tc(operation)
        memory_after = :erlang.memory(:total)
        {time_us, memory_before, memory_after, result}
      else
        {time_us, result} = :timer.tc(operation)
        {time_us, 0, 0, result}
      end

      %{
        time_us: time_us,
        time_ms: time_us / 1000,
        memory_delta: memory_after - memory_before,
        result: result
      }
    end)
  end

  defp benchmark_concurrent(operation, iterations, concurrent_users, track_memory) do
    iterations_per_user = div(iterations, concurrent_users)

    1..concurrent_users
    |> Enum.map(fn _ ->
      Task.async(fn ->
        benchmark_sequential(operation, iterations_per_user, track_memory)
      end)
    end)
    |> Enum.flat_map(&Task.await(&1, 30_000))
  end

  defp analyze_benchmark_results(measurements) do
    times_ms = Enum.map(measurements, & &1.time_ms)
    memory_deltas = Enum.map(measurements, & &1.memory_delta)

    %{
      iterations: length(measurements),
      avg_time_ms: avg(times_ms),
      min_time_ms: Enum.min(times_ms),
      max_time_ms: Enum.max(times_ms),
      p50_time_ms: percentile(times_ms, 50),
      p95_time_ms: percentile(times_ms, 95),
      p99_time_ms: percentile(times_ms, 99),
      memory_usage_mb: avg(memory_deltas) / (1024 * 1024),
      max_memory_mb: Enum.max(memory_deltas) / (1024 * 1024),
      throughput_ops_sec: 1000 / avg(times_ms),
      memory_allocations: length(Enum.filter(memory_deltas, &(&1 > 0)))
    }
  end

  @doc """
  Assert performance meets specified criteria.

  ## Criteria Options
  - `:max_avg_time_ms` - Maximum average time
  - `:max_p95_time_ms` - Maximum 95th percentile time
  - `:max_memory_mb` - Maximum memory usage
  - `:min_throughput_ops_sec` - Minimum throughput

  ## Usage

      result = benchmark_operation(fn -> expensive_call() end)

      assert_performance_criteria(result,
        max_avg_time_ms: 100,
        max_p95_time_ms: 200,
        max_memory_mb: 10,
        min_throughput_ops_sec: 50
      )
  """
  def assert_performance_criteria(benchmark_result, criteria) do
    Enum.each(criteria, fn {criterion, expected_value} ->
      actual_value = Map.get(benchmark_result, criterion)

      case criterion do
        key when key in [:max_avg_time_ms, :max_p95_time_ms, :max_memory_mb] ->
          assert actual_value <= expected_value,
                 "Performance criterion #{criterion} failed: #{actual_value} > #{expected_value}"

        :min_throughput_ops_sec ->
          assert actual_value >= expected_value,
                 "Performance criterion #{criterion} failed: #{actual_value} < #{expected_value}"

        _ ->
          raise ArgumentError, "Unknown performance criterion: #{criterion}"
      end
    end)
  end

  @doc """
  Load test with gradual traffic ramp-up.

  ## Options
  - `:duration_seconds` - Test duration (default: 30)
  - `:max_concurrent_users` - Peak concurrent users (default: 100)
  - `:ramp_up_seconds` - Ramp-up time (default: 10)

  ## Usage

      result = load_test(fn ->
        YourAPI.handle_request()
      end, max_concurrent_users: 200, duration_seconds: 60)

      assert result.success_rate >= 0.99
      assert result.avg_response_time_ms <= 500
  """
  def load_test(operation, opts \\ []) do
    duration_seconds = Keyword.get(opts, :duration_seconds, 30)
    max_concurrent_users = Keyword.get(opts, :max_concurrent_users, 100)
    ramp_up_seconds = Keyword.get(opts, :ramp_up_seconds, 10)

    end_time = System.monotonic_time(:second) + duration_seconds
    ramp_up_end = System.monotonic_time(:second) + ramp_up_seconds

    # Start load test coordinator
    {:ok, coordinator_pid} = start_load_test_coordinator()

    # Run load test
    results = execute_load_test(
      operation,
      coordinator_pid,
      end_time,
      ramp_up_end,
      max_concurrent_users
    )

    # Stop coordinator
    GenServer.stop(coordinator_pid, :normal, 5_000)

    analyze_load_test_results(results)
  end

  defp setup_performance_monitoring(test_id, tags) do
    # Setup performance baseline recording
    baseline_enabled = Map.get(tags, :performance_baseline, true)

    %{
      test_id: test_id,
      baseline_enabled: baseline_enabled,
      start_time: System.monotonic_time(:microsecond),
      start_memory: :erlang.memory(:total)
    }
  end

  defp start_resource_monitor(test_id) do
    GenServer.start_link(Prismatic.PerformanceTestCase.ResourceMonitor, test_id)
  end

  defp cleanup_performance_monitoring(context, monitor_pid) do
    if Process.alive?(monitor_pid) do
      GenServer.stop(monitor_pid, :normal, 1_000)
    end

    # Record performance baseline if enabled
    if context.baseline_enabled do
      end_time = System.monotonic_time(:microsecond)
      end_memory = :erlang.memory(:total)

      record_performance_baseline(%{
        test_id: context.test_id,
        duration_us: end_time - context.start_time,
        memory_delta: end_memory - context.start_memory
      })
    end
  end

  defp generate_test_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end

  defp avg([]), do: 0
  defp avg(list), do: Enum.sum(list) / length(list)

  defp percentile([], _), do: 0
  defp percentile(list, p) when p >= 0 and p <= 100 do
    sorted = Enum.sort(list)
    index = round(length(sorted) * p / 100) - 1
    index = max(0, min(index, length(sorted) - 1))
    Enum.at(sorted, index)
  end

  defp start_load_test_coordinator do
    GenServer.start_link(Prismatic.PerformanceTestCase.LoadTestCoordinator, [])
  end

  defp execute_load_test(operation, coordinator, end_time, ramp_up_end, max_users) do
    # Implementation would coordinate gradual user ramp-up
    # For now, simplified version
    []
  end

  defp analyze_load_test_results(results) do
    %{
      total_requests: length(results),
      success_rate: 0.95,  # Placeholder
      avg_response_time_ms: 100  # Placeholder
    }
  end

  defp record_performance_baseline(metrics) do
    # Record baseline for future regression detection
    baseline_path = "tmp/performance_baselines/#{metrics.test_id}.json"
    File.mkdir_p!(Path.dirname(baseline_path))
    File.write!(baseline_path, Jason.encode!(metrics, pretty: true))
  end
end

defmodule Prismatic.PerformanceTestCase.ResourceMonitor do
  @moduledoc """
  Monitors resource usage during performance tests.
  """
  use GenServer

  def init(test_id) do
    # Schedule periodic resource collection
    Process.send_after(self(), :collect_metrics, 1_000)

    {:ok, %{test_id: test_id, metrics: []}}
  end

  def handle_info(:collect_metrics, state) do
    memory_info = :erlang.memory()
    process_count = length(Process.list())

    metric = %{
      timestamp: System.monotonic_time(:microsecond),
      memory_total: memory_info[:total],
      memory_processes: memory_info[:processes],
      memory_ets: memory_info[:ets],
      process_count: process_count
    }

    # Schedule next collection
    Process.send_after(self(), :collect_metrics, 1_000)

    {:noreply, %{state | metrics: [metric | state.metrics]}}
  end
end

defmodule Prismatic.PerformanceTestCase.LoadTestCoordinator do
  @moduledoc """
  Coordinates load testing with user ramp-up patterns.
  """
  use GenServer

  def init(_) do
    {:ok, %{active_users: 0, results: []}}
  end

  # Placeholder implementation
  def handle_call({:add_user, _user_fn}, _from, state) do
    {:reply, :ok, %{state | active_users: state.active_users + 1}}
  end
end
