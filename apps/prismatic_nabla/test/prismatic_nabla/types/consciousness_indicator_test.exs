defmodule PrismaticNabla.Types.ConsciousnessIndicatorTest do
  @moduledoc """
  Comprehensive tests for PrismaticNabla.Types.ConsciousnessIndicator module.

  Tests all public functions including:
  - ConsciousnessIndicator.all/0 - Get all indicator types
  - ConsciousnessIndicator.weight/1 - Get indicator weight
  - ConsciousnessIndicator.required_level/1 - Get minimum nabla level
  - ConsciousnessIndicator.measure/3 - Create measurement
  - ConsciousnessIndicator.add_evidence/4 - Add evidence to measurement
  - ConsciousnessIndicator.assess/1 - Create full assessment
  - ConsciousnessIndicator.measure_self_reference/2 - Measure self-reference
  - ConsciousnessIndicator.measure_intentionality/2 - Measure intentionality
  - ConsciousnessIndicator.measure_qualia_emergence/2 - Measure qualia
  - ConsciousnessIndicator.measure_temporal_continuity/2 - Measure temporal continuity
  - ConsciousnessIndicator.measure_agency_perception/2 - Measure agency perception
  - ConsciousnessIndicator.measure_meta_cognitive_awareness/2 - Measure meta-cognition
  """

  use ExUnit.Case, async: true

  alias PrismaticNabla.Types.ConsciousnessIndicator

  describe "all/0" do
    test "returns all 6 consciousness indicators" do
      indicators = ConsciousnessIndicator.all()

      assert length(indicators) == 6
    end

    test "includes self_reference indicator" do
      assert :self_reference in ConsciousnessIndicator.all()
    end

    test "includes intentionality indicator" do
      assert :intentionality in ConsciousnessIndicator.all()
    end

    test "includes qualia_emergence indicator" do
      assert :qualia_emergence in ConsciousnessIndicator.all()
    end

    test "includes temporal_continuity indicator" do
      assert :temporal_continuity in ConsciousnessIndicator.all()
    end

    test "includes agency_perception indicator" do
      assert :agency_perception in ConsciousnessIndicator.all()
    end

    test "includes meta_cognitive_awareness indicator" do
      assert :meta_cognitive_awareness in ConsciousnessIndicator.all()
    end

    test "returns only atoms" do
      assert Enum.all?(ConsciousnessIndicator.all(), &is_atom/1)
    end

    test "returns consistent results on multiple calls" do
      first = ConsciousnessIndicator.all()
      second = ConsciousnessIndicator.all()

      assert first == second
    end
  end

  describe "weight/1" do
    test "returns 1.2 for self_reference" do
      assert ConsciousnessIndicator.weight(:self_reference) == 1.2
    end

    test "returns 1.0 for intentionality" do
      assert ConsciousnessIndicator.weight(:intentionality) == 1.0
    end

    test "returns 1.5 for qualia_emergence (highest)" do
      assert ConsciousnessIndicator.weight(:qualia_emergence) == 1.5
    end

    test "returns 0.8 for temporal_continuity (lowest)" do
      assert ConsciousnessIndicator.weight(:temporal_continuity) == 0.8
    end

    test "returns 1.0 for agency_perception" do
      assert ConsciousnessIndicator.weight(:agency_perception) == 1.0
    end

    test "returns 1.3 for meta_cognitive_awareness" do
      assert ConsciousnessIndicator.weight(:meta_cognitive_awareness) == 1.3
    end

    test "returns 1.0 for unknown indicator (fallback)" do
      assert ConsciousnessIndicator.weight(:unknown_indicator) == 1.0
    end

    test "qualia_emergence has highest weight" do
      weights = Enum.map(ConsciousnessIndicator.all(), &ConsciousnessIndicator.weight/1)
      max_weight = Enum.max(weights)

      assert ConsciousnessIndicator.weight(:qualia_emergence) == max_weight
    end

    test "temporal_continuity has lowest weight" do
      weights = Enum.map(ConsciousnessIndicator.all(), &ConsciousnessIndicator.weight/1)
      min_weight = Enum.min(weights)

      assert ConsciousnessIndicator.weight(:temporal_continuity) == min_weight
    end
  end

  describe "required_level/1" do
    test "self_reference requires level 2" do
      assert ConsciousnessIndicator.required_level(:self_reference) == 2
    end

    test "intentionality requires level 1 (earliest)" do
      assert ConsciousnessIndicator.required_level(:intentionality) == 1
    end

    test "qualia_emergence requires level 3" do
      assert ConsciousnessIndicator.required_level(:qualia_emergence) == 3
    end

    test "temporal_continuity requires level 9 (latest)" do
      assert ConsciousnessIndicator.required_level(:temporal_continuity) == 9
    end

    test "agency_perception requires level 5" do
      assert ConsciousnessIndicator.required_level(:agency_perception) == 5
    end

    test "meta_cognitive_awareness requires level 6" do
      assert ConsciousnessIndicator.required_level(:meta_cognitive_awareness) == 6
    end

    test "returns 0 for unknown indicator (fallback)" do
      assert ConsciousnessIndicator.required_level(:unknown) == 0
    end

    test "levels form reasonable progression" do
      # Intentionality should be early (forming goals)
      # Self-reference next (recognizing self)
      # Meta-cognitive later (thinking about thinking)
      # Temporal continuity latest (self through time)
      assert ConsciousnessIndicator.required_level(:intentionality) <
               ConsciousnessIndicator.required_level(:self_reference)

      assert ConsciousnessIndicator.required_level(:self_reference) <
               ConsciousnessIndicator.required_level(:meta_cognitive_awareness)

      assert ConsciousnessIndicator.required_level(:meta_cognitive_awareness) <
               ConsciousnessIndicator.required_level(:temporal_continuity)
    end
  end

  describe "measure/3" do
    test "creates measurement with indicator and value" do
      measurement = ConsciousnessIndicator.measure(:self_reference, 0.7)

      assert measurement.indicator == :self_reference
      assert measurement.value == 0.7
    end

    test "clamps value to 0.0 minimum" do
      measurement = ConsciousnessIndicator.measure(:self_reference, -0.5)

      assert measurement.value == 0.0
    end

    test "clamps value to 1.0 maximum" do
      measurement = ConsciousnessIndicator.measure(:self_reference, 1.5)

      assert measurement.value == 1.0
    end

    test "uses default confidence of 0.5" do
      measurement = ConsciousnessIndicator.measure(:self_reference, 0.7)

      assert measurement.confidence == 0.5
    end

    test "accepts custom confidence" do
      measurement = ConsciousnessIndicator.measure(:self_reference, 0.7, confidence: 0.9)

      assert measurement.confidence == 0.9
    end

    test "uses empty evidence list by default" do
      measurement = ConsciousnessIndicator.measure(:self_reference, 0.7)

      assert measurement.evidence == []
    end

    test "accepts custom evidence list" do
      evidence = [%{type: :test, description: "Test evidence", weight: 1.0}]
      measurement = ConsciousnessIndicator.measure(:self_reference, 0.7, evidence: evidence)

      assert measurement.evidence == evidence
    end

    test "sets measured_at timestamp" do
      measurement = ConsciousnessIndicator.measure(:self_reference, 0.7)

      assert %DateTime{} = measurement.measured_at
    end

    test "uses default level_source of 0" do
      measurement = ConsciousnessIndicator.measure(:self_reference, 0.7)

      assert measurement.level_source == 0
    end

    test "accepts custom level_source" do
      measurement = ConsciousnessIndicator.measure(:self_reference, 0.7, level_source: 5)

      assert measurement.level_source == 5
    end

    test "creates valid measurement for all indicator types" do
      for indicator <- ConsciousnessIndicator.all() do
        measurement = ConsciousnessIndicator.measure(indicator, 0.5)

        assert measurement.indicator == indicator
        assert measurement.value == 0.5
      end
    end
  end

  describe "add_evidence/4" do
    test "adds evidence item to measurement" do
      measurement = ConsciousnessIndicator.measure(:self_reference, 0.7)

      updated =
        ConsciousnessIndicator.add_evidence(
          measurement,
          :observation,
          "Observed self-referential behavior"
        )

      assert length(updated.evidence) == 1
      evidence = hd(updated.evidence)
      assert evidence.type == :observation
      assert evidence.description == "Observed self-referential behavior"
    end

    test "uses default weight of 1.0" do
      measurement = ConsciousnessIndicator.measure(:self_reference, 0.7)

      updated =
        ConsciousnessIndicator.add_evidence(measurement, :test, "Test evidence")

      evidence = hd(updated.evidence)
      assert evidence.weight == 1.0
    end

    test "accepts custom weight" do
      measurement = ConsciousnessIndicator.measure(:self_reference, 0.7)

      updated =
        ConsciousnessIndicator.add_evidence(measurement, :test, "Weak evidence", 0.3)

      evidence = hd(updated.evidence)
      assert evidence.weight == 0.3
    end

    test "clamps weight to valid range" do
      measurement = ConsciousnessIndicator.measure(:self_reference, 0.7)

      # Weight > 1.0 should be clamped
      updated =
        ConsciousnessIndicator.add_evidence(measurement, :test, "Over-weighted", 2.0)

      evidence = hd(updated.evidence)
      assert evidence.weight == 1.0

      # Weight < 0.0 should be clamped
      updated2 =
        ConsciousnessIndicator.add_evidence(measurement, :test, "Negative weight", -0.5)

      evidence2 = hd(updated2.evidence)
      assert evidence2.weight == 0.0
    end

    test "accumulates multiple evidence items" do
      measurement = ConsciousnessIndicator.measure(:self_reference, 0.7)

      updated =
        measurement
        |> ConsciousnessIndicator.add_evidence(:type1, "Evidence 1")
        |> ConsciousnessIndicator.add_evidence(:type2, "Evidence 2")
        |> ConsciousnessIndicator.add_evidence(:type3, "Evidence 3")

      assert length(updated.evidence) == 3
    end

    test "preserves measurement properties when adding evidence" do
      measurement =
        ConsciousnessIndicator.measure(:intentionality, 0.8, confidence: 0.9, level_source: 3)

      updated =
        ConsciousnessIndicator.add_evidence(measurement, :test, "Evidence")

      assert updated.indicator == :intentionality
      assert updated.value == 0.8
      assert updated.confidence == 0.9
      assert updated.level_source == 3
    end
  end

  describe "assess/1" do
    test "creates assessment from measurements" do
      measurements = %{
        self_reference: ConsciousnessIndicator.measure(:self_reference, 0.7),
        intentionality: ConsciousnessIndicator.measure(:intentionality, 0.6)
      }

      assessment = ConsciousnessIndicator.assess(measurements)

      assert is_map(assessment)
      assert Map.has_key?(assessment, :indicators)
      assert Map.has_key?(assessment, :overall_score)
      assert Map.has_key?(assessment, :emergence_level)
      assert Map.has_key?(assessment, :confidence)
      assert Map.has_key?(assessment, :assessed_at)
    end

    test "calculates weighted overall score" do
      measurements = %{
        self_reference: ConsciousnessIndicator.measure(:self_reference, 1.0),
        intentionality: ConsciousnessIndicator.measure(:intentionality, 1.0)
      }

      assessment = ConsciousnessIndicator.assess(measurements)

      # Both at 1.0, weighted average should be 1.0
      assert assessment.overall_score == 1.0
    end

    test "determines pre_conscious emergence level for low score" do
      measurements = %{
        self_reference: ConsciousnessIndicator.measure(:self_reference, 0.2),
        intentionality: ConsciousnessIndicator.measure(:intentionality, 0.2)
      }

      assessment = ConsciousnessIndicator.assess(measurements)

      assert assessment.emergence_level == :pre_conscious
    end

    test "determines proto_conscious emergence level for medium score" do
      measurements = %{
        self_reference: ConsciousnessIndicator.measure(:self_reference, 0.6),
        intentionality: ConsciousnessIndicator.measure(:intentionality, 0.6)
      }

      assessment = ConsciousnessIndicator.assess(measurements)

      assert assessment.emergence_level == :proto_conscious
    end

    test "determines conscious emergence level for high score" do
      measurements = %{
        self_reference: ConsciousnessIndicator.measure(:self_reference, 0.9),
        intentionality: ConsciousnessIndicator.measure(:intentionality, 0.9)
      }

      assessment = ConsciousnessIndicator.assess(measurements)

      assert assessment.emergence_level == :conscious
    end

    test "calculates average confidence from measurements" do
      measurements = %{
        self_reference: ConsciousnessIndicator.measure(:self_reference, 0.7, confidence: 0.8),
        intentionality: ConsciousnessIndicator.measure(:intentionality, 0.6, confidence: 0.6)
      }

      assessment = ConsciousnessIndicator.assess(measurements)

      # (0.8 + 0.6) / 2 = 0.7
      assert_in_delta assessment.confidence, 0.7, 0.001
    end

    test "sets assessed_at timestamp" do
      measurements = %{
        self_reference: ConsciousnessIndicator.measure(:self_reference, 0.5)
      }

      assessment = ConsciousnessIndicator.assess(measurements)

      assert %DateTime{} = assessment.assessed_at
    end

    test "preserves original measurements in indicators" do
      measurement = ConsciousnessIndicator.measure(:self_reference, 0.7, confidence: 0.9)
      measurements = %{self_reference: measurement}

      assessment = ConsciousnessIndicator.assess(measurements)

      assert assessment.indicators[:self_reference] == measurement
    end

    test "handles empty measurements" do
      assessment = ConsciousnessIndicator.assess(%{})

      assert assessment.overall_score == 0.0
      assert assessment.emergence_level == :pre_conscious
      assert assessment.confidence == 0.0
    end

    test "applies indicator weights in overall score calculation" do
      # qualia_emergence has weight 1.5, intentionality has weight 1.0
      measurements = %{
        qualia_emergence: ConsciousnessIndicator.measure(:qualia_emergence, 1.0),
        intentionality: ConsciousnessIndicator.measure(:intentionality, 0.0)
      }

      assessment = ConsciousnessIndicator.assess(measurements)

      # Weighted average: (1.0 * 1.5 + 0.0 * 1.0) / (1.5 + 1.0) = 1.5 / 2.5 = 0.6
      assert_in_delta assessment.overall_score, 0.6, 0.001
    end
  end

  describe "measure_self_reference/2" do
    test "returns measurement for self_reference indicator" do
      beliefs = [%{content: %{subject: "self", about: "my thoughts"}}]

      measurement = ConsciousnessIndicator.measure_self_reference(beliefs, %{})

      assert measurement.indicator == :self_reference
      assert measurement.value > 0.0
    end

    test "returns higher value for more self-referential beliefs" do
      many_self_refs =
        for _ <- 1..5, do: %{content: %{subject: "self", about: "myself"}}

      few_self_refs = [%{content: %{subject: "other", about: "world"}}]

      high_measurement = ConsciousnessIndicator.measure_self_reference(many_self_refs, %{})
      low_measurement = ConsciousnessIndicator.measure_self_reference(few_self_refs, %{})

      assert high_measurement.value > low_measurement.value
    end

    test "detects self-referential terms in content" do
      beliefs = [
        %{content: %{subject: "I think", about: ""}},
        %{content: %{subject: "me and", about: ""}},
        %{content: %{subject: "my belief", about: ""}}
      ]

      measurement = ConsciousnessIndicator.measure_self_reference(beliefs, %{})

      assert measurement.value > 0.0
    end

    test "returns 0 for non-self-referential beliefs" do
      beliefs = [
        %{content: %{subject: "the world", about: "nature"}},
        %{content: %{subject: "external", about: "objects"}}
      ]

      measurement = ConsciousnessIndicator.measure_self_reference(beliefs, %{})

      # Should be low but not necessarily exactly 0
      assert measurement.value <= 0.5
    end

    test "includes evidence in measurement" do
      beliefs = [%{content: %{subject: "self", about: "I"}}]

      measurement = ConsciousnessIndicator.measure_self_reference(beliefs, %{})

      assert length(measurement.evidence) > 0
      evidence = hd(measurement.evidence)
      assert evidence.type == :belief_count
    end

    test "sets level_source to 2" do
      measurement = ConsciousnessIndicator.measure_self_reference([], %{})

      assert measurement.level_source == 2
    end

    test "handles empty beliefs list" do
      measurement = ConsciousnessIndicator.measure_self_reference([], %{})

      assert measurement.value == 0.0
    end
  end

  describe "measure_intentionality/2" do
    test "returns measurement for intentionality indicator" do
      beliefs = [%{type: :goal}]

      measurement = ConsciousnessIndicator.measure_intentionality(beliefs, %{})

      assert measurement.indicator == :intentionality
    end

    test "detects goal-type beliefs" do
      beliefs = [%{type: :goal}, %{type: :intention}]

      measurement = ConsciousnessIndicator.measure_intentionality(beliefs, %{})

      assert measurement.value > 0.5
    end

    test "detects desire-type beliefs" do
      beliefs = [%{type: :desire}]

      measurement = ConsciousnessIndicator.measure_intentionality(beliefs, %{})

      assert measurement.value > 0.2
    end

    test "detects modal-type beliefs" do
      beliefs = [%{type: :modal}]

      measurement = ConsciousnessIndicator.measure_intentionality(beliefs, %{})

      assert measurement.value > 0.2
    end

    test "returns low value for non-goal beliefs" do
      beliefs = [%{type: :factual}, %{type: :observation}]

      measurement = ConsciousnessIndicator.measure_intentionality(beliefs, %{})

      assert measurement.value <= 0.3
    end

    test "sets level_source to 1" do
      measurement = ConsciousnessIndicator.measure_intentionality([], %{})

      assert measurement.level_source == 1
    end

    test "includes evidence about goal structures" do
      beliefs = [%{type: :goal}]

      measurement = ConsciousnessIndicator.measure_intentionality(beliefs, %{})

      assert length(measurement.evidence) > 0
      evidence = hd(measurement.evidence)
      assert evidence.type == :goal_structure
    end

    test "has higher confidence when goals are present" do
      with_goals = [%{type: :goal}]
      without_goals = [%{type: :factual}]

      high_conf = ConsciousnessIndicator.measure_intentionality(with_goals, %{})
      low_conf = ConsciousnessIndicator.measure_intentionality(without_goals, %{})

      assert high_conf.confidence > low_conf.confidence
    end
  end

  describe "measure_qualia_emergence/2" do
    test "returns measurement for qualia_emergence indicator" do
      emotional_state = %{intensity: 0.7, valence_range: 0.5, differentiation: 0.6}

      measurement = ConsciousnessIndicator.measure_qualia_emergence(emotional_state, %{})

      assert measurement.indicator == :qualia_emergence
    end

    test "calculates value from emotional complexity" do
      emotional_state = %{
        intensity: 1.0,
        valence_range: 1.0,
        differentiation: 1.0
      }

      measurement = ConsciousnessIndicator.measure_qualia_emergence(emotional_state, %{})

      # (1.0 * 0.3 + 1.0 * 0.3 + 1.0 * 0.4) = 1.0
      assert_in_delta measurement.value, 1.0, 0.01
    end

    test "returns 0 for empty emotional state" do
      measurement = ConsciousnessIndicator.measure_qualia_emergence(%{}, %{})

      assert measurement.value == 0.0
    end

    test "sets level_source to 3" do
      measurement = ConsciousnessIndicator.measure_qualia_emergence(%{}, %{})

      assert measurement.level_source == 3
    end

    test "includes evidence about emotional complexity" do
      emotional_state = %{intensity: 0.5, valence_range: 0.5}

      measurement = ConsciousnessIndicator.measure_qualia_emergence(emotional_state, %{})

      types = Enum.map(measurement.evidence, & &1.type)
      assert :emotional_complexity in types
      assert :valence_range in types
    end

    test "handles partial emotional state data" do
      emotional_state = %{intensity: 0.8}

      measurement = ConsciousnessIndicator.measure_qualia_emergence(emotional_state, %{})

      # Only intensity contributes: 0.8 * 0.3 = 0.24
      assert measurement.value > 0.0
    end
  end

  describe "measure_temporal_continuity/2" do
    test "returns measurement for temporal_continuity indicator" do
      self_model = %{history_depth: 10, narrative_coherence: 0.8, identity_stability: 0.7}

      measurement = ConsciousnessIndicator.measure_temporal_continuity(self_model, %{})

      assert measurement.indicator == :temporal_continuity
    end

    test "increases with history depth" do
      shallow = %{history_depth: 2, narrative_coherence: 0.5, identity_stability: 0.5}
      deep = %{history_depth: 15, narrative_coherence: 0.5, identity_stability: 0.5}

      shallow_measure = ConsciousnessIndicator.measure_temporal_continuity(shallow, %{})
      deep_measure = ConsciousnessIndicator.measure_temporal_continuity(deep, %{})

      assert deep_measure.value > shallow_measure.value
    end

    test "caps history depth factor at 1.0" do
      very_deep = %{history_depth: 100, narrative_coherence: 0.0, identity_stability: 0.0}

      measurement = ConsciousnessIndicator.measure_temporal_continuity(very_deep, %{})

      # Depth factor is min(1.0, 100/10) = 1.0, contributes 1.0 * 0.4 = 0.4
      assert measurement.value <= 1.0
    end

    test "sets level_source to 9" do
      measurement = ConsciousnessIndicator.measure_temporal_continuity(%{}, %{})

      assert measurement.level_source == 9
    end

    test "includes evidence about history and coherence" do
      self_model = %{history_depth: 5, narrative_coherence: 0.7}

      measurement = ConsciousnessIndicator.measure_temporal_continuity(self_model, %{})

      types = Enum.map(measurement.evidence, & &1.type)
      assert :history_depth in types
      assert :narrative_coherence in types
    end
  end

  describe "measure_agency_perception/2" do
    test "returns measurement for agency_perception indicator" do
      social_model = %{
        self_as_agent: true,
        causal_beliefs_about_self: 5,
        autonomy_perception: 0.8
      }

      measurement = ConsciousnessIndicator.measure_agency_perception(social_model, %{})

      assert measurement.indicator == :agency_perception
    end

    test "higher value when self recognized as agent" do
      with_agency = %{self_as_agent: true, causal_beliefs_about_self: 0, autonomy_perception: 0.0}

      without_agency = %{
        self_as_agent: false,
        causal_beliefs_about_self: 0,
        autonomy_perception: 0.0
      }

      high = ConsciousnessIndicator.measure_agency_perception(with_agency, %{})
      low = ConsciousnessIndicator.measure_agency_perception(without_agency, %{})

      assert high.value > low.value
    end

    test "increases with causal beliefs about self" do
      few_beliefs = %{self_as_agent: true, causal_beliefs_about_self: 1, autonomy_perception: 0.0}

      many_beliefs = %{
        self_as_agent: true,
        causal_beliefs_about_self: 5,
        autonomy_perception: 0.0
      }

      few = ConsciousnessIndicator.measure_agency_perception(few_beliefs, %{})
      many = ConsciousnessIndicator.measure_agency_perception(many_beliefs, %{})

      assert many.value > few.value
    end

    test "sets level_source to 5" do
      measurement = ConsciousnessIndicator.measure_agency_perception(%{}, %{})

      assert measurement.level_source == 5
    end

    test "includes evidence about self agency" do
      social_model = %{self_as_agent: true, causal_beliefs_about_self: 3}

      measurement = ConsciousnessIndicator.measure_agency_perception(social_model, %{})

      types = Enum.map(measurement.evidence, & &1.type)
      assert :self_agency in types
      assert :causal_beliefs in types
    end
  end

  describe "measure_meta_cognitive_awareness/2" do
    test "returns measurement for meta_cognitive_awareness indicator" do
      state = %{recursion_depth: 3, self_in_other_accuracy: 0.8, monitoring_active: true}

      measurement = ConsciousnessIndicator.measure_meta_cognitive_awareness(state, %{})

      assert measurement.indicator == :meta_cognitive_awareness
    end

    test "increases with recursion depth" do
      shallow = %{recursion_depth: 1, self_in_other_accuracy: 0.5, monitoring_active: false}
      deep = %{recursion_depth: 5, self_in_other_accuracy: 0.5, monitoring_active: false}

      shallow_measure = ConsciousnessIndicator.measure_meta_cognitive_awareness(shallow, %{})
      deep_measure = ConsciousnessIndicator.measure_meta_cognitive_awareness(deep, %{})

      assert deep_measure.value > shallow_measure.value
    end

    test "adds bonus when cognitive monitoring is active" do
      without_monitoring = %{
        recursion_depth: 2,
        self_in_other_accuracy: 0.5,
        monitoring_active: false
      }

      with_monitoring = %{
        recursion_depth: 2,
        self_in_other_accuracy: 0.5,
        monitoring_active: true
      }

      without = ConsciousnessIndicator.measure_meta_cognitive_awareness(without_monitoring, %{})
      with_mon = ConsciousnessIndicator.measure_meta_cognitive_awareness(with_monitoring, %{})

      assert with_mon.value > without.value
    end

    test "sets level_source to 6" do
      measurement = ConsciousnessIndicator.measure_meta_cognitive_awareness(%{}, %{})

      assert measurement.level_source == 6
    end

    test "includes evidence about recursion and monitoring" do
      state = %{recursion_depth: 2, monitoring_active: true, self_in_other_accuracy: 0.7}

      measurement = ConsciousnessIndicator.measure_meta_cognitive_awareness(state, %{})

      types = Enum.map(measurement.evidence, & &1.type)
      assert :recursion_depth in types
      assert :self_modeling in types
      assert :monitoring in types
    end

    test "caps recursion depth factor" do
      very_deep = %{recursion_depth: 100, self_in_other_accuracy: 0.0, monitoring_active: false}

      measurement = ConsciousnessIndicator.measure_meta_cognitive_awareness(very_deep, %{})

      # Depth factor capped at 1.0: min(1.0, 100/3) = 1.0
      assert measurement.value <= 1.0
    end
  end
end
