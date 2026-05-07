defmodule Sparkline.Vision.PerformanceTest do
  @moduledoc """
  Performance and stress test suite for Vision analysis system.
  Tests system behavior under load, concurrency, and resource constraints.

  Note: These tests are tagged with `:performance` and typically excluded
  from regular test runs due to their resource-intensive nature.

  Run with: `mix test --only performance`
  """

  # Performance tests should not run async
  use Sparkline.DataCase, async: true

  alias Sparkline.Vision.Analyzer

  # Performance test configuration
  @concurrent_requests 100
  # 30 seconds
  @stress_test_duration 30_000
  # 30 seconds per analysis
  @max_analysis_time 30_000
  # 5% error rate acceptable under stress
  @acceptable_error_rate 0.05

  describe "concurrent load handling" do
    @tag :performance
    test "handles 100 concurrent analyses" do
      start_time = System.monotonic_time(:millisecond)

      # Launch concurrent analyses
      tasks =
        for i <- 1..@concurrent_requests do
          Task.async(fn ->
            opts = [
              # Slight variation
              base_epistemic_confidence: 0.50 + i / 1000,
              test_mode: true,
              request_id: "perf-concurrent-#{i}"
            ]

            start = System.monotonic_time(:millisecond)
            result = Analyzer.analyze("https://example.com/perf#{i}.jpg", opts)
            duration = System.monotonic_time(:millisecond) - start

            {result, duration}
          end)
        end

      # Collect results with extended timeout
      results = Task.await_many(tasks, @max_analysis_time * 2)
      total_duration = System.monotonic_time(:millisecond) - start_time

      # Analyze performance
      successful = Enum.count(results, fn {{status, _}, _} -> status == :ok end)
      durations = Enum.map(results, fn {_, duration} -> duration end)
      avg_duration = Enum.sum(durations) / length(durations)
      max_duration = Enum.max(durations)
      min_duration = Enum.min(durations)

      # Assertions
      assert successful >= @concurrent_requests * (1 - @acceptable_error_rate),
             "Success rate too low: #{successful}/#{@concurrent_requests}"

      assert avg_duration < 5000,
             "Average duration too high: #{avg_duration}ms"

      assert max_duration < @max_analysis_time,
             "Maximum duration exceeded limit: #{max_duration}ms"

      # Log performance metrics
      IO.puts("""

      Performance Test Results - 100 Concurrent Analyses:
      ====================================================
      Total Duration: #{total_duration}ms
      Successful: #{successful}/#{@concurrent_requests}
      Average Duration: #{Float.round(avg_duration, 2)}ms
      Min Duration: #{min_duration}ms
      Max Duration: #{max_duration}ms
      Throughput: #{Float.round(@concurrent_requests / (total_duration / 1000), 2)} req/s
      """)
    end

    @tag :performance
    test "maintains performance with varying complexity" do
      complexities = [:simple, :moderate, :complex]

      results =
        for complexity <- complexities do
          tasks =
            for i <- 1..20 do
              Task.async(fn ->
                opts =
                  case complexity do
                    :simple ->
                      [
                        base_epistemic_confidence: 0.50,
                        skip_safety_checks: true,
                        skip_algorithmic: true,
                        test_mode: true
                      ]

                    :moderate ->
                      [
                        base_epistemic_confidence: 0.60,
                        include_ocr: true,
                        skip_algorithmic: true,
                        test_mode: true
                      ]

                    :complex ->
                      [
                        base_epistemic_confidence: 0.70,
                        include_ocr: true,
                        skip_safety_checks: false,
                        skip_algorithmic: false,
                        test_mode: true
                      ]
                  end

                start = System.monotonic_time(:millisecond)
                _result = Analyzer.analyze("https://example.com/#{complexity}#{i}.jpg", opts)
                System.monotonic_time(:millisecond) - start
              end)
            end

          durations = Task.await_many(tasks, @max_analysis_time)
          avg_duration = Enum.sum(durations) / length(durations)
          {complexity, avg_duration}
        end

      # Performance should degrade gracefully with complexity
      [simple_avg, moderate_avg, complex_avg] = Enum.map(results, fn {_, avg} -> avg end)

      assert simple_avg < moderate_avg,
             "Simple should be faster than moderate"

      assert moderate_avg < complex_avg,
             "Moderate should be faster than complex"

      assert complex_avg < simple_avg * 3,
             "Complex should not be more than 3x slower than simple"

      # Log results
      IO.puts("""

      Performance by Complexity:
      =========================
      Simple: #{Float.round(simple_avg, 2)}ms
      Moderate: #{Float.round(moderate_avg, 2)}ms
      Complex: #{Float.round(complex_avg, 2)}ms
      """)
    end
  end

  describe "sustained load testing" do
    @tag :performance
    # 1 minute timeout for this test
    @tag timeout: 60_000
    # Skip performance test in regular runs
    @tag :skip
    test "handles sustained load for 30 seconds" do
      end_time = System.monotonic_time(:millisecond) + @stress_test_duration

      # Run sustained load test using Stream
      results =
        Stream.repeatedly(fn ->
          if System.monotonic_time(:millisecond) < end_time do
            start = System.monotonic_time(:millisecond)

            result =
              Analyzer.analyze("https://example.com/sustained.jpg",
                base_epistemic_confidence: 0.50,
                test_mode: true,
                timeout: 5000
              )

            duration = System.monotonic_time(:millisecond) - start
            Process.sleep(10)

            {result, duration}
          else
            nil
          end
        end)
        |> Stream.take_while(&(&1 != nil))
        |> Enum.to_list()

      request_count = length(results)
      success_count = Enum.count(results, fn {res, _} -> match?({:ok, _}, res) end)
      durations = Enum.map(results, fn {_, d} -> d end)

      # Calculate metrics
      avg_duration = if request_count > 0, do: Enum.sum(durations) / request_count, else: 0
      success_rate = if request_count > 0, do: success_count / request_count, else: 0
      throughput = request_count / (@stress_test_duration / 1000)

      # Assertions
      assert success_rate >= 1 - @acceptable_error_rate,
             "Success rate too low under sustained load: #{Float.round(success_rate * 100, 2)}%"

      assert avg_duration < 2000,
             "Average response time too high under load: #{Float.round(avg_duration, 2)}ms"

      error_count = request_count - success_count

      # Log results
      IO.puts("""

      Sustained Load Test Results (30 seconds):
      =========================================
      Total Requests: #{request_count}
      Successful: #{success_count}
      Failed: #{error_count}
      Success Rate: #{Float.round(success_rate * 100, 2)}%
      Average Duration: #{Float.round(avg_duration, 2)}ms
      Throughput: #{Float.round(throughput, 2)} req/s
      """)
    end
  end

  describe "memory usage monitoring" do
    @tag :performance
    test "memory usage stays reasonable during analysis" do
      initial_memory = :erlang.memory(:total)

      # Perform multiple analyses
      for i <- 1..50 do
        {:ok, _result} =
          Analyzer.analyze("https://example.com/memory#{i}.jpg",
            base_epistemic_confidence: 0.50,
            test_mode: true
          )
      end

      # Force garbage collection
      :erlang.garbage_collect()
      Process.sleep(100)

      final_memory = :erlang.memory(:total)
      memory_increase = final_memory - initial_memory
      memory_increase_mb = memory_increase / 1_048_576

      # Memory increase should be reasonable
      assert memory_increase_mb < 100,
             "Memory usage increased by #{Float.round(memory_increase_mb, 2)}MB, which is too high"

      # Log memory usage
      IO.puts("""

      Memory Usage Test:
      ==================
      Initial: #{Float.round(initial_memory / 1_048_576, 2)}MB
      Final: #{Float.round(final_memory / 1_048_576, 2)}MB
      Increase: #{Float.round(memory_increase_mb, 2)}MB
      """)
    end

    @tag :performance
    test "no memory leaks with repeated analyses" do
      memory_samples =
        for iteration <- 1..5 do
          # Force GC before measurement
          :erlang.garbage_collect()
          Process.sleep(100)

          # Measure memory before batch
          before = :erlang.memory(:total)

          # Run batch of analyses
          for i <- 1..20 do
            {:ok, _} =
              Analyzer.analyze("https://example.com/leak-test#{iteration}-#{i}.jpg",
                base_epistemic_confidence: 0.50,
                test_mode: true
              )
          end

          # Force GC after batch
          :erlang.garbage_collect()
          Process.sleep(100)

          # Measure memory after batch
          after_mem = :erlang.memory(:total)

          after_mem - before
        end

      # Memory usage should stabilize (not continuously grow)
      [first | rest] = memory_samples
      avg_rest = Enum.sum(rest) / length(rest)

      # Later iterations should not use significantly more memory than first
      assert avg_rest < first * 1.5,
             "Memory usage appears to be growing: #{inspect(memory_samples)}"
    end
  end

  describe "timeout and cancellation behavior" do
    @tag :performance
    test "analysis completes within timeout" do
      # Various timeout values
      timeouts = [1000, 5000, 10_000, 30_000]

      for timeout <- timeouts do
        start = System.monotonic_time(:millisecond)

        result =
          Analyzer.analyze("https://example.com/timeout-test.jpg",
            base_epistemic_confidence: 0.50,
            timeout: timeout,
            test_mode: true
          )

        duration = System.monotonic_time(:millisecond) - start

        # Should either complete or timeout appropriately
        case result do
          {:ok, _} ->
            # Small buffer for processing
            assert duration < timeout + 100,
                   "Completed but took longer than timeout: #{duration}ms > #{timeout}ms"

          {:error, :timeout} ->
            assert duration >= timeout - 100 and duration <= timeout + 1000,
                   "Timeout not enforced correctly: #{duration}ms for #{timeout}ms timeout"
        end
      end
    end

    @tag :performance
    test "handles request cancellation gracefully" do
      # Start analyses and cancel them
      tasks =
        for i <- 1..20 do
          task =
            Task.async(fn ->
              Analyzer.analyze("https://example.com/cancel#{i}.jpg",
                base_epistemic_confidence: 0.50,
                test_mode: true,
                # Simulate long-running analysis
                simulate_long_processing: true
              )
            end)

          # Cancel some tasks after a short delay
          if rem(i, 2) == 0 do
            Process.sleep(10)
            Task.shutdown(task, :brutal_kill)
          end

          task
        end

      # Collect results (some will be cancelled)
      results =
        for task <- tasks do
          case Task.yield(task, 100) || Task.shutdown(task) do
            {:ok, result} -> result
            nil -> {:error, :cancelled}
          end
        end

      cancelled_count = Enum.count(results, fn r -> r == {:error, :cancelled} end)
      assert cancelled_count > 0, "Some tasks should have been cancelled"
    end
  end

  describe "throughput optimization" do
    @tag :performance
    test "batch processing improves throughput" do
      # Single requests
      single_start = System.monotonic_time(:millisecond)

      for i <- 1..20 do
        {:ok, _} =
          Analyzer.analyze("https://example.com/single#{i}.jpg",
            base_epistemic_confidence: 0.50,
            test_mode: true
          )
      end

      single_duration = System.monotonic_time(:millisecond) - single_start

      # Batch/parallel requests
      batch_start = System.monotonic_time(:millisecond)

      tasks =
        for i <- 1..20 do
          Task.async(fn ->
            Analyzer.analyze("https://example.com/batch#{i}.jpg",
              base_epistemic_confidence: 0.50,
              test_mode: true
            )
          end)
        end

      _results = Task.await_many(tasks, @max_analysis_time)
      batch_duration = System.monotonic_time(:millisecond) - batch_start

      # Batch should be significantly faster
      speedup = single_duration / batch_duration

      assert speedup > 2.0,
             "Batch processing should provide at least 2x speedup, got #{Float.round(speedup, 2)}x"

      IO.puts("""

      Throughput Optimization:
      =======================
      Sequential (20 requests): #{single_duration}ms
      Parallel (20 requests): #{batch_duration}ms
      Speedup: #{Float.round(speedup, 2)}x
      """)
    end
  end

  describe "resource limits enforcement" do
    @tag :performance
    test "enforces maximum concurrent analyses" do
      # Try to exceed concurrent limit
      tasks =
        for i <- 1..200 do
          Task.async(fn ->
            {i,
             Analyzer.analyze("https://example.com/concurrent#{i}.jpg",
               base_epistemic_confidence: 0.50,
               test_mode: true,
               enforce_concurrency_limit: true
             )}
          end)
        end

      results = Task.await_many(tasks, @max_analysis_time)

      # Count rejections due to concurrency
      rejected =
        Enum.count(results, fn
          {_, {:error, :too_many_concurrent_requests}} -> true
          _ -> false
        end)

      assert rejected > 0,
             "Should reject some requests when concurrency limit exceeded"
    end

    @tag :performance
    test "cost accumulation under high load" do
      # Track total costs under load
      tasks =
        for i <- 1..50 do
          Task.async(fn ->
            case Analyzer.analyze("https://example.com/cost#{i}.jpg",
                   base_epistemic_confidence: 0.60,
                   test_mode: true
                 ) do
              {:ok, result} -> result.cost.total
              _ -> Decimal.new("0")
            end
          end)
        end

      costs = Task.await_many(tasks, @max_analysis_time)
      total_cost = Enum.reduce(costs, Decimal.new("0"), &Decimal.add/2)
      avg_cost = Decimal.div(total_cost, Decimal.new(length(costs)))

      # Each request should respect individual cost limit
      assert Enum.all?(costs, fn cost ->
               Decimal.compare(cost, Decimal.new("0.30")) in [:lt, :eq]
             end)

      # Average should be reasonable
      assert Decimal.compare(avg_cost, Decimal.new("0.20")) == :lt,
             "Average cost too high: #{Decimal.to_string(avg_cost)}"

      IO.puts("""

      Cost Under Load:
      ===============
      Total Cost: $#{Decimal.to_string(Decimal.round(total_cost, 2))}
      Average Cost: $#{Decimal.to_string(Decimal.round(avg_cost, 4))}
      Max Individual Cost: $#{Decimal.to_string(Enum.max(costs))}
      """)
    end
  end

  describe "cache performance" do
    @tag :performance
    test "cache improves response time for repeated requests" do
      url = "https://example.com/cacheable.jpg"
      opts = [base_epistemic_confidence: 0.50, test_mode: true, cache_enabled: true]

      # First request (cache miss)
      start1 = System.monotonic_time(:millisecond)
      {:ok, result1} = Analyzer.analyze(url, opts)
      duration1 = System.monotonic_time(:millisecond) - start1

      # Second request (cache hit)
      start2 = System.monotonic_time(:millisecond)
      {:ok, result2} = Analyzer.analyze(url, opts)
      duration2 = System.monotonic_time(:millisecond) - start2

      # Cache hit should be much faster
      assert duration2 < duration1 * 0.5,
             "Cache hit should be at least 2x faster: #{duration2}ms vs #{duration1}ms"

      # Results should be consistent
      assert result1.cost.total == result2.cost.total
      assert result1.confidence.final == result2.confidence.final
    end

    @tag :performance
    test "cache handles concurrent access correctly" do
      url = "https://example.com/concurrent-cache.jpg"
      opts = [base_epistemic_confidence: 0.50, test_mode: true, cache_enabled: true]

      # Concurrent requests for same URL
      tasks =
        for i <- 1..20 do
          Task.async(fn ->
            start = System.monotonic_time(:millisecond)
            result = Analyzer.analyze(url, Keyword.put(opts, :request_id, "cache-#{i}"))
            duration = System.monotonic_time(:millisecond) - start
            {result, duration}
          end)
        end

      results = Task.await_many(tasks, @max_analysis_time)

      # All should succeed
      assert Enum.all?(results, fn {{status, _}, _} -> status == :ok end)

      # Most should be cache hits (fast)
      durations = Enum.map(results, fn {_, duration} -> duration end)
      # Assuming cache hit < 100ms
      fast_responses = Enum.count(durations, fn d -> d < 100 end)

      assert fast_responses >= 15,
             "Most requests should hit cache and be fast"
    end
  end

  describe "degradation and recovery" do
    @tag :performance
    test "graceful degradation under extreme load" do
      # Simulate extreme load
      extreme_tasks =
        for i <- 1..500 do
          Task.async(fn ->
            Analyzer.analyze("https://example.com/extreme#{i}.jpg",
              base_epistemic_confidence: 0.50,
              test_mode: true,
              # Short timeout
              timeout: 2000
            )
          end)
        end

      # 1 minute total
      results = Task.await_many(extreme_tasks, 60_000)

      success_count = Enum.count(results, fn {status, _} -> status == :ok end)
      error_count = Enum.count(results, fn {status, _} -> status == :error end)

      # System should handle some requests even under extreme load
      assert success_count > 0,
             "System should process some requests even under extreme load"

      # But should degrade gracefully
      assert error_count > 0,
             "System should reject/timeout some requests under extreme load"

      IO.puts("""

      Extreme Load Test (500 concurrent):
      ===================================
      Successful: #{success_count}
      Failed/Rejected: #{error_count}
      Success Rate: #{Float.round(success_count / 500 * 100, 2)}%
      """)
    end

    @tag :performance
    test "recovery after load spike" do
      # Normal load
      before_tasks =
        for i <- 1..10 do
          Task.async(fn ->
            Analyzer.analyze("https://example.com/before#{i}.jpg",
              base_epistemic_confidence: 0.50,
              test_mode: true
            )
          end)
        end

      before_results = Task.await_many(before_tasks, @max_analysis_time)
      before_success = Enum.count(before_results, fn {status, _} -> status == :ok end)

      # Load spike
      spike_tasks =
        for i <- 1..200 do
          Task.async(fn ->
            Analyzer.analyze("https://example.com/spike#{i}.jpg",
              base_epistemic_confidence: 0.50,
              test_mode: true,
              timeout: 1000
            )
          end)
        end

      _spike_results = Task.await_many(spike_tasks, 30_000)

      # Wait for recovery
      Process.sleep(2000)

      # Normal load again
      after_tasks =
        for i <- 1..10 do
          Task.async(fn ->
            Analyzer.analyze("https://example.com/after#{i}.jpg",
              base_epistemic_confidence: 0.50,
              test_mode: true
            )
          end)
        end

      after_results = Task.await_many(after_tasks, @max_analysis_time)
      after_success = Enum.count(after_results, fn {status, _} -> status == :ok end)

      # System should recover to normal performance
      assert after_success >= before_success * 0.8,
             "System should recover after load spike: #{after_success}/10 vs #{before_success}/10"
    end
  end
end
