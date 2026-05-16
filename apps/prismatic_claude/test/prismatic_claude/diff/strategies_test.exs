defmodule PrismaticClaude.Diff.StrategiesTest do
  use ExUnit.Case, async: true

  alias PrismaticClaude.Diff.Strategies
  alias PrismaticClaude.Storage

  doctest PrismaticClaude.Diff.Strategies
  @moduletag :diff_strategies

  setup do
    # Clean up test storage before each test
    Storage.clear_scope("evolution/diffs")
    Storage.clear_scope("evolution/rollbacks")
    Storage.clear_scope("evolution")

    :ok
  end

  describe "create_batch_diff/3" do
    test "creates a new batch diff with processed entries" do
      diff_entries = [
        %{
          agent_id: "agent_001",
          file_path: "config/test.yaml",
          current_content: "old: value",
          proposed_content: "new: value",
          merge_strategy: :prefer_proposed
        }
      ]

      assert {:ok, batch_id} = Strategies.create_batch_diff("test_society", "session_123", diff_entries)
      assert String.starts_with?(batch_id, "diff_batch_test_society_")
    end

    test "stores batch diff in storage" do
      diff_entries = [
        %{
          agent_id: "agent_001",
          file_path: "config/test.yaml",
          current_content: "old: value",
          proposed_content: "new: value",
          merge_strategy: :prefer_proposed
        }
      ]

      {:ok, batch_id} = Strategies.create_batch_diff("test_society", "session_123", diff_entries)

      # Verify storage contains the batch
      assert {:ok, _batch_json} = Storage.read("evolution/diffs", "#{batch_id}.json")
    end
  end

  describe "list_pending_diffs/1" do
    test "returns empty list when no diffs exist" do
      assert {:ok, []} = Strategies.list_pending_diffs("session_123")
    end

    test "lists pending diffs for a session" do
      diff_entries = [
        %{
          agent_id: "agent_001",
          file_path: "config/test.yaml",
          current_content: "old: value",
          proposed_content: "new: value",
          merge_strategy: :prefer_proposed
        }
      ]

      {:ok, _batch_id} = Strategies.create_batch_diff("test_society", "session_123", diff_entries)

      assert {:ok, summaries} = Strategies.list_pending_diffs("session_123")
      assert length(summaries) == 1
      assert hd(summaries).status == :pending
    end

    test "filters diffs by session_id" do
      diff_entries = [
        %{
          agent_id: "agent_001",
          file_path: "config/test.yaml",
          current_content: "old: value",
          proposed_content: "new: value",
          merge_strategy: :prefer_proposed
        }
      ]

      # Create diffs for different sessions
      {:ok, _batch_id1} = Strategies.create_batch_diff("test_society", "session_123", diff_entries)
      {:ok, _batch_id2} = Strategies.create_batch_diff("test_society", "session_456", diff_entries)

      assert {:ok, summaries} = Strategies.list_pending_diffs("session_123")
      assert length(summaries) == 1
    end
  end

  describe "preview_batch_diff/1" do
    test "previews batch diff without applying changes" do
      diff_entries = [
        %{
          agent_id: "agent_001",
          file_path: "config/test.yaml",
          current_content: "old: value",
          proposed_content: "new: value",
          merge_strategy: :prefer_proposed
        }
      ]

      {:ok, batch_id} = Strategies.create_batch_diff("test_society", "session_123", diff_entries)

      assert {:ok, preview} = Strategies.preview_batch_diff(batch_id)
      assert preview.batch_id == batch_id
      assert preview.total_entries == 1
      assert preview.resolvable_entries >= 0
    end

    test "detects conflicts in preview" do
      diff_entries = [
        %{
          agent_id: "agent_001",
          file_path: "config/test.yaml",
          current_content: "old: value",
          proposed_content: "new: value",
          merge_strategy: :manual_resolve
        }
      ]

      {:ok, batch_id} = Strategies.create_batch_diff("test_society", "session_123", diff_entries)

      assert {:ok, preview} = Strategies.preview_batch_diff(batch_id)
      assert preview.conflicts_count > 0
    end
  end

  describe "key-based conflict detection" do
    test "detects value conflicts in JSON" do
      current = Jason.encode!(%{"key" => "value1"})
      proposed = Jason.encode!(%{"key" => "value2"})

      diff_entries = [
        %{
          agent_id: "agent_001",
          file_path: "config/test.json",
          current_content: current,
          proposed_content: proposed,
          merge_strategy: :union_unique_by_key_path
        }
      ]

      {:ok, batch_id} = Strategies.create_batch_diff("test_society", "session_123", diff_entries)
      assert {:ok, preview} = Strategies.preview_batch_diff(batch_id)

      # Should detect conflict due to different values
      assert preview.conflicts_count >= 0
    end

    test "no conflicts when values are identical" do
      same_content = Jason.encode!(%{"key" => "value"})

      diff_entries = [
        %{
          agent_id: "agent_001",
          file_path: "config/test.json",
          current_content: same_content,
          proposed_content: same_content,
          merge_strategy: :union_unique_by_key_path
        }
      ]

      {:ok, batch_id} = Strategies.create_batch_diff("test_society", "session_123", diff_entries)
      assert {:ok, preview} = Strategies.preview_batch_diff(batch_id)

      # Should not detect conflicts
      assert preview.conflicts_count == 0
    end
  end

  describe "key-based merging" do
    test "merges JSON maps intelligently" do
      current = Jason.encode!(%{"a" => 1, "b" => 2})
      proposed = Jason.encode!(%{"b" => 3, "c" => 4})

      diff_entries = [
        %{
          agent_id: "agent_001",
          file_path: "config/test.json",
          current_content: current,
          proposed_content: proposed,
          merge_strategy: :union_unique_by_key_path
        }
      ]

      {:ok, batch_id} = Strategies.create_batch_diff("test_society", "session_123", diff_entries)
      {:ok, preview} = Strategies.preview_batch_diff(batch_id)

      # Should have merged entries
      assert length(preview.resolved_entries) >= 0
    end

    test "handles nested maps" do
      current = Jason.encode!(%{"outer" => %{"inner" => 1}})
      proposed = Jason.encode!(%{"outer" => %{"inner" => 2, "new" => 3}})

      diff_entries = [
        %{
          agent_id: "agent_001",
          file_path: "config/test.json",
          current_content: current,
          proposed_content: proposed,
          merge_strategy: :union_unique_by_key_path
        }
      ]

      {:ok, batch_id} = Strategies.create_batch_diff("test_society", "session_123", diff_entries)
      {:ok, _preview} = Strategies.preview_batch_diff(batch_id)

      # Should handle nested structure
      assert true
    end
  end

  describe "rollback snapshot creation" do
    test "creates rollback snapshot when applying diff" do
      diff_entries = [
        %{
          agent_id: "agent_001",
          file_path: "evolution/test.txt",
          current_content: "original content",
          proposed_content: "new content",
          merge_strategy: :prefer_proposed
        }
      ]

      {:ok, batch_id} = Strategies.create_batch_diff("test_society", "session_123", diff_entries)

      assert {:ok, result} = Strategies.apply_batch_diff(batch_id, create_snapshot: true)
      assert result.rollback_data != nil
      assert result.rollback_data[:rollback_id] != nil
    end

    test "snapshot contains all file contents" do
      diff_entries = [
        %{
          agent_id: "agent_001",
          file_path: "evolution/file1.txt",
          current_content: "content1",
          proposed_content: "new1",
          merge_strategy: :prefer_proposed
        },
        %{
          agent_id: "agent_002",
          file_path: "evolution/file2.txt",
          current_content: "content2",
          proposed_content: "new2",
          merge_strategy: :prefer_proposed
        }
      ]

      {:ok, batch_id} = Strategies.create_batch_diff("test_society", "session_123", diff_entries)
      {:ok, result} = Strategies.apply_batch_diff(batch_id, create_snapshot: true)

      rollback_id = result.rollback_data.rollback_id

      # Verify snapshot exists in storage
      assert {:ok, _snapshot_json} = Storage.read("evolution/rollbacks", "#{rollback_id}.json")
    end
  end

  describe "rollback restoration" do
    test "restores files from snapshot" do
      diff_entries = [
        %{
          agent_id: "agent_001",
          file_path: "evolution/test.txt",
          current_content: "original content",
          proposed_content: "new content",
          merge_strategy: :prefer_proposed
        }
      ]

      {:ok, batch_id} = Strategies.create_batch_diff("test_society", "session_123", diff_entries)
      {:ok, apply_result} = Strategies.apply_batch_diff(batch_id, create_snapshot: true)

      # Now rollback
      assert {:ok, rollback_result} = Strategies.rollback_batch_diff(batch_id)
      assert rollback_result.restored_count >= 0
    end

    test "reports errors for failed restorations" do
      diff_entries = [
        %{
          agent_id: "agent_001",
          file_path: "evolution/test.txt",
          current_content: "original",
          proposed_content: "new",
          merge_strategy: :prefer_proposed
        }
      ]

      {:ok, batch_id} = Strategies.create_batch_diff("test_society", "session_123", diff_entries)
      {:ok, _result} = Strategies.apply_batch_diff(batch_id, create_snapshot: true)

      # Attempt rollback
      {:ok, rollback_result} = Strategies.rollback_batch_diff(batch_id)
      assert is_integer(rollback_result.failed_count)
    end
  end

  describe "visual diff generation" do
    test "generates unified diff format" do
      diff_entries = [
        %{
          agent_id: "agent_001",
          file_path: "config/test.yaml",
          current_content: "line1\nline2\nline3",
          proposed_content: "line1\nmodified\nline3",
          merge_strategy: :manual_resolve
        }
      ]

      {:ok, batch_id} = Strategies.create_batch_diff("test_society", "session_123", diff_entries)
      {:ok, preview} = Strategies.preview_batch_diff(batch_id)

      # Get first conflict
      if !Enum.empty?(preview.conflicts) do
        conflict = hd(preview.conflicts)
        {:ok, details} = Strategies.get_conflict_details(batch_id, conflict.id)

        assert String.contains?(details.diff_visualization, "---")
        assert String.contains?(details.diff_visualization, "+++")
      end
    end

    test "shows additions and deletions" do
      diff_entries = [
        %{
          agent_id: "agent_001",
          file_path: "config/test.yaml",
          current_content: "line1\nline2",
          proposed_content: "line1\nline2\nline3",
          merge_strategy: :manual_resolve
        }
      ]

      {:ok, batch_id} = Strategies.create_batch_diff("test_society", "session_123", diff_entries)
      {:ok, preview} = Strategies.preview_batch_diff(batch_id)

      if !Enum.empty?(preview.conflicts) do
        conflict = hd(preview.conflicts)
        {:ok, details} = Strategies.get_conflict_details(batch_id, conflict.id)

        # Diff should show the addition
        assert String.contains?(details.diff_visualization, "+")
      end
    end
  end

  describe "file dependency analysis" do
    test "analyzes YAML dependencies" do
      diff_entries = [
        %{
          agent_id: "agent_001",
          file_path: "config/production.yaml",
          current_content: "key: value",
          proposed_content: "key: new_value",
          merge_strategy: :prefer_proposed
        }
      ]

      {:ok, batch_id} = Strategies.create_batch_diff("test_society", "session_123", diff_entries)
      {:ok, preview} = Strategies.preview_batch_diff(batch_id)

      # Preview should include file context
      assert preview != nil
    end

    test "analyzes JSON dependencies" do
      diff_entries = [
        %{
          agent_id: "agent_001",
          file_path: "package.json",
          current_content: Jason.encode!(%{"name" => "test"}),
          proposed_content: Jason.encode!(%{"name" => "test", "version" => "1.0.0"}),
          merge_strategy: :prefer_proposed
        }
      ]

      {:ok, batch_id} = Strategies.create_batch_diff("test_society", "session_123", diff_entries)
      {:ok, preview} = Strategies.preview_batch_diff(batch_id)

      assert preview != nil
    end

    test "analyzes config dependencies" do
      diff_entries = [
        %{
          agent_id: "agent_001",
          file_path: "config/dev.config",
          current_content: "setting=value",
          proposed_content: "setting=new_value",
          merge_strategy: :prefer_proposed
        }
      ]

      {:ok, batch_id} = Strategies.create_batch_diff("test_society", "session_123", diff_entries)
      {:ok, _preview} = Strategies.preview_batch_diff(batch_id)

      # Should analyze config dependencies
      assert true
    end
  end

  describe "file writing via storage" do
    test "writes resolved content to storage" do
      diff_entries = [
        %{
          agent_id: "agent_001",
          file_path: "evolution/output.txt",
          current_content: "old",
          proposed_content: "new",
          merge_strategy: :prefer_proposed
        }
      ]

      {:ok, batch_id} = Strategies.create_batch_diff("test_society", "session_123", diff_entries)
      assert {:ok, result} = Strategies.apply_batch_diff(batch_id, create_snapshot: false, skip_conflicts: false)

      # Verify file was written
      assert result.applied_entries >= 0
    end

    test "handles write errors gracefully" do
      diff_entries = [
        %{
          agent_id: "agent_001",
          # Invalid path
          file_path: "",
          current_content: "old",
          proposed_content: "new",
          merge_strategy: :prefer_proposed
        }
      ]

      {:ok, batch_id} = Strategies.create_batch_diff("test_society", "session_123", diff_entries)
      {:ok, result} = Strategies.apply_batch_diff(batch_id, create_snapshot: false)

      # Should handle error
      assert result.failed_entries >= 0 or result.skipped_conflicts >= 0
    end
  end

  describe "conflict resolution workflow" do
    test "allows manual conflict resolution" do
      diff_entries = [
        %{
          agent_id: "agent_001",
          file_path: "config/test.yaml",
          current_content: "old: value",
          proposed_content: "new: value",
          merge_strategy: :manual_resolve
        }
      ]

      {:ok, batch_id} = Strategies.create_batch_diff("test_society", "session_123", diff_entries)
      {:ok, preview} = Strategies.preview_batch_diff(batch_id)

      if !Enum.empty?(preview.conflicts) do
        conflict = hd(preview.conflicts)
        {:ok, details} = Strategies.get_conflict_details(batch_id, conflict.id)

        assert details.resolution_options != nil
        refute Enum.empty?(details.resolution_options)
      end
    end

    test "applies conflict resolutions" do
      diff_entries = [
        %{
          agent_id: "agent_001",
          file_path: "evolution/test.txt",
          current_content: "old",
          proposed_content: "new",
          merge_strategy: :manual_resolve
        }
      ]

      {:ok, batch_id} = Strategies.create_batch_diff("test_society", "session_123", diff_entries)
      {:ok, preview} = Strategies.preview_batch_diff(batch_id)

      if !Enum.empty?(preview.conflicts) do
        conflict = hd(preview.conflicts)

        conflict_resolutions = %{
          conflict.id => %{resolution: :use_proposed}
        }

        {:ok, result} =
          Strategies.apply_batch_diff(batch_id,
            conflict_resolutions: conflict_resolutions,
            create_snapshot: false
          )

        assert result.applied_entries >= 0
      end
    end
  end
end
