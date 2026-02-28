defmodule AppAiEvoMonitor.RollbackManagerTest do
  use ExUnit.Case, async: true

  alias AppAiEvoMonitor.{RollbackManager, VersionControl}

  @entity_prefix "test-rollback"

  defp unique_entity_id do
    "#{@entity_prefix}-#{System.unique_integer([:positive])}"
  end

  describe "rollback/3" do
    test "executes rollback to existing checkpoint" do
      entity_id = unique_entity_id()

      {:ok, _} =
        VersionControl.checkpoint(entity_id, %{version: "v1.0", state: %{}, metrics: %{}})

      assert {:ok, record} = RollbackManager.rollback(entity_id, "v1.0")
      assert record.entity_id == entity_id
      assert record.to_version == "v1.0"
      assert record.success == true
      assert %DateTime{} = record.timestamp
      assert is_binary(record.id)
    end

    test "includes reason in rollback record" do
      entity_id = unique_entity_id()

      {:ok, _} =
        VersionControl.checkpoint(entity_id, %{version: "v1.0", state: %{}, metrics: %{}})

      assert {:ok, record} = RollbackManager.rollback(entity_id, "v1.0", reason: "drift detected")
      assert record.reason == "drift detected"
    end

    test "tracks from_version" do
      entity_id = unique_entity_id()

      {:ok, _} =
        VersionControl.checkpoint(entity_id, %{version: "v1.0", state: %{}, metrics: %{}})

      {:ok, _} =
        VersionControl.checkpoint(entity_id, %{version: "v2.0", state: %{}, metrics: %{}})

      assert {:ok, record} = RollbackManager.rollback(entity_id, "v1.0")
      assert record.from_version == "v2.0"
    end

    test "fails for nonexistent checkpoint" do
      entity_id = unique_entity_id()
      assert {:error, :checkpoint_not_found} = RollbackManager.rollback(entity_id, "v999")
    end

    test "records rollback in history" do
      entity_id = unique_entity_id()

      {:ok, _} =
        VersionControl.checkpoint(entity_id, %{version: "v1.0", state: %{}, metrics: %{}})

      {:ok, _} = RollbackManager.rollback(entity_id, "v1.0")

      assert {:ok, records} = RollbackManager.list_rollbacks(entity_id)
      assert length(records) == 1
    end
  end

  describe "should_rollback?/2" do
    test "returns true for critical hopf bifurcation" do
      analysis = %{
        bifurcation: %{detected: true, type: :hopf, confidence: 0.9},
        drift: %{detected: false, magnitude: 0.0}
      }

      assert RollbackManager.should_rollback?("entity", analysis) == true
    end

    test "returns true for saddle-node with high confidence" do
      analysis = %{
        bifurcation: %{detected: true, type: :saddle_node, confidence: 0.85},
        drift: %{detected: false, magnitude: 0.0}
      }

      assert RollbackManager.should_rollback?("entity", analysis) == true
    end

    test "returns true for high-magnitude drift" do
      analysis = %{
        bifurcation: %{detected: false},
        drift: %{detected: true, magnitude: 0.5}
      }

      assert RollbackManager.should_rollback?("entity", analysis) == true
    end

    test "returns true when both bifurcation and drift detected" do
      analysis = %{
        bifurcation: %{detected: true, type: :pitchfork, confidence: 0.5},
        drift: %{detected: true, magnitude: 0.1}
      }

      assert RollbackManager.should_rollback?("entity", analysis) == true
    end

    test "returns true when unsafe flag is set" do
      analysis = %{unsafe: true}
      assert RollbackManager.should_rollback?("entity", analysis) == true
    end

    test "returns false for low-confidence bifurcation without drift" do
      analysis = %{
        bifurcation: %{detected: true, type: :pitchfork, confidence: 0.3},
        drift: %{detected: false, magnitude: 0.0}
      }

      assert RollbackManager.should_rollback?("entity", analysis) == false
    end

    test "returns false when no issues detected" do
      analysis = %{
        bifurcation: %{detected: false},
        drift: %{detected: false, magnitude: 0.0}
      }

      assert RollbackManager.should_rollback?("entity", analysis) == false
    end

    test "returns false for non-map analysis" do
      assert RollbackManager.should_rollback?("entity", "not a map") == false
    end
  end

  describe "safe_checkpoint/1" do
    test "finds safe checkpoint" do
      entity_id = unique_entity_id()

      {:ok, _} =
        VersionControl.checkpoint(entity_id, %{
          version: "v1.0",
          state: %{},
          metrics: %{},
          safe: true
        })

      {:ok, _} =
        VersionControl.checkpoint(entity_id, %{
          version: "v2.0",
          state: %{},
          metrics: %{},
          safe: false
        })

      assert {:ok, checkpoint} = RollbackManager.safe_checkpoint(entity_id)
      assert checkpoint.version == "v1.0"
      assert checkpoint.safe == true
    end

    test "returns most recent safe checkpoint" do
      entity_id = unique_entity_id()

      {:ok, _} =
        VersionControl.checkpoint(entity_id, %{
          version: "v1.0",
          state: %{},
          metrics: %{},
          safe: true
        })

      {:ok, _} =
        VersionControl.checkpoint(entity_id, %{
          version: "v2.0",
          state: %{},
          metrics: %{},
          safe: true
        })

      {:ok, _} =
        VersionControl.checkpoint(entity_id, %{
          version: "v3.0",
          state: %{},
          metrics: %{},
          safe: false
        })

      assert {:ok, checkpoint} = RollbackManager.safe_checkpoint(entity_id)
      assert checkpoint.version == "v2.0"
    end

    test "returns error when no safe checkpoints exist" do
      entity_id = unique_entity_id()

      {:ok, _} =
        VersionControl.checkpoint(entity_id, %{
          version: "v1.0",
          state: %{},
          metrics: %{},
          safe: false
        })

      assert {:error, :no_safe_checkpoint} = RollbackManager.safe_checkpoint(entity_id)
    end

    test "returns error for entity with no checkpoints" do
      entity_id = unique_entity_id()
      assert {:error, :no_safe_checkpoint} = RollbackManager.safe_checkpoint(entity_id)
    end
  end

  describe "create_rollback_record/2" do
    test "creates immutable record" do
      record =
        RollbackManager.create_rollback_record("ai-001", %{
          from: "v2.0",
          to: "v1.0",
          reason: "drift"
        })

      assert record.entity_id == "ai-001"
      assert record.from_version == "v2.0"
      assert record.to_version == "v1.0"
      assert record.reason == "drift"
      assert record.success == true
      assert is_binary(record.id)
    end
  end

  describe "list_rollbacks/1" do
    test "lists rollback history" do
      entity_id = unique_entity_id()

      {:ok, _} =
        VersionControl.checkpoint(entity_id, %{version: "v1.0", state: %{}, metrics: %{}})

      {:ok, _} = RollbackManager.rollback(entity_id, "v1.0")

      assert {:ok, records} = RollbackManager.list_rollbacks(entity_id)
      assert length(records) == 1
      assert hd(records).entity_id == entity_id
    end

    test "returns empty list when no rollbacks" do
      entity_id = unique_entity_id()
      assert {:ok, []} = RollbackManager.list_rollbacks(entity_id)
    end
  end
end
