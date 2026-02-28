defmodule PrismaticVisitorIntelligence.Performance.CoreEngineBenchmarkTest do
  @moduledoc """
  Performance benchmark suite for CORE engine components.

  Measures and validates:
  - Individual component performance
  - Full pipeline throughput
  - Memory usage patterns
  - Scalability characteristics
  - Performance regression detection
  """

  use ExUnit.Case, async: false

  alias PrismaticVisitorIntelligence.Core.{
    DistributionSimulator,
    PlatformGates,
    CounterfactualEngine,
    AudienceResonance,
    EpistemicConfidence,
    CoreOrchestrator
  }

  @moduletag :benchmark
  @moduletag :performance

  # Performance targets (milliseconds)
  @component_targets %{
    distribution_simulator: 1.0,      # 0.42ms achieved
    platform_gates: 10.0,             # Sub-10ms target
    counterfactual_engine: 70.0,     # 65ms achieved
    audience_resonance: 5.0,          # 4ms achieved
    epistemic_confidence: 3.0,        # Fast integration
    core_orchestrator: 10.0          # 6-8ms overhead
  }

  @pipeline_targets %{
    lite_p50: 25.0,
    lite_p95: 50.0,
    lite_p99: 75.0,
    core_p50: 50.0,
    core_p95: 100.0,
    core_p99: 150.0
  }

  describe "Component-Level Benchmarks" do
    setup do
      # Standard test visitor
      visitor = %{
        id: "bench_visitor",
        ip: "192.168.1.100",
        user_agent: "Mozilla/5.0 Benchmark/1.0",
        session_id: "bench_session",
        events: [
          %{type: "pageview", url: "/", timestamp: ~U[2024-01-01 10:00:00Z]},
          %{type: "pageview", url: "/features", timestamp: ~U[2024-01-01 10:01:00Z]},
          %{type: "click", element: "cta_demo", timestamp: ~U[2024-01-01 10:01:30Z]},
          %{type: "pageview", url: "/pricing", timestamp: ~U[2024-01-01 10:02:00Z]},
          %{type: "form_start", form: "contact", timestamp: ~U[2024-01-01 10:03:00Z]}
        ]
      }

      {:ok, visitor: visitor}
    end

    test "DistributionSimulator performance", %{visitor: visitor} do
      results = benchmark_component(
        "DistributionSimulator",
        fn -> DistributionSimulator.simulate(visitor) end,
        @component_targets.distribution_simulator
      )

      assert results.passed, "DistributionSimulator failed performance target"
      log_benchmark_results("DistributionSimulator", results)
    end

    test "PlatformGates performance", %{visitor: visitor} do
      distribution = %{beta_params: %{alpha: 3, beta: 2}}

      results = benchmark_component(
        "PlatformGates",
        fn -> PlatformGates.evaluate(visitor, distribution: distribution) end,
        @component_targets.platform_gates
      )

      assert results.passed, "PlatformGates failed performance target"
      log_benchmark_results("PlatformGates", results)
    end

    test "CounterfactualEngine performance", %{visitor: visitor} do
      gates = %{
        linkedin_gate: true,
        github_gate: false,
        composite_score: 65
      }

      results = benchmark_component(
        "CounterfactualEngine",
        fn -> CounterfactualEngine.generate(visitor, gates: gates) end,
        @component_targets.counterfactual_engine
      )

      assert results.passed, "CounterfactualEngine failed performance target"
      log_benchmark_results("CounterfactualEngine", results)
    end

    test "AudienceResonance performance", %{visitor: visitor} do
      counterfactuals = %{
        scenarios: [
          %{dimension: :technical, impact: :high},
          %{dimension: :business, impact: :medium}
        ]
      }

      results = benchmark_component(
        "AudienceResonance",
        fn -> AudienceResonance.calculate(visitor, counterfactuals: counterfactuals) end,
        @component_targets.audience_resonance
      )

      assert results.passed, "AudienceResonance failed performance target"
      log_benchmark_results("AudienceResonance", results)
    end

    test "EpistemicConfidence performance", %{visitor: visitor} do
      components = %{
        distribution: %{confidence: 0.7},
        gates: %{confidence: 0.8},
        counterfactuals: %{confidence: 0.6},
        resonance: %{confidence: 0.75}
      }

      results = benchmark_component(
        "EpistemicConfidence",
        fn -> EpistemicConfidence.calculate(visitor, components) end,
        @component_targets.epistemic_confidence
      )

      assert results.passed, "EpistemicConfidence failed performance target"
      log_benchmark_results("EpistemicConfidence", results)
    end

    test "CoreOrchestrator overhead", %{visitor: visitor} do
      # Measure orchestration overhead (CORE vs LITE)
      lite_times = measure_execution_times(
        fn -> CoreOrchestrator.process(visitor, mode: :lite) end,
        100
      )

      core_times = measure_execution_times(
        fn -> CoreOrchestrator.process(visitor, mode: :core) end,
        100
      )

      overhead = calculate_percentiles(core_times).p50 - calculate_percentiles(lite_times).p50

      results = %{
        overhead: overhead,
        target: @component_targets.core_orchestrator,
        passed: overhead <= @component_targets.core_orchestrator,
        lite_stats: calculate_percentiles(lite_times),
        core_stats: calculate_percentiles(core_times)
      }

      assert results.passed,
        "Orchestration overhead #{Float.round(overhead, 2)}ms exceeds target #{@component_targets.core_orchestrator}ms"

      IO.puts("\n=== Orchestration Overhead ===")
      IO.puts("LITE p50: #{Float.round(results.lite_stats.p50, 2)}ms")
      IO.puts("CORE p50: #{Float.round(results.core_stats.p50, 2)}ms")
      IO.puts("Overhead: #{Float.round(overhead, 2)}ms (target: #{@component_targets.core_orchestrator}ms)")
    end
  end

  describe "Pipeline Performance Benchmarks" do
    test "LITE pipeline meets latency targets" do
      visitors = generate_varied_visitors(500)

      times = measure_pipeline_performance(visitors, :lite)
      stats = calculate_percentiles(times)

      assert stats.p50 <= @pipeline_targets.lite_p50,
        "LITE p50 #{Float.round(stats.p50, 2)}ms exceeds target #{@pipeline_targets.lite_p50}ms"

      assert stats.p95 <= @pipeline_targets.lite_p95,
        "LITE p95 #{Float.round(stats.p95, 2)}ms exceeds target #{@pipeline_targets.lite_p95}ms"

      assert stats.p99 <= @pipeline_targets.lite_p99,
        "LITE p99 #{Float.round(stats.p99, 2)}ms exceeds target #{@pipeline_targets.lite_p99}ms"

      log_pipeline_stats("LITE Pipeline", stats)
    end

    test "CORE pipeline meets latency targets" do
      visitors = generate_varied_visitors(500)

      times = measure_pipeline_performance(visitors, :core)
      stats = calculate_percentiles(times)

      assert stats.p50 <= @pipeline_targets.core_p50,
        "CORE p50 #{Float.round(stats.p50, 2)}ms exceeds target #{@pipeline_targets.core_p50}ms"

      assert stats.p95 <= @pipeline_targets.core_p95,
        "CORE p95 #{Float.round(stats.p95, 2)}ms exceeds target #{@pipeline_targets.core_p95}ms"

      assert stats.p99 <= @pipeline_targets.core_p99,
        "CORE p99 #{Float.round(stats.p99, 2)}ms exceeds target #{@pipeline_targets.core_p99}ms"

      log_pipeline_stats("CORE Pipeline", stats)
    end

    test "throughput under sustained load" do
      # Test with different batch sizes
      batch_sizes = [100, 500, 1000]

      for batch_size <- batch_sizes do
        visitors = generate_varied_visitors(batch_size)

        # LITE throughput
        lite_start = System.monotonic_time(:millisecond)
        for visitor <- visitors do
          CoreOrchestrator.process(visitor, mode: :lite)
        end
        lite_duration = System.monotonic_time(:millisecond) - lite_start
        lite_throughput = batch_size / (lite_duration / 1000.0)

        # CORE throughput
        core_start = System.monotonic_time(:millisecond)
        for visitor <- visitors do
          CoreOrchestrator.process(visitor, mode: :core)
        end
        core_duration = System.monotonic_time(:millisecond) - core_start
        core_throughput = batch_size / (core_duration / 1000.0)

        IO.puts("\n=== Throughput (#{batch_size} visitors) ===")
        IO.puts("LITE: #{Float.round(lite_throughput, 1)} visitors/sec")
        IO.puts("CORE: #{Float.round(core_throughput, 1)} visitors/sec")

        # Minimum throughput requirements
        assert lite_throughput >= 20, "LITE throughput too low: #{lite_throughput}/sec"
        assert core_throughput >= 10, "CORE throughput too low: #{core_throughput}/sec"
      end
    end

    test "concurrent processing performance" do
      visitors = generate_varied_visitors(200)

      # Test different concurrency levels
      for concurrency <- [1, 5, 10, 20] do
        start_time = System.monotonic_time(:millisecond)

        visitors
        |> Task.async_stream(
          fn visitor ->
            CoreOrchestrator.process(visitor, mode: :core)
          end,
          max_concurrency: concurrency,
          timeout: 5000
        )
        |> Stream.run()

        duration = System.monotonic_time(:millisecond) - start_time
        throughput = 200 / (duration / 1000.0)

        IO.puts("\nConcurrency #{concurrency}: #{Float.round(throughput, 1)} visitors/sec")

        # Should scale reasonably with concurrency
        if concurrency > 1 do
          assert throughput > 10, "Poor concurrent performance at concurrency=#{concurrency}"
        end
      end
    end
  end

  describe "Memory Usage Benchmarks" do
    test "memory usage per visitor stays bounded" do
      visitor = generate_complex_visitor()

      # Measure memory for single visitor
      :erlang.garbage_collect()
      mem_before = :erlang.memory(:processes)

      # Process visitor multiple times
      for _ <- 1..100 do
        CoreOrchestrator.process(visitor, mode: :core)
      end

      :erlang.garbage_collect()
      mem_after = :erlang.memory(:processes)

      memory_per_visitor = (mem_after - mem_before) / 100 / 1024  # KB per visitor

      IO.puts("\n=== Memory Usage ===")
      IO.puts("Memory per visitor: #{Float.round(memory_per_visitor, 2)}KB")

      assert memory_per_visitor < 100,
        "Excessive memory usage: #{memory_per_visitor}KB per visitor"
    end

    test "no memory leaks under sustained load" do
      # Process many batches and check for memory growth
      memory_samples = for batch <- 1..10 do
        :erlang.garbage_collect()
        Process.sleep(10)  # Let GC settle

        # Process batch
        for i <- 1..100 do
          visitor = %{
            id: "mem_test_#{batch}_#{i}",
            events: Enum.map(1..10, &%{type: "event", index: &1})
          }
          CoreOrchestrator.process(visitor, mode: :core)
        end

        :erlang.garbage_collect()
        :erlang.memory(:processes)
      end

      # Calculate memory growth trend
      first_half = Enum.take(memory_samples, 5)
      second_half = Enum.drop(memory_samples, 5)

      avg_first = Enum.sum(first_half) / length(first_half)
      avg_second = Enum.sum(second_half) / length(second_half)

      growth_rate = (avg_second - avg_first) / avg_first * 100

      IO.puts("\n=== Memory Leak Check ===")
      IO.puts("First half avg: #{Float.round(avg_first / 1_000_000, 2)}MB")
      IO.puts("Second half avg: #{Float.round(avg_second / 1_000_000, 2)}MB")
      IO.puts("Growth rate: #{Float.round(growth_rate, 2)}%")

      # Growth should be minimal (< 10%)
      assert abs(growth_rate) < 10, "Memory leak detected: #{growth_rate}% growth"
    end

    test "large visitor data handled efficiently" do
      # Create visitor with many events
      large_visitor = %{
        id: "large_visitor",
        events: for i <- 1..1000 do
          %{
            type: "event",
            index: i,
            data: String.duplicate("x", 100),
            timestamp: DateTime.utc_now()
          }
        end
      }

      # Measure processing
      {time, result} = :timer.tc(fn ->
        CoreOrchestrator.process(large_visitor, mode: :core)
      end)

      time_ms = time / 1000.0

      # Should still be reasonably fast
      assert time_ms < 500, "Large visitor processing too slow: #{time_ms}ms"
      assert is_map(result)
      assert result.score >= 0
    end
  end

  describe "Scalability Benchmarks" do
    @tag :slow
    test "linear scalability with event count" do
      event_counts = [10, 50, 100, 200, 500]
      times = %{}

      for count <- event_counts do
        visitor = %{
          id: "scale_test",
          events: for i <- 1..count do
            %{type: "event", index: i}
          end
        }

        # Measure average time
        measurements = measure_execution_times(
          fn -> CoreOrchestrator.process(visitor, mode: :core) end,
          20
        )

        times = Map.put(times, count, Enum.sum(measurements) / length(measurements))
      end

      IO.puts("\n=== Scalability Analysis ===")
      for count <- event_counts do
        IO.puts("#{count} events: #{Float.round(times[count], 2)}ms")
      end

      # Calculate scalability factor (should be close to linear)
      base_time = times[10]
      for count <- event_counts do
        expected_time = base_time * (count / 10)
        actual_time = times[count]
        ratio = actual_time / expected_time

        # Should be within 2x of linear scaling
        assert ratio < 2.0,
          "Non-linear scaling at #{count} events: #{Float.round(ratio, 2)}x expected"
      end
    end

    @tag :slow
    test "performance degradation under extreme load" do
      # Simulate extreme load
      extreme_visitor = %{
        id: "extreme_test",
        events: for i <- 1..10_000 do
          %{type: "event", index: i, data: "data_#{i}"}
        end
      }

      # Should still complete in reasonable time
      task = Task.async(fn ->
        CoreOrchestrator.process(extreme_visitor, mode: :core)
      end)

      # 5 second timeout
      case Task.yield(task, 5000) do
        {:ok, result} ->
          assert is_map(result)
          assert result.score >= 0

        nil ->
          Task.shutdown(task)
          flunk("Processing timeout under extreme load")
      end
    end
  end

  describe "Regression Detection" do
    test "detect performance regression vs baseline" do
      # Baseline performance (hardcoded from Issue achievements)
      baseline = %{
        distribution_simulator: 0.42,  # From Issue #1225
        platform_gates: 8.0,           # Estimated
        counterfactual_engine: 65.0,   # From Issue #1227
        audience_resonance: 4.0,        # From Issue #1228
        epistemic_confidence: 2.5       # Estimated
      }

      visitor = generate_standard_visitor()

      # Measure current performance
      current = %{
        distribution_simulator:
          measure_component_time(fn -> DistributionSimulator.simulate(visitor) end),
        platform_gates:
          measure_component_time(fn -> PlatformGates.evaluate(visitor) end),
        counterfactual_engine:
          measure_component_time(fn -> CounterfactualEngine.generate(visitor) end),
        audience_resonance:
          measure_component_time(fn -> AudienceResonance.calculate(visitor) end),
        epistemic_confidence:
          measure_component_time(fn -> EpistemicConfidence.calculate(visitor, %{}) end)
      }

      IO.puts("\n=== Performance Regression Check ===")
      for {component, baseline_time} <- baseline do
        current_time = current[component]
        regression = (current_time - baseline_time) / baseline_time * 100

        IO.puts("#{component}:")
        IO.puts("  Baseline: #{baseline_time}ms")
        IO.puts("  Current: #{Float.round(current_time, 2)}ms")
        IO.puts("  Change: #{Float.round(regression, 1)}%")

        # Allow 50% degradation max
        assert regression < 50,
          "Performance regression in #{component}: #{Float.round(regression, 1)}% slower"
      end
    end
  end

  # Helper functions

  defp benchmark_component(name, func, target) do
    times = measure_execution_times(func, 100)
    stats = calculate_percentiles(times)

    %{
      name: name,
      target: target,
      stats: stats,
      passed: stats.p95 <= target
    }
  end

  defp measure_execution_times(func, count) do
    for _ <- 1..count do
      {time, _} = :timer.tc(func)
      time / 1000.0  # Convert to ms
    end
  end

  defp measure_component_time(func) do
    times = measure_execution_times(func, 20)
    Enum.sum(times) / length(times)
  end

  defp measure_pipeline_performance(visitors, mode) do
    for visitor <- visitors do
      {time, _} = :timer.tc(fn ->
        CoreOrchestrator.process(visitor, mode: mode)
      end)
      time / 1000.0
    end
  end

  defp calculate_percentiles(times) do
    sorted = Enum.sort(times)
    count = length(sorted)

    %{
      min: Enum.min(sorted),
      p50: Enum.at(sorted, round(count * 0.50)),
      p95: Enum.at(sorted, round(count * 0.95)),
      p99: Enum.at(sorted, round(count * 0.99)),
      max: Enum.max(sorted),
      avg: Enum.sum(sorted) / count
    }
  end

  defp generate_varied_visitors(count) do
    for i <- 1..count do
      %{
        id: "visitor_#{i}",
        ip: "192.168.#{rem(i, 255)}.#{rem(i + 1, 255)}",
        user_agent: Enum.random(["Chrome", "Safari", "Firefox"]),
        events: for j <- 1..Enum.random(1..20) do
          %{
            type: Enum.random(["pageview", "click", "form", "scroll"]),
            timestamp: DateTime.utc_now(),
            index: j
          }
        end
      }
    end
  end

  defp generate_standard_visitor do
    %{
      id: "standard_visitor",
      ip: "10.0.0.1",
      events: [
        %{type: "pageview", url: "/"},
        %{type: "click", element: "button"},
        %{type: "pageview", url: "/pricing"}
      ]
    }
  end

  defp generate_complex_visitor do
    %{
      id: "complex_visitor",
      ip: "172.16.0.1",
      user_agent: "Mozilla/5.0 Complex Test",
      session_id: "complex_session",
      metadata: %{
        referrer: "google.com",
        campaign: "test_campaign"
      },
      events: for i <- 1..50 do
        %{
          type: Enum.random(["pageview", "click", "scroll", "form", "input"]),
          url: "/page#{i}",
          element: "element_#{i}",
          timestamp: DateTime.utc_now(),
          metadata: %{
            x: Enum.random(1..1000),
            y: Enum.random(1..1000),
            duration: Enum.random(100..5000)
          }
        }
      end
    }
  end

  defp log_benchmark_results(name, results) do
    IO.puts("\n=== #{name} Benchmark ===")
    IO.puts("Target: #{results.target}ms")
    IO.puts("P50: #{Float.round(results.stats.p50, 2)}ms")
    IO.puts("P95: #{Float.round(results.stats.p95, 2)}ms")
    IO.puts("P99: #{Float.round(results.stats.p99, 2)}ms")
    IO.puts("Status: #{if results.passed, do: "✅ PASSED", else: "❌ FAILED"}")
  end

  defp log_pipeline_stats(name, stats) do
    IO.puts("\n=== #{name} Performance ===")
    IO.puts("Min: #{Float.round(stats.min, 2)}ms")
    IO.puts("P50: #{Float.round(stats.p50, 2)}ms")
    IO.puts("P95: #{Float.round(stats.p95, 2)}ms")
    IO.puts("P99: #{Float.round(stats.p99, 2)}ms")
    IO.puts("Max: #{Float.round(stats.max, 2)}ms")
    IO.puts("Avg: #{Float.round(stats.avg, 2)}ms")
  end
end
