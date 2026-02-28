defmodule PrismaticNabla.EpistemicStateMachineTest do
  @moduledoc """
  Comprehensive tests for PrismaticNabla.EpistemicStateMachine module.

  Tests all public functions including:
  - EpistemicStateMachine.new/1 - Create new state machine
  - EpistemicStateMachine.transition/3 - Attempt state transition
  - EpistemicStateMachine.current_state/1 - Get current state
  - EpistemicStateMachine.can_transition?/2 - Check if transition is valid
  - EpistemicStateMachine.history/1 - Get state transition history
  - EpistemicStateMachine.valid_states/0 - Get all valid states
  - EpistemicStateMachine.terminal_states/0 - Get terminal states
  - EpistemicStateMachine.terminal?/1 - Check if in terminal state
  - EpistemicStateMachine.valid_triggers/1 - Get valid triggers for current state
  - EpistemicStateMachine.set_guard/3 - Add transition guard
  - EpistemicStateMachine.remove_guard/2 - Remove transition guard
  - EpistemicStateMachine.update_metadata/2 - Update metadata
  - EpistemicStateMachine.time_in_state/1 - Get time in current state
  - EpistemicStateMachine.to_map/1 - Serialize to map
  """

  use ExUnit.Case, async: true

  alias PrismaticNabla.EpistemicStateMachine

  describe "new/1" do
    test "creates state machine with defaults" do
      {:ok, esm} = EpistemicStateMachine.new()

      assert %EpistemicStateMachine{} = esm
      assert String.starts_with?(esm.id, "esm-")
      assert esm.current_state == :unknown
      assert esm.history == []
      assert esm.guards == %{}
      assert %DateTime{} = esm.created_at
      assert esm.updated_at == nil
      assert esm.metadata == %{}
    end

    test "creates state machine with custom ID" do
      {:ok, esm} = EpistemicStateMachine.new(id: "esm-custom-123")

      assert esm.id == "esm-custom-123"
    end

    test "creates state machine with guards" do
      guard = fn _esm -> true end
      {:ok, esm} = EpistemicStateMachine.new(guards: %{hypothesize: guard})

      assert is_function(esm.guards[:hypothesize], 1)
    end

    test "creates state machine with metadata" do
      metadata = %{subject: "test-entity", confidence: 0.5}
      {:ok, esm} = EpistemicStateMachine.new(metadata: metadata)

      assert esm.metadata == metadata
    end

    test "generates unique IDs" do
      {:ok, esm1} = EpistemicStateMachine.new()
      {:ok, esm2} = EpistemicStateMachine.new()

      assert esm1.id != esm2.id
    end
  end

  describe "transition/3" do
    test "valid transition from unknown to hypothesized" do
      {:ok, esm} = EpistemicStateMachine.new()

      {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)

      assert esm.current_state == :hypothesized
    end

    test "valid transition from hypothesized to supported" do
      {:ok, esm} = EpistemicStateMachine.new()
      {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)

      {:ok, esm} = EpistemicStateMachine.transition(esm, :support)

      assert esm.current_state == :supported
    end

    test "valid transition from hypothesized to refuted" do
      {:ok, esm} = EpistemicStateMachine.new()
      {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)

      {:ok, esm} = EpistemicStateMachine.transition(esm, :refute)

      assert esm.current_state == :refuted
    end

    test "valid transition from supported to validated" do
      {:ok, esm} = EpistemicStateMachine.new()
      {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)
      {:ok, esm} = EpistemicStateMachine.transition(esm, :support)

      {:ok, esm} = EpistemicStateMachine.transition(esm, :validate)

      assert esm.current_state == :validated
    end

    test "valid expire transition from hypothesized" do
      {:ok, esm} = EpistemicStateMachine.new()
      {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)

      {:ok, esm} = EpistemicStateMachine.transition(esm, :expire)

      assert esm.current_state == :expired
    end

    test "valid expire transition from supported" do
      {:ok, esm} = EpistemicStateMachine.new()
      {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)
      {:ok, esm} = EpistemicStateMachine.transition(esm, :support)

      {:ok, esm} = EpistemicStateMachine.transition(esm, :expire)

      assert esm.current_state == :expired
    end

    test "valid expire transition from validated" do
      {:ok, esm} = EpistemicStateMachine.new()
      {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)
      {:ok, esm} = EpistemicStateMachine.transition(esm, :support)
      {:ok, esm} = EpistemicStateMachine.transition(esm, :validate)

      {:ok, esm} = EpistemicStateMachine.transition(esm, :expire)

      assert esm.current_state == :expired
    end

    test "valid expire transition from refuted" do
      {:ok, esm} = EpistemicStateMachine.new()
      {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)
      {:ok, esm} = EpistemicStateMachine.transition(esm, :refute)

      {:ok, esm} = EpistemicStateMachine.transition(esm, :expire)

      assert esm.current_state == :expired
    end

    test "invalid transition from unknown to supported" do
      {:ok, esm} = EpistemicStateMachine.new()

      result = EpistemicStateMachine.transition(esm, :support)

      assert {:error, {:invalid_transition, :unknown, :support}} = result
    end

    test "invalid transition from unknown to validated" do
      {:ok, esm} = EpistemicStateMachine.new()

      result = EpistemicStateMachine.transition(esm, :validate)

      assert {:error, {:invalid_transition, :unknown, :validate}} = result
    end

    test "invalid transition from hypothesized to validated (skipping supported)" do
      {:ok, esm} = EpistemicStateMachine.new()
      {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)

      result = EpistemicStateMachine.transition(esm, :validate)

      assert {:error, {:invalid_transition, :hypothesized, :validate}} = result
    end

    test "cannot transition from terminal state (expired)" do
      {:ok, esm} = EpistemicStateMachine.new()
      {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)
      {:ok, esm} = EpistemicStateMachine.transition(esm, :expire)

      result = EpistemicStateMachine.transition(esm, :hypothesize)

      assert {:error, :terminal_state} = result
    end

    test "records transition in history" do
      {:ok, esm} = EpistemicStateMachine.new()

      {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)

      assert length(esm.history) == 1
      [record] = esm.history
      assert record.from == :unknown
      assert record.to == :hypothesized
      assert record.trigger == :hypothesize
      assert %DateTime{} = record.timestamp
    end

    test "records transition metadata" do
      {:ok, esm} = EpistemicStateMachine.new()
      metadata = %{reason: "observed pattern", confidence: 0.7}

      {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize, metadata: metadata)

      [record] = esm.history
      assert record.metadata == metadata
    end

    test "updates updated_at timestamp" do
      {:ok, esm} = EpistemicStateMachine.new()
      assert esm.updated_at == nil

      {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)

      assert %DateTime{} = esm.updated_at
    end

    test "history is ordered newest first" do
      {:ok, esm} = EpistemicStateMachine.new()

      {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)
      {:ok, esm} = EpistemicStateMachine.transition(esm, :support)
      {:ok, esm} = EpistemicStateMachine.transition(esm, :validate)

      [latest, middle, earliest] = esm.history
      assert latest.trigger == :validate
      assert middle.trigger == :support
      assert earliest.trigger == :hypothesize
    end

    test "guard failure blocks transition" do
      guard = fn _esm -> false end
      {:ok, esm} = EpistemicStateMachine.new(guards: %{hypothesize: guard})

      result = EpistemicStateMachine.transition(esm, :hypothesize)

      assert {:error, {:guard_failed, :hypothesize}} = result
    end

    test "guard success allows transition" do
      guard = fn _esm -> true end
      {:ok, esm} = EpistemicStateMachine.new(guards: %{hypothesize: guard})

      {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)

      assert esm.current_state == :hypothesized
    end

    test "guard can access state machine metadata" do
      guard = fn esm -> Map.get(esm.metadata, :has_evidence, false) end
      {:ok, esm} = EpistemicStateMachine.new(guards: %{support: guard})
      {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)

      # Without evidence, guard fails
      result = EpistemicStateMachine.transition(esm, :support)
      assert {:error, {:guard_failed, :support}} = result

      # With evidence, guard passes
      esm = EpistemicStateMachine.update_metadata(esm, %{has_evidence: true})
      {:ok, esm} = EpistemicStateMachine.transition(esm, :support)
      assert esm.current_state == :supported
    end
  end

  describe "current_state/1" do
    test "returns :unknown for new state machine" do
      {:ok, esm} = EpistemicStateMachine.new()

      assert EpistemicStateMachine.current_state(esm) == :unknown
    end

    test "returns correct state after transitions" do
      {:ok, esm} = EpistemicStateMachine.new()
      {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)
      {:ok, esm} = EpistemicStateMachine.transition(esm, :support)

      assert EpistemicStateMachine.current_state(esm) == :supported
    end
  end

  describe "can_transition?/2" do
    test "returns true for valid transition from unknown" do
      {:ok, esm} = EpistemicStateMachine.new()

      assert EpistemicStateMachine.can_transition?(esm, :hypothesize) == true
    end

    test "returns false for invalid transition from unknown" do
      {:ok, esm} = EpistemicStateMachine.new()

      assert EpistemicStateMachine.can_transition?(esm, :validate) == false
      assert EpistemicStateMachine.can_transition?(esm, :support) == false
      assert EpistemicStateMachine.can_transition?(esm, :refute) == false
    end

    test "returns true for valid transitions from hypothesized" do
      {:ok, esm} = EpistemicStateMachine.new()
      {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)

      assert EpistemicStateMachine.can_transition?(esm, :support) == true
      assert EpistemicStateMachine.can_transition?(esm, :refute) == true
      assert EpistemicStateMachine.can_transition?(esm, :expire) == true
    end

    test "returns false for invalid transitions from hypothesized" do
      {:ok, esm} = EpistemicStateMachine.new()
      {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)

      assert EpistemicStateMachine.can_transition?(esm, :hypothesize) == false
      assert EpistemicStateMachine.can_transition?(esm, :validate) == false
    end

    test "returns false for terminal state" do
      {:ok, esm} = EpistemicStateMachine.new()
      {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)
      {:ok, esm} = EpistemicStateMachine.transition(esm, :expire)

      assert EpistemicStateMachine.can_transition?(esm, :hypothesize) == false
      assert EpistemicStateMachine.can_transition?(esm, :expire) == false
    end
  end

  describe "history/1" do
    test "returns empty list for new state machine" do
      {:ok, esm} = EpistemicStateMachine.new()

      assert EpistemicStateMachine.history(esm) == []
    end

    test "returns all transition records" do
      {:ok, esm} = EpistemicStateMachine.new()
      {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)
      {:ok, esm} = EpistemicStateMachine.transition(esm, :support)

      history = EpistemicStateMachine.history(esm)

      assert length(history) == 2
    end

    test "records contain all required fields" do
      {:ok, esm} = EpistemicStateMachine.new()
      {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)

      [record] = EpistemicStateMachine.history(esm)

      assert Map.has_key?(record, :from)
      assert Map.has_key?(record, :to)
      assert Map.has_key?(record, :trigger)
      assert Map.has_key?(record, :timestamp)
      assert Map.has_key?(record, :metadata)
    end
  end

  describe "valid_states/0" do
    test "returns all valid states" do
      states = EpistemicStateMachine.valid_states()

      assert :unknown in states
      assert :hypothesized in states
      assert :supported in states
      assert :validated in states
      assert :refuted in states
      assert :expired in states
      assert length(states) == 6
    end
  end

  describe "terminal_states/0" do
    test "returns terminal states" do
      states = EpistemicStateMachine.terminal_states()

      assert :expired in states
      assert length(states) == 1
    end
  end

  describe "terminal?/1" do
    test "returns false for unknown state" do
      {:ok, esm} = EpistemicStateMachine.new()

      assert EpistemicStateMachine.terminal?(esm) == false
    end

    test "returns false for hypothesized state" do
      {:ok, esm} = EpistemicStateMachine.new()
      {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)

      assert EpistemicStateMachine.terminal?(esm) == false
    end

    test "returns false for supported state" do
      {:ok, esm} = EpistemicStateMachine.new()
      {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)
      {:ok, esm} = EpistemicStateMachine.transition(esm, :support)

      assert EpistemicStateMachine.terminal?(esm) == false
    end

    test "returns false for validated state" do
      {:ok, esm} = EpistemicStateMachine.new()
      {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)
      {:ok, esm} = EpistemicStateMachine.transition(esm, :support)
      {:ok, esm} = EpistemicStateMachine.transition(esm, :validate)

      assert EpistemicStateMachine.terminal?(esm) == false
    end

    test "returns false for refuted state" do
      {:ok, esm} = EpistemicStateMachine.new()
      {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)
      {:ok, esm} = EpistemicStateMachine.transition(esm, :refute)

      assert EpistemicStateMachine.terminal?(esm) == false
    end

    test "returns true for expired state" do
      {:ok, esm} = EpistemicStateMachine.new()
      {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)
      {:ok, esm} = EpistemicStateMachine.transition(esm, :expire)

      assert EpistemicStateMachine.terminal?(esm) == true
    end
  end

  describe "valid_triggers/1" do
    test "returns [:hypothesize] for unknown state" do
      {:ok, esm} = EpistemicStateMachine.new()

      triggers = EpistemicStateMachine.valid_triggers(esm)

      assert triggers == [:hypothesize]
    end

    test "returns [:support, :refute, :expire] for hypothesized state" do
      {:ok, esm} = EpistemicStateMachine.new()
      {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)

      triggers = EpistemicStateMachine.valid_triggers(esm)

      assert :support in triggers
      assert :refute in triggers
      assert :expire in triggers
      assert length(triggers) == 3
    end

    test "returns [:validate, :expire] for supported state" do
      {:ok, esm} = EpistemicStateMachine.new()
      {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)
      {:ok, esm} = EpistemicStateMachine.transition(esm, :support)

      triggers = EpistemicStateMachine.valid_triggers(esm)

      assert :validate in triggers
      assert :expire in triggers
      assert length(triggers) == 2
    end

    test "returns [:expire] for validated state" do
      {:ok, esm} = EpistemicStateMachine.new()
      {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)
      {:ok, esm} = EpistemicStateMachine.transition(esm, :support)
      {:ok, esm} = EpistemicStateMachine.transition(esm, :validate)

      triggers = EpistemicStateMachine.valid_triggers(esm)

      assert triggers == [:expire]
    end

    test "returns empty list for expired state" do
      {:ok, esm} = EpistemicStateMachine.new()
      {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)
      {:ok, esm} = EpistemicStateMachine.transition(esm, :expire)

      triggers = EpistemicStateMachine.valid_triggers(esm)

      assert triggers == []
    end
  end

  describe "set_guard/3" do
    test "adds guard for trigger" do
      {:ok, esm} = EpistemicStateMachine.new()
      guard = fn _esm -> true end

      esm = EpistemicStateMachine.set_guard(esm, :hypothesize, guard)

      assert is_function(esm.guards[:hypothesize], 1)
    end

    test "overwrites existing guard" do
      guard1 = fn _esm -> false end
      guard2 = fn _esm -> true end
      {:ok, esm} = EpistemicStateMachine.new(guards: %{hypothesize: guard1})

      esm = EpistemicStateMachine.set_guard(esm, :hypothesize, guard2)

      # The new guard should allow transition
      {:ok, _esm} = EpistemicStateMachine.transition(esm, :hypothesize)
    end

    test "does not affect other guards" do
      guard1 = fn _esm -> false end
      guard2 = fn _esm -> true end
      {:ok, esm} = EpistemicStateMachine.new(guards: %{support: guard1})

      esm = EpistemicStateMachine.set_guard(esm, :hypothesize, guard2)

      assert is_function(esm.guards[:support], 1)
      assert is_function(esm.guards[:hypothesize], 1)
    end
  end

  describe "remove_guard/2" do
    test "removes existing guard" do
      guard = fn _esm -> false end
      {:ok, esm} = EpistemicStateMachine.new(guards: %{hypothesize: guard})

      esm = EpistemicStateMachine.remove_guard(esm, :hypothesize)

      assert esm.guards[:hypothesize] == nil
      # Now transition should work
      {:ok, _esm} = EpistemicStateMachine.transition(esm, :hypothesize)
    end

    test "does nothing for non-existent guard" do
      {:ok, esm} = EpistemicStateMachine.new()

      esm = EpistemicStateMachine.remove_guard(esm, :hypothesize)

      assert esm.guards == %{}
    end
  end

  describe "update_metadata/2" do
    test "adds metadata" do
      {:ok, esm} = EpistemicStateMachine.new()

      esm = EpistemicStateMachine.update_metadata(esm, %{key: "value"})

      assert esm.metadata == %{key: "value"}
    end

    test "merges with existing metadata" do
      {:ok, esm} = EpistemicStateMachine.new(metadata: %{existing: "data"})

      esm = EpistemicStateMachine.update_metadata(esm, %{new: "data"})

      assert esm.metadata == %{existing: "data", new: "data"}
    end

    test "overwrites conflicting keys" do
      {:ok, esm} = EpistemicStateMachine.new(metadata: %{key: "old"})

      esm = EpistemicStateMachine.update_metadata(esm, %{key: "new"})

      assert esm.metadata == %{key: "new"}
    end

    test "updates updated_at timestamp" do
      {:ok, esm} = EpistemicStateMachine.new()
      assert esm.updated_at == nil

      esm = EpistemicStateMachine.update_metadata(esm, %{})

      assert %DateTime{} = esm.updated_at
    end
  end

  describe "time_in_state/1" do
    test "returns non-negative integer for new state machine" do
      {:ok, esm} = EpistemicStateMachine.new()

      time = EpistemicStateMachine.time_in_state(esm)

      assert is_integer(time)
      assert time >= 0
    end

    test "increases over time" do
      {:ok, esm} = EpistemicStateMachine.new()

      time1 = EpistemicStateMachine.time_in_state(esm)
      Process.sleep(100)
      time2 = EpistemicStateMachine.time_in_state(esm)

      # Due to timing, time2 should be >= time1
      assert time2 >= time1
    end

    test "resets after transition" do
      {:ok, esm} = EpistemicStateMachine.new()
      Process.sleep(100)

      {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)
      time = EpistemicStateMachine.time_in_state(esm)

      # Should be very small after transition
      assert time < 2
    end
  end

  describe "to_map/1" do
    test "serializes state machine to map" do
      {:ok, esm} = EpistemicStateMachine.new()

      map = EpistemicStateMachine.to_map(esm)

      assert is_map(map)
      assert map.id == esm.id
      assert map.current_state == :unknown
      assert map.is_terminal == false
      assert map.valid_triggers == [:hypothesize]
      assert map.transition_count == 0
      assert is_integer(map.time_in_state_seconds)
      assert map.history == []
      assert is_binary(map.created_at)
      assert map.updated_at == nil
      assert map.metadata == %{}
    end

    test "includes history with serialized timestamps" do
      {:ok, esm} = EpistemicStateMachine.new()

      {:ok, esm} =
        EpistemicStateMachine.transition(esm, :hypothesize, metadata: %{reason: "test"})

      map = EpistemicStateMachine.to_map(esm)

      assert map.transition_count == 1
      [record] = map.history
      assert record.from == :unknown
      assert record.to == :hypothesized
      assert record.trigger == :hypothesize
      assert is_binary(record.timestamp)
      assert record.metadata == %{reason: "test"}
    end

    test "includes terminal state info" do
      {:ok, esm} = EpistemicStateMachine.new()
      {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)
      {:ok, esm} = EpistemicStateMachine.transition(esm, :expire)

      map = EpistemicStateMachine.to_map(esm)

      assert map.is_terminal == true
      assert map.valid_triggers == []
    end

    test "created_at is ISO8601 formatted" do
      {:ok, esm} = EpistemicStateMachine.new()

      map = EpistemicStateMachine.to_map(esm)

      assert {:ok, _, _} = DateTime.from_iso8601(map.created_at)
    end

    test "updated_at is ISO8601 formatted when present" do
      {:ok, esm} = EpistemicStateMachine.new()
      {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)

      map = EpistemicStateMachine.to_map(esm)

      assert {:ok, _, _} = DateTime.from_iso8601(map.updated_at)
    end
  end

  describe "full lifecycle scenarios" do
    test "happy path: unknown -> hypothesized -> supported -> validated" do
      {:ok, esm} = EpistemicStateMachine.new()

      {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)
      assert esm.current_state == :hypothesized

      {:ok, esm} = EpistemicStateMachine.transition(esm, :support)
      assert esm.current_state == :supported

      {:ok, esm} = EpistemicStateMachine.transition(esm, :validate)
      assert esm.current_state == :validated

      assert length(esm.history) == 3
    end

    test "refutation path: unknown -> hypothesized -> refuted" do
      {:ok, esm} = EpistemicStateMachine.new()

      {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)
      {:ok, esm} = EpistemicStateMachine.transition(esm, :refute)

      assert esm.current_state == :refuted
      assert length(esm.history) == 2
    end

    test "expiration from any non-terminal state" do
      # From hypothesized
      {:ok, esm1} = EpistemicStateMachine.new()
      {:ok, esm1} = EpistemicStateMachine.transition(esm1, :hypothesize)
      {:ok, esm1} = EpistemicStateMachine.transition(esm1, :expire)
      assert esm1.current_state == :expired

      # From supported
      {:ok, esm2} = EpistemicStateMachine.new()
      {:ok, esm2} = EpistemicStateMachine.transition(esm2, :hypothesize)
      {:ok, esm2} = EpistemicStateMachine.transition(esm2, :support)
      {:ok, esm2} = EpistemicStateMachine.transition(esm2, :expire)
      assert esm2.current_state == :expired

      # From validated
      {:ok, esm3} = EpistemicStateMachine.new()
      {:ok, esm3} = EpistemicStateMachine.transition(esm3, :hypothesize)
      {:ok, esm3} = EpistemicStateMachine.transition(esm3, :support)
      {:ok, esm3} = EpistemicStateMachine.transition(esm3, :validate)
      {:ok, esm3} = EpistemicStateMachine.transition(esm3, :expire)
      assert esm3.current_state == :expired
    end

    test "conditional transition with metadata-based guard" do
      # Guard requires confidence >= 0.7 for support
      confidence_guard = fn esm ->
        Map.get(esm.metadata, :confidence, 0.0) >= 0.7
      end

      {:ok, esm} = EpistemicStateMachine.new(guards: %{support: confidence_guard})
      {:ok, esm} = EpistemicStateMachine.transition(esm, :hypothesize)

      # Low confidence - guard fails
      esm = EpistemicStateMachine.update_metadata(esm, %{confidence: 0.5})
      assert {:error, {:guard_failed, :support}} = EpistemicStateMachine.transition(esm, :support)

      # High confidence - guard passes
      esm = EpistemicStateMachine.update_metadata(esm, %{confidence: 0.8})
      {:ok, esm} = EpistemicStateMachine.transition(esm, :support)
      assert esm.current_state == :supported
    end
  end
end
