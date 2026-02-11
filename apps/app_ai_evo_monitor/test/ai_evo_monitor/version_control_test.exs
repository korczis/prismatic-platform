defmodule AppAiEvoMonitor.VersionControlTest do
  use ExUnit.Case, async: true

  alias AppAiEvoMonitor.VersionControl

  @entity_prefix "test-vc"

  defp unique_entity_id do
    "#{@entity_prefix}-#{System.unique_integer([:positive])}"
  end

  describe "checkpoint/2" do
    test "creates a checkpoint with valid spec" do
      entity_id = unique_entity_id()
      spec = %{version: "v1.0", state: %{weights: [1, 2]}, metrics: %{accuracy: 0.95}}
      assert {:ok, checkpoint} = VersionControl.checkpoint(entity_id, spec)
      assert checkpoint.entity_id == entity_id
      assert checkpoint.version == "v1.0"
      assert checkpoint.state == %{weights: [1, 2]}
      assert checkpoint.metrics == %{accuracy: 0.95}
      assert checkpoint.safe == true
      assert is_binary(checkpoint.id)
      assert %DateTime{} = checkpoint.created_at
    end

    test "creates checkpoint with default version" do
      entity_id = unique_entity_id()
      spec = %{state: %{}, metrics: %{}}
      assert {:ok, checkpoint} = VersionControl.checkpoint(entity_id, spec)
      assert is_binary(checkpoint.version)
    end

    test "allows marking checkpoint as unsafe" do
      entity_id = unique_entity_id()
      spec = %{version: "v-unsafe", state: %{}, metrics: %{}, safe: false}
      assert {:ok, checkpoint} = VersionControl.checkpoint(entity_id, spec)
      assert checkpoint.safe == false
    end

    test "rejects invalid entity_id" do
      assert {:error, :invalid_args} = VersionControl.checkpoint(123, %{state: %{}, metrics: %{}})
    end

    test "creates multiple checkpoints for same entity" do
      entity_id = unique_entity_id()

      assert {:ok, _} =
               VersionControl.checkpoint(entity_id, %{version: "v1.0", state: %{}, metrics: %{}})

      assert {:ok, _} =
               VersionControl.checkpoint(entity_id, %{version: "v2.0", state: %{}, metrics: %{}})

      assert {:ok, checkpoints} = VersionControl.list_checkpoints(entity_id)
      assert length(checkpoints) == 2
    end
  end

  describe "get_checkpoint/2" do
    test "retrieves existing checkpoint" do
      entity_id = unique_entity_id()
      spec = %{version: "v1.0", state: %{data: "test"}, metrics: %{}}
      {:ok, _} = VersionControl.checkpoint(entity_id, spec)

      assert {:ok, retrieved} = VersionControl.get_checkpoint(entity_id, "v1.0")
      assert retrieved.version == "v1.0"
      assert retrieved.state == %{data: "test"}
    end

    test "returns not_found for nonexistent version" do
      entity_id = unique_entity_id()
      assert {:error, :not_found} = VersionControl.get_checkpoint(entity_id, "v999")
    end

    test "returns not_found for nonexistent entity" do
      assert {:error, :not_found} =
               VersionControl.get_checkpoint(
                 "nonexistent-#{System.unique_integer([:positive])}",
                 "v1.0"
               )
    end
  end

  describe "list_checkpoints/1" do
    test "lists checkpoints in order" do
      entity_id = unique_entity_id()

      {:ok, _} =
        VersionControl.checkpoint(entity_id, %{version: "v1.0", state: %{}, metrics: %{}})

      {:ok, _} =
        VersionControl.checkpoint(entity_id, %{version: "v2.0", state: %{}, metrics: %{}})

      assert {:ok, checkpoints} = VersionControl.list_checkpoints(entity_id)
      assert length(checkpoints) == 2
      assert hd(checkpoints).version == "v1.0"
    end

    test "returns empty list for entity with no checkpoints" do
      entity_id = unique_entity_id()
      assert {:ok, []} = VersionControl.list_checkpoints(entity_id)
    end
  end

  describe "latest/1" do
    test "returns the most recent checkpoint" do
      entity_id = unique_entity_id()

      {:ok, _} =
        VersionControl.checkpoint(entity_id, %{version: "v1.0", state: %{}, metrics: %{}})

      Process.sleep(1)

      {:ok, _} =
        VersionControl.checkpoint(entity_id, %{version: "v2.0", state: %{}, metrics: %{}})

      assert {:ok, latest} = VersionControl.latest(entity_id)
      assert latest.version == "v2.0"
    end

    test "returns not_found when no checkpoints exist" do
      entity_id = unique_entity_id()
      assert {:error, :not_found} = VersionControl.latest(entity_id)
    end
  end

  describe "diff/3" do
    test "computes diff between two checkpoints" do
      entity_id = unique_entity_id()

      {:ok, _} =
        VersionControl.checkpoint(entity_id, %{
          version: "v1.0",
          state: %{a: 1, b: 2},
          metrics: %{acc: 0.9}
        })

      {:ok, _} =
        VersionControl.checkpoint(entity_id, %{
          version: "v2.0",
          state: %{a: 1, c: 3},
          metrics: %{acc: 0.95}
        })

      assert {:ok, diff} = VersionControl.diff(entity_id, "v1.0", "v2.0")
      assert diff.entity_id == entity_id
      assert diff.from_version == "v1.0"
      assert diff.to_version == "v2.0"
      assert is_map(diff.state_changes)
      assert is_map(diff.metrics_changes)
    end

    test "returns error when checkpoint not found" do
      entity_id = unique_entity_id()

      {:ok, _} =
        VersionControl.checkpoint(entity_id, %{version: "v1.0", state: %{}, metrics: %{}})

      assert {:error, :not_found} = VersionControl.diff(entity_id, "v1.0", "v999")
    end

    test "diff of identical checkpoints shows no changes" do
      entity_id = unique_entity_id()

      {:ok, _} =
        VersionControl.checkpoint(entity_id, %{
          version: "v1.0",
          state: %{a: 1},
          metrics: %{acc: 0.9}
        })

      # Create second checkpoint with same data
      {:ok, _} =
        VersionControl.checkpoint(entity_id, %{
          version: "v1.1",
          state: %{a: 1},
          metrics: %{acc: 0.9}
        })

      assert {:ok, diff} = VersionControl.diff(entity_id, "v1.0", "v1.1")
      assert diff.state_changes == %{}
      assert diff.metrics_changes == %{}
    end
  end

  describe "validate/1" do
    test "validates valid spec" do
      assert :ok = VersionControl.validate(%{version: "v1.0", state: %{}, metrics: %{}})
    end

    test "validates spec with only defaults" do
      assert :ok = VersionControl.validate(%{})
    end

    test "rejects invalid state" do
      assert {:error, :invalid_state} = VersionControl.validate(%{state: "not a map"})
    end

    test "rejects invalid metrics" do
      assert {:error, :invalid_metrics} =
               VersionControl.validate(%{state: %{}, metrics: "not a map"})
    end

    test "rejects non-map" do
      assert {:error, :invalid_spec} = VersionControl.validate("not a map")
    end
  end
end
