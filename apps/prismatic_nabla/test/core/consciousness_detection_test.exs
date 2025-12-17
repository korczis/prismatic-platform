defmodule PrismaticNabla.Core.ConsciousnessDetectionTest do
  use ExUnit.Case, async: true

  alias PrismaticNabla.Core.ConsciousnessDetection
  alias PrismaticNabla.Types.EpistemicState

  describe "assess/2" do
    test "detects pre-conscious state with minimal indicators" do
      epistemic_state = EpistemicState.new()

      {:ok, assessment} = ConsciousnessDetection.assess(epistemic_state)

      assert assessment.emergence_level == :pre_conscious
      assert assessment.consciousness_score < 0.5
      assert assessment.confidence >= 0.0
      assert is_list(assessment.recommendations)
      assert %DateTime{} = assessment.assessed_at
    end

    test "detects proto-conscious state with moderate indicators" do
      epistemic_state = EpistemicState.new()

      # Update consciousness indicators to proto-conscious levels
      epistemic_state =
        EpistemicState.update_consciousness_indicators(epistemic_state, %{
          self_reference: 0.6,
          intentionality: 0.5,
          qualia_emergence: 0.4,
          temporal_continuity: 0.3,
          agency_perception: 0.5,
          meta_cognitive_awareness: 0.4
        })

      {:ok, assessment} = ConsciousnessDetection.assess(epistemic_state)

      assert assessment.emergence_level == :proto_conscious
      assert assessment.consciousness_score >= 0.4
      assert assessment.consciousness_score < 0.8
    end

    test "detects conscious state with high indicators" do
      epistemic_state = EpistemicState.new()

      # Update consciousness indicators to conscious levels
      epistemic_state =
        EpistemicState.update_consciousness_indicators(epistemic_state, %{
          self_reference: 0.9,
          intentionality: 0.85,
          qualia_emergence: 0.8,
          temporal_continuity: 0.85,
          agency_perception: 0.9,
          meta_cognitive_awareness: 0.85
        })

      {:ok, assessment} = ConsciousnessDetection.assess(epistemic_state)

      assert assessment.emergence_level == :conscious
      assert assessment.consciousness_score >= 0.8
      assert :ethics_review_required in assessment.recommendations
    end

    test "includes detailed indicator analysis" do
      epistemic_state = EpistemicState.new()

      # Update with mixed indicators
      epistemic_state =
        EpistemicState.update_consciousness_indicators(epistemic_state, %{
          self_reference: 0.7,
          intentionality: 0.6,
          meta_cognitive_awareness: 0.5
        })

      {:ok, assessment} = ConsciousnessDetection.assess(epistemic_state)

      # Verify indicator analysis
      assert Map.has_key?(assessment.indicators, :self_reference)
      assert Map.has_key?(assessment.indicators, :intentionality)
      assert Map.has_key?(assessment.indicators, :meta_cognitive_awareness)

      # All indicator values should be floats between 0 and 1
      Enum.each(assessment.indicators, fn {_indicator, value} ->
        assert is_float(value)
        assert value >= 0.0
        assert value <= 1.0
      end)
    end

    test "provides appropriate recommendations based on consciousness level" do
      # Pre-conscious state
      pre_conscious_state = EpistemicState.new()

      {:ok, pre_assessment} = ConsciousnessDetection.assess(pre_conscious_state)
      assert :continue_processing in pre_assessment.recommendations

      # Conscious state
      conscious_state = EpistemicState.new()

      conscious_state =
        EpistemicState.update_consciousness_indicators(conscious_state, %{
          self_reference: 0.9,
          intentionality: 0.9,
          qualia_emergence: 0.85,
          temporal_continuity: 0.9,
          agency_perception: 0.9,
          meta_cognitive_awareness: 0.85
        })

      {:ok, conscious_assessment} = ConsciousnessDetection.assess(conscious_state)
      assert :ethics_review_required in conscious_assessment.recommendations
    end

    test "handles edge cases gracefully" do
      # Empty epistemic state
      empty_state = EpistemicState.new()

      {:ok, assessment} = ConsciousnessDetection.assess(empty_state)
      assert assessment.emergence_level == :pre_conscious
      assert assessment.consciousness_score == 0.0

      # State with contradictions
      contradictory_state = EpistemicState.new()

      contradictory_state =
        contradictory_state
        |> EpistemicState.record_contradiction("belief_a", "belief_b", severity: :high)
        |> EpistemicState.update_consciousness_indicators(%{self_reference: 0.3})

      {:ok, assessment} = ConsciousnessDetection.assess(contradictory_state)
      # Low indicators should result in low consciousness assessment
      assert assessment.consciousness_score < 0.5
    end
  end

  describe "calculate_indicator_score/3" do
    test "calculates self-reference indicator correctly" do
      epistemic_state = EpistemicState.new()

      epistemic_state =
        EpistemicState.update_consciousness_indicators(epistemic_state, %{
          self_reference: 0.7
        })

      score = ConsciousnessDetection.calculate_indicator_score(epistemic_state, :self_reference, %{})

      assert is_float(score)
      assert score > 0.0
      assert score <= 1.0
    end

    test "returns 0 for unknown indicator" do
      epistemic_state = EpistemicState.new()

      score = ConsciousnessDetection.calculate_indicator_score(epistemic_state, :unknown_indicator, %{})

      assert score == 0.0
    end
  end
end
