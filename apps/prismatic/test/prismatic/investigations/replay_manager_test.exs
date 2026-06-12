defmodule Prismatic.Investigations.ReplayManagerTest do
  use ExUnit.Case, async: true
  # doctest  Prismatic.Investigations.ReplayManager
  # (broken: %{...} placeholder in @doc)

  alias Prismatic.Investigations.ReplayManager

  setup do
    # Initialize ReplayManager ETS tables
    ReplayManager.init()

    run_id = Ecto.UUID.generate()

    execution_state = %{
      plan: %{run_id: run_id, execution_order: ["node1", "node2"]},
      completed: MapSet.new(["node1"]),
      pending: MapSet.new(["node2"]),
      running: MapSet.new(),
      results: %{"node1" => %{data: "result"}},
      errors: %{},
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    %{run_id: run_id, execution_state: execution_state}
  end

  describe "create_checkpoint/3" do
    test "creates checkpoint with execution state", %{
      run_id: run_id,
      execution_state: execution_state
    } do
      {:ok, checkpoint_id} =
        ReplayManager.create_checkpoint(
          run_id,
          execution_state,
          reason: "Test checkpoint",
          phase: :osint_collection
        )

      assert is_binary(checkpoint_id)
      assert String.starts_with?(checkpoint_id, "chkpt-#{run_id}")
    end

    test "captures DAG state in checkpoint", %{
      run_id: run_id,
      execution_state: execution_state
    } do
      {:ok, checkpoint_id} =
        ReplayManager.create_checkpoint(run_id, execution_state, phase: :osint_collection)

      {:ok, checkpoint} = ReplayManager.restore_checkpoint(checkpoint_id)

      assert checkpoint.dag_state.completed == ["node1"]
      assert checkpoint.dag_state.pending == ["node2"]
      assert checkpoint.dag_state.running == []
    end

    test "stores trigger reason and metadata", %{
      run_id: run_id,
      execution_state: execution_state
    } do
      {:ok, checkpoint_id} =
        ReplayManager.create_checkpoint(
          run_id,
          execution_state,
          reason: "Before critical phase",
          phase: :ir_analysis
        )

      {:ok, checkpoint} = ReplayManager.restore_checkpoint(checkpoint_id)

      assert checkpoint.trigger_reason == "Before critical phase"
      assert checkpoint.phase == :ir_analysis
      assert checkpoint.run_id == run_id
    end
  end

  describe "restore_checkpoint/1" do
    test "restores checkpoint by ID", %{run_id: run_id, execution_state: execution_state} do
      {:ok, checkpoint_id} =
        ReplayManager.create_checkpoint(run_id, execution_state, phase: :collecting)

      {:ok, checkpoint} = ReplayManager.restore_checkpoint(checkpoint_id)

      assert checkpoint.checkpoint_id == checkpoint_id
      assert checkpoint.run_id == run_id
      assert checkpoint.phase == :collecting
      assert is_map(checkpoint.execution_state)
    end

    test "returns error for non-existent checkpoint" do
      assert {:error, :not_found} = ReplayManager.restore_checkpoint("non-existent-id")
    end
  end

  describe "replay_from_checkpoint/2" do
    test "performs full replay from checkpoint", %{
      run_id: run_id,
      execution_state: execution_state
    } do
      {:ok, checkpoint_id} =
        ReplayManager.create_checkpoint(run_id, execution_state, phase: :osint_collection)

      {:ok, replay_result} =
        ReplayManager.replay_from_checkpoint(checkpoint_id, %{mode: :full, dry_run: true})

      assert replay_result.checkpoint_id == checkpoint_id
      assert replay_result.run_id == run_id
      assert replay_result.dry_run == true
      assert is_list(replay_result.replayed_phases)
      assert :osint_collection in replay_result.replayed_phases
    end

    test "performs partial replay with phase range", %{
      run_id: run_id,
      execution_state: execution_state
    } do
      {:ok, checkpoint_id} =
        ReplayManager.create_checkpoint(run_id, execution_state, phase: :osint_collection)

      {:ok, replay_result} =
        ReplayManager.replay_from_checkpoint(checkpoint_id, %{
          mode: :partial,
          from_phase: :osint_collection,
          to_phase: :ir_analysis,
          dry_run: true
        })

      assert replay_result.replayed_phases == [:osint_collection, :ir_analysis]
    end

    test "returns error for invalid checkpoint" do
      assert {:error, :not_found} =
               ReplayManager.replay_from_checkpoint("invalid-id", %{mode: :full})
    end
  end

  describe "get_audit_trail/1" do
    test "returns audit trail for run", %{run_id: run_id, execution_state: execution_state} do
      # Create multiple checkpoints to generate audit events
      {:ok, _checkpoint_id1} =
        ReplayManager.create_checkpoint(run_id, execution_state, phase: :init)

      {:ok, checkpoint_id2} =
        ReplayManager.create_checkpoint(run_id, execution_state, phase: :collecting)

      {:ok, _replay} =
        ReplayManager.replay_from_checkpoint(checkpoint_id2, %{mode: :full, dry_run: true})

      {:ok, audit_trail} = ReplayManager.get_audit_trail(run_id)

      assert length(audit_trail) >= 3
      assert Enum.any?(audit_trail, &(&1.event_type == :checkpoint_created))
      assert Enum.any?(audit_trail, &(&1.event_type == :replay_executed))
    end

    test "returns events in descending timestamp order", %{
      run_id: run_id,
      execution_state: execution_state
    } do
      {:ok, _checkpoint_id1} =
        ReplayManager.create_checkpoint(run_id, execution_state, phase: :init)

      # Small delay to ensure different timestamps
      :timer.sleep(10)

      {:ok, _checkpoint_id2} =
        ReplayManager.create_checkpoint(run_id, execution_state, phase: :collecting)

      {:ok, audit_trail} = ReplayManager.get_audit_trail(run_id)

      timestamps = Enum.map(audit_trail, & &1.timestamp)

      assert timestamps == Enum.sort(timestamps, {:desc, DateTime})
    end
  end

  describe "list_checkpoints/1" do
    test "lists all checkpoints for run", %{run_id: run_id, execution_state: execution_state} do
      {:ok, checkpoint_id1} =
        ReplayManager.create_checkpoint(
          run_id,
          execution_state,
          phase: :init,
          reason: "First checkpoint"
        )

      :timer.sleep(10)

      {:ok, checkpoint_id2} =
        ReplayManager.create_checkpoint(
          run_id,
          execution_state,
          phase: :collecting,
          reason: "Second checkpoint"
        )

      {:ok, checkpoints} = ReplayManager.list_checkpoints(run_id)

      assert length(checkpoints) == 2
      checkpoint_ids = Enum.map(checkpoints, & &1.checkpoint_id)
      assert checkpoint_id1 in checkpoint_ids
      assert checkpoint_id2 in checkpoint_ids
    end

    test "returns checkpoints sorted by timestamp descending", %{
      run_id: run_id,
      execution_state: execution_state
    } do
      {:ok, _checkpoint_id1} =
        ReplayManager.create_checkpoint(run_id, execution_state, phase: :init)

      :timer.sleep(10)

      {:ok, _checkpoint_id2} =
        ReplayManager.create_checkpoint(run_id, execution_state, phase: :collecting)

      {:ok, checkpoints} = ReplayManager.list_checkpoints(run_id)

      timestamps = Enum.map(checkpoints, & &1.timestamp)
      assert timestamps == Enum.sort(timestamps, {:desc, DateTime})
    end

    test "includes checkpoint metadata", %{run_id: run_id, execution_state: execution_state} do
      {:ok, _checkpoint_id} =
        ReplayManager.create_checkpoint(
          run_id,
          execution_state,
          phase: :osint_collection,
          reason: "Test checkpoint"
        )

      {:ok, checkpoints} = ReplayManager.list_checkpoints(run_id)

      checkpoint = List.first(checkpoints)

      assert checkpoint.phase == :osint_collection
      assert checkpoint.trigger_reason == "Test checkpoint"
      assert is_integer(checkpoint.ir_results_count)
    end
  end

  describe "delete_checkpoint/1" do
    test "deletes checkpoint successfully", %{
      run_id: run_id,
      execution_state: execution_state
    } do
      {:ok, checkpoint_id} =
        ReplayManager.create_checkpoint(run_id, execution_state, phase: :init)

      assert {:ok, _checkpoint} = ReplayManager.restore_checkpoint(checkpoint_id)

      :ok = ReplayManager.delete_checkpoint(checkpoint_id)

      assert {:error, :not_found} = ReplayManager.restore_checkpoint(checkpoint_id)
    end

    test "records deletion in audit trail", %{
      run_id: run_id,
      execution_state: execution_state
    } do
      {:ok, checkpoint_id} =
        ReplayManager.create_checkpoint(run_id, execution_state, phase: :init)

      :ok = ReplayManager.delete_checkpoint(checkpoint_id)

      {:ok, audit_trail} = ReplayManager.get_audit_trail(run_id)

      assert Enum.any?(audit_trail, fn entry ->
               entry.event_type == :checkpoint_deleted and
                 entry.details.checkpoint_id == checkpoint_id
             end)
    end

    test "handles deletion of non-existent checkpoint gracefully" do
      assert :ok = ReplayManager.delete_checkpoint("non-existent-id")
    end
  end
end
