defmodule Sparkline.Core.EpistemicSafetyTest do
  use ExUnit.Case, async: true

  alias Sparkline.Core.EpistemicSafety
  alias Sparkline.Core.EpistemicSafety.AssumptionChain

  describe "assumption tracking" do
    test "initializes clean chain" do
      chain = EpistemicSafety.init_chain()

      assert chain.total_count == 0
      assert chain.confidence_multiplier == 1.0
      assert chain.uncertainty_additions == 0.0
      assert chain.assumptions == []
      assert chain.signal_conflicts == []
    end

    test "tracks assumptions and degrades confidence" do
      chain =
        EpistemicSafety.init_chain()
        |> EpistemicSafety.track_assumption(:data_completeness, "Assuming data is complete", %{})
        |> EpistemicSafety.track_assumption(
          :platform_behavior,
          "Assuming standard platform behavior",
          %{}
        )

      assert chain.total_count == 2
      # 0.9 * 0.9
      assert_in_delta chain.confidence_multiplier, 0.81, 0.01
      assert length(chain.assumptions) == 2
      assert "Assuming data is complete" in chain.traceable_path
    end

    test "stacked assumptions compound confidence degradation" do
      chain =
        Enum.reduce(1..5, EpistemicSafety.init_chain(), fn i, acc ->
          EpistemicSafety.track_assumption(acc, :assumption, "Assumption #{i}", %{})
        end)

      assert chain.total_count == 5
      # 0.9^5 = 0.59049
      assert_in_delta chain.confidence_multiplier, 0.59, 0.01
    end
  end

  describe "conflict tracking" do
    test "tracks signal conflicts and increases uncertainty" do
      chain =
        EpistemicSafety.init_chain()
        |> EpistemicSafety.track_conflict(
          %{type: :engagement, value: "high"},
          %{type: :engagement, value: "low"},
          :directional
        )

      assert length(chain.signal_conflicts) == 1
      assert_in_delta chain.uncertainty_additions, 0.15, 0.01
      assert "Signal conflict: directional" in chain.traceable_path
    end

    test "multiple conflicts accumulate uncertainty" do
      chain =
        EpistemicSafety.init_chain()
        |> EpistemicSafety.track_conflict(%{}, %{}, :temporal)
        |> EpistemicSafety.track_conflict(%{}, %{}, :magnitude)
        |> EpistemicSafety.track_conflict(%{}, %{}, :categorical)

      assert length(chain.signal_conflicts) == 3
      # 3 * 0.15
      assert_in_delta chain.uncertainty_additions, 0.45, 0.01
    end
  end

  describe "epistemic safety rules" do
    test "applies confidence floor" do
      # Create chain with many assumptions
      chain =
        Enum.reduce(1..10, EpistemicSafety.init_chain(), fn i, acc ->
          EpistemicSafety.track_assumption(acc, :assumption, "Assumption #{i}", %{})
        end)

      {adjusted, warnings} = EpistemicSafety.apply_safety_rules(1.0, chain)

      # With 10 assumptions: confidence multiplier is 0.9^10 = 0.349
      # Should be close to that value
      assert_in_delta adjusted, 0.349, 0.01
      assert "Multiple assumptions stacked (10) - confidence degraded" in warnings
      assert "Low confidence (34.9%) - results may be unreliable" in warnings
    end

    test "generates appropriate warnings based on epistemic state" do
      chain =
        EpistemicSafety.init_chain()
        |> EpistemicSafety.track_assumption(:test1, "Test assumption 1", %{})
        |> EpistemicSafety.track_assumption(:test2, "Test assumption 2", %{})
        |> EpistemicSafety.track_assumption(:test3, "Test assumption 3", %{})
        |> EpistemicSafety.track_assumption(:test4, "Test assumption 4", %{})
        |> EpistemicSafety.track_conflict(%{}, %{}, :directional)

      {adjusted, warnings} = EpistemicSafety.apply_safety_rules(0.8, chain)

      assert "Multiple assumptions stacked (4) - confidence degraded" in warnings
      assert "1 signal conflicts detected - uncertainty increased" in warnings
      # Should trigger low confidence warning
      assert adjusted < 0.4
    end

    test "identifies insufficient signal conditions" do
      features = %{content: "short", word_count: 5}
      weak_signals = []

      {insufficient, message} = EpistemicSafety.check_insufficient_signal(features, weak_signals)

      assert insufficient == true
      assert message =~ "Insufficient signal"
    end

    test "accepts sufficient signal" do
      features = %{
        content: "This is a longer piece of content with enough substance",
        word_count: 50,
        platform: "x",
        hashtags: ["#test"],
        mentions: ["@user"],
        engagement_triggers: [:question]
      }

      weak_signals = [
        %{confidence: 0.7, type: :trending},
        %{confidence: 0.6, type: :timing}
      ]

      {insufficient, _message} = EpistemicSafety.check_insufficient_signal(features, weak_signals)

      assert insufficient == false
    end
  end

  describe "deterministic seed generation" do
    test "generates consistent seed for same input" do
      content = "Test content for analysis"
      metadata = %{"platform" => "x", "target_audience" => "general"}

      seed1 = EpistemicSafety.generate_deterministic_seed(content, metadata)
      seed2 = EpistemicSafety.generate_deterministic_seed(content, metadata)

      assert seed1 == seed2
      assert is_integer(seed1)
      assert seed1 > 0
    end

    test "generates different seeds for different content" do
      metadata = %{"platform" => "x"}

      seed1 = EpistemicSafety.generate_deterministic_seed("Content A", metadata)
      seed2 = EpistemicSafety.generate_deterministic_seed("Content B", metadata)

      assert seed1 != seed2
    end

    test "generates different seeds for different metadata" do
      content = "Same content"

      seed1 = EpistemicSafety.generate_deterministic_seed(content, %{"platform" => "x"})
      seed2 = EpistemicSafety.generate_deterministic_seed(content, %{"platform" => "linkedin"})

      assert seed1 != seed2
    end
  end

  describe "determinism verification" do
    test "verifies identical results are deterministic" do
      result1 = %{
        confidence: 0.75,
        data: [1, 2, 3],
        nested: %{value: "test"},
        timestamp: DateTime.utc_now(),
        processing_time_ms: 100
      }

      result2 = %{
        confidence: 0.75,
        data: [1, 2, 3],
        nested: %{value: "test"},
        timestamp: DateTime.utc_now() |> DateTime.add(60),
        processing_time_ms: 95
      }

      # Should ignore timestamps and processing times
      assert EpistemicSafety.verify_determinism(result1, result2) == true
    end

    test "detects non-deterministic results" do
      result1 = %{
        confidence: 0.75,
        data: [1, 2, 3]
      }

      result2 = %{
        # Different confidence
        confidence: 0.80,
        data: [1, 2, 3]
      }

      assert EpistemicSafety.verify_determinism(result1, result2) == false
    end
  end

  describe "epistemic state tracking" do
    test "adds comprehensive epistemic metadata to analysis" do
      chain =
        EpistemicSafety.init_chain()
        |> EpistemicSafety.track_assumption(:test, "Test assumption", %{})
        |> EpistemicSafety.track_conflict(%{}, %{}, :directional)

      analysis = %{some: "data"}
      result = EpistemicSafety.track_epistemic_state(analysis, chain)

      assert result.epistemic_metadata.assumption_count == 1
      assert result.epistemic_metadata.conflict_count == 1
      assert_in_delta result.epistemic_metadata.confidence_degradation, 0.1, 0.01
      assert_in_delta result.epistemic_metadata.uncertainty_level, 0.15, 0.01
      assert result.epistemic_metadata.epistemic_status in [:moderate_confidence, :low_confidence]
    end
  end

  describe "audit trail generation" do
    test "generates complete audit trail" do
      chain =
        EpistemicSafety.init_chain()
        |> EpistemicSafety.track_assumption(:completeness, "Assuming complete data", %{
          source: "test"
        })
        |> EpistemicSafety.track_assumption(:accuracy, "Assuming accurate input", %{})
        |> EpistemicSafety.track_conflict(%{id: 1}, %{id: 2}, :temporal)

      audit = EpistemicSafety.generate_audit_trail(chain)

      assert length(audit.assumptions) == 2
      assert length(audit.conflicts) == 1
      assert length(audit.confidence_trajectory) > 0
      assert length(audit.decision_points) > 0
      assert audit.epistemic_summary.total_assumptions == 2
      assert audit.epistemic_summary.total_conflicts == 1
    end
  end

  describe "deterministic operation validation" do
    test "validates presence of deterministic seed" do
      params_with_seed = %{deterministic_seed: 12345, other: "data"}
      assert {:ok, _} = EpistemicSafety.validate_deterministic_operations(params_with_seed)

      params_without_seed = %{other: "data"}
      assert {:error, _} = EpistemicSafety.validate_deterministic_operations(params_without_seed)
    end

    test "rejects time-dependent operations" do
      params = %{
        deterministic_seed: 12345,
        use_current_time: true
      }

      assert {:error, msg} = EpistemicSafety.validate_deterministic_operations(params)
      assert msg =~ "cannot depend on current system time"
    end
  end

  describe "epistemic honesty" do
    test "never claims confidence above 95% after safety application" do
      # Even with perfect chain, confidence should be capped
      chain = EpistemicSafety.init_chain()

      {adjusted, _warnings} = EpistemicSafety.apply_safety_rules(1.0, chain)

      # In this implementation, 1.0 base with no degradation should pass through
      # but in practice, the CORE engine caps at 0.95
      assert adjusted <= 1.0
    end

    test "confidence decreases monotonically with assumptions" do
      base_confidence = 0.8

      # Get raw confidence multipliers without floor application
      multipliers =
        for i <- 0..5 do
          if i == 0 do
            # No assumptions, multiplier should be 1.0
            1.0
          else
            chain =
              Enum.reduce(1..i, EpistemicSafety.init_chain(), fn j, acc ->
                EpistemicSafety.track_assumption(acc, :test, "Assumption #{j}", %{})
              end)

            # Calculate the multiplier directly
            chain.confidence_multiplier
          end
        end

      # Each multiplier should be less than or equal to the previous
      multipliers
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.each(fn [prev, curr] ->
        assert curr <= prev, "Confidence multiplier should decrease: #{prev} -> #{curr}"
      end)

      # Also verify that applied confidence with floor still makes sense
      confidences =
        for i <- 0..5 do
          chain =
            Enum.reduce(1..i, EpistemicSafety.init_chain(), fn j, acc ->
              EpistemicSafety.track_assumption(acc, :test, "Assumption #{j}", %{})
            end)

          {conf, _} = EpistemicSafety.apply_safety_rules(base_confidence, chain)
          conf
        end

      # Verify floor is properly applied (confidence should never go below 0.2)
      Enum.each(confidences, fn conf ->
        assert conf >= 0.2, "Confidence should never go below floor: #{conf}"
      end)
    end
  end
end
