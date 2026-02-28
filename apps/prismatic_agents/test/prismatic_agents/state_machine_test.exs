defmodule PrismaticAgents.StateMachineTest do
  @moduledoc """
  Comprehensive tests for PrismaticAgents.StateMachine module.

  Tests state machine functionality including:
  - State definitions
  - Valid/invalid transitions
  - State persistence
  - State recovery
  - Telemetry events
  - History tracking
  """

  use ExUnit.Case, async: false

  alias PrismaticAgents.StateMachine

  @states_table :agent_states

  setup do
    # Clean up ETS table before each test
    if :ets.whereis(@states_table) != :undefined do
      :ets.delete_all_objects(@states_table)
    end

    # Generate unique agent ID for each test
    agent_id = "test-agent-#{System.unique_integer([:positive])}"

    {:ok, agent_id: agent_id}
  end

  describe "all_states/0" do
    test "returns all valid states" do
      states = StateMachine.all_states()

      assert is_list(states)
      assert length(states) == 6
      assert :idle in states
      assert :initializing in states
      assert :running in states
      assert :paused in states
      assert :completed in states
      assert :failed in states
    end
  end

  describe "valid_transitions_map/0" do
    test "returns valid transitions map" do
      transitions = StateMachine.valid_transitions_map()

      assert is_map(transitions)
      assert Map.keys(transitions) |> Enum.sort() ==
               [:completed, :failed, :idle, :initializing, :paused, :running]
    end

    test "idle can only transition to initializing" do
      transitions = StateMachine.valid_transitions_map()
      assert transitions[:idle] == [:initializing]
    end

    test "initializing can transition to running or failed" do
      transitions = StateMachine.valid_transitions_map()
      assert Enum.sort(transitions[:initializing]) == [:failed, :running]
    end

    test "running can transition to paused, completed, or failed" do
      transitions = StateMachine.valid_transitions_map()
      assert Enum.sort(transitions[:running]) == [:completed, :failed, :paused]
    end

    test "paused can transition to running or failed" do
      transitions = StateMachine.valid_transitions_map()
      assert Enum.sort(transitions[:paused]) == [:failed, :running]
    end

    test "completed can only transition to idle" do
      transitions = StateMachine.valid_transitions_map()
      assert transitions[:completed] == [:idle]
    end

    test "failed can only transition to idle" do
      transitions = StateMachine.valid_transitions_map()
      assert transitions[:failed] == [:idle]
    end
  end

  describe "valid_transition?/2" do
    test "returns true for valid transitions" do
      assert StateMachine.valid_transition?(:idle, :initializing)
      assert StateMachine.valid_transition?(:initializing, :running)
      assert StateMachine.valid_transition?(:initializing, :failed)
      assert StateMachine.valid_transition?(:running, :paused)
      assert StateMachine.valid_transition?(:running, :completed)
      assert StateMachine.valid_transition?(:running, :failed)
      assert StateMachine.valid_transition?(:paused, :running)
      assert StateMachine.valid_transition?(:paused, :failed)
      assert StateMachine.valid_transition?(:completed, :idle)
      assert StateMachine.valid_transition?(:failed, :idle)
    end

    test "returns false for invalid transitions" do
      refute StateMachine.valid_transition?(:idle, :running)
      refute StateMachine.valid_transition?(:idle, :paused)
      refute StateMachine.valid_transition?(:idle, :completed)
      refute StateMachine.valid_transition?(:idle, :failed)
      refute StateMachine.valid_transition?(:running, :initializing)
      refute StateMachine.valid_transition?(:completed, :running)
      refute StateMachine.valid_transition?(:failed, :running)
    end

    test "returns false for same-state transitions" do
      refute StateMachine.valid_transition?(:idle, :idle)
      refute StateMachine.valid_transition?(:running, :running)
      refute StateMachine.valid_transition?(:failed, :failed)
    end
  end

  describe "next_valid_states/1" do
    test "returns valid next states for idle" do
      assert StateMachine.next_valid_states(:idle) == [:initializing]
    end

    test "returns valid next states for running" do
      next_states = StateMachine.next_valid_states(:running)
      assert :paused in next_states
      assert :completed in next_states
      assert :failed in next_states
    end

    test "returns empty list for invalid state" do
      assert StateMachine.next_valid_states(:invalid_state) == []
    end
  end

  describe "initialize_state/1" do
    test "initializes agent state to idle", %{agent_id: agent_id} do
      assert {:ok, :idle} = StateMachine.initialize_state(agent_id)
    end

    test "persists the initialized state", %{agent_id: agent_id} do
      {:ok, :idle} = StateMachine.initialize_state(agent_id)

      assert {:ok, :idle} = StateMachine.get_state(agent_id)
    end

    test "creates history entry on initialization", %{agent_id: agent_id} do
      {:ok, :idle} = StateMachine.initialize_state(agent_id)

      {:ok, history} = StateMachine.get_state_history(agent_id)
      assert length(history) == 1

      [entry] = history
      assert entry.from_state == nil
      assert entry.to_state == :idle
      assert entry.reason == "initialized"
    end

    test "handles atom agent IDs" do
      atom_id = :test_agent_atom
      assert {:ok, :idle} = StateMachine.initialize_state(atom_id)
      assert {:ok, :idle} = StateMachine.get_state(atom_id)
    end
  end

  describe "get_state/1" do
    test "returns current state for initialized agent", %{agent_id: agent_id} do
      {:ok, :idle} = StateMachine.initialize_state(agent_id)
      assert {:ok, :idle} = StateMachine.get_state(agent_id)
    end

    test "returns error for uninitialized agent" do
      assert {:error, :not_found} = StateMachine.get_state("nonexistent-agent")
    end
  end

  describe "get_state_record/1" do
    test "returns full state record", %{agent_id: agent_id} do
      {:ok, :idle} = StateMachine.initialize_state(agent_id)

      assert {:ok, record} = StateMachine.get_state_record(agent_id)
      assert record.agent_id == agent_id
      assert record.current_state == :idle
      assert record.previous_state == nil
      assert %DateTime{} = record.updated_at
      assert is_list(record.history)
    end

    test "returns error for nonexistent agent" do
      assert {:error, :not_found} = StateMachine.get_state_record("nonexistent")
    end
  end

  describe "transition/3" do
    test "successful transition from idle to initializing", %{agent_id: agent_id} do
      {:ok, :idle} = StateMachine.initialize_state(agent_id)

      assert {:ok, :initializing} = StateMachine.transition(agent_id, :idle, :initializing)
      assert {:ok, :initializing} = StateMachine.get_state(agent_id)
    end

    test "successful transition through full lifecycle", %{agent_id: agent_id} do
      {:ok, :idle} = StateMachine.initialize_state(agent_id)

      assert {:ok, :initializing} = StateMachine.transition(agent_id, :idle, :initializing)
      assert {:ok, :running} = StateMachine.transition(agent_id, :initializing, :running)
      assert {:ok, :completed} = StateMachine.transition(agent_id, :running, :completed)
      assert {:ok, :idle} = StateMachine.transition(agent_id, :completed, :idle)
    end

    test "handles pause and resume flow", %{agent_id: agent_id} do
      {:ok, :idle} = StateMachine.initialize_state(agent_id)

      assert {:ok, :initializing} = StateMachine.transition(agent_id, :idle, :initializing)
      assert {:ok, :running} = StateMachine.transition(agent_id, :initializing, :running)
      assert {:ok, :paused} = StateMachine.transition(agent_id, :running, :paused)
      assert {:ok, :running} = StateMachine.transition(agent_id, :paused, :running)
      assert {:ok, :completed} = StateMachine.transition(agent_id, :running, :completed)
    end

    test "handles failure and recovery flow", %{agent_id: agent_id} do
      {:ok, :idle} = StateMachine.initialize_state(agent_id)

      assert {:ok, :initializing} = StateMachine.transition(agent_id, :idle, :initializing)
      assert {:ok, :failed} = StateMachine.transition(agent_id, :initializing, :failed)
      assert {:ok, :idle} = StateMachine.transition(agent_id, :failed, :idle)
    end

    test "rejects invalid transition", %{agent_id: agent_id} do
      {:ok, :idle} = StateMachine.initialize_state(agent_id)

      assert {:error, {:invalid_transition, :idle, :running}} =
               StateMachine.transition(agent_id, :idle, :running)

      # State should remain unchanged
      assert {:ok, :idle} = StateMachine.get_state(agent_id)
    end

    test "rejects transition when current state doesn't match", %{agent_id: agent_id} do
      {:ok, :idle} = StateMachine.initialize_state(agent_id)

      assert {:error, {:state_mismatch, :idle, :running}} =
               StateMachine.transition(agent_id, :running, :paused)
    end

    test "initializes agent if not found and transitions", %{agent_id: agent_id} do
      # Don't initialize, let transition handle it
      assert {:ok, :initializing} = StateMachine.transition(agent_id, :idle, :initializing)
    end

    test "records transition reason in history", %{agent_id: agent_id} do
      {:ok, :idle} = StateMachine.initialize_state(agent_id)

      assert {:ok, :initializing} =
               StateMachine.transition(agent_id, :idle, :initializing, reason: "starting task")

      {:ok, history} = StateMachine.get_state_history(agent_id)
      [latest | _] = history
      assert latest.reason == "starting task"
    end
  end

  describe "force_transition/3" do
    test "forces transition regardless of validity", %{agent_id: agent_id} do
      {:ok, :idle} = StateMachine.initialize_state(agent_id)

      # This would normally be invalid
      assert {:ok, :running} = StateMachine.force_transition(agent_id, :running, reason: "forced")
      assert {:ok, :running} = StateMachine.get_state(agent_id)
    end

    test "works on uninitialized agents", %{agent_id: agent_id} do
      assert {:ok, :failed} =
               StateMachine.force_transition(agent_id, :failed, reason: "emergency")

      assert {:ok, :failed} = StateMachine.get_state(agent_id)
    end

    test "records forced transition in history", %{agent_id: agent_id} do
      {:ok, :idle} = StateMachine.initialize_state(agent_id)

      assert {:ok, :failed} =
               StateMachine.force_transition(agent_id, :failed, reason: "manual override")

      {:ok, history} = StateMachine.get_state_history(agent_id)
      [latest | _] = history
      assert latest.to_state == :failed
      assert latest.reason == "manual override"
    end
  end

  describe "get_state_history/1" do
    test "returns empty list for new agent", %{agent_id: agent_id} do
      {:ok, :idle} = StateMachine.initialize_state(agent_id)

      {:ok, history} = StateMachine.get_state_history(agent_id)
      assert length(history) == 1
    end

    test "tracks multiple transitions", %{agent_id: agent_id} do
      {:ok, :idle} = StateMachine.initialize_state(agent_id)
      {:ok, :initializing} = StateMachine.transition(agent_id, :idle, :initializing)
      {:ok, :running} = StateMachine.transition(agent_id, :initializing, :running)

      {:ok, history} = StateMachine.get_state_history(agent_id)
      assert length(history) == 3

      states = Enum.map(history, & &1.to_state)
      # Most recent first
      assert states == [:running, :initializing, :idle]
    end

    test "returns error for nonexistent agent" do
      assert {:error, :not_found} = StateMachine.get_state_history("nonexistent")
    end
  end

  describe "recover_state/1" do
    test "recovers existing state", %{agent_id: agent_id} do
      {:ok, :idle} = StateMachine.initialize_state(agent_id)
      {:ok, :initializing} = StateMachine.transition(agent_id, :idle, :initializing)
      {:ok, :running} = StateMachine.transition(agent_id, :initializing, :running)

      assert {:ok, :running, :recovered} = StateMachine.recover_state(agent_id)
    end

    test "initializes if no state exists" do
      new_agent = "brand-new-agent-#{System.unique_integer([:positive])}"

      assert {:ok, :idle, :initialized} = StateMachine.recover_state(new_agent)
    end
  end

  describe "remove_state/1" do
    test "removes state tracking", %{agent_id: agent_id} do
      {:ok, :idle} = StateMachine.initialize_state(agent_id)

      assert :ok = StateMachine.remove_state(agent_id)
      assert {:error, :not_found} = StateMachine.get_state(agent_id)
    end

    test "handles nonexistent agent gracefully" do
      assert :ok = StateMachine.remove_state("nonexistent")
    end
  end

  describe "list_states/1" do
    test "lists all tracked states" do
      # Create multiple agents
      agent1 = "list-test-1-#{System.unique_integer([:positive])}"
      agent2 = "list-test-2-#{System.unique_integer([:positive])}"
      agent3 = "list-test-3-#{System.unique_integer([:positive])}"

      {:ok, :idle} = StateMachine.initialize_state(agent1)
      {:ok, :idle} = StateMachine.initialize_state(agent2)
      {:ok, :idle} = StateMachine.initialize_state(agent3)

      # Transition some
      {:ok, :initializing} = StateMachine.transition(agent1, :idle, :initializing)
      {:ok, :running} = StateMachine.transition(agent1, :initializing, :running)
      {:ok, :initializing} = StateMachine.transition(agent2, :idle, :initializing)

      states = StateMachine.list_states()

      assert length(states) >= 3
      agent_ids = Enum.map(states, & &1.agent_id)
      assert agent1 in agent_ids
      assert agent2 in agent_ids
      assert agent3 in agent_ids
    end

    test "filters by state" do
      agent1 = "filter-test-1-#{System.unique_integer([:positive])}"
      agent2 = "filter-test-2-#{System.unique_integer([:positive])}"

      {:ok, :idle} = StateMachine.initialize_state(agent1)
      {:ok, :idle} = StateMachine.initialize_state(agent2)

      {:ok, :initializing} = StateMachine.transition(agent1, :idle, :initializing)
      {:ok, :running} = StateMachine.transition(agent1, :initializing, :running)

      running_states = StateMachine.list_states(state: :running)

      assert Enum.any?(running_states, &(&1.agent_id == agent1))
      refute Enum.any?(running_states, &(&1.agent_id == agent2))
    end

    test "limits results" do
      # Create many agents
      for i <- 1..5 do
        {:ok, :idle} = StateMachine.initialize_state("limit-test-#{i}-#{System.unique_integer([:positive])}")
      end

      states = StateMachine.list_states(limit: 3)
      assert length(states) == 3
    end
  end

  describe "get_statistics/0" do
    test "returns statistics" do
      agent1 = "stats-test-1-#{System.unique_integer([:positive])}"
      agent2 = "stats-test-2-#{System.unique_integer([:positive])}"

      {:ok, :idle} = StateMachine.initialize_state(agent1)
      {:ok, :idle} = StateMachine.initialize_state(agent2)
      {:ok, :initializing} = StateMachine.transition(agent1, :idle, :initializing)
      {:ok, :running} = StateMachine.transition(agent1, :initializing, :running)

      stats = StateMachine.get_statistics()

      assert stats.total >= 2
      assert is_map(stats.by_state)
      assert stats.transition_count >= 4
      assert is_list(stats.states)
    end
  end

  describe "telemetry integration" do
    test "emits transition telemetry", %{agent_id: agent_id} do
      ref =
        :telemetry_test.attach_event_handlers(self(), [
          [:prismatic_agents, :state_machine, :transition]
        ])

      {:ok, :idle} = StateMachine.initialize_state(agent_id)
      {:ok, :initializing} = StateMachine.transition(agent_id, :idle, :initializing)

      assert_receive {[:prismatic_agents, :state_machine, :transition], ^ref, _measurements,
                      %{from_state: :idle, to_state: :initializing}}
    end

    test "emits invalid transition telemetry", %{agent_id: agent_id} do
      ref =
        :telemetry_test.attach_event_handlers(self(), [
          [:prismatic_agents, :state_machine, :invalid_transition]
        ])

      {:ok, :idle} = StateMachine.initialize_state(agent_id)
      {:error, _} = StateMachine.transition(agent_id, :idle, :running)

      assert_receive {[:prismatic_agents, :state_machine, :invalid_transition], ^ref,
                      _measurements, %{from_state: :idle, to_state: :running}}
    end

    test "emits recovery telemetry", %{agent_id: agent_id} do
      ref =
        :telemetry_test.attach_event_handlers(self(), [
          [:prismatic_agents, :state_machine, :recovered]
        ])

      {:ok, :idle} = StateMachine.initialize_state(agent_id)
      {:ok, :initializing} = StateMachine.transition(agent_id, :idle, :initializing)
      {:ok, :initializing, :recovered} = StateMachine.recover_state(agent_id)

      assert_receive {[:prismatic_agents, :state_machine, :recovered], ^ref, _measurements,
                      %{agent_id: ^agent_id, recovered_state: :initializing}}
    end
  end

  describe "edge cases" do
    test "handles concurrent access", %{agent_id: agent_id} do
      {:ok, :idle} = StateMachine.initialize_state(agent_id)

      # Simulate concurrent transitions
      tasks =
        for _ <- 1..10 do
          Task.async(fn ->
            StateMachine.get_state(agent_id)
          end)
        end

      results = Task.await_many(tasks)
      assert Enum.all?(results, fn {:ok, _state} -> true end)
    end

    test "handles special characters in agent ID" do
      special_id = "agent-with-special-chars!@#$%"
      {:ok, :idle} = StateMachine.initialize_state(special_id)
      assert {:ok, :idle} = StateMachine.get_state(special_id)
    end

    test "handles empty string agent ID" do
      {:ok, :idle} = StateMachine.initialize_state("")
      assert {:ok, :idle} = StateMachine.get_state("")
    end

    test "history is limited to prevent memory issues", %{agent_id: agent_id} do
      {:ok, :idle} = StateMachine.initialize_state(agent_id)

      # Perform many transitions
      for _ <- 1..150 do
        current_state =
          case StateMachine.get_state(agent_id) do
            {:ok, state} -> state
          end

        next_state =
          case current_state do
            :idle -> :initializing
            :initializing -> :running
            :running -> :completed
            :completed -> :idle
            :paused -> :running
            :failed -> :idle
          end

        StateMachine.transition(agent_id, current_state, next_state)
      end

      {:ok, history} = StateMachine.get_state_history(agent_id)
      # History should be limited to 100 entries
      assert length(history) <= 100
    end
  end
end
