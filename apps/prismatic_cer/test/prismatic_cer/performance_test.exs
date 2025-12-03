defmodule PrismaticCer.PerformanceTest do
  @moduledoc """
  Performance and stress tests for CER system.
  Tests latency, throughput, concurrent operations, and resource usage.
  """
  use ExUnit.Case, async: false

  @moduletag :performance

  # Performance requirements from documentation
  @screening_latency_requirement 5_000  # 5 seconds
  @vetting_latency_requirement 30_000   # 30 seconds
  @report_generation_requirement 300_000  # 5 minutes
  @monitoring_check_requirement 10_000   # 10 seconds
  @detection_latency_requirement 86_400_000  # 24 hours

  describe "Latency Tests" do
    test "employee screening completes within 5 seconds" do
      params = %{
        name: "Performance Test User",
        birth_date: ~D[1990-01-01],
        position: "Test Position",
        access_level: :standard
      }

      latencies = measure_latencies(10, fn ->
        PrismaticCer.screen_employee(params)
      end)

      avg_latency = Enum.sum(latencies) / length(latencies)
      max_latency = Enum.max(latencies)
      p95_latency = percentile(latencies, 0.95)

      IO.puts("\nEmployee Screening Latency:")
      IO.puts("  Average: #{format_ms(avg_latency)}")
      IO.puts("  P95: #{format_ms(p95_latency)}")
      IO.puts("  Max: #{format_ms(max_latency)}")

      assert avg_latency < @screening_latency_requirement,
        "Average latency #{avg_latency}ms exceeds 5s requirement"

      assert p95_latency < @screening_latency_requirement * 1.5,
        "P95 latency #{p95_latency}ms exceeds 150% of requirement"
    end

    test "supplier vetting with basic depth completes quickly" do
      ico = "12345678"
      opts = [depth: :basic]

      latencies = measure_latencies(5, fn ->
        PrismaticCer.vet_supplier(ico, opts)
      end)

      avg_latency = Enum.sum(latencies) / length(latencies)

      IO.puts("\nBasic Vetting Latency:")
      IO.puts("  Average: #{format_ms(avg_latency)}")

      # Basic vetting should be much faster than comprehensive
      assert avg_latency < 10_000,
        "Basic vetting latency #{avg_latency}ms exceeds 10s"
    end

    test "comprehensive vetting completes within 30 seconds" do
      ico = "87654321"
      opts = [depth: :comprehensive, include_subsidiaries: true]

      latencies = measure_latencies(3, fn ->
        PrismaticCer.vet_supplier(ico, opts)
      end)

      avg_latency = Enum.sum(latencies) / length(latencies)
      max_latency = Enum.max(latencies)

      IO.puts("\nComprehensive Vetting Latency:")
      IO.puts("  Average: #{format_ms(avg_latency)}")
      IO.puts("  Max: #{format_ms(max_latency)}")

      assert max_latency < @vetting_latency_requirement,
        "Max vetting latency #{max_latency}ms exceeds 30s requirement"
    end

    test "risk assessment completes quickly" do
      latencies = measure_latencies(20, fn ->
        entity_id = :crypto.strong_rand_bytes(4) |> Base.encode64()
        PrismaticCer.assess_risk(entity_id, :supplier)
      end)

      avg_latency = Enum.sum(latencies) / length(latencies)
      p99_latency = percentile(latencies, 0.99)

      IO.puts("\nRisk Assessment Latency:")
      IO.puts("  Average: #{format_ms(avg_latency)}")
      IO.puts("  P99: #{format_ms(p99_latency)}")

      assert avg_latency < 1_000, "Risk assessment should complete within 1s"
      assert p99_latency < 2_000, "P99 should be under 2s"
    end

    test "health check responds within 1 second" do
      latencies = measure_latencies(50, fn ->
        PrismaticCer.health_check()
      end)

      avg_latency = Enum.sum(latencies) / length(latencies)
      max_latency = Enum.max(latencies)

      IO.puts("\nHealth Check Latency:")
      IO.puts("  Average: #{format_ms(avg_latency)}")
      IO.puts("  Max: #{format_ms(max_latency)}")

      assert avg_latency < 100, "Health check average should be under 100ms"
      assert max_latency < 1_000, "Health check max should be under 1s"
    end
  end

  describe "Throughput Tests" do
    test "handles target screening throughput" do
      # Test handling 100 screenings per minute
      employees = for i <- 1..100 do
        %{
          name: "Employee #{i}",
          birth_date: ~D[1990-01-01],
          position: "Position #{rem(i, 5)}"
        }
      end

      start_time = System.monotonic_time(:millisecond)
      {:ok, results} = PrismaticCer.screen_employees_batch(employees, max_concurrency: 10)
      duration = System.monotonic_time(:millisecond) - start_time

      successful = Enum.count(results, & &1.compliant != nil)
      throughput = successful / (duration / 1000.0)  # per second

      IO.puts("\nScreening Throughput:")
      IO.puts("  Total: #{successful}/#{length(employees)} successful")
      IO.puts("  Duration: #{format_ms(duration)}")
      IO.puts("  Throughput: #{Float.round(throughput, 2)} req/s")

      # Should handle at least 1.67 req/s (100/minute)
      assert throughput > 1.5, "Throughput #{throughput} req/s below requirement"
    end

    test "handles target vetting throughput" do
      # Test handling 50 vettings per minute
      icos = for i <- 1..50 do
        String.pad_leading("#{i}", 8, "0")
      end

      start_time = System.monotonic_time(:millisecond)
      {:ok, results} = PrismaticCer.vet_suppliers_batch(icos, max_concurrency: 5)
      duration = System.monotonic_time(:millisecond) - start_time

      successful = Enum.count(results, & &1.ico != nil)
      throughput = successful / (duration / 1000.0)

      IO.puts("\nVetting Throughput:")
      IO.puts("  Total: #{successful}/#{length(icos)} successful")
      IO.puts("  Duration: #{format_ms(duration)}")
      IO.puts("  Throughput: #{Float.round(throughput, 2)} req/s")

      # Should handle at least 0.83 req/s (50/minute)
      assert throughput > 0.5, "Throughput #{throughput} req/s below requirement"
    end
  end

  describe "Concurrent Operations Tests" do
    test "handles concurrent screenings without degradation" do
      params = fn i ->
        %{
          name: "Concurrent User #{i}",
          birth_date: ~D[1990-01-01]
        }
      end

      # Test with increasing concurrency levels
      for concurrency <- [5, 10, 20, 50] do
        tasks = for i <- 1..concurrency do
          Task.async(fn ->
            start = System.monotonic_time(:millisecond)
            result = PrismaticCer.screen_employee(params.(i))
            duration = System.monotonic_time(:millisecond) - start
            {result, duration}
          end)
        end

        results = Task.await_many(tasks, 30_000)

        successful = Enum.count(results, fn {result, _} ->
          match?({:ok, _}, result)
        end)

        latencies = results
        |> Enum.filter(fn {result, _} -> match?({:ok, _}, result) end)
        |> Enum.map(fn {_, duration} -> duration end)

        avg_latency = if length(latencies) > 0 do
          Enum.sum(latencies) / length(latencies)
        else
          0
        end

        IO.puts("\nConcurrent Screening (#{concurrency} workers):")
        IO.puts("  Success Rate: #{successful}/#{concurrency}")
        IO.puts("  Avg Latency: #{format_ms(avg_latency)}")

        # Should maintain high success rate
        assert successful >= concurrency * 0.8,
          "Too many failures at concurrency #{concurrency}"

        # Latency should not degrade too much
        assert avg_latency < @screening_latency_requirement * 2,
          "Latency degraded too much at concurrency #{concurrency}"
      end
    end

    test "handles mixed concurrent operations" do
      # Mix of screening, vetting, and risk assessment
      tasks = []

      # 20 screenings
      screening_tasks = for i <- 1..20 do
        Task.async(fn ->
          start = System.monotonic_time(:millisecond)
          result = PrismaticCer.screen_employee(%{
            name: "Screen #{i}",
            birth_date: ~D[1990-01-01]
          })
          duration = System.monotonic_time(:millisecond) - start
          {:screening, result, duration}
        end)
      end

      # 10 vettings
      vetting_tasks = for i <- 1..10 do
        Task.async(fn ->
          start = System.monotonic_time(:millisecond)
          ico = String.pad_leading("#{i}", 8, "0")
          result = PrismaticCer.vet_supplier(ico)
          duration = System.monotonic_time(:millisecond) - start
          {:vetting, result, duration}
        end)
      end

      # 10 risk assessments
      risk_tasks = for i <- 1..10 do
        Task.async(fn ->
          start = System.monotonic_time(:millisecond)
          result = PrismaticCer.assess_risk("ENTITY-#{i}", :supplier)
          duration = System.monotonic_time(:millisecond) - start
          {:risk, result, duration}
        end)
      end

      all_tasks = screening_tasks ++ vetting_tasks ++ risk_tasks
      results = Task.await_many(all_tasks, 60_000)

      # Analyze results by type
      by_type = Enum.group_by(results, fn {type, _, _} -> type end)

      for {type, type_results} <- by_type do
        successful = Enum.count(type_results, fn {_, result, _} ->
          match?({:ok, _}, result)
        end)

        latencies = type_results
        |> Enum.filter(fn {_, result, _} -> match?({:ok, _}, result) end)
        |> Enum.map(fn {_, _, duration} -> duration end)

        avg_latency = if length(latencies) > 0 do
          Enum.sum(latencies) / length(latencies)
        else
          0
        end

        IO.puts("\nMixed Operations - #{type}:")
        IO.puts("  Success: #{successful}/#{length(type_results)}")
        IO.puts("  Avg Latency: #{format_ms(avg_latency)}")
      end

      total_successful = Enum.count(results, fn {_, result, _} ->
        match?({:ok, _}, result)
      end)

      assert total_successful >= length(results) * 0.8,
        "Overall success rate too low in mixed operations"
    end

    test "handles burst traffic gracefully" do
      # Simulate burst of 100 requests arriving simultaneously
      burst_size = 100

      tasks = for i <- 1..burst_size do
        Task.async(fn ->
          start = System.monotonic_time(:millisecond)

          # Random operation type
          operation = Enum.random([:screen, :vet, :risk])

          result = case operation do
            :screen ->
              PrismaticCer.screen_employee(%{
                name: "Burst User #{i}",
                birth_date: ~D[1990-01-01]
              })
            :vet ->
              ico = String.pad_leading("#{rem(i, 100)}", 8, "0")
              PrismaticCer.vet_supplier(ico)
            :risk ->
              PrismaticCer.assess_risk("BURST-#{i}", :employee)
          end

          duration = System.monotonic_time(:millisecond) - start
          {operation, result, duration}
        end)
      end

      start_time = System.monotonic_time(:millisecond)
      results = Task.await_many(tasks, 120_000)
      total_duration = System.monotonic_time(:millisecond) - start_time

      successful = Enum.count(results, fn {_, result, _} ->
        match?({:ok, _}, result)
      end)

      IO.puts("\nBurst Traffic Test (#{burst_size} requests):")
      IO.puts("  Success Rate: #{successful}/#{burst_size}")
      IO.puts("  Total Duration: #{format_ms(total_duration)}")
      IO.puts("  Throughput: #{Float.round(burst_size / (total_duration / 1000.0), 2)} req/s")

      # System should handle burst without crashing
      assert successful > 0, "No requests succeeded during burst"

      # Should complete burst within reasonable time
      assert total_duration < 120_000, "Burst took too long to process"
    end
  end

  describe "Cache Performance Tests" do
    test "cache significantly improves screening performance" do
      params = %{
        name: "Cached User",
        birth_date: ~D[1990-01-01],
        position: "Developer"
      }

      # First call - cold cache
      cold_latencies = measure_latencies(3, fn ->
        # Clear cache if possible
        PrismaticCer.Cache.clear(:cer_screening)
        PrismaticCer.screen_employee(params)
      end)

      # Warm cache with a call
      {:ok, _} = PrismaticCer.screen_employee(params)

      # Subsequent calls - warm cache
      warm_latencies = measure_latencies(10, fn ->
        PrismaticCer.screen_employee(params)
      end)

      cold_avg = Enum.sum(cold_latencies) / length(cold_latencies)
      warm_avg = Enum.sum(warm_latencies) / length(warm_latencies)
      speedup = cold_avg / warm_avg

      IO.puts("\nCache Performance - Screening:")
      IO.puts("  Cold Cache: #{format_ms(cold_avg)}")
      IO.puts("  Warm Cache: #{format_ms(warm_avg)}")
      IO.puts("  Speedup: #{Float.round(speedup, 2)}x")

      # Cache should provide significant speedup
      assert warm_avg < cold_avg, "Cache didn't improve performance"
      assert warm_avg < 100, "Cached response should be under 100ms"
    end

    test "cache handles high load efficiently" do
      # Create 100 unique entries
      entries = for i <- 1..100 do
        %{
          name: "Cache Test #{i}",
          birth_date: ~D[1990-01-01]
        }
      end

      # Warm the cache
      Enum.each(entries, &PrismaticCer.screen_employee/1)

      # Measure cache hit performance under load
      tasks = for _ <- 1..500 do
        Task.async(fn ->
          # Random cached entry
          params = Enum.random(entries)
          start = System.monotonic_time(:microsecond)
          {:ok, _} = PrismaticCer.screen_employee(params)
          System.monotonic_time(:microsecond) - start
        end)
      end

      latencies = Task.await_many(tasks, 30_000)
      latencies_ms = Enum.map(latencies, &(&1 / 1000.0))

      avg_latency = Enum.sum(latencies_ms) / length(latencies_ms)
      p99_latency = percentile(latencies_ms, 0.99)

      IO.puts("\nCache Under Load:")
      IO.puts("  Requests: #{length(latencies)}")
      IO.puts("  Avg Latency: #{format_ms(avg_latency)}")
      IO.puts("  P99 Latency: #{format_ms(p99_latency)}")

      # Cache should handle load efficiently
      assert avg_latency < 50, "Cache latency too high under load"
      assert p99_latency < 200, "P99 cache latency too high"
    end
  end

  describe "Memory Usage Tests" do
    test "memory usage remains stable during sustained load" do
      initial_memory = :erlang.memory(:total)

      # Run sustained load for 30 seconds
      end_time = System.monotonic_time(:second) + 30
      operation_count = 0

      memory_samples = []

      while System.monotonic_time(:second) < end_time do
        # Perform random operations
        operation = Enum.random([:screen, :vet, :risk])

        case operation do
          :screen ->
            PrismaticCer.screen_employee(%{
              name: "Memory Test #{operation_count}",
              birth_date: ~D[1990-01-01]
            })
          :vet ->
            ico = String.pad_leading("#{rem(operation_count, 1000)}", 8, "0")
            PrismaticCer.vet_supplier(ico)
          :risk ->
            PrismaticCer.assess_risk("MEM-#{operation_count}", :employee)
        end

        operation_count = operation_count + 1

        # Sample memory every 100 operations
        if rem(operation_count, 100) == 0 do
          current_memory = :erlang.memory(:total)
          memory_samples = [current_memory | memory_samples]

          # Force garbage collection periodically
          if rem(operation_count, 500) == 0 do
            :erlang.garbage_collect()
          end
        end

        # Small delay to prevent overwhelming
        Process.sleep(10)
      end

      final_memory = :erlang.memory(:total)
      memory_increase = (final_memory - initial_memory) / (1024 * 1024)  # MB

      # Calculate memory trend
      if length(memory_samples) > 1 do
        memory_deltas = memory_samples
        |> Enum.chunk_every(2, 1, :discard)
        |> Enum.map(fn [a, b] -> b - a end)

        avg_delta = Enum.sum(memory_deltas) / length(memory_deltas)
        avg_delta_mb = avg_delta / (1024 * 1024)

        IO.puts("\nMemory Usage Test:")
        IO.puts("  Operations: #{operation_count}")
        IO.puts("  Initial: #{Float.round(initial_memory / (1024 * 1024), 2)} MB")
        IO.puts("  Final: #{Float.round(final_memory / (1024 * 1024), 2)} MB")
        IO.puts("  Increase: #{Float.round(memory_increase, 2)} MB")
        IO.puts("  Avg Delta: #{Float.round(avg_delta_mb, 2)} MB per sample")

        # Memory shouldn't grow unbounded
        assert memory_increase < 100,
          "Memory increased by #{memory_increase}MB, possible leak"

        # Average delta should be small (allowing for GC cycles)
        assert abs(avg_delta_mb) < 5,
          "Memory trend unstable: #{avg_delta_mb}MB per sample"
      end
    end
  end

  describe "Error Recovery Tests" do
    test "recovers from temporary failures" do
      # Test resilience to intermittent failures
      results = for i <- 1..100 do
        # Some requests will have invalid data
        params = if rem(i, 10) == 0 do
          %{}  # Invalid - missing name
        else
          %{
            name: "Recovery Test #{i}",
            birth_date: ~D[1990-01-01]
          }
        end

        PrismaticCer.screen_employee(params)
      end

      successful = Enum.count(results, &match?({:ok, _}, &1))
      failed = Enum.count(results, &match?({:error, _}, &1))

      IO.puts("\nError Recovery Test:")
      IO.puts("  Successful: #{successful}/100")
      IO.puts("  Failed: #{failed}/100")

      # Should handle most requests successfully
      assert successful >= 85, "Too many failures: #{failed}/100"

      # Failed requests should return proper errors
      assert successful + failed == 100, "Some requests didn't return"
    end

    test "handles network timeout simulation" do
      # Simulate slow operations
      slow_tasks = for i <- 1..10 do
        Task.async(fn ->
          # Add artificial delay
          Process.sleep(Enum.random(100..500))

          PrismaticCer.screen_employee(%{
            name: "Timeout Test #{i}",
            birth_date: ~D[1990-01-01]
          })
        end)
      end

      # Use reasonable timeout
      results = Task.await_many(slow_tasks, 10_000)

      successful = Enum.count(results, &match?({:ok, _}, &1))

      IO.puts("\nTimeout Recovery Test:")
      IO.puts("  Completed: #{successful}/10")

      # All should complete within timeout
      assert successful == 10, "Some operations timed out"
    end
  end

  # Helper Functions

  defp measure_latencies(count, operation) do
    for _i <- 1..count do
      start_time = System.monotonic_time(:millisecond)
      {:ok, _} = operation.()
      System.monotonic_time(:millisecond) - start_time
    end
  end

  defp percentile(list, p) when p >= 0 and p <= 1 do
    sorted = Enum.sort(list)
    index = round(p * (length(sorted) - 1))
    Enum.at(sorted, index)
  end

  defp format_ms(ms) when is_float(ms), do: "#{Float.round(ms, 2)}ms"
  defp format_ms(ms), do: "#{ms}ms"
end