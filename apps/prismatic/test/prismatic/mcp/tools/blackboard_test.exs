defmodule Prismatic.MCP.Tools.BlackboardTest do
  use ExUnit.Case, async: false

  alias Prismatic.MCP.Tools.Blackboard, as: BlackboardTools
  alias Prismatic.MCP.Blackboard

  setup do
    # Start Blackboard if not already running
    case Process.whereis(Blackboard) do
      nil ->
        {:ok, _pid} = start_supervised(Blackboard)
        # Give it time to create ETS table
        Process.sleep(10)

      _pid ->
        :ok
    end

    # Clean up blackboard before each test (only if table exists)
    if :ets.whereis(:blackboard_storage) != :undefined do
      :ets.delete_all_objects(:blackboard_storage)
    end

    :ok
  end

  describe "tool_definitions/0" do
    test "returns list of tool definitions" do
      definitions = BlackboardTools.tool_definitions()

      assert is_list(definitions)
      assert length(definitions) == 6

      # Verify all required tools are present
      tool_names = Enum.map(definitions, & &1["name"])
      assert "blackboard.get" in tool_names
      assert "blackboard.put" in tool_names
      assert "blackboard.query" in tool_names
      assert "blackboard.list_frames" in tool_names
      assert "blackboard.delete" in tool_names
      assert "blackboard.subscribe" in tool_names
    end

    test "each tool has required fields" do
      definitions = BlackboardTools.tool_definitions()

      Enum.each(definitions, fn tool ->
        assert Map.has_key?(tool, "name")
        assert Map.has_key?(tool, "description")
        assert Map.has_key?(tool, "inputSchema")

        assert is_binary(tool["name"])
        assert is_binary(tool["description"])
        assert is_map(tool["inputSchema"])

        # Verify inputSchema structure
        schema = tool["inputSchema"]
        assert schema["type"] == "object"
        assert Map.has_key?(schema, "properties")
      end)
    end
  end

  describe "execute_tool/2 - blackboard.put" do
    test "stores value in blackboard" do
      params = %{
        "frame" => "tasks",
        "key" => "test-key",
        "value" => %{"data" => "test-value"}
      }

      assert {:ok, result} = BlackboardTools.execute_tool("blackboard.put", params)
      assert result["frame"] == "tasks"
      assert result["key"] == "test-key"
      assert Map.has_key?(result, "timestamp")
    end

    test "supports optional priority parameter" do
      params = %{
        "frame" => "tasks",
        "key" => "high-priority",
        "value" => %{"urgent" => true},
        "priority" => "high"
      }

      assert {:ok, _result} = BlackboardTools.execute_tool("blackboard.put", params)

      # Verify priority was set
      {:ok, message} = Blackboard.get("tasks", "high-priority")
      assert message.priority == :high
    end

    test "supports tags and metadata" do
      params = %{
        "frame" => "tasks",
        "key" => "tagged-entry",
        "value" => %{"content" => "data"},
        "tags" => ["tag1", "tag2"],
        "metadata" => %{"source" => "test"}
      }

      assert {:ok, _result} = BlackboardTools.execute_tool("blackboard.put", params)

      {:ok, message} = Blackboard.get("tasks", "tagged-entry")
      assert message.tags == ["tag1", "tag2"]
      assert message.metadata == %{"source" => "test"}
    end

    test "supports TTL parameter" do
      params = %{
        "frame" => "tasks",
        "key" => "expiring-entry",
        "value" => %{"temp" => true},
        "ttl" => 3600
      }

      assert {:ok, result} = BlackboardTools.execute_tool("blackboard.put", params)
      assert Map.has_key?(result, "expires_at")
      assert result["expires_at"] != nil
    end
  end

  describe "execute_tool/2 - blackboard.get" do
    test "retrieves existing value" do
      # Store value first
      Blackboard.put("agents", "my-key", %{"data" => "my-value"})

      params = %{"frame" => "agents", "key" => "my-key"}
      assert {:ok, result} = BlackboardTools.execute_tool("blackboard.get", params)

      assert result["value"] == %{"data" => "my-value"}
      assert result["priority"] == :normal
      assert Map.has_key?(result, "timestamp")
      assert Map.has_key?(result, "tags")
      assert Map.has_key?(result, "metadata")
    end

    test "returns error for non-existent key" do
      params = %{"frame" => "agents", "key" => "nonexistent"}
      assert {:error, error} = BlackboardTools.execute_tool("blackboard.get", params)

      assert error["code"] == "NOT_FOUND"
      assert String.contains?(error["message"], "not found")
    end

    test "includes priority and metadata in response" do
      Blackboard.put("agents", "meta-key", %{"x" => 1},
        priority: :high,
        tags: ["test"],
        metadata: %{"source" => "unit-test"}
      )

      params = %{"frame" => "agents", "key" => "meta-key"}
      assert {:ok, result} = BlackboardTools.execute_tool("blackboard.get", params)

      assert result["priority"] == :high
      assert result["tags"] == ["test"]
      assert result["metadata"] == %{"source" => "unit-test"}
    end
  end

  describe "execute_tool/2 - blackboard.query" do
    setup do
      # Populate test data in coordination frame
      Blackboard.put("coordination", "entry1", %{"num" => 1}, priority: :high, tags: ["tag1"])
      Blackboard.put("coordination", "entry2", %{"num" => 2}, priority: :normal, tags: ["tag2"])

      Blackboard.put("coordination", "entry3", %{"num" => 3},
        priority: :low,
        tags: ["tag1", "tag3"]
      )

      Blackboard.put("coordination", "entry4", %{"num" => 4}, priority: :high, tags: ["tag2"])

      :ok
    end

    test "queries all entries in a frame" do
      params = %{"frame" => "coordination"}
      assert {:ok, result} = BlackboardTools.execute_tool("blackboard.query", params)

      assert result["count"] == 4
      assert length(result["results"]) == 4
      assert result["limit"] == 100
      assert result["offset"] == 0
    end

    test "filters by priority" do
      params = %{"frame" => "coordination", "priority" => "high"}
      assert {:ok, result} = BlackboardTools.execute_tool("blackboard.query", params)

      assert result["count"] == 2
      assert length(result["results"]) == 2

      # Verify all results have high priority
      Enum.each(result["results"], fn entry ->
        assert entry["priority"] == :high
      end)
    end

    test "filters by tags" do
      params = %{"frame" => "coordination", "tags" => ["tag1"]}
      assert {:ok, result} = BlackboardTools.execute_tool("blackboard.query", params)

      assert result["count"] == 2

      # Verify all results include tag1
      Enum.each(result["results"], fn entry ->
        assert "tag1" in entry["tags"]
      end)
    end

    test "supports pagination with limit" do
      params = %{"frame" => "coordination", "limit" => 2}
      assert {:ok, result} = BlackboardTools.execute_tool("blackboard.query", params)

      assert result["count"] == 2
      assert length(result["results"]) == 2
      assert result["limit"] == 2
    end

    test "supports pagination with offset" do
      params = %{"frame" => "coordination", "limit" => 2, "offset" => 2}
      assert {:ok, result} = BlackboardTools.execute_tool("blackboard.query", params)

      assert result["count"] == 2
      assert result["offset"] == 2
    end

    test "returns empty results for artifacts frame (no data yet)" do
      params = %{"frame" => "artifacts"}
      assert {:ok, result} = BlackboardTools.execute_tool("blackboard.query", params)

      assert result["count"] == 0
      assert result["results"] == []
    end

    test "combines priority and tag filters" do
      params = %{
        "frame" => "coordination",
        "priority" => "high",
        "tags" => ["tag1"]
      }

      assert {:ok, result} = BlackboardTools.execute_tool("blackboard.query", params)

      # Should match entry1 only (high + tag1)
      assert result["count"] == 1
      entry = hd(result["results"])
      assert entry["key"] == "entry1"
      assert entry["value"] == %{"num" => 1}
    end
  end

  describe "execute_tool/2 - blackboard.list_frames" do
    test "lists all hardcoded frames" do
      assert {:ok, result} = BlackboardTools.execute_tool("blackboard.list_frames", %{})

      assert Map.has_key?(result, "frames")
      frames = result["frames"]
      assert is_list(frames)

      # Verify hardcoded frames are present
      expected_frames = [
        "agents",
        "tasks",
        "coordination",
        "shared_knowledge",
        "artifacts",
        "chat"
      ]

      assert Enum.sort(frames) == Enum.sort(expected_frames)
    end

    test "works with no parameters" do
      assert {:ok, result} = BlackboardTools.execute_tool("blackboard.list_frames", %{})
      assert Map.has_key?(result, "frames")
      assert is_list(result["frames"])
      assert length(result["frames"]) == 6
    end
  end

  describe "execute_tool/2 - blackboard.delete" do
    test "deletes existing entry" do
      Blackboard.put("agents", "to-delete", %{"data" => "value"})

      params = %{"frame" => "agents", "key" => "to-delete"}
      assert {:ok, result} = BlackboardTools.execute_tool("blackboard.delete", params)

      assert result["deleted"] == true
      assert result["frame"] == "agents"
      assert result["key"] == "to-delete"

      # Verify entry is deleted
      assert {:error, :not_found} = Blackboard.get("agents", "to-delete")
    end

    test "returns error for non-existent entry" do
      params = %{"frame" => "agents", "key" => "nonexistent"}
      assert {:error, error} = BlackboardTools.execute_tool("blackboard.delete", params)

      assert error["code"] == "NOT_FOUND"
    end
  end

  describe "execute_tool/2 - blackboard.subscribe" do
    test "subscribes to frame events" do
      params = %{
        "frame" => "test_events",
        "event_types" => ["message_put"]
      }

      assert {:ok, result} = BlackboardTools.execute_tool("blackboard.subscribe", params)

      assert result["subscribed"] == true
      assert result["frame"] == "test_events"
      assert result["event_types"] == ["message_put"]
      assert is_list(result["topics"])
    end

    test "defaults to all event types" do
      params = %{"frame" => "test_events"}

      assert {:ok, result} = BlackboardTools.execute_tool("blackboard.subscribe", params)

      assert result["event_types"] == ["all"]
    end
  end

  describe "execute_tool/2 - error handling" do
    test "returns error for unknown tool" do
      assert {:error, error} = BlackboardTools.execute_tool("blackboard.unknown", %{})

      assert error["code"] == "UNKNOWN_TOOL"
      assert String.contains?(error["message"], "Unknown tool")
    end

    test "handles blackboard errors gracefully" do
      # Try to get from invalid frame structure
      params = %{"frame" => "", "key" => ""}

      result = BlackboardTools.execute_tool("blackboard.get", params)
      assert match?({:error, _}, result)
    end
  end

  describe "priority parsing" do
    test "parses all priority levels correctly" do
      priorities = ["critical", "high", "normal", "low"]

      Enum.each(priorities, fn priority_str ->
        params = %{
          "frame" => "agents",
          "key" => "priority-#{priority_str}",
          "value" => %{},
          "priority" => priority_str
        }

        assert {:ok, _} = BlackboardTools.execute_tool("blackboard.put", params)

        {:ok, message} = Blackboard.get("agents", "priority-#{priority_str}")
        assert message.priority == String.to_existing_atom(priority_str)
      end)
    end

    test "defaults to normal for invalid priority" do
      params = %{
        "frame" => "agents",
        "key" => "invalid-priority",
        "value" => %{},
        "priority" => "invalid"
      }

      assert {:ok, _} = BlackboardTools.execute_tool("blackboard.put", params)

      {:ok, message} = Blackboard.get("agents", "invalid-priority")
      assert message.priority == :normal
    end
  end
end
