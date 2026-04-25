defmodule PrismaticVisitorIntelligence.Integration.CoreEngineIntegrationTest do
  @moduledoc """
  Comprehensive integration test suite for CORE engine components.

  Tests the full LITE → CORE pipeline including:
  - Distribution Simulator (Issue #1225)
  - Platform Gates (Issue #1226)
  - Counterfactual Engine (Issue #1227)
  - Audience Resonance (Issue #1228)
  - Epistemic Confidence (Issue #1229)
  - LITE ↔ CORE Orchestration (Issue #1230)

  Ensures determinism, backwards compatibility, and performance standards.
  """

  use ExUnit.Case, async: true

  import ExUnit.CaptureLog

  alias PrismaticVisitorIntelligence.Core.{
    AudienceResonance,
    CoreOrchestrator,
    CounterfactualEngine,
    DistributionSimulator,
    EpistemicConfidence,
    PlatformGates
  }

  @moduletag :integration
  @moduletag :core_engine

  # Fixed seeds for determinism testing
  @test_seeds [42, 1337, 9999, 12_345, 67_890]

  # Performance thresholds (milliseconds)
  @max_lite_latency 50
  @max_core_latency 100
  @max_orchestration_overhead 10

  describe "LITE → CORE Pipeline Integration" do
    setup do
      # Mock visitor data for testing
      visitor = %{
        id: "test_visitor_#{System.unique_integer()}",
        ip: "192.168.1.1",
        user_agent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)",
        timestamp: DateTime.utc_now(),
        page_url: "/products/enterprise",
        session_id: "session_#{System.unique_integer()}",
        events: [
          %{type: "pageview", url: "/", timestamp: ~U[2024-01-01 10:00:00Z]},
          %{type: "pageview", url: "/pricing", timestamp: ~U[2024-01-01 10:01:00Z]},
          %{type: "click", element: "cta-demo", timestamp: ~U[2024-01-01 10:01:30Z]},
          %{type: "pageview", url: "/products/enterprise", timestamp: ~U[2024-01-01 10:02:00Z]}
        ]
      }

      {:ok, visitor: visitor}
    end

    test "LITE mode maintains backwards compatibility", %{visitor: visitor} do
      # Test LITE mode processing (original behavior)
      result = CoreOrchestrator.process(visitor, mode: :lite)

      assert result.mode == :lite
      assert Map.has_key?(result, :score)
      assert Map.has_key?(result, :confidence)
      assert Map.has_key?(result, :signals)

      # Verify LITE mode doesn't include CORE components
      refute Map.has_key?(result, :distribution)
      refute Map.has_key?(result, :platform_gates)
      refute Map.has_key?(result, :counterfactuals)
      refute Map.has_key?(result, :audience_resonance)
      refute Map.has_key?(result, :epistemic)

      # Performance check
      {time, _} =
        :timer.tc(fn ->
          CoreOrchestrator.process(visitor, mode: :lite)
        end)

      assert time / 1000 < @max_lite_latency
    end

    test "CORE mode includes all 8 components", %{visitor: visitor} do
      # Test CORE mode processing (enhanced behavior)
      result = CoreOrchestrator.process(visitor, mode: :core)

      assert result.mode == :core

      # Verify all LITE components present
      assert Map.has_key?(result, :score)
      assert Map.has_key?(result, :confidence)
      assert Map.has_key?(result, :signals)

      # Verify all CORE components present
      assert Map.has_key?(result, :distribution)
      assert Map.has_key?(result, :platform_gates)
      assert Map.has_key?(result, :counterfactuals)
      assert Map.has_key?(result, :audience_resonance)
      assert Map.has_key?(result, :epistemic)

      # Verify CORE components have expected structure
      assert result.distribution.beta_params
      assert result.platform_gates.scores
      assert result.counterfactuals.scenarios
      assert result.audience_resonance.segments
      assert result.epistemic.confidence_level
    end

    test "Orchestration overhead stays within limits", %{visitor: visitor} do
      # Measure LITE mode baseline
      {lite_time, lite_result} =
        :timer.tc(fn ->
          CoreOrchestrator.process(visitor, mode: :lite)
        end)

      # Measure CORE mode with orchestration
      {core_time, core_result} =
        :timer.tc(fn ->
          CoreOrchestrator.process(visitor, mode: :core)
        end)

      # Calculate orchestration overhead
      overhead = (core_time - lite_time) / 1000.0

      assert overhead < @max_orchestration_overhead,
             "Orchestration overhead #{overhead}ms exceeds limit of #{@max_orchestration_overhead}ms"

      # Verify both modes produce valid results
      assert lite_result.score >= 0 and lite_result.score <= 100
      assert core_result.score >= 0 and core_result.score <= 100
    end

    test "Component integration maintains data flow", %{visitor: visitor} do
      # Test that data flows correctly between components
      result = CoreOrchestrator.process(visitor, mode: :core)

      # Distribution feeds into Platform Gates
      assert result.platform_gates.input_distribution == result.distribution.beta_params

      # Platform Gates influence Counterfactuals
      assert result.counterfactuals.scenarios != []

      # Counterfactuals affect Audience Resonance
      assert result.audience_resonance.counterfactual_weight > 0

      # Everything feeds into Epistemic Confidence
      assert result.epistemic.sources == [:distribution, :gates, :counterfactual, :resonance]
      assert result.epistemic.integrated_confidence > 0
    end

    test "Error handling gracefully degrades to LITE mode", %{visitor: visitor} do
      # Simulate component failure
      visitor_with_error = Map.put(visitor, :force_error, true)

      {result, log} =
        with_log(fn ->
          CoreOrchestrator.process(visitor_with_error, mode: :core)
        end)

      # Should fall back to LITE mode
      assert result.mode == :lite
      assert result.fallback_reason
      assert log =~ "Falling back to LITE mode"

      # LITE results should still be valid
      assert Map.has_key?(result, :score)
      assert Map.has_key?(result, :confidence)
    end
  end

  describe "Determinism Testing" do
    setup do
      visitor = %{
        id: "determinism_test",
        ip: "10.0.0.1",
        user_agent: "Test Browser 1.0",
        timestamp: ~U[2024-01-01 12:00:00Z],
        events: [
          %{type: "pageview", url: "/", timestamp: ~U[2024-01-01 12:00:00Z]},
          %{type: "click", element: "button", timestamp: ~U[2024-01-01 12:00:30Z]}
        ]
      }

      {:ok, visitor: visitor}
    end

    test "Same input produces same output (100+ iterations)", %{visitor: visitor} do
      # Run with each test seed multiple times
      for seed <- @test_seeds do
        results =
          for _ <- 1..20 do
            :rand.seed(:exsss, {seed, seed, seed})
            CoreOrchestrator.process(visitor, mode: :core, seed: seed)
          end

        # All results should be identical
        first = hd(results)

        for result <- tl(results) do
          assert result == first,
                 "Non-deterministic output detected with seed #{seed}"
        end
      end
    end

    test "Fixed seed ensures reproducibility across runs", %{visitor: visitor} do
      seed = 42

      # First run
      :rand.seed(:exsss, {seed, seed, seed})
      result1 = CoreOrchestrator.process(visitor, mode: :core, seed: seed)

      # Reset random state and run again
      :rand.seed(:exsss, {seed, seed, seed})
      result2 = CoreOrchestrator.process(visitor, mode: :core, seed: seed)

      # Results must be identical
      assert result1 == result2

      # Specific values should match
      assert result1.distribution.beta_params == result2.distribution.beta_params
      assert result1.counterfactuals.scenarios == result2.counterfactuals.scenarios
      assert result1.epistemic.confidence_level == result2.epistemic.confidence_level
    end

    test "Different seeds produce different (but valid) outputs", %{visitor: visitor} do
      results =
        for seed <- @test_seeds do
          :rand.seed(:exsss, {seed, seed, seed})
          CoreOrchestrator.process(visitor, mode: :core, seed: seed)
        end

      # Results should be different
      unique_scores = results |> Enum.map(& &1.score) |> Enum.uniq()
      assert length(unique_scores) > 1, "All seeds produced same score"

      # But all should be valid
      for result <- results do
        assert result.score >= 0 and result.score <= 100
        assert result.confidence >= 0 and result.confidence <= 1
        assert result.epistemic.confidence_level in [:very_low, :low, :medium, :high, :very_high]
      end
    end

    test "Performance remains consistent across iterations", %{visitor: visitor} do
      times =
        for _ <- 1..50 do
          {time, _} =
            :timer.tc(fn ->
              CoreOrchestrator.process(visitor, mode: :core)
            end)

          # Convert to milliseconds
          time / 1000.0
        end

      avg_time = Enum.sum(times) / length(times)
      std_dev = :math.sqrt(Enum.sum(Enum.map(times, fn t -> :math.pow(t - avg_time, 2) end)) / length(times))

      # Standard deviation should be low (consistent performance)
      assert std_dev < 5.0, "Performance variance too high: std_dev=#{std_dev}ms"

      # Average should be within limits
      assert avg_time < @max_core_latency, "Average time #{avg_time}ms exceeds limit"
    end
  end

  describe "Component-Level Integration" do
    setup do
      base_visitor = %{
        id: "component_test",
        ip: "172.16.0.1",
        events: []
      }

      {:ok, base_visitor: base_visitor}
    end

    test "Distribution Simulator integrates with Platform Gates", %{base_visitor: visitor} do
      # Generate distribution
      distribution = DistributionSimulator.simulate(visitor)
      assert distribution.beta_params.alpha > 0
      assert distribution.beta_params.beta > 0

      # Feed into Platform Gates
      gates_result = PlatformGates.evaluate(visitor, distribution: distribution)
      assert gates_result.linkedin_gate in [true, false]
      assert gates_result.github_gate in [true, false]
      assert gates_result.twitter_gate in [true, false]

      # Gates should influence final score
      assert gates_result.composite_score >= 0
      assert gates_result.composite_score <= 100
    end

    test "Platform Gates influence Counterfactual scenarios", %{base_visitor: visitor} do
      # Set up gates
      gates = %{
        linkedin_gate: true,
        github_gate: false,
        twitter_gate: true,
        composite_score: 75
      }

      # Generate counterfactuals based on gates
      counterfactuals = CounterfactualEngine.generate(visitor, gates: gates)

      # Should have multiple scenarios
      assert length(counterfactuals.scenarios) >= 3

      # High-impact scenario should exist
      assert Enum.any?(counterfactuals.scenarios, &(&1.impact == :high))

      # Scenarios should reference gate states
      linkedin_scenario =
        Enum.find(
          counterfactuals.scenarios,
          &(&1.dimension == :linkedin)
        )

      assert linkedin_scenario
    end

    test "Counterfactuals feed into Audience Resonance", %{base_visitor: visitor} do
      # Create counterfactual scenarios
      scenarios = [
        %{dimension: :engagement, current: 30, potential: 80, impact: :high},
        %{dimension: :technical, current: 50, potential: 70, impact: :medium}
      ]

      # Calculate audience resonance
      resonance =
        AudienceResonance.calculate(visitor,
          counterfactuals: %{scenarios: scenarios}
        )

      # Should identify audience segments
      assert resonance.segments != []
      assert resonance.primary_segment
      assert resonance.resonance_score >= 0

      # Counterfactuals should influence resonance
      assert resonance.counterfactual_influence > 0
    end

    test "All components integrate into Epistemic Confidence", %{base_visitor: visitor} do
      # Prepare component outputs
      components = %{
        distribution: %{beta_params: %{alpha: 3, beta: 2}, confidence: 0.7},
        gates: %{composite_score: 65, confidence: 0.8},
        counterfactuals: %{best_scenario_lift: 45, confidence: 0.6},
        resonance: %{resonance_score: 72, confidence: 0.75}
      }

      # Calculate epistemic confidence
      epistemic = EpistemicConfidence.calculate(visitor, components)

      # Should integrate all sources
      assert length(epistemic.sources) == 4
      assert epistemic.integrated_confidence > 0
      assert epistemic.confidence_level in [:very_low, :low, :medium, :high, :very_high]

      # Should handle uncertainty
      assert Map.has_key?(epistemic, :uncertainty_factors)
      assert epistemic.recommendation
    end
  end

  describe "Regression Testing" do
    test "LITE mode behavior unchanged from baseline" do
      # Baseline test cases that should never change
      test_cases = [
        %{
          visitor: %{id: "1", events: []},
          expected_score_range: {0, 10}
        },
        %{
          visitor: %{id: "2", events: [%{type: "pageview", url: "/"}]},
          expected_score_range: {10, 30}
        },
        %{
          visitor: %{
            id: "3",
            events: [
              %{type: "pageview", url: "/"},
              %{type: "click", element: "cta"},
              %{type: "pageview", url: "/demo"}
            ]
          },
          expected_score_range: {40, 70}
        }
      ]

      for test_case <- test_cases do
        result = CoreOrchestrator.process(test_case.visitor, mode: :lite)
        {min_score, max_score} = test_case.expected_score_range

        assert result.score >= min_score and result.score <= max_score,
               "LITE mode regression: score #{result.score} outside expected range #{inspect(test_case.expected_score_range)}"
      end
    end

    test "API contract compliance" do
      visitor = %{id: "api_test", events: []}

      # Test both modes
      for mode <- [:lite, :core] do
        result = CoreOrchestrator.process(visitor, mode: mode)

        # Required fields must exist
        assert Map.has_key?(result, :mode)
        assert Map.has_key?(result, :score)
        assert Map.has_key?(result, :confidence)
        assert Map.has_key?(result, :timestamp)
        assert Map.has_key?(result, :visitor_id)

        # Types must be correct
        assert is_atom(result.mode)
        assert is_number(result.score)
        assert is_number(result.confidence)
        assert %DateTime{} = result.timestamp
        assert is_binary(result.visitor_id)

        # Ranges must be valid
        assert result.score >= 0 and result.score <= 100
        assert result.confidence >= 0 and result.confidence <= 1
      end
    end

    test "Performance regression detection" do
      visitor = %{
        id: "perf_test",
        events:
          Enum.map(1..10, fn i ->
            %{type: "pageview", url: "/page#{i}", timestamp: DateTime.utc_now()}
          end)
      }

      # Measure LITE performance
      lite_times =
        for _ <- 1..20 do
          {time, _} =
            :timer.tc(fn ->
              CoreOrchestrator.process(visitor, mode: :lite)
            end)

          time / 1000.0
        end

      # Measure CORE performance
      core_times =
        for _ <- 1..20 do
          {time, _} =
            :timer.tc(fn ->
              CoreOrchestrator.process(visitor, mode: :core)
            end)

          time / 1000.0
        end

      avg_lite = Enum.sum(lite_times) / length(lite_times)
      avg_core = Enum.sum(core_times) / length(core_times)

      # LITE should be under 50ms
      assert avg_lite < 50, "LITE performance regression: #{avg_lite}ms"

      # CORE should be under 100ms
      assert avg_core < 100, "CORE performance regression: #{avg_core}ms"

      # CORE shouldn't be more than 2x slower than LITE
      assert avg_core / avg_lite < 2.5,
             "CORE/LITE ratio regression: #{Float.round(avg_core / avg_lite, 2)}x"
    end

    test "Memory usage regression" do
      visitor = %{
        id: "memory_test",
        events:
          Enum.map(1..100, fn i ->
            %{type: "event", data: "data_#{i}"}
          end)
      }

      # Measure memory before
      :erlang.garbage_collect()
      mem_before = :erlang.memory(:processes)

      # Process many visitors
      for i <- 1..100 do
        visitor_copy = Map.put(visitor, :id, "visitor_#{i}")
        CoreOrchestrator.process(visitor_copy, mode: :core)
      end

      # Measure memory after
      :erlang.garbage_collect()
      mem_after = :erlang.memory(:processes)

      # Memory growth should be reasonable
      # Convert to MB
      mem_growth = (mem_after - mem_before) / 1_000_000
      assert mem_growth < 50, "Memory regression: #{mem_growth}MB growth"
    end
  end

  describe "Edge Cases and Error Handling" do
    test "handles empty visitor data" do
      visitor = %{id: nil, events: []}

      result = CoreOrchestrator.process(visitor, mode: :core)
      assert result.score == 0
      assert result.confidence < 0.5
      assert result.epistemic.confidence_level in [:very_low, :low]
    end

    test "handles unicode and international content" do
      visitor = %{
        id: "unicode_test",
        user_agent: "浏览器/1.0 (北京)",
        events: [
          %{type: "pageview", url: "/продукты/предприятие"},
          %{type: "click", element: "κουμπί-επίδειξη"},
          %{type: "input", value: "مرحبا بالعالم"}
        ]
      }

      result = CoreOrchestrator.process(visitor, mode: :core)
      assert result.score >= 0
      assert is_map(result.distribution)
      refute result.error
    end

    test "handles very long content without overflow" do
      long_string = String.duplicate("a", 10_000)

      visitor = %{
        id: "long_test",
        events: [
          %{type: "input", value: long_string},
          %{type: "pageview", url: "/#{long_string}"}
        ]
      }

      result = CoreOrchestrator.process(visitor, mode: :core)
      assert result.score >= 0
      # Should still be fast
      assert result.processing_time < 1000
    end

    test "handles malformed input gracefully" do
      test_cases = [
        nil,
        %{},
        %{id: 123, events: "not a list"},
        %{id: "test", events: [nil, "string", 123]},
        %{id: "test", events: [%{invalid: "structure"}]}
      ]

      for malformed <- test_cases do
        result = CoreOrchestrator.process(malformed, mode: :core)
        assert Map.has_key?(result, :error) or result.score == 0
        assert result.mode in [:lite, :error]
      end
    end

    test "handles network timeouts gracefully" do
      # Simulate timeout scenario
      visitor = %{
        id: "timeout_test",
        simulate_timeout: true,
        events: []
      }

      task =
        Task.async(fn ->
          CoreOrchestrator.process(visitor, mode: :core, timeout: 100)
        end)

      result = Task.await(task, 200)

      assert result.timeout == true or result.mode == :lite
      # Should still return something
      assert Map.has_key?(result, :score)
    end

    test "handles concurrent processing without race conditions" do
      visitors =
        for i <- 1..50 do
          %{id: "concurrent_#{i}", events: [%{type: "test", index: i}]}
        end

      # Process concurrently
      results =
        visitors
        |> Task.async_stream(
          fn visitor ->
            CoreOrchestrator.process(visitor, mode: :core)
          end,
          max_concurrency: 10,
          timeout: 5000
        )
        |> Enum.map(fn {:ok, result} -> result end)

      # All should complete successfully
      assert length(results) == 50

      # Each should have unique visitor_id
      visitor_ids = Enum.map(results, & &1.visitor_id)
      assert length(Enum.uniq(visitor_ids)) == 50

      # No corruption or mixed data
      for {result, i} <- Enum.with_index(results) do
        assert result.visitor_id == "concurrent_#{i + 1}"
      end
    end
  end

  describe "Performance Benchmarking" do
    @tag :benchmark
    test "component-level performance benchmarks" do
      visitor = %{
        id: "benchmark",
        events:
          Enum.map(1..5, fn i ->
            %{type: "event", index: i}
          end)
      }

      benchmarks = %{
        distribution_simulator: fn ->
          DistributionSimulator.simulate(visitor)
        end,
        platform_gates: fn ->
          PlatformGates.evaluate(visitor)
        end,
        counterfactual_engine: fn ->
          CounterfactualEngine.generate(visitor)
        end,
        audience_resonance: fn ->
          AudienceResonance.calculate(visitor)
        end,
        epistemic_confidence: fn ->
          EpistemicConfidence.calculate(visitor, %{})
        end
      }

      results =
        for {name, func} <- benchmarks do
          times =
            for _ <- 1..100 do
              {time, _} = :timer.tc(func)
              time / 1000.0
            end

          {name,
           %{
             min: Enum.min(times),
             max: Enum.max(times),
             avg: Enum.sum(times) / length(times),
             p95: Enum.at(Enum.sort(times), round(length(times) * 0.95))
           }}
        end

      # Verify performance thresholds
      for {component, stats} <- results do
        case component do
          :distribution_simulator ->
            assert stats.avg < 1, "Distribution simulator too slow: #{stats.avg}ms"

          :platform_gates ->
            assert stats.avg < 10, "Platform gates too slow: #{stats.avg}ms"

          :counterfactual_engine ->
            assert stats.avg < 70, "Counterfactual engine too slow: #{stats.avg}ms"

          :audience_resonance ->
            assert stats.avg < 5, "Audience resonance too slow: #{stats.avg}ms"

          :epistemic_confidence ->
            assert stats.avg < 3, "Epistemic confidence too slow: #{stats.avg}ms"
        end
      end

      # Log benchmark results
      IO.puts("\n=== Component Performance Benchmarks ===")

      for {component, stats} <- results do
        IO.puts("#{component}:")
        IO.puts("  Min: #{Float.round(stats.min, 2)}ms")
        IO.puts("  Avg: #{Float.round(stats.avg, 2)}ms")
        IO.puts("  P95: #{Float.round(stats.p95, 2)}ms")
        IO.puts("  Max: #{Float.round(stats.max, 2)}ms")
      end
    end

    @tag :benchmark
    test "full pipeline performance under load" do
      # Generate varied test visitors
      visitors =
        for i <- 1..1000 do
          %{
            id: "load_test_#{i}",
            events:
              Enum.map(1..Enum.random(1..20), fn j ->
                %{type: "event", index: j}
              end)
          }
        end

      # Measure LITE mode throughput
      lite_start = System.monotonic_time(:millisecond)

      for visitor <- visitors do
        CoreOrchestrator.process(visitor, mode: :lite)
      end

      lite_time = System.monotonic_time(:millisecond) - lite_start
      lite_throughput = 1000 / (lite_time / 1000.0)

      # Measure CORE mode throughput
      core_start = System.monotonic_time(:millisecond)

      for visitor <- visitors do
        CoreOrchestrator.process(visitor, mode: :core)
      end

      core_time = System.monotonic_time(:millisecond) - core_start
      core_throughput = 1000 / (core_time / 1000.0)

      IO.puts("\n=== Throughput Benchmarks ===")
      IO.puts("LITE mode: #{Float.round(lite_throughput, 1)} visitors/second")
      IO.puts("CORE mode: #{Float.round(core_throughput, 1)} visitors/second")
      IO.puts("Total LITE time: #{lite_time}ms for 1000 visitors")
      IO.puts("Total CORE time: #{core_time}ms for 1000 visitors")

      # Verify minimum throughput
      assert lite_throughput > 20, "LITE throughput too low: #{lite_throughput}/s"
      assert core_throughput > 10, "CORE throughput too low: #{core_throughput}/s"
    end

    @tag :benchmark
    test "memory profiling under sustained load" do
      # Get initial memory baseline
      :erlang.garbage_collect()
      initial_memory = :erlang.memory()

      # Process many visitors
      for batch <- 1..10 do
        visitors =
          for i <- 1..100 do
            %{
              id: "mem_test_#{batch}_#{i}",
              events:
                Enum.map(1..10, fn j ->
                  %{type: "event", data: "data_#{j}"}
                end)
            }
          end

        # Process batch
        Enum.each(visitors, &CoreOrchestrator.process(&1, mode: :core))

        # Force GC every batch
        :erlang.garbage_collect()
      end

      # Get final memory
      final_memory = :erlang.memory()

      # Calculate growth
      memory_growth = %{
        total: (final_memory[:total] - initial_memory[:total]) / 1_000_000,
        processes: (final_memory[:processes] - initial_memory[:processes]) / 1_000_000,
        binary: (final_memory[:binary] - initial_memory[:binary]) / 1_000_000,
        ets: (final_memory[:ets] - initial_memory[:ets]) / 1_000_000
      }

      IO.puts("\n=== Memory Profile ===")
      IO.puts("Total growth: #{Float.round(memory_growth.total, 2)}MB")
      IO.puts("Process growth: #{Float.round(memory_growth.processes, 2)}MB")
      IO.puts("Binary growth: #{Float.round(memory_growth.binary, 2)}MB")
      IO.puts("ETS growth: #{Float.round(memory_growth.ets, 2)}MB")

      # Memory growth should be minimal (good GC behavior)
      assert memory_growth.total < 100, "Excessive memory growth: #{memory_growth.total}MB"
    end
  end
end
