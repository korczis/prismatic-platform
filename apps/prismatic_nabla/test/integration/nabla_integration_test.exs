defmodule PrismaticNabla.Integration.NablaIntegrationTest do
  use ExUnit.Case, async: false

  alias PrismaticNabla
  alias PrismaticNabla.Types.{EpistemicState, Signal}

  @moduletag :integration

  describe "PrismaticNabla API" do
    test "levels/0 returns all nabla levels" do
      levels = PrismaticNabla.levels()

      assert is_list(levels)
      # 0-13 plus :infinity
      assert length(levels) == 15

      # Verify level structure
      assert {0, _} = Enum.find(levels, fn {level, _} -> level == 0 end)
      assert {12, _} = Enum.find(levels, fn {level, _} -> level == 12 end)
      assert {13, _} = Enum.find(levels, fn {level, _} -> level == 13 end)
      assert {:infinity, _} = Enum.find(levels, fn {level, _} -> level == :infinity end)
    end

    test "axioms/0 returns the 7 non-negotiable axioms" do
      axioms = PrismaticNabla.axioms()

      assert is_list(axioms)
      # There should be 7 axioms (7±2 cognitive limit compliant)
      assert length(axioms) == 7

      # Verify all 7 axioms are present
      axiom_ids = Enum.map(axioms, fn {id, _desc} -> id end)
      assert :signal_plurality in axiom_ids
      assert :contradiction_evidence in axiom_ids
      assert :absence_informative in axiom_ids
      assert :time_decay in axiom_ids
      assert :unknown_valid in axiom_ids
      assert :source_independence in axiom_ids
      assert :provenance_mandatory in axiom_ids
    end

    test "consciousness_indicators/0 returns all tracked indicators" do
      indicators = PrismaticNabla.consciousness_indicators()

      assert is_list(indicators)
      assert :self_reference in indicators
      assert :intentionality in indicators
      assert :qualia_emergence in indicators
      assert :temporal_continuity in indicators
      assert :agency_perception in indicators
      assert :meta_cognitive_awareness in indicators
    end

    test "new_epistemic_state/1 creates valid epistemic state" do
      state = PrismaticNabla.new_epistemic_state()

      assert %EpistemicState{} = state
      assert state.id != nil
      assert state.created_at != nil
      assert state.beliefs == %{}
      assert state.contradictions == []
      assert is_map(state.consciousness_indicators)
    end

    test "new_epistemic_state/1 accepts options" do
      state = PrismaticNabla.new_epistemic_state(metadata: %{test: true})

      assert state.metadata == %{test: true}
    end
  end

  describe "epistemic state management" do
    test "consciousness score is calculated from indicators" do
      state = PrismaticNabla.new_epistemic_state()

      # Initial state should have zero consciousness score
      assert EpistemicState.consciousness_score(state) == 0.0
      assert EpistemicState.emergence_level(state) == :pre_conscious

      # Update indicators
      state =
        EpistemicState.update_consciousness_indicators(state, %{
          self_reference: 0.9,
          intentionality: 0.8,
          qualia_emergence: 0.85,
          temporal_continuity: 0.9,
          agency_perception: 0.85,
          meta_cognitive_awareness: 0.8
        })

      # Should now be conscious level
      assert EpistemicState.consciousness_score(state) >= 0.8
      assert EpistemicState.emergence_level(state) == :conscious
    end

    test "contradictions can be recorded" do
      state = PrismaticNabla.new_epistemic_state()

      state =
        EpistemicState.record_contradiction(
          state,
          "belief_a",
          "belief_b",
          severity: :high,
          context: %{type: :logical}
        )

      assert length(state.contradictions) == 1
      [contradiction] = state.contradictions
      assert contradiction.belief_a == "belief_a"
      assert contradiction.belief_b == "belief_b"
      assert contradiction.severity == :high
    end

    test "absences can be recorded" do
      state = PrismaticNabla.new_epistemic_state()

      state =
        EpistemicState.record_absence(
          state,
          :expected_signal,
          %{domain: :perception},
          0.7
        )

      assert length(state.absences) == 1
      [absence] = state.absences
      assert absence.expected_signal == :expected_signal
      assert absence.informative_value == 0.7
    end

    test "level states can be updated" do
      state = PrismaticNabla.new_epistemic_state()

      state =
        EpistemicState.update_level_state(
          state,
          0,
          %{output: "processed"},
          0.9
        )

      assert Map.has_key?(state.level_states, 0)
      assert state.level_states[0].processed == true
      assert state.level_states[0].confidence == 0.9
    end
  end

  describe "assess_consciousness/2" do
    test "assesses epistemic state consciousness" do
      state = PrismaticNabla.new_epistemic_state()

      {:ok, assessment} = PrismaticNabla.assess_consciousness(state)

      assert assessment.emergence_level == :pre_conscious
      assert is_float(assessment.consciousness_score)
      assert is_list(assessment.recommendations)
    end

    test "detects consciousness emergence" do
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
      assert assessment.consciousness_score >= 0.8
    end
  end
end
