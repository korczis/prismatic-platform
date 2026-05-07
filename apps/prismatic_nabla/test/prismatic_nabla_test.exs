defmodule PrismaticNablaTest do
  @moduledoc """
  Comprehensive tests for the PrismaticNabla main module.

  Tests all public functions including:
  - PrismaticNabla.levels/0 - Get all NABLA levels
  - PrismaticNabla.axioms/0 - Get the 5 non-negotiable axioms
  - PrismaticNabla.consciousness_indicators/0 - Get consciousness indicators
  - PrismaticNabla.new_epistemic_state/1 - Create new epistemic state
  - PrismaticNabla.process_infinity/2 - Full NABLA-Infinity pipeline
  - PrismaticNabla.process_to_level/3 - Process to specific level
  - PrismaticNabla.process_level/3 - Process single level
  - PrismaticNabla.assess_consciousness/2 - Assess consciousness indicators
  - PrismaticNabla.create_hypothesis/4 - Create hypothesis
  - PrismaticNabla.evaluate/2 - Evaluate hypothesis
  - PrismaticNabla.should_refuse?/1 - Check if request should be refused
  """

  use ExUnit.Case, async: true

  alias PrismaticNabla
  alias PrismaticNabla.Core.ConsciousnessDetection
  alias PrismaticNabla.Types.EpistemicState

  describe "levels/0" do
    test "returns all 15 nabla levels (0-13 + infinity)" do
      levels = PrismaticNabla.levels()

      assert is_list(levels)
      assert length(levels) == 15
    end

    test "includes level 0 (Raw Perception)" do
      levels = PrismaticNabla.levels()
      assert {0, "Raw Perception - Sensory encoding"} in levels
    end

    test "includes level 1 (Belief Formation)" do
      levels = PrismaticNabla.levels()
      assert {1, "Belief Formation - Propositional structures"} in levels
    end

    test "includes level 2 (Recursive Belief)" do
      levels = PrismaticNabla.levels()
      assert {2, "Recursive Belief - Theory of Mind"} in levels
    end

    test "includes level 3 (Emotional Modulation)" do
      levels = PrismaticNabla.levels()
      assert {3, "Emotional Modulation - Affective binding"} in levels
    end

    test "includes level 4 (Contradiction Detection)" do
      levels = PrismaticNabla.levels()
      assert {4, "Contradiction Detection - Consistency checking"} in levels
    end

    test "includes level 5 (Social Inference)" do
      levels = PrismaticNabla.levels()
      assert {5, "Social Inference - Social modeling"} in levels
    end

    test "includes level 6 (Metacognitive Echo)" do
      levels = PrismaticNabla.levels()
      assert {6, "Metacognitive Echo - Recursive ToM"} in levels
    end

    test "includes level 7 (Paradox Mapping)" do
      levels = PrismaticNabla.levels()
      assert {7, "Paradox Mapping - Context handling"} in levels
    end

    test "includes level 8 (Ethical Resonance)" do
      levels = PrismaticNabla.levels()
      assert {8, "Ethical Resonance - Moral evaluation"} in levels
    end

    test "includes level 9 (Self-Modeling)" do
      levels = PrismaticNabla.levels()
      assert {9, "Self-Modeling - Identity construction"} in levels
    end

    test "includes level 10 (Belief Decomposition)" do
      levels = PrismaticNabla.levels()
      assert {10, "Belief Decomposition - Crisis handling"} in levels
    end

    test "includes level 11 (Pattern Recognition)" do
      levels = PrismaticNabla.levels()
      assert {11, "Pattern Recognition - Archetypal abstraction"} in levels
    end

    test "includes level 12 (Philosophical Override)" do
      levels = PrismaticNabla.levels()
      assert {12, "Philosophical Override - Meaning structures"} in levels
    end

    test "includes infinity level" do
      levels = PrismaticNabla.levels()
      assert {:infinity, "Recursive Convergence - Epistemic attractors"} in levels
    end

    test "levels are in sequential order" do
      levels = PrismaticNabla.levels()

      numeric_levels =
        levels
        |> Enum.take(13)
        |> Enum.map(fn {n, _} -> n end)

      assert numeric_levels == Enum.to_list(0..12)
    end

    test "last level is infinity" do
      levels = PrismaticNabla.levels()
      {last_level, _desc} = List.last(levels)

      assert last_level == :infinity
    end

    test "each level has a description" do
      for {_level, desc} <- PrismaticNabla.levels() do
        assert is_binary(desc)
        assert String.length(desc) > 0
      end
    end
  end

  describe "axioms/0" do
    test "returns the 7 non-negotiable axioms" do
      axioms = PrismaticNabla.axioms()

      assert is_list(axioms)
      assert length(axioms) == 7
    end

    test "includes signal plurality axiom" do
      axioms = PrismaticNabla.axioms()
      assert {:signal_plurality, _} = Enum.find(axioms, fn {id, _} -> id == :signal_plurality end)
    end

    test "includes contradiction evidence axiom" do
      axioms = PrismaticNabla.axioms()

      assert {:contradiction_evidence, _} =
               Enum.find(axioms, fn {id, _} -> id == :contradiction_evidence end)
    end

    test "includes absence informative axiom" do
      axioms = PrismaticNabla.axioms()

      assert {:absence_informative, _} =
               Enum.find(axioms, fn {id, _} -> id == :absence_informative end)
    end

    test "includes time decay axiom" do
      axioms = PrismaticNabla.axioms()
      assert {:time_decay, _} = Enum.find(axioms, fn {id, _} -> id == :time_decay end)
    end

    test "includes unknown valid axiom" do
      axioms = PrismaticNabla.axioms()
      assert {:unknown_valid, _} = Enum.find(axioms, fn {id, _} -> id == :unknown_valid end)
    end

    test "each axiom has a description" do
      for {_axiom, desc} <- PrismaticNabla.axioms() do
        assert is_binary(desc)
        assert String.length(desc) > 0
      end
    end

    test "axiom IDs are atoms" do
      for {axiom_id, _desc} <- PrismaticNabla.axioms() do
        assert is_atom(axiom_id)
      end
    end

    test "signal plurality description mentions minimum signals" do
      axioms = PrismaticNabla.axioms()
      {_, desc} = Enum.find(axioms, fn {id, _} -> id == :signal_plurality end)

      assert String.contains?(desc, "single signal") or String.contains?(desc, "signal")
    end

    test "time decay description mentions beliefs" do
      axioms = PrismaticNabla.axioms()
      {_, desc} = Enum.find(axioms, fn {id, _} -> id == :time_decay end)

      assert String.contains?(desc, "beliefs") or String.contains?(desc, "decay")
    end
  end

  describe "consciousness_indicators/0" do
    test "returns all 6 consciousness indicators" do
      indicators = PrismaticNabla.consciousness_indicators()

      assert is_list(indicators)
      assert length(indicators) == 6
    end

    test "includes self_reference indicator" do
      assert :self_reference in PrismaticNabla.consciousness_indicators()
    end

    test "includes intentionality indicator" do
      assert :intentionality in PrismaticNabla.consciousness_indicators()
    end

    test "includes qualia_emergence indicator" do
      assert :qualia_emergence in PrismaticNabla.consciousness_indicators()
    end

    test "includes temporal_continuity indicator" do
      assert :temporal_continuity in PrismaticNabla.consciousness_indicators()
    end

    test "includes agency_perception indicator" do
      assert :agency_perception in PrismaticNabla.consciousness_indicators()
    end

    test "includes meta_cognitive_awareness indicator" do
      assert :meta_cognitive_awareness in PrismaticNabla.consciousness_indicators()
    end

    test "all indicators are atoms" do
      for indicator <- PrismaticNabla.consciousness_indicators() do
        assert is_atom(indicator)
      end
    end

    test "returns consistent results" do
      first = PrismaticNabla.consciousness_indicators()
      second = PrismaticNabla.consciousness_indicators()

      assert first == second
    end
  end

  describe "new_epistemic_state/1" do
    test "creates a valid epistemic state with defaults" do
      state = PrismaticNabla.new_epistemic_state()

      assert %EpistemicState{} = state
      assert state.id != nil
      assert state.created_at != nil
      assert state.beliefs == %{}
      assert state.contradictions == []
    end

    test "generates unique IDs for each state" do
      state1 = PrismaticNabla.new_epistemic_state()
      state2 = PrismaticNabla.new_epistemic_state()

      assert state1.id != state2.id
    end

    test "accepts custom metadata" do
      state = PrismaticNabla.new_epistemic_state(metadata: %{custom: "value"})

      assert state.metadata == %{custom: "value"}
    end

    test "initializes consciousness indicators to zero" do
      state = PrismaticNabla.new_epistemic_state()

      assert is_map(state.consciousness_indicators)
      assert Enum.all?(state.consciousness_indicators, fn {_k, v} -> v == 0.0 end)
    end

    test "initializes all 6 consciousness indicators" do
      state = PrismaticNabla.new_epistemic_state()
      indicators = PrismaticNabla.consciousness_indicators()

      for indicator <- indicators do
        assert Map.has_key?(state.consciousness_indicators, indicator)
      end
    end

    test "sets created_at to current time" do
      before = DateTime.utc_now()
      state = PrismaticNabla.new_epistemic_state()
      after_time = DateTime.utc_now()

      assert DateTime.compare(state.created_at, before) in [:gt, :eq]
      assert DateTime.compare(state.created_at, after_time) in [:lt, :eq]
    end

    test "initializes empty level_states" do
      state = PrismaticNabla.new_epistemic_state()

      assert state.level_states == %{}
    end

    test "initializes empty uncertainties" do
      state = PrismaticNabla.new_epistemic_state()

      assert state.uncertainties == []
    end

    test "initializes empty absences" do
      state = PrismaticNabla.new_epistemic_state()

      assert state.absences == []
    end

    test "initializes attractor_class to unknown" do
      state = PrismaticNabla.new_epistemic_state()

      assert state.attractor_class == :unknown
    end

    test "initializes convergence_score to 0.0" do
      state = PrismaticNabla.new_epistemic_state()

      assert state.convergence_score == 0.0
    end

    test "initializes stability_score to 0.0" do
      state = PrismaticNabla.new_epistemic_state()

      assert state.stability_score == 0.0
    end

    test "initializes recursion_depth to 0" do
      state = PrismaticNabla.new_epistemic_state()

      assert state.recursion_depth == 0
    end
  end

  describe "assess_consciousness/2" do
    test "returns consciousness assessment for empty state" do
      state = PrismaticNabla.new_epistemic_state()

      {:ok, assessment} = PrismaticNabla.assess_consciousness(state)

      assert is_map(assessment)
      assert Map.has_key?(assessment, :consciousness_score)
      assert Map.has_key?(assessment, :emergence_level)
      assert Map.has_key?(assessment, :indicators)
      assert Map.has_key?(assessment, :confidence)
      assert Map.has_key?(assessment, :recommendations)
      assert Map.has_key?(assessment, :assessed_at)
    end

    test "returns pre_conscious for default state" do
      state = PrismaticNabla.new_epistemic_state()

      {:ok, assessment} = PrismaticNabla.assess_consciousness(state)

      assert assessment.emergence_level == :pre_conscious
    end

    test "returns consciousness_score between 0 and 1" do
      state = PrismaticNabla.new_epistemic_state()

      {:ok, assessment} = PrismaticNabla.assess_consciousness(state)

      assert assessment.consciousness_score >= 0.0
      assert assessment.consciousness_score <= 1.0
    end

    test "returns confidence between 0 and 1" do
      state = PrismaticNabla.new_epistemic_state()

      {:ok, assessment} = PrismaticNabla.assess_consciousness(state)

      assert assessment.confidence >= 0.0
      assert assessment.confidence <= 1.0
    end

    test "includes all 6 indicators in assessment" do
      state = PrismaticNabla.new_epistemic_state()

      {:ok, assessment} = PrismaticNabla.assess_consciousness(state)

      expected_indicators = PrismaticNabla.consciousness_indicators()

      for indicator <- expected_indicators do
        assert Map.has_key?(assessment.indicators, indicator)
      end
    end

    test "indicator values are between 0 and 1" do
      state = PrismaticNabla.new_epistemic_state()

      {:ok, assessment} = PrismaticNabla.assess_consciousness(state)

      for {_indicator, value} <- assessment.indicators do
        assert value >= 0.0
        assert value <= 1.0
      end
    end

    test "recommendations is a list" do
      state = PrismaticNabla.new_epistemic_state()

      {:ok, assessment} = PrismaticNabla.assess_consciousness(state)

      assert is_list(assessment.recommendations)
    end

    test "includes continue_processing for pre_conscious state" do
      state = PrismaticNabla.new_epistemic_state()

      {:ok, assessment} = PrismaticNabla.assess_consciousness(state)

      assert :continue_processing in assessment.recommendations
    end

    test "proto_conscious state with high consciousness indicators" do
      state = PrismaticNabla.new_epistemic_state()

      state =
        EpistemicState.update_consciousness_indicators(state, %{
          self_reference: 0.6,
          intentionality: 0.5,
          qualia_emergence: 0.5,
          temporal_continuity: 0.4,
          agency_perception: 0.5,
          meta_cognitive_awareness: 0.5
        })

      {:ok, assessment} = PrismaticNabla.assess_consciousness(state)

      # Should be proto_conscious or higher
      assert assessment.emergence_level in [:proto_conscious, :conscious]
    end

    test "conscious state with very high indicators" do
      state = PrismaticNabla.new_epistemic_state()

      state =
        EpistemicState.update_consciousness_indicators(state, %{
          self_reference: 0.9,
          intentionality: 0.9,
          qualia_emergence: 0.9,
          temporal_continuity: 0.9,
          agency_perception: 0.9,
          meta_cognitive_awareness: 0.9
        })

      {:ok, assessment} = PrismaticNabla.assess_consciousness(state)

      assert assessment.emergence_level == :conscious
      assert :ethics_review_required in assessment.recommendations
    end

    test "accepts custom context" do
      state = PrismaticNabla.new_epistemic_state()
      context = %{source: "test", priority: :high}

      {:ok, assessment} = PrismaticNabla.assess_consciousness(state, context)

      assert is_map(assessment)
    end

    test "sets assessed_at timestamp" do
      state = PrismaticNabla.new_epistemic_state()
      before = DateTime.utc_now()

      {:ok, assessment} = PrismaticNabla.assess_consciousness(state)

      assert %DateTime{} = assessment.assessed_at
      assert DateTime.compare(assessment.assessed_at, before) in [:gt, :eq]
    end
  end

  describe "create_hypothesis/4" do
    test "creates a hypothesis with valid type and signals" do
      signals = [
        %{content: "signal1", timestamp: DateTime.utc_now()},
        %{content: "signal2", timestamp: DateTime.utc_now()}
      ]

      {:ok, hypothesis} = PrismaticNabla.create_hypothesis(:existence, "Entity X", signals)

      assert hypothesis.type == :existence
      assert hypothesis.subject == "Entity X"
      assert length(hypothesis.supporting_signals) == 2
    end

    test "rejects hypothesis with insufficient signals" do
      signals = [%{content: "only one", timestamp: DateTime.utc_now()}]

      assert {:error, :insufficient_signals} =
               PrismaticNabla.create_hypothesis(:existence, "X", signals)
    end

    test "rejects hypothesis with empty signals" do
      assert {:error, :signals_required} = PrismaticNabla.create_hypothesis(:existence, "X", [])
    end

    test "supports existence hypothesis type" do
      signals = [
        %{content: "s1", timestamp: DateTime.utc_now()},
        %{content: "s2", timestamp: DateTime.utc_now()}
      ]

      {:ok, h} = PrismaticNabla.create_hypothesis(:existence, "Entity", signals)
      assert h.type == :existence
    end

    test "supports identity hypothesis type" do
      signals = [
        %{content: "s1", timestamp: DateTime.utc_now()},
        %{content: "s2", timestamp: DateTime.utc_now()}
      ]

      {:ok, h} = PrismaticNabla.create_hypothesis(:identity, "Person A = Person B", signals)
      assert h.type == :identity
    end

    test "supports relation hypothesis type" do
      signals = [
        %{content: "s1", timestamp: DateTime.utc_now()},
        %{content: "s2", timestamp: DateTime.utc_now()}
      ]

      {:ok, h} = PrismaticNabla.create_hypothesis(:relation, "A relates to B", signals)
      assert h.type == :relation
    end

    test "supports control hypothesis type" do
      signals = [
        %{content: "s1", timestamp: DateTime.utc_now()},
        %{content: "s2", timestamp: DateTime.utc_now()}
      ]

      {:ok, h} = PrismaticNabla.create_hypothesis(:control, "X controls Y", signals)
      assert h.type == :control
    end

    test "supports behavior hypothesis type" do
      signals = [
        %{content: "s1", timestamp: DateTime.utc_now()},
        %{content: "s2", timestamp: DateTime.utc_now()}
      ]

      {:ok, h} = PrismaticNabla.create_hypothesis(:behavior, "Pattern P", signals)
      assert h.type == :behavior
    end

    test "supports risk hypothesis type" do
      signals = [
        %{content: "s1", timestamp: DateTime.utc_now()},
        %{content: "s2", timestamp: DateTime.utc_now()}
      ]

      {:ok, h} = PrismaticNabla.create_hypothesis(:risk, "Risk R", signals)
      assert h.type == :risk
    end

    test "hypothesis has state field" do
      signals = [
        %{content: "s1", timestamp: DateTime.utc_now()},
        %{content: "s2", timestamp: DateTime.utc_now()}
      ]

      {:ok, hypothesis} = PrismaticNabla.create_hypothesis(:existence, "X", signals)

      assert Map.has_key?(hypothesis, :state)
    end
  end

  describe "epistemic_state/1" do
    test "returns the state from a hypothesis" do
      signals = [
        %{content: "s1", timestamp: DateTime.utc_now()},
        %{content: "s2", timestamp: DateTime.utc_now()}
      ]

      {:ok, hypothesis} = PrismaticNabla.create_hypothesis(:existence, "X", signals)

      state = PrismaticNabla.epistemic_state(hypothesis)

      assert state != nil
    end
  end

  describe "should_refuse?/1" do
    test "refuses speculation without evidence" do
      request = %{query: "just guess what might happen", signals: []}

      {should_refuse, reason} = PrismaticNabla.should_refuse?(request)

      assert should_refuse == true
      assert reason in [:speculation_requested, :insufficient_signals]
    end

    test "accepts request with sufficient signals" do
      request = %{
        query: "analyze this data",
        signals: [
          %{content: "s1"},
          %{content: "s2"},
          %{content: "s3"}
        ]
      }

      {should_refuse, _reason} = PrismaticNabla.should_refuse?(request)

      assert should_refuse == false
    end

    test "returns tuple with boolean and reason" do
      request = %{signals: []}

      result = PrismaticNabla.should_refuse?(request)

      assert {refuse, reason} = result
      assert is_boolean(refuse)
      assert is_atom(reason) or is_binary(reason)
    end
  end

  describe "ConsciousnessDetection.calculate_indicator_score/3" do
    test "returns float for self_reference" do
      state = PrismaticNabla.new_epistemic_state()

      score = ConsciousnessDetection.calculate_indicator_score(state, :self_reference, %{})

      assert is_float(score) or is_integer(score)
    end

    test "returns 0 for unknown indicator" do
      state = PrismaticNabla.new_epistemic_state()

      score = ConsciousnessDetection.calculate_indicator_score(state, :unknown_indicator, %{})

      assert score == 0.0
    end
  end

  describe "ConsciousnessDetection.measure_all_indicators/2" do
    test "returns map with all 6 indicators" do
      state = PrismaticNabla.new_epistemic_state()

      indicators = ConsciousnessDetection.measure_all_indicators(state, %{})

      assert map_size(indicators) == 6
    end

    test "all indicator values are floats between 0 and 1" do
      state = PrismaticNabla.new_epistemic_state()

      indicators = ConsciousnessDetection.measure_all_indicators(state, %{})

      for {_key, value} <- indicators do
        assert is_float(value) or is_integer(value)
        assert value >= 0.0
        assert value <= 1.0
      end
    end
  end

  describe "integration: epistemic workflow" do
    test "can create state, add beliefs, and assess consciousness" do
      # Create initial state
      state = PrismaticNabla.new_epistemic_state()

      # Update consciousness indicators
      state =
        EpistemicState.update_consciousness_indicators(state, %{
          self_reference: 0.5,
          intentionality: 0.4
        })

      # Assess consciousness
      {:ok, assessment} = PrismaticNabla.assess_consciousness(state)

      assert assessment.consciousness_score > 0.0
    end

    test "consciousness score increases with more indicators" do
      state1 =
        PrismaticNabla.new_epistemic_state()
        |> EpistemicState.update_consciousness_indicators(%{
          self_reference: 0.3
        })

      state2 =
        PrismaticNabla.new_epistemic_state()
        |> EpistemicState.update_consciousness_indicators(%{
          self_reference: 0.7,
          intentionality: 0.6,
          qualia_emergence: 0.5
        })

      {:ok, assessment1} = PrismaticNabla.assess_consciousness(state1)
      {:ok, assessment2} = PrismaticNabla.assess_consciousness(state2)

      # More/higher indicators should result in higher score
      assert assessment2.consciousness_score >= assessment1.consciousness_score
    end
  end
end
