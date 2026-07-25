defmodule PrismaticCore.ZeroDowntimeEvolution.RollbackSystemTest do
  @moduledoc """
  Regression + behavior coverage for
  `PrismaticCore.ZeroDowntimeEvolution.RollbackSystem`.

  Most of `RollbackSystem`'s wrapped helpers (state capture, process
  restart, checkpoint restoration internals) are hard-coded stubs today
  (see `apps/prismatic_core/lib/prismatic_core/zero_downtime_evolution/rollback_system.ex`
  lines 491-547) - this is a real, pre-existing functional gap and not
  something these tests paper over. These tests exercise the module's two
  public functions against its *actual* current behavior, including:

  - `CheckpointManager`'s checkpoint metadata never persists `:evolution_id`
    (see `create_checkpoint_internal/3` in `checkpoint_manager.ex`), so
    `rollback_evolution/2` can never find a pre-evolution snapshot today -
    it always resolves to `{:error, {:snapshot_not_found, id}}` once past
    the safety check, even when a checkpoint was created for that
    evolution id.
  - `CheckpointManager.restore_checkpoint/1` returns a bare `:ok` on
    success, but `rollback_to_checkpoint/2` pattern-matches
    `{:ok, checkpoint_data}` on that same call - a real return-shape
    mismatch that raises `WithClauseError` for any checkpoint that
    actually exists. Only the "checkpoint not found" path resolves
    cleanly.
  """

  use ExUnit.Case, async: false

  alias PrismaticCore.ZeroDowntimeEvolution.{CheckpointManager, RollbackSystem}

  setup do
    start_supervised!(CheckpointManager)
    :ok
  end

  describe "rollback_evolution/2" do
    test "returns {:error, {:safety_check_failed, _}} without ever touching checkpoints for an unsafe reason" do
      evolution = %{id: "evo-unsafe", type: :module_update}

      assert {:error, {:safety_check_failed, :data_corruption_unsafe_for_rollback}} =
               RollbackSystem.rollback_evolution(evolution, :data_corruption)
    end

    test "returns {:error, {:snapshot_not_found, id}} when no checkpoint exists at all" do
      evolution = %{id: "evo-no-checkpoint", type: :module_update}

      assert {:error, {:snapshot_not_found, "evo-no-checkpoint"}} =
               RollbackSystem.rollback_evolution(evolution, :user_requested)
    end

    test "still returns {:error, {:snapshot_not_found, id}} even after creating a checkpoint for that evolution id" do
      # Documents the functional gap: CheckpointManager's stored metadata
      # (id/created_at/size_bytes/checksum/type/compressed/encrypted) never
      # includes :evolution_id, so find_pre_evolution_checkpoint/2 can never
      # match on it - the snapshot lookup is unreachable today regardless
      # of what checkpoints exist.
      evolution_id = "evo-#{System.unique_integer([:positive])}"

      assert {:ok, _checkpoint_id} =
               CheckpointManager.create_checkpoint(%{evolution_id: evolution_id, type: :system})

      evolution = %{id: evolution_id, type: :module_update}

      assert {:error, {:snapshot_not_found, ^evolution_id}} =
               RollbackSystem.rollback_evolution(evolution, :health_check_failed)
    end

    test "unknown rollback reasons are treated as safe by SafetySystem's default clause" do
      evolution = %{id: "evo-unknown-reason"}

      assert {:error, {:snapshot_not_found, "evo-unknown-reason"}} =
               RollbackSystem.rollback_evolution(evolution, :some_reason_safety_system_has_never_seen)
    end
  end

  describe "rollback_to_checkpoint/2" do
    test "returns {:error, :not_found} for a checkpoint id that was never created" do
      checkpoint = %{id: "cp-does-not-exist"}

      assert {:error, :not_found} = RollbackSystem.rollback_to_checkpoint(checkpoint, :manual_restore)
    end

    test "raises WithClauseError for a checkpoint that actually exists (restore_checkpoint/1 returns bare :ok, not {:ok, _})" do
      assert {:ok, checkpoint_id} = CheckpointManager.create_checkpoint(%{type: :system})

      # Sanity check: the underlying restore call really does succeed with
      # a bare :ok, confirming the mismatch is in RollbackSystem's `with`
      # pattern, not in CheckpointManager.
      assert :ok = CheckpointManager.restore_checkpoint(checkpoint_id)

      checkpoint = %{id: checkpoint_id}

      assert_raise WithClauseError, fn ->
        RollbackSystem.rollback_to_checkpoint(checkpoint, :manual_restore)
      end
    end
  end
end
