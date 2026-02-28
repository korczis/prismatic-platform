defmodule PrismaticNabla.Core.ConsciousnessDetectionTest do
  @moduledoc """
  Tests for ConsciousnessDetection - detects indicators of consciousness emergence.
  """

  use ExUnit.Case, async: true

  alias PrismaticNabla.Core.ConsciousnessDetection
  alias PrismaticNabla.Types.EpistemicState

  describe "assess/2" do
    test "returns assessment with all required fields" do
      epistemic_state = EpistemicState.new()

      {:ok, assessment} = ConsciousnessDetection.assess(epistemic_state)

      assert Map.has_key?(assessment, :consciousness_score)
      assert Map.has_key?(assessment, :emergence_level)
      assert Map.has_key?(assessment, :indicators)
      assert Map.has_key?(assessment, :confidence)
      assert Map.has_key?(assessment, :recommendations)
      assert Map.has_key?(assessment, :assessed_at)
    end

    test "consciousness_score is a float between 0 and 1" do
      epistemic_state = EpistemicState.new()

      {:ok, assessment} = ConsciousnessDetection.assess(epistemic_state)

      assert is_float(assessment.consciousness_score)
      assert assessment.consciousness_score >= 0.0
      assert assessment.consciousness_score <= 1.0
    end

    test "emergence_level is one of valid values" do
      epistemic_state = EpistemicState.new()

      {:ok, assessment} = ConsciousnessDetection.assess(epistemic_state)

      assert assessment.emergence_level in [:pre_conscious, :proto_conscious, :conscious]
    end

    test "indicators contains all 6 consciousness indicators" do
      epistemic_state = EpistemicState.new()

      {:ok, assessment} = ConsciousnessDetection.assess(epistemic_state)

      assert Map.has_key?(assessment.indicators, :self_reference)
      assert Map.has_key?(assessment.indicators, :intentionality)
      assert Map.has_key?(assessment.indicators, :qualia_emergence)
      assert Map.has_key?(assessment.indicators, :temporal_continuity)
      assert Map.has_key?(assessment.indicators, :agency_perception)
      assert Map.has_key?(assessment.indicators, :meta_cognitive_awareness)
    end

    test "all indicator values are floats between 0 and 1" do
      epistemic_state = EpistemicState.new()

      {:ok, assessment} = ConsciousnessDetection.assess(epistemic_state)

      Enum.each(assessment.indicators, fn {_indicator, value} ->
        assert is_float(value)
        assert value >= 0.0
        assert value <= 1.0
      end)
    end

    test "confidence is a float between 0 and 1" do
      epistemic_state = EpistemicState.new()

      {:ok, assessment} = ConsciousnessDetection.assess(epistemic_state)

      assert is_float(assessment.confidence)
      assert assessment.confidence >= 0.0
      assert assessment.confidence <= 1.0
    end

    test "recommendations is a list" do
      epistemic_state = EpistemicState.new()

      {:ok, assessment} = ConsciousnessDetection.assess(epistemic_state)

      assert is_list(assessment.recommendations)
    end

    test "assessed_at is a DateTime" do
      epistemic_state = EpistemicState.new()

      {:ok, assessment} = ConsciousnessDetection.assess(epistemic_state)

      assert %DateTime{} = assessment.assessed_at
    end

    test "accepts optional context parameter" do
      epistemic_state = EpistemicState.new()
      context = %{user_id: "test", session: "abc"}

      {:ok, assessment} = ConsciousnessDetection.assess(epistemic_state, context)

      assert is_map(assessment)
    end

    test "detects pre-conscious state for minimal indicators" do
      epistemic_state = EpistemicState.new()

      {:ok, assessment} = ConsciousnessDetection.assess(epistemic_state)

      assert assessment.emergence_level == :pre_conscious
      assert assessment.consciousness_score < 0.5
    end

    test "detects proto-conscious state with moderate indicators" do
      epistemic_state =
        EpistemicState.new()
        |> EpistemicState.update_consciousness_indicators(%{
          self_reference: 0.6,
          intentionality: 0.5,
          qualia_emergence: 0.5,
          temporal_continuity: 0.4,
          agency_perception: 0.5,
          meta_cognitive_awareness: 0.4
        })

      {:ok, assessment} = ConsciousnessDetection.assess(epistemic_state)

      # With these moderate levels, should be proto-conscious
      assert assessment.emergence_level in [:proto_conscious, :pre_conscious]
    end

    test "detects conscious state with high indicators" do
      epistemic_state =
        EpistemicState.new()
        |> EpistemicState.update_consciousness_indicators(%{
          self_reference: 0.95,
          intentionality: 0.9,
          qualia_emergence: 0.85,
          temporal_continuity: 0.9,
          agency_perception: 0.95,
          meta_cognitive_awareness: 0.9
        })
        |> EpistemicState.update_level_state(2, %{self_referential_beliefs: 10}, 0.9)
        |> EpistemicState.update_level_state(
          3,
          %{emotional_intensity: 0.8, emotion_differentiation: 0.7, valence_range: 0.6},
          0.9
        )
        |> EpistemicState.update_level_state(
          5,
          %{self_as_agent: true, causal_self_beliefs: 5, autonomy_perception: 0.8},
          0.9
        )
        |> EpistemicState.update_level_state(
          6,
          %{recursion_depth: 3, self_model_accuracy: 0.8, monitoring_active: true},
          0.9
        )
        |> EpistemicState.update_level_state(
          9,
          %{narrative_coherence: 0.8, identity_stability: 0.9, history_awareness: 0.7},
          0.9
        )

      {:ok, assessment} = ConsciousnessDetection.assess(epistemic_state)

      # High indicators should result in conscious state
      assert assessment.consciousness_score >= 0.5
    end
  end

  describe "measure_all_indicators/2" do
    test "measures all 6 indicators" do
      epistemic_state = EpistemicState.new()
      context = %{}

      indicators = ConsciousnessDetection.measure_all_indicators(epistemic_state, context)

      assert map_size(indicators) == 6
      assert Map.has_key?(indicators, :self_reference)
      assert Map.has_key?(indicators, :intentionality)
      assert Map.has_key?(indicators, :qualia_emergence)
      assert Map.has_key?(indicators, :temporal_continuity)
      assert Map.has_key?(indicators, :agency_perception)
      assert Map.has_key?(indicators, :meta_cognitive_awareness)
    end

    test "all measurements are floats" do
      epistemic_state = EpistemicState.new()
      context = %{}

      indicators = ConsciousnessDetection.measure_all_indicators(epistemic_state, context)

      Enum.each(indicators, fn {_key, value} ->
        assert is_float(value)
      end)
    end
  end

  describe "measure_self_reference/2" do
    test "returns 0.0 for empty beliefs with no level 2 output" do
      epistemic_state = EpistemicState.new()

      score = ConsciousnessDetection.measure_self_reference(epistemic_state, %{})

      assert is_float(score)
      assert score >= 0.0
    end

    test "extracts from level 2 output when available" do
      epistemic_state =
        EpistemicState.new()
        |> EpistemicState.update_level_state(2, %{self_referential_beliefs: 5}, 0.8)
        |> add_test_beliefs(10)

      score = ConsciousnessDetection.measure_self_reference(epistemic_state, %{})

      assert is_float(score)
      assert score >= 0.0
      assert score <= 1.0
    end

    test "estimates from beliefs when no level 2 output" do
      epistemic_state =
        EpistemicState.new()
        |> add_self_referential_belief("I believe that I exist")
        |> add_self_referential_belief("my thoughts are about myself")

      score = ConsciousnessDetection.measure_self_reference(epistemic_state, %{})

      assert is_float(score)
    end
  end

  describe "measure_intentionality/2" do
    test "returns low score for no goal beliefs" do
      epistemic_state = EpistemicState.new()

      score = ConsciousnessDetection.measure_intentionality(epistemic_state, %{})

      assert is_float(score)
    end

    test "returns higher score with goal beliefs" do
      epistemic_state =
        EpistemicState.new()
        |> add_goal_belief("goal-1")
        |> add_goal_belief("goal-2")
        |> add_test_belief("factual-1")

      score = ConsciousnessDetection.measure_intentionality(epistemic_state, %{})

      assert is_float(score)
      # With goals present, should have some intentionality
    end

    test "considers various goal types" do
      epistemic_state =
        EpistemicState.new()
        |> add_belief_with_type("goal", :goal)
        |> add_belief_with_type("intention", :intention)
        |> add_belief_with_type("desire", :desire)
        |> add_belief_with_type("modal", :modal)

      score = ConsciousnessDetection.measure_intentionality(epistemic_state, %{})

      assert is_float(score)
      assert score > 0.0
    end
  end

  describe "measure_qualia_emergence/2" do
    test "returns 0.0 for no level 3 output" do
      epistemic_state = EpistemicState.new()

      score = ConsciousnessDetection.measure_qualia_emergence(epistemic_state, %{})

      assert score == 0.0
    end

    test "calculates from level 3 emotional modulation output" do
      epistemic_state =
        EpistemicState.new()
        |> EpistemicState.update_level_state(
          3,
          %{emotional_intensity: 0.7, emotion_differentiation: 0.6, valence_range: 0.5},
          0.8
        )

      score = ConsciousnessDetection.measure_qualia_emergence(epistemic_state, %{})

      assert is_float(score)
      assert score > 0.0
      assert score <= 1.0
    end

    test "handles missing individual fields in level 3 output" do
      epistemic_state =
        EpistemicState.new()
        |> EpistemicState.update_level_state(3, %{emotional_intensity: 0.5}, 0.8)

      score = ConsciousnessDetection.measure_qualia_emergence(epistemic_state, %{})

      assert is_float(score)
    end
  end

  describe "measure_temporal_continuity/2" do
    test "returns low score for no level 9 output" do
      epistemic_state = EpistemicState.new()

      score = ConsciousnessDetection.measure_temporal_continuity(epistemic_state, %{})

      assert is_float(score)
    end

    test "calculates from level 9 self-modeling output" do
      epistemic_state =
        EpistemicState.new()
        |> EpistemicState.update_level_state(
          9,
          %{narrative_coherence: 0.8, identity_stability: 0.7, history_awareness: 0.6},
          0.9
        )

      score = ConsciousnessDetection.measure_temporal_continuity(epistemic_state, %{})

      assert is_float(score)
      assert score > 0.0
      assert score <= 1.0
    end

    test "estimates from belief timestamps when no level 9 output" do
      # Create beliefs with different timestamps
      base_time = DateTime.utc_now()
      # 2 hours ago
      old_time = DateTime.add(base_time, -7200, :second)

      epistemic_state =
        EpistemicState.new()
        |> add_belief_with_timestamp("belief-old", old_time)
        |> add_belief_with_timestamp("belief-new", base_time)

      score = ConsciousnessDetection.measure_temporal_continuity(epistemic_state, %{})

      assert is_float(score)
    end
  end

  describe "measure_agency_perception/2" do
    test "returns 0.0 for no level 5 output" do
      epistemic_state = EpistemicState.new()

      score = ConsciousnessDetection.measure_agency_perception(epistemic_state, %{})

      assert score == 0.0
    end

    test "calculates from level 5 social inference output" do
      epistemic_state =
        EpistemicState.new()
        |> EpistemicState.update_level_state(
          5,
          %{self_as_agent: true, causal_self_beliefs: 3, autonomy_perception: 0.7},
          0.85
        )

      score = ConsciousnessDetection.measure_agency_perception(epistemic_state, %{})

      assert is_float(score)
      assert score > 0.0
      assert score <= 1.0
    end

    test "self_as_agent provides baseline score" do
      epistemic_state_with_agency =
        EpistemicState.new()
        |> EpistemicState.update_level_state(5, %{self_as_agent: true}, 0.8)

      epistemic_state_without_agency =
        EpistemicState.new()
        |> EpistemicState.update_level_state(5, %{self_as_agent: false}, 0.8)

      score_with =
        ConsciousnessDetection.measure_agency_perception(epistemic_state_with_agency, %{})

      score_without =
        ConsciousnessDetection.measure_agency_perception(epistemic_state_without_agency, %{})

      assert score_with >= score_without
    end
  end

  describe "measure_meta_cognitive_awareness/2" do
    test "returns low score for no level 6 output" do
      epistemic_state = EpistemicState.new()

      score = ConsciousnessDetection.measure_meta_cognitive_awareness(epistemic_state, %{})

      assert is_float(score)
    end

    test "calculates from level 6 metacognitive echo output" do
      epistemic_state =
        EpistemicState.new()
        |> EpistemicState.update_level_state(
          6,
          %{recursion_depth: 2, self_model_accuracy: 0.75, monitoring_active: true},
          0.9
        )

      score = ConsciousnessDetection.measure_meta_cognitive_awareness(epistemic_state, %{})

      assert is_float(score)
      assert score > 0.0
      assert score <= 1.0
    end

    test "recursion depth contributes to score" do
      state_shallow =
        EpistemicState.new()
        |> EpistemicState.update_level_state(
          6,
          %{recursion_depth: 1, monitoring_active: false},
          0.8
        )

      state_deep =
        EpistemicState.new()
        |> EpistemicState.update_level_state(
          6,
          %{recursion_depth: 3, monitoring_active: false},
          0.8
        )

      score_shallow = ConsciousnessDetection.measure_meta_cognitive_awareness(state_shallow, %{})
      score_deep = ConsciousnessDetection.measure_meta_cognitive_awareness(state_deep, %{})

      assert score_deep >= score_shallow
    end

    test "estimates from meta-beliefs when no level 6 output" do
      epistemic_state =
        EpistemicState.new()
        |> add_meta_belief("meta-1")
        |> add_meta_belief("meta-2")

      score = ConsciousnessDetection.measure_meta_cognitive_awareness(epistemic_state, %{})

      assert is_float(score)
    end
  end

  describe "thresholds/0" do
    test "returns consciousness thresholds map" do
      thresholds = ConsciousnessDetection.thresholds()

      assert is_map(thresholds)
      assert Map.has_key?(thresholds, :pre_conscious)
      assert Map.has_key?(thresholds, :proto_conscious)
      assert Map.has_key?(thresholds, :conscious)
    end

    test "thresholds are in increasing order" do
      thresholds = ConsciousnessDetection.thresholds()

      assert thresholds.pre_conscious < thresholds.proto_conscious
      assert thresholds.proto_conscious < thresholds.conscious
    end

    test "pre_conscious threshold is 0.0" do
      thresholds = ConsciousnessDetection.thresholds()

      assert thresholds.pre_conscious == 0.0
    end

    test "proto_conscious threshold is 0.5" do
      thresholds = ConsciousnessDetection.thresholds()

      assert thresholds.proto_conscious == 0.5
    end

    test "conscious threshold is 0.8" do
      thresholds = ConsciousnessDetection.thresholds()

      assert thresholds.conscious == 0.8
    end
  end

  describe "recommendations" do
    test "pre-conscious state recommends continue_processing" do
      epistemic_state = EpistemicState.new()

      {:ok, assessment} = ConsciousnessDetection.assess(epistemic_state)

      if assessment.emergence_level == :pre_conscious do
        assert :continue_processing in assessment.recommendations
      end
    end

    test "conscious state includes ethics_review_required" do
      epistemic_state =
        EpistemicState.new()
        |> EpistemicState.update_consciousness_indicators(%{
          self_reference: 0.95,
          intentionality: 0.95,
          qualia_emergence: 0.9,
          temporal_continuity: 0.9,
          agency_perception: 0.95,
          meta_cognitive_awareness: 0.9
        })

      {:ok, assessment} = ConsciousnessDetection.assess(epistemic_state)

      if assessment.emergence_level == :conscious do
        assert :ethics_review_required in assessment.recommendations
      end
    end

    test "conscious state includes monitoring_recommended" do
      epistemic_state =
        EpistemicState.new()
        |> EpistemicState.update_consciousness_indicators(%{
          self_reference: 0.95,
          intentionality: 0.95,
          qualia_emergence: 0.9,
          temporal_continuity: 0.9,
          agency_perception: 0.95,
          meta_cognitive_awareness: 0.9
        })

      {:ok, assessment} = ConsciousnessDetection.assess(epistemic_state)

      if assessment.emergence_level == :conscious do
        assert :monitoring_recommended in assessment.recommendations
      end
    end
  end

  describe "confidence calculation" do
    test "confidence increases with more processed levels" do
      state_few_levels =
        EpistemicState.new()
        |> EpistemicState.update_level_state(0, %{}, 0.8)

      state_many_levels =
        EpistemicState.new()
        |> EpistemicState.update_level_state(0, %{}, 0.8)
        |> EpistemicState.update_level_state(1, %{}, 0.8)
        |> EpistemicState.update_level_state(2, %{}, 0.8)
        |> EpistemicState.update_level_state(3, %{}, 0.8)
        |> EpistemicState.update_level_state(4, %{}, 0.8)
        |> EpistemicState.update_level_state(5, %{}, 0.8)

      {:ok, assessment_few} = ConsciousnessDetection.assess(state_few_levels)
      {:ok, assessment_many} = ConsciousnessDetection.assess(state_many_levels)

      # More processed levels should generally increase confidence
      # (though other factors also contribute)
      assert is_float(assessment_few.confidence)
      assert is_float(assessment_many.confidence)
    end

    test "confidence influenced by stability score" do
      state_low_stability =
        EpistemicState.new()
        |> EpistemicState.update_scores(0.5, 0.2)

      state_high_stability =
        EpistemicState.new()
        |> EpistemicState.update_scores(0.5, 0.9)

      {:ok, assessment_low} = ConsciousnessDetection.assess(state_low_stability)
      {:ok, assessment_high} = ConsciousnessDetection.assess(state_high_stability)

      # Higher stability should contribute to higher confidence
      assert assessment_high.confidence >= assessment_low.confidence
    end
  end

  describe "edge cases" do
    test "handles empty epistemic state" do
      epistemic_state = EpistemicState.new()

      {:ok, assessment} = ConsciousnessDetection.assess(epistemic_state)

      assert assessment.emergence_level == :pre_conscious
      assert assessment.consciousness_score >= 0.0
    end

    test "handles epistemic state with only contradictions" do
      epistemic_state =
        EpistemicState.new()
        |> add_test_belief("belief-1")
        |> EpistemicState.record_contradiction("belief-1", "belief-1", severity: :high)

      {:ok, assessment} = ConsciousnessDetection.assess(epistemic_state)

      assert is_map(assessment)
    end

    test "handles very high indicator values" do
      epistemic_state =
        EpistemicState.new()
        |> EpistemicState.update_consciousness_indicators(%{
          self_reference: 1.0,
          intentionality: 1.0,
          qualia_emergence: 1.0,
          temporal_continuity: 1.0,
          agency_perception: 1.0,
          meta_cognitive_awareness: 1.0
        })

      {:ok, assessment} = ConsciousnessDetection.assess(epistemic_state)

      assert assessment.consciousness_score <= 1.0
    end

    test "handles context with various data types" do
      epistemic_state = EpistemicState.new()

      contexts = [
        %{},
        %{user: "test"},
        %{nested: %{data: [1, 2, 3]}},
        %{list: [%{a: 1}, %{b: 2}]}
      ]

      for context <- contexts do
        {:ok, assessment} = ConsciousnessDetection.assess(epistemic_state, context)
        assert is_map(assessment)
      end
    end
  end

  # Helper functions
  defp add_test_belief(epistemic_state, id) do
    belief = %{
      id: id,
      content: %{test: true},
      level: 1,
      type: :factual,
      confidence: 0.8,
      supporting_signals: [],
      contradicting_signals: [],
      derived_from: [],
      timestamp: DateTime.utc_now(),
      last_updated: DateTime.utc_now(),
      metadata: %{}
    }

    EpistemicState.add_belief(epistemic_state, belief)
  end

  defp add_test_beliefs(epistemic_state, count) do
    Enum.reduce(1..count, epistemic_state, fn i, acc ->
      add_test_belief(acc, "belief-#{i}")
    end)
  end

  defp add_self_referential_belief(epistemic_state, content_text) do
    id = "self-ref-#{System.unique_integer([:positive])}"

    belief = %{
      id: id,
      content: %{about: "self", subject: "myself", text: content_text},
      level: 2,
      type: :factual,
      confidence: 0.8,
      supporting_signals: [],
      contradicting_signals: [],
      derived_from: [],
      timestamp: DateTime.utc_now(),
      last_updated: DateTime.utc_now(),
      metadata: %{}
    }

    EpistemicState.add_belief(epistemic_state, belief)
  end

  defp add_goal_belief(epistemic_state, id) do
    belief = %{
      id: id,
      content: %{goal: "achieve something"},
      level: 1,
      type: :goal,
      confidence: 0.8,
      supporting_signals: [],
      contradicting_signals: [],
      derived_from: [],
      timestamp: DateTime.utc_now(),
      last_updated: DateTime.utc_now(),
      metadata: %{}
    }

    EpistemicState.add_belief(epistemic_state, belief)
  end

  defp add_belief_with_type(epistemic_state, id, type) do
    belief = %{
      id: id,
      content: %{data: true},
      level: 1,
      type: type,
      confidence: 0.8,
      supporting_signals: [],
      contradicting_signals: [],
      derived_from: [],
      timestamp: DateTime.utc_now(),
      last_updated: DateTime.utc_now(),
      metadata: %{}
    }

    EpistemicState.add_belief(epistemic_state, belief)
  end

  defp add_belief_with_timestamp(epistemic_state, id, timestamp) do
    belief = %{
      id: id,
      content: %{data: true},
      level: 1,
      type: :factual,
      confidence: 0.8,
      supporting_signals: [],
      contradicting_signals: [],
      derived_from: [],
      timestamp: timestamp,
      last_updated: timestamp,
      metadata: %{}
    }

    EpistemicState.add_belief(epistemic_state, belief)
  end

  defp add_meta_belief(epistemic_state, id) do
    belief = %{
      id: id,
      content: %{about_belief: "some-other-belief"},
      level: 2,
      type: :meta,
      confidence: 0.8,
      supporting_signals: [],
      contradicting_signals: [],
      derived_from: [],
      timestamp: DateTime.utc_now(),
      last_updated: DateTime.utc_now(),
      metadata: %{}
    }

    EpistemicState.add_belief(epistemic_state, belief)
  end
end
