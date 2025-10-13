defmodule Prismatic.MCP.PerformanceTest do
  use ExUnit.Case, async: false

  @moduletag :performance
  @moduletag timeout: 120_000

  alias Prismatic.MCP.{Discovery, Cache}

  setup_all do
    # Ensure services are running
    {:ok, _} = Application.ensure_all_started(:fuse)
    :ok
  end

  setup do
    # Register a test instance for performance testing
    {:ok, instance_id} =
      Discovery.register_instance(%{
        id: "perf-test-instance",
        url: "http://localhost:5000/mcp"
      })

    # Mark instance as online
    send(Discovery, {:health_check_result, instance_id, :ok})
    Process.sleep(100)

    on_exit(fn ->
      # Cleanup
      Cache.clear_all()
    end)

    {:ok, instance_id: instance_id}
  end

  describe "throughput performance" do
    # Skip by default, run with: mix test --only performance
    @tag :skip
    test "achieves 100+ requests per second (cached)" do
      # Warm up cache
      Cache.put_tool_result("perf-test-instance", "echo", %{msg: "test"}, %{result: "ok"})

      # Measure throughput over 5 seconds
      duration_ms = 5000
      start_time = System.monotonic_time(:millisecond)
      end_time = start_time + duration_ms

      request_count =
        perform_requests_until(end_time, fn ->
          # Use cached requests for maximum throughput
          Cache.get_tool_result("perf-test-instance", "echo", %{msg: "test"})
        end)

      elapsed_seconds = duration_ms / 1000
      rps = request_count / elapsed_seconds

      IO.puts("\nPerformance Results:")
      IO.puts("  Total Requests: #{request_count}")
      IO.puts("  Duration: #{elapsed_seconds}s")
      IO.puts("  Throughput: #{Float.round(rps, 2)} req/s")

      # Assert minimum throughput
      assert rps >= 100, "Expected >= 100 req/s, got #{Float.round(rps, 2)} req/s"
    end

    @tag :skip
    test "cache hit performance is <1ms" do
      # Warm up cache
      Cache.put_tool_result("perf-test-instance", "echo", %{msg: "test"}, %{result: "ok"})

      # Measure cache hit latency (1000 requests)
      durations =
        for _ <- 1..1000 do
          start = System.monotonic_time(:microsecond)
          Cache.get_tool_result("perf-test-instance", "echo", %{msg: "test"})
          finish = System.monotonic_time(:microsecond)
          finish - start
        end

      avg_microseconds = Enum.sum(durations) / length(durations)
      avg_milliseconds = avg_microseconds / 1000

      p50 = percentile(durations, 0.50) / 1000
      p95 = percentile(durations, 0.95) / 1000
      p99 = percentile(durations, 0.99) / 1000

      IO.puts("\nCache Hit Latency:")
      IO.puts("  Average: #{Float.round(avg_milliseconds, 3)}ms")
      IO.puts("  P50: #{Float.round(p50, 3)}ms")
      IO.puts("  P95: #{Float.round(p95, 3)}ms")
      IO.puts("  P99: #{Float.round(p99, 3)}ms")

      # Cache hits should be very fast
      assert avg_milliseconds < 1.0,
             "Expected <1ms avg, got #{Float.round(avg_milliseconds, 3)}ms"
    end

    @tag :skip
    test "telemetry overhead is minimal" do
      # Measure operations with telemetry
      with_telemetry =
        measure_operation_time(1000, fn ->
          :telemetry.execute(
            [:mcp, :client, :execute_tool, :stop],
            %{duration: 1_000_000},
            %{result: :success}
          )
        end)

      # Measure operations without telemetry (baseline)
      without_telemetry =
        measure_operation_time(1000, fn ->
          # Just a simple counter update
          :persistent_term.put({:test_counter}, :persistent_term.get({:test_counter}, 0) + 1)
        end)

      overhead_percent = (with_telemetry - without_telemetry) / without_telemetry * 100

      IO.puts("\nTelemetry Overhead:")
      IO.puts("  With telemetry: #{Float.round(with_telemetry, 3)}ms")
      IO.puts("  Baseline: #{Float.round(without_telemetry, 3)}ms")
      IO.puts("  Overhead: #{Float.round(overhead_percent, 1)}%")

      # Telemetry should add minimal overhead
      assert overhead_percent < 50,
             "Telemetry overhead too high: #{Float.round(overhead_percent, 1)}%"
    end

    @tag :skip
    test "discovery next_instance scales linearly" do
      # Register multiple instances
      for i <- 1..10 do
        {:ok, _} =
          Discovery.register_instance(%{
            id: "perf-instance-#{i}",
            url: "http://localhost:#{5000 + i}/mcp"
          })
      end

      Process.sleep(100)

      # Measure round-robin performance
      duration =
        measure_operation_time(10_000, fn ->
          Discovery.next_instance()
        end)

      avg_microseconds = duration * 1000 / 10_000

      IO.puts("\nDiscovery Performance:")
      IO.puts("  10,000 next_instance() calls: #{Float.round(duration, 3)}ms")
      IO.puts("  Average per call: #{Float.round(avg_microseconds, 3)}µs")

      # Should be very fast (< 10µs per call)
      assert avg_microseconds < 10,
             "next_instance too slow: #{Float.round(avg_microseconds, 3)}µs"
    end
  end

  describe "concurrency performance" do
    @tag :skip
    test "handles concurrent cache operations" do
      # Warm up cache
      Cache.put_tool_result("perf-test-instance", "echo", %{msg: "test"}, %{result: "ok"})

      # Spawn 100 concurrent processes
      tasks =
        for i <- 1..100 do
          Task.async(fn ->
            # Each task performs 100 cache reads
            for _ <- 1..100 do
              Cache.get_tool_result("perf-test-instance", "echo", %{msg: "test"})
            end

            i
          end)
        end

      start = System.monotonic_time(:millisecond)
      results = Task.await_many(tasks, 30_000)
      finish = System.monotonic_time(:millisecond)

      total_operations = 100 * 100
      duration_seconds = (finish - start) / 1000
      ops_per_second = total_operations / duration_seconds

      IO.puts("\nConcurrent Operations:")
      IO.puts("  Total operations: #{total_operations}")
      IO.puts("  Duration: #{Float.round(duration_seconds, 2)}s")
      IO.puts("  Throughput: #{Float.round(ops_per_second, 2)} ops/s")

      # Should handle all requests
      assert length(results) == 100
      assert ops_per_second > 1000, "Expected >1000 ops/s, got #{Float.round(ops_per_second, 2)}"
    end
  end

  # Helper Functions

  defp perform_requests_until(end_time, operation) do
    perform_requests_until(end_time, operation, 0)
  end

  defp perform_requests_until(end_time, operation, count) do
    if System.monotonic_time(:millisecond) < end_time do
      operation.()
      perform_requests_until(end_time, operation, count + 1)
    else
      count
    end
  end

  defp measure_operation_time(iterations, operation) do
    start = System.monotonic_time(:microsecond)

    for _ <- 1..iterations do
      operation.()
    end

    finish = System.monotonic_time(:microsecond)
    # Convert to milliseconds
    (finish - start) / 1000
  end

  defp percentile(list, p) do
    sorted = Enum.sort(list)
    index = round(length(sorted) * p) - 1
    index = max(0, index)
    Enum.at(sorted, index)
  end
end
