defmodule PrismaticNabla.UnifiedEpistemicStoreTest do
  use ExUnit.Case, async: false

  alias PrismaticNabla.UnifiedEpistemicStore
  alias PrismaticNabla.Types.EpistemicState

  setup do
    # Stop if already running
    case Process.whereis(UnifiedEpistemicStore) do
      nil -> :ok
      pid -> GenServer.stop(pid)
    end

    # Start the store with default name for tests
    {:ok, pid} = UnifiedEpistemicStore.start_link()

    on_exit(fn ->
      if Process.alive?(pid), do: GenServer.stop(pid)
    end)

    {:ok, store: pid}
  end

  describe "get_or_create/2" do
    test "creates new state when not exists" do
      state_id = "test-state-#{System.unique_integer()}"

      assert {:ok, state} = UnifiedEpistemicStore.get_or_create(state_id)
      assert %EpistemicState{} = state
      assert state.id != nil
    end

    test "returns existing state when already exists" do
      state_id = "test-state-#{System.unique_integer()}"

      {:ok, state1} = UnifiedEpistemicStore.get_or_create(state_id)
      {:ok, state2} = UnifiedEpistemicStore.get_or_create(state_id)

      assert state1.id == state2.id
    end

    test "accepts metadata options" do
      state_id = "test-state-#{System.unique_integer()}"

      {:ok, _state} = UnifiedEpistemicStore.get_or_create(state_id, metadata: %{test: true})

      {:ok, entry} = UnifiedEpistemicStore.get_entry(state_id)
      assert entry.metadata == %{test: true}
    end
  end

  describe "get/1" do
    test "returns state when exists" do
      state_id = "test-state-#{System.unique_integer()}"
      {:ok, _} = UnifiedEpistemicStore.get_or_create(state_id)

      assert {:ok, %EpistemicState{}} = UnifiedEpistemicStore.get(state_id)
    end

    test "returns error when not exists" do
      assert {:error, :not_found} = UnifiedEpistemicStore.get("nonexistent")
    end
  end

  describe "get_entry/1" do
    test "returns full entry with version" do
      state_id = "test-state-#{System.unique_integer()}"
      {:ok, _} = UnifiedEpistemicStore.get_or_create(state_id)

      assert {:ok, entry} = UnifiedEpistemicStore.get_entry(state_id)
      assert entry.version == 1
      assert %EpistemicState{} = entry.state
      assert entry.created_at != nil
      assert entry.updated_at != nil
    end
  end

  describe "update_from_subsystem/3" do
    test "updates state and increments version" do
      state_id = "test-state-#{System.unique_integer()}"
      {:ok, _} = UnifiedEpistemicStore.get_or_create(state_id)

      {:ok, updated} =
        UnifiedEpistemicStore.update_from_subsystem(
          state_id,
          :nabla,
          fn state -> %{state | metadata: %{updated: true}} end
        )

      assert updated.metadata == %{updated: true}

      {:ok, entry} = UnifiedEpistemicStore.get_entry(state_id)
      assert entry.version == 2
      assert entry.subsystem_versions[:nabla] == 1
    end

    test "tracks subsystem versions separately" do
      state_id = "test-state-#{System.unique_integer()}"
      {:ok, _} = UnifiedEpistemicStore.get_or_create(state_id)

      UnifiedEpistemicStore.update_from_subsystem(state_id, :nabla, & &1)
      UnifiedEpistemicStore.update_from_subsystem(state_id, :prolog, & &1)
      UnifiedEpistemicStore.update_from_subsystem(state_id, :nabla, & &1)

      {:ok, entry} = UnifiedEpistemicStore.get_entry(state_id)
      assert entry.subsystem_versions[:nabla] == 2
      assert entry.subsystem_versions[:prolog] == 1
      # 1 (create) + 3 (updates)
      assert entry.version == 4
    end

    test "returns error for nonexistent state" do
      result = UnifiedEpistemicStore.update_from_subsystem("nonexistent", :nabla, & &1)
      assert {:error, :not_found} = result
    end
  end

  describe "add_beliefs/3" do
    test "adds beliefs to state" do
      state_id = "test-state-#{System.unique_integer()}"
      {:ok, _} = UnifiedEpistemicStore.get_or_create(state_id)

      beliefs = [
        %{content: %{subject: "A", predicate: "exists"}, confidence: 0.9, level: 1},
        %{content: %{subject: "B", predicate: "exists"}, confidence: 0.8, level: 1}
      ]

      {:ok, updated} = UnifiedEpistemicStore.add_beliefs(state_id, :osint, beliefs)

      assert map_size(updated.beliefs) == 2
    end
  end

  describe "record_contradiction/5" do
    test "records contradiction in state" do
      state_id = "test-state-#{System.unique_integer()}"
      {:ok, _} = UnifiedEpistemicStore.get_or_create(state_id)

      {:ok, updated} =
        UnifiedEpistemicStore.record_contradiction(
          state_id,
          :nabla,
          "belief-a",
          "belief-b",
          severity: :high
        )

      assert length(updated.contradictions) == 1
      [contradiction] = updated.contradictions
      assert contradiction.severity == :high
    end
  end

  describe "create_snapshot/2 and restore_snapshot/2" do
    test "creates and restores snapshot" do
      state_id = "test-state-#{System.unique_integer()}"
      {:ok, _} = UnifiedEpistemicStore.get_or_create(state_id)

      # Add some data
      {:ok, _} =
        UnifiedEpistemicStore.add_beliefs(state_id, :nabla, [
          %{content: %{subject: "A"}, level: 1}
        ])

      # Create snapshot
      {:ok, snapshot} = UnifiedEpistemicStore.create_snapshot(state_id, "checkpoint-1")
      assert snapshot.version > 0

      # Modify state further
      {:ok, _} =
        UnifiedEpistemicStore.add_beliefs(state_id, :nabla, [
          %{content: %{subject: "B"}, level: 1}
        ])

      {:ok, modified} = UnifiedEpistemicStore.get(state_id)
      assert map_size(modified.beliefs) == 2

      # Restore snapshot
      {:ok, restored} = UnifiedEpistemicStore.restore_snapshot(state_id, "checkpoint-1")
      assert map_size(restored.beliefs) == 1
    end

    test "returns error for nonexistent snapshot" do
      state_id = "test-state-#{System.unique_integer()}"
      {:ok, _} = UnifiedEpistemicStore.get_or_create(state_id)

      result = UnifiedEpistemicStore.restore_snapshot(state_id, "nonexistent")
      assert {:error, :snapshot_not_found} = result
    end
  end

  describe "query_beliefs/1" do
    test "queries beliefs across states" do
      state_id1 = "test-state-#{System.unique_integer()}"
      state_id2 = "test-state-#{System.unique_integer()}"

      {:ok, _} = UnifiedEpistemicStore.get_or_create(state_id1)
      {:ok, _} = UnifiedEpistemicStore.get_or_create(state_id2)

      {:ok, _} =
        UnifiedEpistemicStore.add_beliefs(state_id1, :nabla, [
          %{content: %{subject: "X"}, confidence: 0.9, level: 1}
        ])

      {:ok, _} =
        UnifiedEpistemicStore.add_beliefs(state_id2, :nabla, [
          %{content: %{subject: "Y"}, confidence: 0.5, level: 1}
        ])

      all_beliefs = UnifiedEpistemicStore.query_beliefs()
      assert length(all_beliefs) == 2

      high_confidence = UnifiedEpistemicStore.query_beliefs(min_confidence: 0.8)
      assert length(high_confidence) == 1
    end

    test "queries beliefs for specific state" do
      state_id = "test-state-#{System.unique_integer()}"
      {:ok, _} = UnifiedEpistemicStore.get_or_create(state_id)

      {:ok, _} =
        UnifiedEpistemicStore.add_beliefs(state_id, :nabla, [
          %{content: %{subject: "A"}, level: 1}
        ])

      beliefs = UnifiedEpistemicStore.query_beliefs(state_id: state_id)
      assert length(beliefs) == 1
    end
  end

  describe "list_states/0" do
    test "lists all state IDs" do
      state_id1 = "test-state-#{System.unique_integer()}"
      state_id2 = "test-state-#{System.unique_integer()}"

      {:ok, _} = UnifiedEpistemicStore.get_or_create(state_id1)
      {:ok, _} = UnifiedEpistemicStore.get_or_create(state_id2)

      states = UnifiedEpistemicStore.list_states()
      assert state_id1 in states
      assert state_id2 in states
    end
  end

  describe "delete/1" do
    test "deletes existing state" do
      state_id = "test-state-#{System.unique_integer()}"
      {:ok, _} = UnifiedEpistemicStore.get_or_create(state_id)

      assert :ok = UnifiedEpistemicStore.delete(state_id)
      assert {:error, :not_found} = UnifiedEpistemicStore.get(state_id)
    end

    test "returns error for nonexistent state" do
      assert {:error, :not_found} = UnifiedEpistemicStore.delete("nonexistent")
    end
  end

  describe "get_statistics/0" do
    test "returns aggregated statistics" do
      state_id = "test-state-#{System.unique_integer()}"
      {:ok, _} = UnifiedEpistemicStore.get_or_create(state_id)

      {:ok, _} =
        UnifiedEpistemicStore.add_beliefs(state_id, :nabla, [
          %{content: %{subject: "A"}, level: 1}
        ])

      {:ok, _} =
        UnifiedEpistemicStore.record_contradiction(
          state_id,
          :nabla,
          "a",
          "b",
          []
        )

      stats = UnifiedEpistemicStore.get_statistics()

      assert stats.active_states >= 1
      assert stats.total_beliefs >= 1
      assert stats.total_contradictions >= 1
      assert is_map(stats.subsystem_activity)
    end
  end
end
