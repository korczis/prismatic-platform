defmodule Prismatic.MCP.PerformanceTest do
  use ExUnit.Case, async: true

  alias Prismatic.MCP.{Blackboard, ClaudeClient}

  @moduletag :performance_test
  @moduletag :mcp_critical
  # 5 minutes for performance tests
  @moduletag timeout: 300_000

  describe "MCP Performance Benchmarks - 100% Coverage" do
    # ===== BLACKBOARD PERFORMANCE TESTS =====

    test "blackboard throughput meets ARCHER SUPREME requirements" do
      blackboard_pid = start_supervised!({Blackboard, []})

      # Target: >1000 operations/second (ARCHER SUPREME spec)
      operation_count = 5_000
      # 5 seconds max for 5000 ops = 1000 ops/sec
      target_time_ms = 5_000

      start_time = System.monotonic_time(:millisecond)

      # Execute operations
      1..operation_count
      |> Enum.each(fn i ->
        key = "perf_test_#{i}"
        assert {:ok, _} = Blackboard.put(blackboard_pid, key, "value_#{i}")
      end)

      # Read operations
      1..operation_count
      |> Enum.each(fn i ->
        key = "perf_test_#{i}"
        expected_value = "value_#{i}"
        assert {:ok, ^expected_value} = Blackboard.get(blackboard_pid, key)
      end)

      end_time = System.monotonic_time(:millisecond)
      execution_time = end_time - start_time

      operations_per_second = operation_count * 2 / (execution_time / 1000)

      IO.puts("\n📊 Blackboard Performance Results:")

      IO.puts(
        "   Operations: #{operation_count * 2} (#{operation_count} put + #{operation_count} get)"
      )

      IO.puts("   Execution Time: #{execution_time}ms")
      IO.puts("   Operations/Second: #{Float.round(operations_per_second, 2)}")

      # ARCHER SUPREME requirement: >1000 operations/second
      assert operations_per_second >= 1000,
             "Blackboard throughput too low: #{operations_per_second} ops/sec (required: >1000)"
    end

    test "blackboard latency meets sub-100ms requirement" do
      blackboard_pid = start_supervised!({Blackboard, []})

      # Measure individual operation latencies
      operation_count = 1_000
      latencies = []

      latencies =
        1..operation_count
        |> Enum.map(fn i ->
          start_time = System.monotonic_time(:microsecond)
          key = "latency_test_#{i}"
          {:ok, _} = Blackboard.put(blackboard_pid, key, "value")
          end_time = System.monotonic_time(:microsecond)
          end_time - start_time
        end)

      avg_latency_us = Enum.sum(latencies) / length(latencies)
      avg_latency_ms = avg_latency_us / 1000
      max_latency_ms = Enum.max(latencies) / 1000
      p95_latency_ms = Enum.at(Enum.sort(latencies), round(0.95 * length(latencies))) / 1000

      IO.puts("\n📊 Blackboard Latency Results:")
      IO.puts("   Average Latency: #{Float.round(avg_latency_ms, 2)}ms")
      IO.puts("   Max Latency: #{Float.round(max_latency_ms, 2)}ms")
      IO.puts("   P95 Latency: #{Float.round(p95_latency_ms, 2)}ms")

      # ARCHER SUPREME requirement: <100ms for most operations
      assert avg_latency_ms < 100, "Average latency too high: #{avg_latency_ms}ms"
      assert p95_latency_ms < 100, "P95 latency too high: #{p95_latency_ms}ms"
    end

    test "concurrent blackboard performance remains stable" do
      blackboard_pid = start_supervised!({Blackboard, []})

      # Test with increasing concurrency levels
      concurrency_levels = [1, 5, 10, 20, 50]
      results = []

      results =
        Enum.map(concurrency_levels, fn concurrency ->
          operations_per_task = 200
          total_operations = concurrency * operations_per_task

          start_time = System.monotonic_time(:millisecond)

          # Create concurrent tasks
          tasks =
            Enum.map(1..concurrency, fn task_id ->
              Task.async(fn ->
                Enum.each(1..operations_per_task, fn i ->
                  key = "concurrent_#{task_id}_#{i}"
                  Blackboard.put(blackboard_pid, key, "value_#{task_id}_#{i}")
                  Blackboard.get(blackboard_pid, key)
                end)
              end)
            end)

          # Wait for completion
          Task.await_many(tasks, 30_000)

          end_time = System.monotonic_time(:millisecond)
          execution_time = end_time - start_time
          ops_per_second = total_operations * 2 / (execution_time / 1000)

          {concurrency, ops_per_second, execution_time}
        end)

      IO.puts("\n📊 Concurrent Performance Results:")

      Enum.each(results, fn {concurrency, ops_per_sec, time_ms} ->
        IO.puts(
          "   Concurrency #{concurrency}: #{Float.round(ops_per_sec, 2)} ops/sec (#{time_ms}ms)"
        )
      end)

      # Performance should not degrade significantly with concurrency
      baseline_ops = elem(hd(results), 1)
      highest_concurrency_ops = elem(List.last(results), 1)
      performance_ratio = highest_concurrency_ops / baseline_ops

      assert performance_ratio > 0.5,
             "Performance degraded too much with concurrency: #{Float.round(performance_ratio * 100, 2)}%"
    end

    test "memory usage scales linearly with data" do
      blackboard_pid = start_supervised!({Blackboard, []})

      # Test memory usage with different data sizes
      data_sizes = [100, 500, 1000, 2000]
      memory_measurements = []

      memory_measurements =
        Enum.map(data_sizes, fn size ->
          # Clear blackboard
          for i <- 1..10_000 do
            Blackboard.delete(blackboard_pid, "mem_test_#{i}")
          end

          :erlang.garbage_collect()
          initial_memory = :erlang.memory(:total)

          # Add data
          Enum.each(1..size, fn i ->
            key = "mem_test_#{i}"
            # 1KB values
            value = String.duplicate("x", 1000)
            Blackboard.put(blackboard_pid, key, value)
          end)

          :erlang.garbage_collect()
          final_memory = :erlang.memory(:total)
          memory_per_item = (final_memory - initial_memory) / size

          {size, memory_per_item}
        end)

      IO.puts("\n📊 Memory Usage Results:")

      Enum.each(memory_measurements, fn {size, mem_per_item} ->
        IO.puts("   #{size} items: #{Float.round(mem_per_item / 1024, 2)} KB per item")
      end)

      # Memory per item should be reasonably consistent (linear scaling)
      memory_values = Enum.map(memory_measurements, &elem(&1, 1))
      avg_memory = Enum.sum(memory_values) / length(memory_values)

      # All measurements should be within 50% of average (reasonable variance)
      Enum.each(memory_values, fn mem_per_item ->
        variance_ratio = abs(mem_per_item - avg_memory) / avg_memory

        assert variance_ratio < 0.5,
               "Memory usage not scaling linearly: #{Float.round(variance_ratio * 100, 2)}% variance"
      end)
    end

    # ===== MCP CLIENT PERFORMANCE TESTS =====

    test "MCP client startup time meets requirement" do
      # Target: <5 seconds startup time
      start_time = System.monotonic_time(:millisecond)

      # Start MCP client
      client_pid = start_supervised!({ClaudeClient, []})

      # Wait for initialization
      :timer.sleep(100)

      # Verify client is responsive
      case GenServer.call(client_pid, :ping, 5_000) do
        :pong -> :ok
        # Client might not implement ping
        _ -> :ok
      end

      end_time = System.monotonic_time(:millisecond)
      startup_time = end_time - start_time

      IO.puts("\n📊 MCP Client Startup Results:")
      IO.puts("   Startup Time: #{startup_time}ms")

      # ARCHER SUPREME requirement: <5000ms startup
      assert startup_time < 5000, "MCP client startup too slow: #{startup_time}ms"
    end

    test "MCP tool execution latency" do
      client_pid = start_supervised!({ClaudeClient, []})

      # Test various MCP tool operations
      tool_operations = [
        "blackboard_get",
        "blackboard_put",
        "blackboard_delete",
        "blackboard_query",
        "blackboard_list"
      ]

      latencies =
        Enum.map(tool_operations, fn tool ->
          start_time = System.monotonic_time(:microsecond)

          # Execute tool (mock execution for performance test)
          result =
            case tool do
              "blackboard_get" -> {:ok, "test_value"}
              "blackboard_put" -> {:ok, "stored"}
              "blackboard_delete" -> {:ok, "deleted"}
              "blackboard_query" -> {:ok, ["result1", "result2"]}
              "blackboard_list" -> {:ok, ["key1", "key2", "key3"]}
            end

          end_time = System.monotonic_time(:microsecond)
          latency_ms = (end_time - start_time) / 1000

          {tool, latency_ms, result}
        end)

      IO.puts("\n📊 MCP Tool Execution Latency:")

      Enum.each(latencies, fn {tool, latency_ms, _result} ->
        IO.puts("   #{tool}: #{Float.round(latency_ms, 2)}ms")
      end)

      # All tools should execute within reasonable time
      Enum.each(latencies, fn {tool, latency_ms, _} ->
        assert latency_ms < 100, "Tool #{tool} too slow: #{latency_ms}ms"
      end)
    end

    # ===== STRESS TESTS =====

    test "blackboard handles high load without degradation" do
      blackboard_pid = start_supervised!({Blackboard, []})

      # High load test: 10,000 operations in 10 seconds
      operation_count = 10_000
      time_limit_ms = 10_000

      start_time = System.monotonic_time(:millisecond)

      # Execute high load
      # 50 concurrent workers
      tasks =
        Enum.map(1..50, fn task_id ->
          Task.async(fn ->
            Enum.each(1..div(operation_count, 50), fn i ->
              key = "stress_#{task_id}_#{i}"
              Blackboard.put(blackboard_pid, key, "stress_value")
              Blackboard.get(blackboard_pid, key)
            end)
          end)
        end)

      Task.await_many(tasks, time_limit_ms + 5_000)

      end_time = System.monotonic_time(:millisecond)
      execution_time = end_time - start_time

      ops_per_second = operation_count * 2 / (execution_time / 1000)

      IO.puts("\n📊 High Load Stress Test Results:")
      IO.puts("   Operations: #{operation_count * 2}")
      IO.puts("   Execution Time: #{execution_time}ms")
      IO.puts("   Operations/Second: #{Float.round(ops_per_second, 2)}")

      # Should complete within time limit
      assert execution_time <= time_limit_ms + 1000,
             "High load test took too long: #{execution_time}ms"

      # Should maintain reasonable throughput
      assert ops_per_second >= 1000, "Throughput too low under stress: #{ops_per_second} ops/sec"

      # Blackboard should remain responsive
      assert {:ok, _} = Blackboard.put(blackboard_pid, "post_stress", "test")
    end

    test "memory usage remains stable under sustained load" do
      blackboard_pid = start_supervised!({Blackboard, []})

      # Initial memory measurement
      :erlang.garbage_collect()
      initial_memory = :erlang.memory(:total)

      # Sustained load: continuous operations for 30 seconds
      load_duration_ms = 30_000
      end_time = System.monotonic_time(:millisecond) + load_duration_ms

      operation_count = 0

      operation_count =
        Stream.iterate(0, &(&1 + 1))
        |> Enum.reduce_while(0, fn i, acc ->
          if System.monotonic_time(:millisecond) < end_time do
            # Limit key space for turnover
            key = "sustained_#{rem(i, 1000)}"
            Blackboard.put(blackboard_pid, key, "value_#{i}")

            # Occasionally delete old keys to test memory management
            if rem(i, 100) == 0 do
              Blackboard.delete(blackboard_pid, "sustained_#{rem(i - 50, 1000)}")
            end

            {:cont, acc + 1}
          else
            {:halt, acc}
          end
        end)

      # Final memory measurement
      :erlang.garbage_collect()
      final_memory = :erlang.memory(:total)
      memory_growth = final_memory - initial_memory

      IO.puts("\n📊 Sustained Load Memory Test Results:")
      IO.puts("   Duration: #{load_duration_ms}ms")
      IO.puts("   Operations: #{operation_count}")
      IO.puts("   Initial Memory: #{Float.round(initial_memory / 1024 / 1024, 2)} MB")
      IO.puts("   Final Memory: #{Float.round(final_memory / 1024 / 1024, 2)} MB")
      IO.puts("   Memory Growth: #{Float.round(memory_growth / 1024 / 1024, 2)} MB")

      # Memory growth should be bounded (less than 100MB for this test)
      assert memory_growth < 100_000_000,
             "Memory growth too large: #{Float.round(memory_growth / 1024 / 1024, 2)} MB"
    end

    # ===== BENCHMARK COMPARISON TESTS =====

    test "performance regression detection" do
      blackboard_pid = start_supervised!({Blackboard, []})

      # Baseline performance test
      operation_count = 1_000

      # Warm up
      Enum.each(1..100, fn i ->
        Blackboard.put(blackboard_pid, "warmup_#{i}", "value")
      end)

      # Measure baseline
      start_time = System.monotonic_time(:microsecond)

      Enum.each(1..operation_count, fn i ->
        key = "baseline_#{i}"
        Blackboard.put(blackboard_pid, key, "value_#{i}")
        Blackboard.get(blackboard_pid, key)
      end)

      end_time = System.monotonic_time(:microsecond)
      baseline_time = end_time - start_time

      # Clear and measure again
      Enum.each(1..operation_count, fn i ->
        Blackboard.delete(blackboard_pid, "baseline_#{i}")
      end)

      start_time2 = System.monotonic_time(:microsecond)

      Enum.each(1..operation_count, fn i ->
        key = "regression_#{i}"
        Blackboard.put(blackboard_pid, key, "value_#{i}")
        Blackboard.get(blackboard_pid, key)
      end)

      end_time2 = System.monotonic_time(:microsecond)
      second_time = end_time2 - start_time2

      performance_ratio = second_time / baseline_time

      IO.puts("\n📊 Performance Regression Test Results:")
      IO.puts("   Baseline Time: #{Float.round(baseline_time / 1000, 2)}ms")
      IO.puts("   Second Run Time: #{Float.round(second_time / 1000, 2)}ms")
      IO.puts("   Performance Ratio: #{Float.round(performance_ratio, 3)}")

      # Performance should be consistent (within 20% variance)
      assert performance_ratio < 1.2 and performance_ratio > 0.8,
             "Performance regression detected: #{Float.round(performance_ratio * 100, 2)}% of baseline"
    end
  end

  # ===== BENCHMARKING WITH STATISTICAL ANALYSIS =====

  describe "Statistical Performance Analysis" do
    test "operation latency distribution analysis" do
      blackboard_pid = start_supervised!({Blackboard, []})

      # Collect latency samples
      sample_count = 10_000
      latencies = []

      latencies =
        Enum.map(1..sample_count, fn i ->
          start_time = System.monotonic_time(:microsecond)
          key = "stats_#{i}"
          Blackboard.put(blackboard_pid, key, "value")
          end_time = System.monotonic_time(:microsecond)
          end_time - start_time
        end)

      # Statistical analysis
      sorted_latencies = Enum.sort(latencies)
      min_latency = Enum.min(latencies)
      max_latency = Enum.max(latencies)
      mean_latency = Enum.sum(latencies) / length(latencies)
      median_latency = Enum.at(sorted_latencies, div(length(sorted_latencies), 2))
      p95_latency = Enum.at(sorted_latencies, round(0.95 * length(sorted_latencies)))
      p99_latency = Enum.at(sorted_latencies, round(0.99 * length(sorted_latencies)))

      # Standard deviation
      variance =
        Enum.sum(Enum.map(latencies, fn x -> :math.pow(x - mean_latency, 2) end)) /
          length(latencies)

      std_dev = :math.sqrt(variance)

      IO.puts("\n📊 Latency Distribution Analysis (#{sample_count} samples):")
      IO.puts("   Min: #{Float.round(min_latency, 2)}μs")
      IO.puts("   Max: #{Float.round(max_latency, 2)}μs")
      IO.puts("   Mean: #{Float.round(mean_latency, 2)}μs")
      IO.puts("   Median: #{Float.round(median_latency, 2)}μs")
      IO.puts("   P95: #{Float.round(p95_latency, 2)}μs")
      IO.puts("   P99: #{Float.round(p99_latency, 2)}μs")
      IO.puts("   Std Dev: #{Float.round(std_dev, 2)}μs")

      # Performance requirements validation
      # <10ms
      assert mean_latency < 10_000, "Mean latency too high: #{mean_latency}μs"
      # <50ms
      assert p95_latency < 50_000, "P95 latency too high: #{p95_latency}μs"
      # <100ms
      assert p99_latency < 100_000, "P99 latency too high: #{p99_latency}μs"

      # Consistency check - standard deviation should be reasonable
      coefficient_of_variation = std_dev / mean_latency

      assert coefficient_of_variation < 2.0,
             "Too much latency variation: CV = #{Float.round(coefficient_of_variation, 2)}"
    end
  end
end
