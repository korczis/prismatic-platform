defmodule Prismatic.Quantum.QuantumRollbackTest do
  @moduledoc """
  GENERATION 19 QUANTUM ROLLBACK TEST SUITE

  Validates instant state restoration with < 100ms target latency.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Quantum.QuantumRollback

  @moduletag :gen19_quantum

  setup do
    start_supervised!(QuantumRollback)
    :ok
  end

  describe "create_checkpoint/2" do
    test "creates checkpoint for simple state" do
      state = %{count: 42, name: "test"}

      {:ok, checkpoint_id} = QuantumRollback.create_checkpoint(state)

      assert is_binary(checkpoint_id)
      assert String.starts_with?(checkpoint_id, "checkpoint-")
    end

    test "creates checkpoint with metadata" do
      state = %{value: 100}
      metadata = %{source: :test, version: "1.0.0"}

      {:ok, checkpoint_id} = QuantumRollback.create_checkpoint(state, metadata)

      {:ok, checkpoints} = QuantumRollback.list_checkpoints()
      checkpoint = Enum.find(checkpoints, fn cp -> cp.id == checkpoint_id end)

      assert checkpoint.metadata.source == :test
    end

    test "creates checkpoint for complex nested state" do
      state = %{
        agents: [
          %{id: 1, name: "agent1", state: %{active: true}},
          %{id: 2, name: "agent2", state: %{active: false}}
        ],
        config: %{
          nested: %{
            deeply: %{
              value: "test"
            }
          }
        }
      }

      {:ok, checkpoint_id} = QuantumRollback.create_checkpoint(state)
      assert QuantumRollback.checkpoint_exists?(checkpoint_id)
    end
  end

  describe "restore/1" do
    test "restores state from checkpoint" do
      original_state = %{count: 42, data: [1, 2, 3]}

      {:ok, checkpoint_id} = QuantumRollback.create_checkpoint(original_state)
      {:ok, restored_state, _latency} = QuantumRollback.restore(checkpoint_id)

      assert restored_state == original_state
    end

    test "restores within target latency" do
      # Create a larger state to test performance
      large_state = %{
        data: Enum.map(1..1000, fn i -> %{id: i, value: "item_#{i}"} end)
      }

      {:ok, checkpoint_id} = QuantumRollback.create_checkpoint(large_state)
      {:ok, _restored, latency_ms} = QuantumRollback.restore(checkpoint_id)

      # Target is 100ms
      assert latency_ms < 100,
             "Restoration took #{latency_ms}ms, exceeds 100ms target"
    end

    test "returns error for non-existent checkpoint" do
      assert {:error, :checkpoint_not_found} = QuantumRollback.restore("non-existent-id")
    end
  end

  describe "restore_latest/0" do
    test "restores most recent checkpoint" do
      state1 = %{version: 1}
      state2 = %{version: 2}

      {:ok, _id1} = QuantumRollback.create_checkpoint(state1)
      # Ensure different timestamps
      Process.sleep(10)
      {:ok, _id2} = QuantumRollback.create_checkpoint(state2)

      {:ok, restored, _latency} = QuantumRollback.restore_latest()

      assert restored.version == 2
    end

    test "returns error when no checkpoints exist" do
      # Clear any existing checkpoints by creating a fresh process
      Supervisor.terminate_child(
        Prismatic.Quantum.QuantumRollbackTest.Supervisor,
        QuantumRollback
      )

      start_supervised!(QuantumRollback)

      assert {:error, :no_checkpoints} = QuantumRollback.restore_latest()
    end
  end

  describe "validate_restoration/2" do
    test "validates identical restoration" do
      state = %{value: 42}

      {:ok, checkpoint_id} = QuantumRollback.create_checkpoint(state)
      {:ok, restored, _} = QuantumRollback.restore(checkpoint_id)

      assert :ok = QuantumRollback.validate_restoration(checkpoint_id, restored)
    end

    test "detects modified restoration" do
      state = %{value: 42}

      {:ok, checkpoint_id} = QuantumRollback.create_checkpoint(state)
      modified_state = %{value: 100}

      assert {:error, :hash_mismatch} =
               QuantumRollback.validate_restoration(checkpoint_id, modified_state)
    end
  end

  describe "list_checkpoints/0" do
    test "returns all checkpoints sorted by creation time" do
      {:ok, _} = QuantumRollback.create_checkpoint(%{order: 1})
      Process.sleep(10)
      {:ok, _} = QuantumRollback.create_checkpoint(%{order: 2})
      Process.sleep(10)
      {:ok, _} = QuantumRollback.create_checkpoint(%{order: 3})

      {:ok, checkpoints} = QuantumRollback.list_checkpoints()

      assert length(checkpoints) >= 3
      # Should be sorted descending by creation time
      dates = Enum.map(checkpoints, & &1.created_at)
      assert dates == Enum.sort(dates, {:desc, DateTime})
    end
  end

  describe "delete_checkpoint/1" do
    test "deletes existing checkpoint" do
      {:ok, checkpoint_id} = QuantumRollback.create_checkpoint(%{test: true})

      assert QuantumRollback.checkpoint_exists?(checkpoint_id)
      assert :ok = QuantumRollback.delete_checkpoint(checkpoint_id)
      refute QuantumRollback.checkpoint_exists?(checkpoint_id)
    end

    test "returns error for non-existent checkpoint" do
      assert {:error, :not_found} = QuantumRollback.delete_checkpoint("non-existent")
    end
  end

  describe "get_stats/0" do
    test "returns comprehensive statistics" do
      {:ok, stats} = QuantumRollback.get_stats()

      assert is_binary(stats.rollback_id)
      assert %DateTime{} = stats.started_at
      assert is_integer(stats.uptime_seconds)
      assert is_integer(stats.checkpoint_count)
      assert is_integer(stats.restoration_count)
      assert is_integer(stats.successful_restorations)
      assert is_integer(stats.failed_restorations)
      assert is_float(stats.avg_restoration_latency_ms)
      assert is_integer(stats.max_restoration_latency_ms)
      assert is_integer(stats.target_latency_ms)
      assert is_boolean(stats.latency_target_met)
    end
  end

  describe "checkpoint_exists?/1" do
    test "returns true for existing checkpoint" do
      {:ok, checkpoint_id} = QuantumRollback.create_checkpoint(%{test: true})
      assert QuantumRollback.checkpoint_exists?(checkpoint_id)
    end

    test "returns false for non-existent checkpoint" do
      refute QuantumRollback.checkpoint_exists?("non-existent-id")
    end
  end
end
