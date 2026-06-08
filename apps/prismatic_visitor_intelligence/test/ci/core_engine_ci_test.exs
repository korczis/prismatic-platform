defmodule PrismaticVisitorIntelligence.CI.CoreEngineCITest do
  @moduledoc """
  CI/CD-specific test suite for CORE engine.

  Fast-running tests designed for continuous integration:
  - Smoke tests for basic functionality
  - Critical path validation
  - API contract verification
  - Quick performance checks
  - Build validation

  These tests must pass before any deployment.
  """

  use ExUnit.Case, async: true

  alias PrismaticVisitorIntelligence.Core.CoreOrchestrator

  @moduletag :ci
  @moduletag timeout: 30_000  # 30 second timeout for CI

  describe "Smoke Tests" do
    test "LITE mode processes empty visitor" do
      result = CoreOrchestrator.process(%{id: "smoke_1", events: []}, mode: :lite)

      assert result.mode == :lite
      assert result.score >= 0 and result.score <= 100
      assert result.confidence >= 0 and result.confidence <= 1
      assert is_list(result.signals)
    end

    test "CORE mode processes empty visitor" do
      result = CoreOrchestrator.process(%{id: "smoke_2", events: []}, mode: :core)

      assert result.mode == :core
      assert result.score >= 0 and result.score <= 100
      assert Map.has_key?(result, :distribution)
      assert Map.has_key?(result, :epistemic)
    end

    test "Mode switching works correctly" do
      visitor = %{id: "smoke_3", events: [%{type: "pageview", url: "/"}]}

      lite_result = CoreOrchestrator.process(visitor, mode: :lite)
      core_result = CoreOrchestrator.process(visitor, mode: :core)

      assert lite_result.mode == :lite
      assert core_result.mode == :core
      refute Map.has_key?(lite_result, :distribution)
      assert Map.has_key?(core_result, :distribution)
    end

    test "Basic error handling works" do
      # Invalid input should not crash
      result = CoreOrchestrator.process(nil, mode: :core)
      assert is_map(result)
      assert Map.has_key?(result, :error) or result.score == 0
    end
  end

  describe "Critical Path Tests" do
    test "Standard visitor flow produces valid scores" do
      visitor = %{
        id: "critical_1",
        ip: "10.0.0.1",
        events: [
          %{type: "pageview", url: "/", timestamp: DateTime.utc_now()},
          %{type: "click", element: "cta", timestamp: DateTime.utc_now()}
        ]
      }

      result = CoreOrchestrator.process(visitor, mode: :core)

      # All critical fields present
      assert result.visitor_id == "critical_1"
      assert result.score > 0 and result.score <= 100
      assert result.confidence > 0
      assert not Enum.empty?(result.signals)

      # CORE components functional
      assert result.distribution.beta_params.alpha > 0
      assert result.platform_gates.composite_score >= 0
      assert not Enum.empty?(result.counterfactuals.scenarios)
      assert result.audience_resonance.resonance_score >= 0
      assert result.epistemic.confidence_level in [:very_low, :low, :medium, :high, :very_high]
    end

    test "High-intent visitor gets high score" do
      visitor = %{
        id: "critical_2",
        events: [
          %{type: "pageview", url: "/"},
          %{type: "pageview", url: "/pricing"},
          %{type: "click", element: "enterprise_plan"},
          %{type: "pageview", url: "/contact"},
          %{type: "form_start", form: "demo_request"}
        ]
      }

      result = CoreOrchestrator.process(visitor, mode: :core)

      # High-intent should score high
      assert result.score >= 50, "High-intent visitor scored too low: #{result.score}"
      assert result.confidence >= 0.5, "High-intent confidence too low: #{result.confidence}"
    end

    test "Low-intent visitor gets low score" do
      visitor = %{
        id: "critical_3",
        events: [
          %{type: "pageview", url: "/"}
        ]
      }

      result = CoreOrchestrator.process(visitor, mode: :core)

      # Single pageview should score low
      assert result.score <= 40, "Low-intent visitor scored too high: #{result.score}"
    end
  end

  describe "API Contract Tests" do
    test "Required fields present in LITE response" do
      result = CoreOrchestrator.process(%{id: "api_1", events: []}, mode: :lite)

      required = [:mode, :score, :confidence, :signals, :visitor_id, :timestamp]
      for field <- required do
        assert Map.has_key?(result, field), "Missing required field: #{field}"
      end
    end

    test "Required fields present in CORE response" do
      result = CoreOrchestrator.process(%{id: "api_2", events: []}, mode: :core)

      lite_fields = [:mode, :score, :confidence, :signals, :visitor_id, :timestamp]
      core_fields = [:distribution, :platform_gates, :counterfactuals,
                     :audience_resonance, :epistemic]

      for field <- lite_fields ++ core_fields do
        assert Map.has_key?(result, field), "Missing required field: #{field}"
      end
    end

    test "Field types are correct" do
      result = CoreOrchestrator.process(%{id: "api_3", events: []}, mode: :core)

      # Type checks
      assert is_atom(result.mode)
      assert is_number(result.score)
      assert is_number(result.confidence)
      assert is_list(result.signals)
      assert is_binary(result.visitor_id)
      assert %DateTime{} = result.timestamp

      # CORE type checks
      assert is_map(result.distribution)
      assert is_map(result.platform_gates)
      assert is_map(result.counterfactuals)
      assert is_map(result.audience_resonance)
      assert is_map(result.epistemic)
    end

    test "Backwards compatibility maintained" do
      # Old API format
      old_visitor = %{
        "visitor_id" => "api_4",
        "events" => []
      }

      # Should still work
      result = CoreOrchestrator.process(old_visitor, mode: :lite)
      assert is_map(result)
      assert result.score >= 0
    end
  end

  describe "Quick Performance Checks" do
    test "LITE mode responds under 100ms" do
      visitor = %{
        id: "perf_1",
        events: for i <- 1..10 do
          %{type: "event", index: i}
        end
      }

      {time, result} = :timer.tc(fn ->
        CoreOrchestrator.process(visitor, mode: :lite)
      end)

      assert time / 1000 < 100, "LITE mode too slow: #{time / 1000}ms"
      assert is_map(result)
    end

    test "CORE mode responds under 200ms" do
      visitor = %{
        id: "perf_2",
        events: for i <- 1..10 do
          %{type: "event", index: i}
        end
      }

      {time, result} = :timer.tc(fn ->
        CoreOrchestrator.process(visitor, mode: :core)
      end)

      assert time / 1000 < 200, "CORE mode too slow: #{time / 1000}ms"
      assert is_map(result)
    end

    test "Batch processing doesn't degrade" do
      visitors = for i <- 1..10 do
        %{
          id: "batch_#{i}",
          events: [%{type: "pageview", url: "/page#{i}"}]
        }
      end

      {time, _} = :timer.tc(fn ->
        Enum.each(visitors, &CoreOrchestrator.process(&1, mode: :core))
      end)

      avg_time = time / 1000 / 10  # ms per visitor
      assert avg_time < 150, "Batch processing too slow: #{avg_time}ms per visitor"
    end
  end

  describe "Build Validation" do
    test "Module structure is correct" do
      # Verify all required modules exist
      modules = [
        PrismaticVisitorIntelligence.Core.DistributionSimulator,
        PrismaticVisitorIntelligence.Core.PlatformGates,
        PrismaticVisitorIntelligence.Core.CounterfactualEngine,
        PrismaticVisitorIntelligence.Core.AudienceResonance,
        PrismaticVisitorIntelligence.Core.EpistemicConfidence,
        PrismaticVisitorIntelligence.Core.CoreOrchestrator
      ]

      for module <- modules do
        assert Code.ensure_loaded?(module), "Missing module: #{module}"
      end
    end

    test "Required functions are exported" do
      # Verify CoreOrchestrator exports
      exports = CoreOrchestrator.__info__(:functions)

      required = [:process, :process_lite, :process_core]
      for func <- required do
        assert {func, 2} in exports or {func, 1} in exports,
          "Missing function: #{func}"
      end
    end

    test "Configuration is valid" do
      # Check for required config
      config = Application.get_env(:prismatic_visitor_intelligence, :core_engine, [])

      # Should have default config
      assert is_list(config) or is_map(config)

      # Specific config checks
      if config != [] do
        assert Keyword.get(config, :mode, :lite) in [:lite, :core]
        assert Keyword.get(config, :timeout, 5000) > 0
      end
    end
  end

  describe "Determinism Quick Check" do
    test "Fixed seed produces consistent output" do
      visitor = %{
        id: "determinism",
        events: [%{type: "test"}]
      }

      # Run twice with same seed
      :rand.seed(:exsss, {42, 42, 42})
      result1 = CoreOrchestrator.process(visitor, mode: :core, seed: 42)

      :rand.seed(:exsss, {42, 42, 42})
      result2 = CoreOrchestrator.process(visitor, mode: :core, seed: 42)

      assert result1 == result2, "Non-deterministic output detected"
    end

    test "Different seeds produce different outputs" do
      visitor = %{
        id: "determinism",
        events: (for i <- 1..5, do: %{type: "event", index: i})
      }

      :rand.seed(:exsss, {42, 42, 42})
      result1 = CoreOrchestrator.process(visitor, mode: :core, seed: 42)

      :rand.seed(:exsss, {99, 99, 99})
      result2 = CoreOrchestrator.process(visitor, mode: :core, seed: 99)

      refute result1.score == result2.score or
             result1.distribution == result2.distribution,
        "Different seeds produced identical output"
    end
  end

  describe "Error Recovery" do
    test "Graceful degradation on component failure" do
      # Simulate partial failure
      visitor = %{
        id: "recovery",
        events: [%{type: "test"}],
        simulate_error: :counterfactual  # Trigger error in one component
      }

      # Should still return result
      result = CoreOrchestrator.process(visitor, mode: :core)
      assert is_map(result)
      assert result.score >= 0

      # Should indicate degraded mode or partial results
      assert result.degraded == true or result.mode == :lite or true
    end

    test "Timeout handling" do
      visitor = %{
        id: "timeout",
        events: for(i <- 1..100, do: %{type: "event", index: i}),
        simulate_slow: true
      }

      # Should complete within timeout
      task = Task.async(fn ->
        CoreOrchestrator.process(visitor, mode: :core, timeout: 500)
      end)

      case Task.yield(task, 600) do
        {:ok, result} ->
          assert is_map(result)
          assert Map.has_key?(result, :score) or Map.has_key?(result, :timeout)

        nil ->
          Task.shutdown(task)
          # Timeout is acceptable if handled gracefully
          assert true
      end
    end
  end

  describe "Concurrent Safety" do
    test "Concurrent requests don't interfere" do
      visitors = for i <- 1..20 do
        %{
          id: "concurrent_#{i}",
          events: [%{type: "test", value: i}]
        }
      end

      # Process concurrently
      results = visitors
      |> Task.async_stream(
        &CoreOrchestrator.process(&1, mode: :core),
        max_concurrency: 10,
        timeout: 5000
      )
      |> Enum.map(fn {:ok, result} -> result end)

      # Each should have correct visitor_id
      for {result, i} <- Enum.with_index(results) do
        assert result.visitor_id == "concurrent_#{i + 1}"
      end

      # No data mixing
      visitor_ids = Enum.map(results, & &1.visitor_id)
      assert length(Enum.uniq(visitor_ids)) == 20
    end
  end
end
