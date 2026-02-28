defmodule PVM.CheckpointTest do
  @moduledoc """
  Comprehensive tests for PVM.Checkpoint.

  ARCHER SUPREME mandate: Rock solid, no stubs, full coverage.
  """

  use ExUnit.Case, async: true

  alias PVM.Checkpoint

  # ============================================================================
  # Test Fixtures
  # ============================================================================

  def sample_execution_state(opts \\ []) do
    %{
      program_id: Keyword.get(opts, :program_id, "prog_#{:rand.uniform(10000)}"),
      session_id: Keyword.get(opts, :session_id, "session_#{:rand.uniform(10000)}"),
      instruction_pointer: Keyword.get(opts, :instruction_pointer, 0),
      variables: Keyword.get(opts, :variables, %{x: 1, y: 2}),
      stack: Keyword.get(opts, :stack, []),
      execution_context: Keyword.get(opts, :execution_context, %{mode: :normal}),
      metrics: Keyword.get(opts, :metrics, %{instructions_executed: 0})
    }
  end

  def unique_name do
    :"checkpoint_test_#{System.unique_integer([:positive])}"
  end

  # ============================================================================
  # start_link/1 Tests
  # ============================================================================

  describe "start_link/1" do
    test "starts with default options" do
      {:ok, pid} = Checkpoint.start_link(name: unique_name())

      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "starts with memory backend" do
      {:ok, pid} = Checkpoint.start_link(name: unique_name(), storage_backend: :memory)

      stats = Checkpoint.get_stats(pid)
      assert stats.backend == :memory
      GenServer.stop(pid)
    end

    test "starts with custom max_checkpoints" do
      {:ok, pid} = Checkpoint.start_link(name: unique_name(), max_checkpoints: 5)

      stats = Checkpoint.get_stats(pid)
      assert stats.max_checkpoints == 5
      GenServer.stop(pid)
    end

    test "starts with compression enabled" do
      {:ok, pid} = Checkpoint.start_link(name: unique_name(), compression_enabled: true)

      stats = Checkpoint.get_stats(pid)
      assert stats.compression_enabled == true
      GenServer.stop(pid)
    end
  end

  # ============================================================================
  # create/3 Tests
  # ============================================================================

  describe "create/3" do
    test "creates a full checkpoint" do
      {:ok, pid} = Checkpoint.start_link(name: unique_name())
      state = sample_execution_state()

      {:ok, checkpoint_id} = Checkpoint.create(pid, state)

      assert is_binary(checkpoint_id)
      assert String.starts_with?(checkpoint_id, "cp_")

      GenServer.stop(pid)
    end

    test "creates checkpoint with correct session_id in ID" do
      {:ok, pid} = Checkpoint.start_link(name: unique_name())
      session_id = "test_session_123"
      state = sample_execution_state(session_id: session_id)

      {:ok, checkpoint_id} = Checkpoint.create(pid, state)

      assert String.contains?(checkpoint_id, session_id)

      GenServer.stop(pid)
    end

    test "creates incremental checkpoint" do
      {:ok, pid} = Checkpoint.start_link(name: unique_name())
      state = sample_execution_state()

      {:ok, parent_id} = Checkpoint.create(pid, state)
      {:ok, child_id} = Checkpoint.create(pid, state, type: :incremental, parent_id: parent_id)

      {:ok, metadata} = Checkpoint.get_metadata(pid, child_id)
      assert metadata.type == :incremental
      assert metadata.parent_id == parent_id

      GenServer.stop(pid)
    end

    test "creates compressed checkpoint" do
      {:ok, pid} = Checkpoint.start_link(name: unique_name(), compression_enabled: true)
      state = sample_execution_state()

      {:ok, checkpoint_id} = Checkpoint.create(pid, state, type: :compressed)

      {:ok, metadata} = Checkpoint.get_metadata(pid, checkpoint_id)
      assert metadata.type == :compressed

      GenServer.stop(pid)
    end

    test "increments checkpoint count" do
      {:ok, pid} = Checkpoint.start_link(name: unique_name())
      state = sample_execution_state()

      assert Checkpoint.get_stats(pid).checkpoint_count == 0

      {:ok, _} = Checkpoint.create(pid, state)
      assert Checkpoint.get_stats(pid).checkpoint_count == 1

      {:ok, _} = Checkpoint.create(pid, state)
      assert Checkpoint.get_stats(pid).checkpoint_count == 2

      GenServer.stop(pid)
    end

    test "stores instruction_pointer in metadata" do
      {:ok, pid} = Checkpoint.start_link(name: unique_name())
      state = sample_execution_state(instruction_pointer: 42)

      {:ok, checkpoint_id} = Checkpoint.create(pid, state)

      {:ok, metadata} = Checkpoint.get_metadata(pid, checkpoint_id)
      assert metadata.instruction_index == 42

      GenServer.stop(pid)
    end
  end

  # ============================================================================
  # restore/2 Tests
  # ============================================================================

  describe "restore/2" do
    test "restores full checkpoint" do
      {:ok, pid} = Checkpoint.start_link(name: unique_name())
      state = sample_execution_state(
        instruction_pointer: 10,
        variables: %{a: 1, b: 2, c: 3}
      )

      {:ok, checkpoint_id} = Checkpoint.create(pid, state)
      {:ok, restored} = Checkpoint.restore(pid, checkpoint_id)

      assert restored.instruction_pointer == 10
      assert restored.variables == %{a: 1, b: 2, c: 3}

      GenServer.stop(pid)
    end

    test "restores compressed checkpoint" do
      {:ok, pid} = Checkpoint.start_link(name: unique_name(), compression_enabled: true)
      large_data = Enum.map(1..100, fn i -> {:"var_#{i}", i} end) |> Enum.into(%{})
      state = sample_execution_state(variables: large_data)

      {:ok, checkpoint_id} = Checkpoint.create(pid, state, type: :compressed)
      {:ok, restored} = Checkpoint.restore(pid, checkpoint_id)

      assert restored.variables == large_data

      GenServer.stop(pid)
    end

    test "returns error for non-existent checkpoint" do
      {:ok, pid} = Checkpoint.start_link(name: unique_name())

      assert {:error, :not_found} = Checkpoint.restore(pid, "non_existent_id")

      GenServer.stop(pid)
    end

    test "preserves all state fields" do
      {:ok, pid} = Checkpoint.start_link(name: unique_name())
      state = sample_execution_state(
        program_id: "prog_test",
        session_id: "sess_test",
        instruction_pointer: 5,
        variables: %{x: 100},
        stack: [:a, :b, :c],
        execution_context: %{mode: :debug},
        metrics: %{instructions_executed: 50}
      )

      {:ok, checkpoint_id} = Checkpoint.create(pid, state)
      {:ok, restored} = Checkpoint.restore(pid, checkpoint_id)

      assert restored.program_id == "prog_test"
      assert restored.session_id == "sess_test"
      assert restored.instruction_pointer == 5
      assert restored.variables == %{x: 100}
      assert restored.stack == [:a, :b, :c]
      assert restored.execution_context == %{mode: :debug}
      assert restored.metrics == %{instructions_executed: 50}

      GenServer.stop(pid)
    end
  end

  # ============================================================================
  # list_checkpoints/2 Tests
  # ============================================================================

  describe "list_checkpoints/2" do
    test "returns empty list for new session" do
      {:ok, pid} = Checkpoint.start_link(name: unique_name())

      assert [] = Checkpoint.list_checkpoints(pid, "non_existent_session")

      GenServer.stop(pid)
    end

    test "returns checkpoints for session" do
      {:ok, pid} = Checkpoint.start_link(name: unique_name())
      session_id = "test_session"

      {:ok, _} = Checkpoint.create(pid, sample_execution_state(session_id: session_id))
      {:ok, _} = Checkpoint.create(pid, sample_execution_state(session_id: session_id))

      checkpoints = Checkpoint.list_checkpoints(pid, session_id)
      assert length(checkpoints) == 2

      GenServer.stop(pid)
    end

    test "filters by session_id" do
      {:ok, pid} = Checkpoint.start_link(name: unique_name())

      {:ok, _} = Checkpoint.create(pid, sample_execution_state(session_id: "session_a"))
      {:ok, _} = Checkpoint.create(pid, sample_execution_state(session_id: "session_b"))
      {:ok, _} = Checkpoint.create(pid, sample_execution_state(session_id: "session_a"))

      a_checkpoints = Checkpoint.list_checkpoints(pid, "session_a")
      b_checkpoints = Checkpoint.list_checkpoints(pid, "session_b")

      assert length(a_checkpoints) == 2
      assert length(b_checkpoints) == 1

      GenServer.stop(pid)
    end

    test "returns checkpoints sorted by created_at descending" do
      {:ok, pid} = Checkpoint.start_link(name: unique_name())
      session_id = "test_session"

      {:ok, _} = Checkpoint.create(pid, sample_execution_state(session_id: session_id, instruction_pointer: 1))
      Process.sleep(10)
      {:ok, _} = Checkpoint.create(pid, sample_execution_state(session_id: session_id, instruction_pointer: 2))
      Process.sleep(10)
      {:ok, _} = Checkpoint.create(pid, sample_execution_state(session_id: session_id, instruction_pointer: 3))

      checkpoints = Checkpoint.list_checkpoints(pid, session_id)

      # Most recent first (instruction_pointer 3)
      [first | _] = checkpoints
      assert first.instruction_index == 3

      GenServer.stop(pid)
    end
  end

  # ============================================================================
  # get_metadata/2 Tests
  # ============================================================================

  describe "get_metadata/2" do
    test "returns metadata for existing checkpoint" do
      {:ok, pid} = Checkpoint.start_link(name: unique_name())
      state = sample_execution_state()

      {:ok, checkpoint_id} = Checkpoint.create(pid, state)
      {:ok, metadata} = Checkpoint.get_metadata(pid, checkpoint_id)

      assert metadata.id == checkpoint_id
      assert metadata.session_id == state.session_id
      assert metadata.type == :full
      assert %DateTime{} = metadata.created_at
      assert is_integer(metadata.size_bytes)

      GenServer.stop(pid)
    end

    test "returns error for non-existent checkpoint" do
      {:ok, pid} = Checkpoint.start_link(name: unique_name())

      assert {:error, :not_found} = Checkpoint.get_metadata(pid, "non_existent")

      GenServer.stop(pid)
    end
  end

  # ============================================================================
  # delete/2 Tests
  # ============================================================================

  describe "delete/2" do
    test "deletes existing checkpoint" do
      {:ok, pid} = Checkpoint.start_link(name: unique_name())
      state = sample_execution_state()

      {:ok, checkpoint_id} = Checkpoint.create(pid, state)
      assert Checkpoint.get_stats(pid).checkpoint_count == 1

      assert :ok = Checkpoint.delete(pid, checkpoint_id)
      assert Checkpoint.get_stats(pid).checkpoint_count == 0

      # Cannot restore deleted checkpoint
      assert {:error, :not_found} = Checkpoint.restore(pid, checkpoint_id)

      GenServer.stop(pid)
    end

    test "returns error for non-existent checkpoint" do
      {:ok, pid} = Checkpoint.start_link(name: unique_name())

      assert {:error, :not_found} = Checkpoint.delete(pid, "non_existent")

      GenServer.stop(pid)
    end
  end

  # ============================================================================
  # delete_session_checkpoints/2 Tests
  # ============================================================================

  describe "delete_session_checkpoints/2" do
    test "deletes all checkpoints for a session" do
      {:ok, pid} = Checkpoint.start_link(name: unique_name())
      session_id = "test_session"

      {:ok, _} = Checkpoint.create(pid, sample_execution_state(session_id: session_id))
      {:ok, _} = Checkpoint.create(pid, sample_execution_state(session_id: session_id))
      {:ok, _} = Checkpoint.create(pid, sample_execution_state(session_id: session_id))

      assert Checkpoint.get_stats(pid).checkpoint_count == 3

      assert :ok = Checkpoint.delete_session_checkpoints(pid, session_id)
      assert Checkpoint.get_stats(pid).checkpoint_count == 0
      assert [] = Checkpoint.list_checkpoints(pid, session_id)

      GenServer.stop(pid)
    end

    test "only deletes checkpoints for specified session" do
      {:ok, pid} = Checkpoint.start_link(name: unique_name())

      {:ok, _} = Checkpoint.create(pid, sample_execution_state(session_id: "keep_me"))
      {:ok, _} = Checkpoint.create(pid, sample_execution_state(session_id: "delete_me"))
      {:ok, _} = Checkpoint.create(pid, sample_execution_state(session_id: "delete_me"))

      Checkpoint.delete_session_checkpoints(pid, "delete_me")

      assert length(Checkpoint.list_checkpoints(pid, "keep_me")) == 1
      assert length(Checkpoint.list_checkpoints(pid, "delete_me")) == 0

      GenServer.stop(pid)
    end
  end

  # ============================================================================
  # prune/3 Tests
  # ============================================================================

  describe "prune/3" do
    test "keeps only specified number of checkpoints" do
      {:ok, pid} = Checkpoint.start_link(name: unique_name())
      session_id = "test_session"

      # Create 5 checkpoints
      for _ <- 1..5 do
        {:ok, _} = Checkpoint.create(pid, sample_execution_state(session_id: session_id))
        Process.sleep(5)  # Ensure different timestamps
      end

      assert length(Checkpoint.list_checkpoints(pid, session_id)) == 5

      # Prune to keep 2
      :ok = Checkpoint.prune(pid, session_id, 2)

      remaining = Checkpoint.list_checkpoints(pid, session_id)
      assert length(remaining) == 2

      GenServer.stop(pid)
    end

    test "keeps most recent checkpoints" do
      {:ok, pid} = Checkpoint.start_link(name: unique_name())
      session_id = "test_session"

      # Create checkpoints with different instruction pointers
      for i <- 1..5 do
        {:ok, _} = Checkpoint.create(pid, sample_execution_state(
          session_id: session_id,
          instruction_pointer: i
        ))
        Process.sleep(10)  # Small delay for distinct millisecond timestamps
      end

      :ok = Checkpoint.prune(pid, session_id, 2)

      remaining = Checkpoint.list_checkpoints(pid, session_id)
      assert length(remaining) == 2

      # Most recent (instruction_pointer 4 and 5) should remain
      instruction_pointers = Enum.map(remaining, & &1.instruction_index)
      assert 5 in instruction_pointers
      assert 4 in instruction_pointers

      GenServer.stop(pid)
    end

    test "does nothing if fewer checkpoints than keep_count" do
      {:ok, pid} = Checkpoint.start_link(name: unique_name())
      session_id = "test_session"

      {:ok, _} = Checkpoint.create(pid, sample_execution_state(session_id: session_id))
      {:ok, _} = Checkpoint.create(pid, sample_execution_state(session_id: session_id))

      :ok = Checkpoint.prune(pid, session_id, 5)

      assert length(Checkpoint.list_checkpoints(pid, session_id)) == 2

      GenServer.stop(pid)
    end
  end

  # ============================================================================
  # get_stats/1 Tests
  # ============================================================================

  describe "get_stats/1" do
    test "returns correct statistics" do
      {:ok, pid} = Checkpoint.start_link(
        name: unique_name(),
        max_checkpoints: 15,
        compression_enabled: true
      )

      stats = Checkpoint.get_stats(pid)

      assert stats.backend == :memory
      assert stats.checkpoint_count == 0
      assert stats.max_checkpoints == 15
      assert stats.compression_enabled == true

      GenServer.stop(pid)
    end

    test "tracks checkpoint count correctly" do
      {:ok, pid} = Checkpoint.start_link(name: unique_name())
      session_id = "test_session"

      assert Checkpoint.get_stats(pid).checkpoint_count == 0

      {:ok, id1} = Checkpoint.create(pid, sample_execution_state(session_id: session_id))
      assert Checkpoint.get_stats(pid).checkpoint_count == 1

      {:ok, _id2} = Checkpoint.create(pid, sample_execution_state(session_id: session_id))
      assert Checkpoint.get_stats(pid).checkpoint_count == 2

      Checkpoint.delete(pid, id1)
      assert Checkpoint.get_stats(pid).checkpoint_count == 1

      GenServer.stop(pid)
    end
  end

  # ============================================================================
  # Auto-pruning Tests
  # ============================================================================

  describe "auto-pruning" do
    test "auto-prunes when exceeding max_checkpoints" do
      {:ok, pid} = Checkpoint.start_link(name: unique_name(), max_checkpoints: 3)
      session_id = "test_session"

      # Create 5 checkpoints, should auto-prune to 3
      for i <- 1..5 do
        {:ok, _} = Checkpoint.create(pid, sample_execution_state(
          session_id: session_id,
          instruction_pointer: i
        ))
        Process.sleep(5)
      end

      remaining = Checkpoint.list_checkpoints(pid, session_id)
      assert length(remaining) == 3

      # Should have kept the 3 most recent
      instruction_pointers = Enum.map(remaining, & &1.instruction_index)
      assert 5 in instruction_pointers
      assert 4 in instruction_pointers
      assert 3 in instruction_pointers

      GenServer.stop(pid)
    end
  end

  # ============================================================================
  # Integration Tests
  # ============================================================================

  describe "integration: checkpoint lifecycle" do
    test "complete checkpoint create-restore-delete cycle" do
      {:ok, pid} = Checkpoint.start_link(name: unique_name())

      # 1. Create initial state
      initial_state = sample_execution_state(
        session_id: "lifecycle_test",
        instruction_pointer: 0,
        variables: %{counter: 0}
      )

      # 2. Execute and checkpoint at multiple points
      {:ok, cp1} = Checkpoint.create(pid, initial_state)

      state_at_10 = %{initial_state | instruction_pointer: 10, variables: %{counter: 10}}
      {:ok, cp2} = Checkpoint.create(pid, state_at_10)

      state_at_20 = %{initial_state | instruction_pointer: 20, variables: %{counter: 20}}
      {:ok, cp3} = Checkpoint.create(pid, state_at_20)

      # 3. Verify all checkpoints exist
      checkpoints = Checkpoint.list_checkpoints(pid, "lifecycle_test")
      assert length(checkpoints) == 3

      # 4. Restore to middle point
      {:ok, restored} = Checkpoint.restore(pid, cp2)
      assert restored.instruction_pointer == 10
      assert restored.variables == %{counter: 10}

      # 5. Delete oldest checkpoint
      :ok = Checkpoint.delete(pid, cp1)
      assert length(Checkpoint.list_checkpoints(pid, "lifecycle_test")) == 2

      # 6. Prune to keep only 1
      :ok = Checkpoint.prune(pid, "lifecycle_test", 1)
      remaining = Checkpoint.list_checkpoints(pid, "lifecycle_test")
      assert length(remaining) == 1

      # 7. Should have kept the most recent (cp3)
      [latest] = remaining
      assert latest.instruction_index == 20

      GenServer.stop(pid)
    end

    test "checkpoint with complex state" do
      {:ok, pid} = Checkpoint.start_link(name: unique_name())

      # Create complex state with nested structures
      complex_state = sample_execution_state(
        variables: %{
          list: [1, 2, 3, 4, 5],
          nested: %{
            a: %{b: %{c: "deep"}},
            tuples: [{:ok, 1}, {:error, "msg"}]
          },
          binary: <<1, 2, 3, 4, 5>>
        },
        stack: [
          %{frame: 1, locals: %{x: 1}},
          %{frame: 2, locals: %{y: 2}}
        ],
        execution_context: %{
          pid: self(),
          timestamp: DateTime.utc_now()
        }
      )

      {:ok, checkpoint_id} = Checkpoint.create(pid, complex_state)
      {:ok, restored} = Checkpoint.restore(pid, checkpoint_id)

      assert restored.variables.list == [1, 2, 3, 4, 5]
      assert restored.variables.nested.a.b.c == "deep"
      assert restored.variables.binary == <<1, 2, 3, 4, 5>>
      assert length(restored.stack) == 2

      GenServer.stop(pid)
    end
  end
end
