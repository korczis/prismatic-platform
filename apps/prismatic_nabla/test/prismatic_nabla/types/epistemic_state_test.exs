defmodule PrismaticNabla.Types.EpistemicStateTest do
  @moduledoc """
  Comprehensive tests for PrismaticNabla.Types.EpistemicState module.

  Tests all public functions including:
  - EpistemicState.new/1 - Create new epistemic state
  - EpistemicState.add_belief/2 - Add belief to state
  - EpistemicState.record_contradiction/4 - Record contradiction between beliefs
  - EpistemicState.record_absence/4 - Record absence of expected signal
  - EpistemicState.update_level_state/4 - Update state for nabla level
  - EpistemicState.update_consciousness_indicators/2 - Update consciousness indicators
  - EpistemicState.consciousness_score/1 - Calculate overall consciousness score
  - EpistemicState.emergence_level/1 - Determine emergence level
  - EpistemicState.update_attractor_class/2 - Update attractor classification
  - EpistemicState.update_scores/3 - Update convergence and stability scores
  - EpistemicState.apply_time_decay/2 - Apply time decay to beliefs
  - EpistemicState.confident_beliefs/2 - Get beliefs above confidence threshold
  - EpistemicState.get_level_output/2 - Get output from specific level
  - EpistemicState.level_processed?/2 - Check if level was processed
  - EpistemicState.consciousness_indicators/0 - Get list of indicators
  - EpistemicState.to_map/1 - Serialize state to map
  """

  use ExUnit.Case, async: true

  alias PrismaticNabla.Types.{Belief, EpistemicState, Signal}

  # Helper functions
  # Create a signal map with id field (required by Belief.from_signals)
  defp build_test_signal_map(modality, content, confidence) do
    %{
      id: "sig-" <> (:crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)),
      modality: modality,
      content: content,
      confidence: confidence,
      source: :test,
      timestamp: DateTime.utc_now(),
      metadata: %{}
    }
  end

  # Create Signal struct for direct Signal function tests
  defp build_test_signal(modality, content, confidence) do
    Signal.new(
      modality: modality,
      content: content,
      confidence: confidence,
      source: :test,
      timestamp: DateTime.utc_now()
    )
  end

  defp build_test_belief(content, confidence, opts \\ []) do
    signal = build_test_signal_map(:textual, content, confidence)
    {:ok, belief} = Belief.from_signals([signal], content, opts)
    belief
  end

  describe "new/1" do
    test "creates empty epistemic state with defaults" do
      state = EpistemicState.new()

      assert %EpistemicState{} = state
      assert String.starts_with?(state.id, "eps-")
      assert %DateTime{} = state.created_at
      assert state.updated_at == nil
      assert state.beliefs == %{}
      assert state.contradictions == []
      assert state.uncertainties == []
      assert state.absences == []
      assert state.level_states == %{}
      assert state.attractor_class == :unknown
      assert state.convergence_score == 0.0
      assert state.stability_score == 0.0
      assert state.recursion_depth == 0
      assert state.metadata == %{}
    end

    test "creates state with custom ID" do
      state = EpistemicState.new(id: "custom-id-123")

      assert state.id == "custom-id-123"
    end

    test "creates state with initial beliefs" do
      belief = build_test_belief("Initial belief", 0.8)
      beliefs = %{belief.id => belief}

      state = EpistemicState.new(beliefs: beliefs)

      assert map_size(state.beliefs) == 1
      assert Map.has_key?(state.beliefs, belief.id)
    end

    test "creates state with custom metadata" do
      metadata = %{experiment: "test-001", version: 1}

      state = EpistemicState.new(metadata: metadata)

      assert state.metadata == metadata
    end

    test "initializes consciousness indicators to 0.0" do
      state = EpistemicState.new()

      indicators = state.consciousness_indicators

      assert indicators[:self_reference] == 0.0
      assert indicators[:intentionality] == 0.0
      assert indicators[:qualia_emergence] == 0.0
      assert indicators[:temporal_continuity] == 0.0
      assert indicators[:agency_perception] == 0.0
      assert indicators[:meta_cognitive_awareness] == 0.0
    end

    test "generates unique IDs" do
      state1 = EpistemicState.new()
      state2 = EpistemicState.new()

      assert state1.id != state2.id
    end

    test "uses provided created_at timestamp" do
      timestamp = ~U[2025-01-01 12:00:00Z]

      state = EpistemicState.new(created_at: timestamp)

      assert state.created_at == timestamp
    end
  end

  describe "add_belief/2" do
    test "adds belief to empty state" do
      state = EpistemicState.new()
      belief = build_test_belief("New belief", 0.8)

      updated = EpistemicState.add_belief(state, belief)

      assert map_size(updated.beliefs) == 1
      assert updated.beliefs[belief.id] == belief
    end

    test "adds multiple beliefs" do
      state = EpistemicState.new()
      belief1 = build_test_belief("Belief 1", 0.8)
      belief2 = build_test_belief("Belief 2", 0.7)

      updated =
        state
        |> EpistemicState.add_belief(belief1)
        |> EpistemicState.add_belief(belief2)

      assert map_size(updated.beliefs) == 2
    end

    test "updates updated_at timestamp" do
      state = EpistemicState.new()
      belief = build_test_belief("Test", 0.8)

      updated = EpistemicState.add_belief(state, belief)

      assert %DateTime{} = updated.updated_at
    end

    test "overwrites belief with same ID" do
      state = EpistemicState.new()
      belief1 = build_test_belief("Original", 0.8)

      # Create belief with same ID but different content
      belief2 = %{belief1 | content: "Updated", confidence: 0.9}

      updated =
        state
        |> EpistemicState.add_belief(belief1)
        |> EpistemicState.add_belief(belief2)

      assert map_size(updated.beliefs) == 1
      assert updated.beliefs[belief1.id].content == "Updated"
    end
  end

  describe "record_contradiction/4" do
    test "records contradiction between two beliefs" do
      state = EpistemicState.new()

      updated = EpistemicState.record_contradiction(state, "belief-a", "belief-b")

      assert length(updated.contradictions) == 1
      contradiction = hd(updated.contradictions)
      assert contradiction.belief_a == "belief-a"
      assert contradiction.belief_b == "belief-b"
    end

    test "records contradiction with default medium severity" do
      state = EpistemicState.new()

      updated = EpistemicState.record_contradiction(state, "a", "b")

      contradiction = hd(updated.contradictions)
      assert contradiction.severity == :medium
    end

    test "records contradiction with custom severity" do
      state = EpistemicState.new()

      updated = EpistemicState.record_contradiction(state, "a", "b", severity: :critical)

      contradiction = hd(updated.contradictions)
      assert contradiction.severity == :critical
    end

    test "records contradiction with custom context" do
      state = EpistemicState.new()
      context = %{reason: "logical inconsistency", level: 4}

      updated = EpistemicState.record_contradiction(state, "a", "b", context: context)

      contradiction = hd(updated.contradictions)
      assert contradiction.context == context
    end

    test "records multiple contradictions" do
      state = EpistemicState.new()

      updated =
        state
        |> EpistemicState.record_contradiction("a", "b")
        |> EpistemicState.record_contradiction("b", "c")
        |> EpistemicState.record_contradiction("a", "c")

      assert length(updated.contradictions) == 3
    end

    test "sets detected_at timestamp" do
      state = EpistemicState.new()

      updated = EpistemicState.record_contradiction(state, "a", "b")

      contradiction = hd(updated.contradictions)
      assert %DateTime{} = contradiction.detected_at
    end

    test "updates updated_at timestamp" do
      state = EpistemicState.new()

      updated = EpistemicState.record_contradiction(state, "a", "b")

      assert %DateTime{} = updated.updated_at
    end
  end

  describe "record_absence/4" do
    test "records absence of expected signal" do
      state = EpistemicState.new()
      context = %{expected_source: :sensor}

      updated = EpistemicState.record_absence(state, :visual_signal, context)

      assert length(updated.absences) == 1
      absence = hd(updated.absences)
      assert absence.expected_signal == :visual_signal
      assert absence.context == context
    end

    test "records absence with default informative value" do
      state = EpistemicState.new()

      updated = EpistemicState.record_absence(state, :signal, %{})

      absence = hd(updated.absences)
      assert absence.informative_value == 0.5
    end

    test "records absence with custom informative value" do
      state = EpistemicState.new()

      updated = EpistemicState.record_absence(state, :signal, %{}, 0.8)

      absence = hd(updated.absences)
      assert absence.informative_value == 0.8
    end

    test "records multiple absences" do
      state = EpistemicState.new()

      updated =
        state
        |> EpistemicState.record_absence(:signal_a, %{})
        |> EpistemicState.record_absence(:signal_b, %{})

      assert length(updated.absences) == 2
    end

    test "sets detected_at timestamp" do
      state = EpistemicState.new()

      updated = EpistemicState.record_absence(state, :signal, %{})

      absence = hd(updated.absences)
      assert %DateTime{} = absence.detected_at
    end
  end

  describe "update_level_state/4" do
    test "updates state for level 0" do
      state = EpistemicState.new()
      output = %{signals: [], processed: true}

      updated = EpistemicState.update_level_state(state, 0, output, 0.8)

      assert Map.has_key?(updated.level_states, 0)
      level_state = updated.level_states[0]
      assert level_state.level == 0
      assert level_state.processed == true
      assert level_state.output == output
      assert level_state.confidence == 0.8
    end

    test "updates recursion depth" do
      state = EpistemicState.new()

      updated =
        state
        |> EpistemicState.update_level_state(0, %{}, 0.8)
        |> EpistemicState.update_level_state(3, %{}, 0.7)
        |> EpistemicState.update_level_state(2, %{}, 0.6)

      assert updated.recursion_depth == 3
    end

    test "handles infinity level" do
      state = EpistemicState.new()

      updated = EpistemicState.update_level_state(state, :infinity, %{converged: true}, 0.9)

      assert Map.has_key?(updated.level_states, :infinity)
      assert updated.recursion_depth == 13
    end

    test "sets timestamp for level state" do
      state = EpistemicState.new()

      updated = EpistemicState.update_level_state(state, 5, %{}, 0.7)

      assert %DateTime{} = updated.level_states[5].timestamp
    end
  end

  describe "update_consciousness_indicators/2" do
    test "updates single indicator" do
      state = EpistemicState.new()

      updated = EpistemicState.update_consciousness_indicators(state, %{self_reference: 0.7})

      assert updated.consciousness_indicators[:self_reference] == 0.7
    end

    test "updates multiple indicators" do
      state = EpistemicState.new()

      updated =
        EpistemicState.update_consciousness_indicators(state, %{
          self_reference: 0.7,
          intentionality: 0.6,
          qualia_emergence: 0.5
        })

      assert updated.consciousness_indicators[:self_reference] == 0.7
      assert updated.consciousness_indicators[:intentionality] == 0.6
      assert updated.consciousness_indicators[:qualia_emergence] == 0.5
    end

    test "preserves unupdated indicators" do
      state = EpistemicState.new()

      # First update
      state = EpistemicState.update_consciousness_indicators(state, %{self_reference: 0.7})

      # Second update (different indicator)
      updated = EpistemicState.update_consciousness_indicators(state, %{intentionality: 0.6})

      assert updated.consciousness_indicators[:self_reference] == 0.7
      assert updated.consciousness_indicators[:intentionality] == 0.6
    end

    test "overwrites existing indicator values" do
      state = EpistemicState.new()

      state = EpistemicState.update_consciousness_indicators(state, %{self_reference: 0.5})
      updated = EpistemicState.update_consciousness_indicators(state, %{self_reference: 0.9})

      assert updated.consciousness_indicators[:self_reference] == 0.9
    end

    test "sets updated_at timestamp" do
      state = EpistemicState.new()

      updated = EpistemicState.update_consciousness_indicators(state, %{self_reference: 0.5})

      assert %DateTime{} = updated.updated_at
    end
  end

  describe "consciousness_score/1" do
    test "returns 0.0 for default state" do
      state = EpistemicState.new()

      assert EpistemicState.consciousness_score(state) == 0.0
    end

    test "calculates average of all indicators" do
      state = EpistemicState.new()

      state =
        EpistemicState.update_consciousness_indicators(state, %{
          self_reference: 0.6,
          intentionality: 0.6,
          qualia_emergence: 0.6,
          temporal_continuity: 0.6,
          agency_perception: 0.6,
          meta_cognitive_awareness: 0.6
        })

      assert EpistemicState.consciousness_score(state) == 0.6
    end

    test "handles mixed indicator values" do
      state = EpistemicState.new()

      state =
        EpistemicState.update_consciousness_indicators(state, %{
          self_reference: 1.0,
          intentionality: 0.5,
          qualia_emergence: 0.0,
          temporal_continuity: 0.5,
          agency_perception: 0.5,
          meta_cognitive_awareness: 0.5
        })

      # Average: (1.0 + 0.5 + 0.0 + 0.5 + 0.5 + 0.5) / 6 = 0.5
      assert EpistemicState.consciousness_score(state) == 0.5
    end

    test "rounds to 3 decimal places" do
      state = EpistemicState.new()

      state =
        EpistemicState.update_consciousness_indicators(state, %{
          self_reference: 0.333,
          intentionality: 0.333,
          qualia_emergence: 0.333,
          temporal_continuity: 0.333,
          agency_perception: 0.333,
          meta_cognitive_awareness: 0.333
        })

      score = EpistemicState.consciousness_score(state)
      assert score == 0.333
    end
  end

  describe "emergence_level/1" do
    test "returns pre_conscious for score < 0.5" do
      state = EpistemicState.new()

      state =
        EpistemicState.update_consciousness_indicators(state, %{
          self_reference: 0.3,
          intentionality: 0.3,
          qualia_emergence: 0.3,
          temporal_continuity: 0.3,
          agency_perception: 0.3,
          meta_cognitive_awareness: 0.3
        })

      assert EpistemicState.emergence_level(state) == :pre_conscious
    end

    test "returns proto_conscious for score >= 0.5 and < 0.8" do
      state = EpistemicState.new()

      state =
        EpistemicState.update_consciousness_indicators(state, %{
          self_reference: 0.6,
          intentionality: 0.6,
          qualia_emergence: 0.6,
          temporal_continuity: 0.6,
          agency_perception: 0.6,
          meta_cognitive_awareness: 0.6
        })

      assert EpistemicState.emergence_level(state) == :proto_conscious
    end

    test "returns conscious for score >= 0.8" do
      state = EpistemicState.new()

      state =
        EpistemicState.update_consciousness_indicators(state, %{
          self_reference: 0.9,
          intentionality: 0.9,
          qualia_emergence: 0.9,
          temporal_continuity: 0.9,
          agency_perception: 0.9,
          meta_cognitive_awareness: 0.9
        })

      assert EpistemicState.emergence_level(state) == :conscious
    end

    test "returns pre_conscious for default state" do
      state = EpistemicState.new()

      assert EpistemicState.emergence_level(state) == :pre_conscious
    end

    test "boundary at 0.5 is proto_conscious" do
      state = EpistemicState.new()

      state =
        EpistemicState.update_consciousness_indicators(state, %{
          self_reference: 0.5,
          intentionality: 0.5,
          qualia_emergence: 0.5,
          temporal_continuity: 0.5,
          agency_perception: 0.5,
          meta_cognitive_awareness: 0.5
        })

      assert EpistemicState.emergence_level(state) == :proto_conscious
    end

    test "boundary at 0.8 is conscious" do
      state = EpistemicState.new()

      state =
        EpistemicState.update_consciousness_indicators(state, %{
          self_reference: 0.8,
          intentionality: 0.8,
          qualia_emergence: 0.8,
          temporal_continuity: 0.8,
          agency_perception: 0.8,
          meta_cognitive_awareness: 0.8
        })

      assert EpistemicState.emergence_level(state) == :conscious
    end
  end

  describe "update_attractor_class/2" do
    test "updates to stable attractor" do
      state = EpistemicState.new()

      updated = EpistemicState.update_attractor_class(state, :stable)

      assert updated.attractor_class == :stable
    end

    test "updates to chaotic attractor" do
      state = EpistemicState.new()

      updated = EpistemicState.update_attractor_class(state, :chaotic)

      assert updated.attractor_class == :chaotic
    end

    test "updates to critical attractor" do
      state = EpistemicState.new()

      updated = EpistemicState.update_attractor_class(state, :critical)

      assert updated.attractor_class == :critical
    end

    test "sets updated_at timestamp" do
      state = EpistemicState.new()

      updated = EpistemicState.update_attractor_class(state, :stable)

      assert %DateTime{} = updated.updated_at
    end
  end

  describe "update_scores/3" do
    test "updates convergence and stability scores" do
      state = EpistemicState.new()

      updated = EpistemicState.update_scores(state, 0.85, 0.92)

      assert updated.convergence_score == 0.85
      assert updated.stability_score == 0.92
    end

    test "rounds scores to 3 decimal places" do
      state = EpistemicState.new()

      updated = EpistemicState.update_scores(state, 0.123456789, 0.987654321)

      assert updated.convergence_score == 0.123
      assert updated.stability_score == 0.988
    end

    test "sets updated_at timestamp" do
      state = EpistemicState.new()

      updated = EpistemicState.update_scores(state, 0.5, 0.5)

      assert %DateTime{} = updated.updated_at
    end
  end

  describe "apply_time_decay/2" do
    test "applies decay to belief confidence based on age" do
      # Create a belief with old timestamp
      old_signal = %Signal{
        modality: :textual,
        content: "old content",
        confidence: 0.8,
        source: :test,
        timestamp: DateTime.add(DateTime.utc_now(), -3600, :second),
        metadata: %{}
      }

      {:ok, old_belief} = Belief.from_signals([old_signal], "Old belief")

      # Manually set the belief's timestamp to be 1 hour old
      # (Belief.from_signals uses current time, not signal time)
      old_belief = %{old_belief | timestamp: DateTime.add(DateTime.utc_now(), -3600, :second)}

      state = EpistemicState.new()
      state = EpistemicState.add_belief(state, old_belief)

      # Apply time decay
      decayed = EpistemicState.apply_time_decay(state)

      # Belief confidence should be reduced
      decayed_belief = decayed.beliefs[old_belief.id]
      assert decayed_belief.confidence < old_belief.confidence
    end

    test "uses custom decay rate" do
      signal = build_test_signal(:textual, "test", 0.8)
      {:ok, belief} = Belief.from_signals([signal], "Test")

      state = EpistemicState.new()
      state = EpistemicState.add_belief(state, belief)

      # Very high decay rate
      decayed = EpistemicState.apply_time_decay(state, decay_rate: 1.0)

      # With high decay rate, even recent beliefs decay more
      decayed_belief = decayed.beliefs[belief.id]
      # Should still have some confidence (just created)
      assert decayed_belief.confidence > 0
    end

    test "updates last_updated on decayed beliefs" do
      signal = build_test_signal(:textual, "test", 0.8)
      {:ok, belief} = Belief.from_signals([signal], "Test")

      state = EpistemicState.new()
      state = EpistemicState.add_belief(state, belief)

      Process.sleep(10)

      decayed = EpistemicState.apply_time_decay(state)

      decayed_belief = decayed.beliefs[belief.id]
      assert DateTime.compare(decayed_belief.last_updated, belief.last_updated) in [:gt, :eq]
    end

    test "sets updated_at on state" do
      state = EpistemicState.new()

      decayed = EpistemicState.apply_time_decay(state)

      assert %DateTime{} = decayed.updated_at
    end
  end

  describe "confident_beliefs/2" do
    test "returns beliefs above default threshold (0.5)" do
      state = EpistemicState.new()

      belief1 = build_test_belief("High conf", 0.8)
      belief2 = build_test_belief("Low conf", 0.3)
      belief3 = build_test_belief("Mid conf", 0.6)

      state =
        state
        |> EpistemicState.add_belief(belief1)
        |> EpistemicState.add_belief(belief2)
        |> EpistemicState.add_belief(belief3)

      confident = EpistemicState.confident_beliefs(state)

      assert length(confident) == 2
      confidences = Enum.map(confident, & &1.confidence)
      assert 0.8 in confidences
      assert 0.6 in confidences
      refute 0.3 in confidences
    end

    test "returns beliefs above custom threshold" do
      state = EpistemicState.new()

      belief1 = build_test_belief("Very high", 0.9)
      belief2 = build_test_belief("High", 0.75)
      belief3 = build_test_belief("Low", 0.5)

      state =
        state
        |> EpistemicState.add_belief(belief1)
        |> EpistemicState.add_belief(belief2)
        |> EpistemicState.add_belief(belief3)

      confident = EpistemicState.confident_beliefs(state, 0.8)

      assert length(confident) == 1
      assert hd(confident).confidence == 0.9
    end

    test "returns empty list when no beliefs meet threshold" do
      state = EpistemicState.new()

      belief = build_test_belief("Low", 0.2)
      state = EpistemicState.add_belief(state, belief)

      confident = EpistemicState.confident_beliefs(state, 0.5)

      assert confident == []
    end

    test "includes beliefs at exactly the threshold" do
      state = EpistemicState.new()

      belief = build_test_belief("Exact", 0.5)
      state = EpistemicState.add_belief(state, belief)

      confident = EpistemicState.confident_beliefs(state, 0.5)

      assert length(confident) == 1
    end
  end

  describe "get_level_output/2" do
    test "returns output for processed level" do
      state = EpistemicState.new()
      output = %{result: "success", data: [1, 2, 3]}

      state = EpistemicState.update_level_state(state, 5, output, 0.8)

      assert {:ok, ^output} = EpistemicState.get_level_output(state, 5)
    end

    test "returns :not_processed for unprocessed level" do
      state = EpistemicState.new()

      assert :not_processed = EpistemicState.get_level_output(state, 3)
    end

    test "works for infinity level" do
      state = EpistemicState.new()
      output = %{converged: true}

      state = EpistemicState.update_level_state(state, :infinity, output, 0.95)

      assert {:ok, ^output} = EpistemicState.get_level_output(state, :infinity)
    end
  end

  describe "level_processed?/2" do
    test "returns true for processed level" do
      state = EpistemicState.new()
      state = EpistemicState.update_level_state(state, 4, %{}, 0.7)

      assert EpistemicState.level_processed?(state, 4) == true
    end

    test "returns false for unprocessed level" do
      state = EpistemicState.new()

      assert EpistemicState.level_processed?(state, 4) == false
    end

    test "works for infinity level" do
      state = EpistemicState.new()
      state = EpistemicState.update_level_state(state, :infinity, %{}, 0.9)

      assert EpistemicState.level_processed?(state, :infinity) == true
    end
  end

  describe "consciousness_indicators/0" do
    test "returns all 6 consciousness indicators" do
      indicators = EpistemicState.consciousness_indicators()

      assert length(indicators) == 6
      assert :self_reference in indicators
      assert :intentionality in indicators
      assert :qualia_emergence in indicators
      assert :temporal_continuity in indicators
      assert :agency_perception in indicators
      assert :meta_cognitive_awareness in indicators
    end

    test "returns consistent results" do
      assert EpistemicState.consciousness_indicators() ==
               EpistemicState.consciousness_indicators()
    end
  end

  describe "to_map/1" do
    test "serializes state to map" do
      state = EpistemicState.new()

      map = EpistemicState.to_map(state)

      assert is_map(map)
      assert map.id == state.id
      assert is_binary(map.created_at)
      assert map.belief_count == 0
      assert map.contradiction_count == 0
      assert map.uncertainty_count == 0
      assert map.absence_count == 0
      assert map.consciousness_score == 0.0
      assert map.emergence_level == :pre_conscious
      assert map.attractor_class == :unknown
      assert map.convergence_score == 0.0
      assert map.stability_score == 0.0
      assert map.recursion_depth == 0
    end

    test "includes correct counts" do
      state = EpistemicState.new()

      belief1 = build_test_belief("B1", 0.8)
      belief2 = build_test_belief("B2", 0.7)

      state =
        state
        |> EpistemicState.add_belief(belief1)
        |> EpistemicState.add_belief(belief2)
        |> EpistemicState.record_contradiction("a", "b")
        |> EpistemicState.record_absence(:signal, %{})

      map = EpistemicState.to_map(state)

      assert map.belief_count == 2
      assert map.contradiction_count == 1
      assert map.absence_count == 1
    end

    test "includes processed levels" do
      state = EpistemicState.new()

      state =
        state
        |> EpistemicState.update_level_state(0, %{}, 0.9)
        |> EpistemicState.update_level_state(1, %{}, 0.8)
        |> EpistemicState.update_level_state(4, %{}, 0.7)

      map = EpistemicState.to_map(state)

      assert 0 in map.processed_levels
      assert 1 in map.processed_levels
      assert 4 in map.processed_levels
    end

    test "formats timestamps as ISO8601" do
      state = EpistemicState.new()

      map = EpistemicState.to_map(state)

      # Should be valid ISO8601 format
      assert {:ok, _, _} = DateTime.from_iso8601(map.created_at)
    end

    test "handles nil updated_at" do
      state = EpistemicState.new()

      map = EpistemicState.to_map(state)

      assert map.updated_at == nil
    end
  end
end
