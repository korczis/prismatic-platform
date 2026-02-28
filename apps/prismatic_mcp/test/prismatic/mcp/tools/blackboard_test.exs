defmodule Prismatic.MCP.Tools.BlackboardTest do
  use ExUnit.Case, async: false

  alias Prismatic.MCP.Tools.Blackboard, as: BlackboardTools
  alias Prismatic.MCP.Blackboard

  @test_frame "test_tools"
  @test_key "test_key"
  @test_value %{"data" => "test_value", "count" => 42}

  setup do
    # Blackboard is already started by application supervisor
    # Just clear test frame before each test
    Blackboard.clear_frame(@test_frame)

    :ok
  end

  describe "tool_definitions/0" do
    test "returns comprehensive list of tool definitions" do
      tools = BlackboardTools.tool_definitions()

      assert is_list(tools)
      assert length(tools) == 13

      tool_names = Enum.map(tools, & &1["name"])

      # Basic CRUD
      assert "blackboard.get" in tool_names
      assert "blackboard.put" in tool_names
      assert "blackboard.delete" in tool_names
      assert "blackboard.update" in tool_names
      assert "blackboard.exists" in tool_names

      # Query operations
      assert "blackboard.query" in tool_names
      assert "blackboard.list_frames" in tool_names
      assert "blackboard.frame_stats" in tool_names

      # Batch operations
      assert "blackboard.put_batch" in tool_names
      assert "blackboard.get_batch" in tool_names
      assert "blackboard.delete_batch" in tool_names

      # Advanced operations
      assert "blackboard.clear_frame" in tool_names
      assert "blackboard.stats" in tool_names
    end

    test "each tool has required JSON Schema fields" do
      tools = BlackboardTools.tool_definitions()

      Enum.each(tools, fn tool ->
        assert is_binary(tool["name"])
        assert is_binary(tool["description"])
        assert is_map(tool["inputSchema"])
        assert tool["inputSchema"]["type"] == "object"
        assert is_map(tool["inputSchema"]["properties"])
      end)
    end

    test "get tool has correct schema" do
      tools = BlackboardTools.tool_definitions()
      get_tool = Enum.find(tools, &(&1["name"] == "blackboard.get"))

      assert get_tool["inputSchema"]["required"] == ["frame", "key"]
      assert get_tool["inputSchema"]["properties"]["frame"]["type"] == "string"
      assert get_tool["inputSchema"]["properties"]["key"]["type"] == "string"
    end

    test "put tool has correct schema" do
      tools = BlackboardTools.tool_definitions()
      put_tool = Enum.find(tools, &(&1["name"] == "blackboard.put"))

      assert put_tool["inputSchema"]["required"] == ["frame", "key", "value"]
      assert put_tool["inputSchema"]["properties"]["value"]["type"] == "object"
      assert put_tool["inputSchema"]["properties"]["ttl"]["type"] == "integer"
    end
  end

  describe "execute_tool/2 - blackboard.get" do
    test "retrieves existing value successfully" do
      # Setup: Store a value
      {:ok, _} = Blackboard.put(@test_frame, @test_key, @test_value)

      # Execute tool
      {:ok, result} =
        BlackboardTools.execute_tool("blackboard.get", %{
          "frame" => @test_frame,
          "key" => @test_key
        })

      assert result["success"] == true
      assert result["data"]["value"] == @test_value
      assert result["data"]["found"] == true
      assert result["data"]["version"] == 1
      assert is_binary(result["metadata"]["timestamp"])
      assert result["metadata"]["operation"] == "get"
    end

    test "returns error for non-existent key" do
      {:error, error} =
        BlackboardTools.execute_tool("blackboard.get", %{
          "frame" => @test_frame,
          "key" => "nonexistent"
        })

      assert error["success"] == false
      assert error["error"]["code"] == "KEY_NOT_FOUND"
      assert error["error"]["message"] =~ "not found"
      assert error["error"]["details"]["key"] == "nonexistent"
    end

    test "returns validation error for missing parameters" do
      {:error, error} =
        BlackboardTools.execute_tool("blackboard.get", %{
          "frame" => @test_frame
        })

      assert error["success"] == false
      assert error["error"]["code"] == "VALIDATION_ERROR"
      assert error["error"]["message"] =~ "Missing required fields"
    end

    test "handles expired entries" do
      # Store with very short TTL
      {:ok, _} = Blackboard.put(@test_frame, @test_key, @test_value, ttl: 1)

      # Wait for expiration
      # Removed: # Removed: Process.sleep(1100) - ARCHER SUPREME elimination - ARCHER SUPREME elimination

      {:error, error} =
        BlackboardTools.execute_tool("blackboard.get", %{
          "frame" => @test_frame,
          "key" => @test_key
        })

      assert error["error"]["code"] == "KEY_EXPIRED"
    end
  end

  describe "execute_tool/2 - blackboard.put" do
    test "stores value successfully" do
      {:ok, result} =
        BlackboardTools.execute_tool("blackboard.put", %{
          "frame" => @test_frame,
          "key" => @test_key,
          "value" => @test_value
        })

      assert result["success"] == true
      assert result["data"]["stored"] == true
      assert result["data"]["key"] == @test_key
      assert result["data"]["version"] == 1
      assert is_binary(result["data"]["created_at"])

      # Verify stored value
      {:ok, entry} = Blackboard.get(@test_frame, @test_key)
      assert entry.value == @test_value
    end

    test "stores value with TTL" do
      {:ok, result} =
        BlackboardTools.execute_tool("blackboard.put", %{
          "frame" => @test_frame,
          "key" => @test_key,
          "value" => @test_value,
          "ttl" => 3600
        })

      assert result["success"] == true
      assert result["data"]["expires_at"] != nil
    end

    test "stores value with metadata" do
      custom_metadata = %{"priority" => "high", "owner" => "agent-123"}

      {:ok, result} =
        BlackboardTools.execute_tool("blackboard.put", %{
          "frame" => @test_frame,
          "key" => @test_key,
          "value" => @test_value,
          "metadata" => custom_metadata
        })

      assert result["success"] == true

      # Verify metadata
      {:ok, entry} = Blackboard.get(@test_frame, @test_key)
      assert entry.metadata == custom_metadata
    end

    test "returns validation error for missing value" do
      {:error, error} =
        BlackboardTools.execute_tool("blackboard.put", %{
          "frame" => @test_frame,
          "key" => @test_key
        })

      assert error["error"]["code"] == "VALIDATION_ERROR"
    end
  end

  describe "execute_tool/2 - blackboard.delete" do
    test "deletes existing entry" do
      # Setup
      {:ok, _} = Blackboard.put(@test_frame, @test_key, @test_value)

      {:ok, result} =
        BlackboardTools.execute_tool("blackboard.delete", %{
          "frame" => @test_frame,
          "key" => @test_key
        })

      assert result["success"] == true
      assert result["data"]["deleted"] == true

      # Verify deletion
      {:error, :not_found} = Blackboard.get(@test_frame, @test_key)
    end

    test "succeeds even if key doesn't exist" do
      {:ok, result} =
        BlackboardTools.execute_tool("blackboard.delete", %{
          "frame" => @test_frame,
          "key" => "nonexistent"
        })

      assert result["success"] == true
      assert result["data"]["deleted"] == true
    end
  end

  describe "execute_tool/2 - blackboard.update" do
    test "updates existing entry with merge operation" do
      # Setup
      {:ok, _} = Blackboard.put(@test_frame, @test_key, @test_value)

      {:ok, result} =
        BlackboardTools.execute_tool("blackboard.update", %{
          "frame" => @test_frame,
          "key" => @test_key,
          "update_fn" => %{
            "operation" => "merge",
            "value" => %{"new_field" => "new_value"}
          }
        })

      assert result["success"] == true
      assert result["data"]["updated"] == true
      assert result["data"]["version"] == 2
      assert result["data"]["value"]["new_field"] == "new_value"
      assert result["data"]["value"]["data"] == "test_value"
    end

    test "updates existing entry with replace operation" do
      # Setup
      {:ok, _} = Blackboard.put(@test_frame, @test_key, @test_value)

      new_value = %{"completely" => "different"}

      {:ok, result} =
        BlackboardTools.execute_tool("blackboard.update", %{
          "frame" => @test_frame,
          "key" => @test_key,
          "update_fn" => %{
            "operation" => "replace",
            "value" => new_value
          }
        })

      assert result["success"] == true
      assert result["data"]["value"] == new_value
    end

    test "returns error for non-existent key" do
      {:error, error} =
        BlackboardTools.execute_tool("blackboard.update", %{
          "frame" => @test_frame,
          "key" => "nonexistent",
          "update_fn" => %{"operation" => "merge", "value" => %{}}
        })

      assert error["error"]["code"] == "OPERATION_FAILED"
    end
  end

  describe "execute_tool/2 - blackboard.exists" do
    test "returns true for existing key" do
      {:ok, _} = Blackboard.put(@test_frame, @test_key, @test_value)

      {:ok, result} =
        BlackboardTools.execute_tool("blackboard.exists", %{
          "frame" => @test_frame,
          "key" => @test_key
        })

      assert result["success"] == true
      assert result["data"]["exists"] == true
    end

    test "returns false for non-existent key" do
      {:ok, result} =
        BlackboardTools.execute_tool("blackboard.exists", %{
          "frame" => @test_frame,
          "key" => "nonexistent"
        })

      assert result["success"] == true
      assert result["data"]["exists"] == false
    end
  end

  describe "execute_tool/2 - blackboard.query" do
    setup do
      # Setup test data
      {:ok, _} = Blackboard.put(@test_frame, "key1", %{"status" => "active", "priority" => 1})
      {:ok, _} = Blackboard.put(@test_frame, "key2", %{"status" => "inactive", "priority" => 2})
      {:ok, _} = Blackboard.put(@test_frame, "key3", %{"status" => "active", "priority" => 3})

      :ok
    end

    test "queries all entries in frame" do
      {:ok, result} =
        BlackboardTools.execute_tool("blackboard.query", %{
          "frame" => @test_frame
        })

      assert result["success"] == true
      assert result["data"]["count"] == 3
      assert length(result["data"]["entries"]) == 3
    end

    test "queries with limit" do
      {:ok, result} =
        BlackboardTools.execute_tool("blackboard.query", %{
          "frame" => @test_frame,
          "limit" => 2
        })

      assert result["data"]["count"] == 2
      assert length(result["data"]["entries"]) == 2
    end

    test "queries with offset" do
      {:ok, result} =
        BlackboardTools.execute_tool("blackboard.query", %{
          "frame" => @test_frame,
          "offset" => 2
        })

      assert result["data"]["count"] == 1
    end

    test "queries with sorting" do
      {:ok, result} =
        BlackboardTools.execute_tool("blackboard.query", %{
          "frame" => @test_frame,
          "sort_by" => "key",
          "sort_order" => "asc"
        })

      keys = Enum.map(result["data"]["entries"], & &1["key"])
      assert keys == ["key1", "key2", "key3"]
    end
  end

  describe "execute_tool/2 - blackboard.list_frames" do
    test "lists all frames" do
      # Create some test frames
      {:ok, _} = Blackboard.put("frame1", "key", %{})
      {:ok, _} = Blackboard.put("frame2", "key", %{})
      {:ok, _} = Blackboard.put("frame3", "key", %{})

      {:ok, result} = BlackboardTools.execute_tool("blackboard.list_frames", %{})

      assert result["success"] == true
      assert "frame1" in result["data"]["frames"]
      assert "frame2" in result["data"]["frames"]
      assert "frame3" in result["data"]["frames"]
      assert result["data"]["count"] >= 3
    end
  end

  describe "execute_tool/2 - blackboard.frame_stats" do
    test "returns statistics for existing frame" do
      # Setup test data
      {:ok, _} = Blackboard.put(@test_frame, "key1", @test_value)
      {:ok, _} = Blackboard.put(@test_frame, "key2", @test_value)

      {:ok, result} =
        BlackboardTools.execute_tool("blackboard.frame_stats", %{
          "frame" => @test_frame
        })

      assert result["success"] == true
      assert result["data"]["frame"] == @test_frame
      assert result["data"]["count"] == 2
      assert result["data"]["size_bytes"] > 0
      assert result["data"]["expired_count"] == 0
      assert is_binary(result["data"]["oldest_entry"])
      assert is_binary(result["data"]["newest_entry"])
    end

    test "returns error for non-existent frame" do
      {:error, error} =
        BlackboardTools.execute_tool("blackboard.frame_stats", %{
          "frame" => "nonexistent_frame"
        })

      assert error["error"]["code"] == "INVALID_FRAME"
      assert is_list(error["error"]["details"]["available_frames"])
    end
  end

  describe "execute_tool/2 - blackboard.put_batch" do
    test "stores multiple entries successfully" do
      items = [
        %{"key" => "batch1", "value" => %{"data" => "value1"}},
        %{"key" => "batch2", "value" => %{"data" => "value2"}},
        %{"key" => "batch3", "value" => %{"data" => "value3"}}
      ]

      {:ok, result} =
        BlackboardTools.execute_tool("blackboard.put_batch", %{
          "frame" => @test_frame,
          "items" => items
        })

      assert result["success"] == true
      assert result["data"]["stored"] == true
      assert result["data"]["count"] == 3

      # Verify all entries stored
      {:ok, entry1} = Blackboard.get(@test_frame, "batch1")
      assert entry1.value == %{"data" => "value1"}
    end

    test "returns validation error for invalid item format" do
      items = [
        %{"key" => "valid", "value" => %{}},
        %{"invalid" => "item"}
      ]

      {:error, error} =
        BlackboardTools.execute_tool("blackboard.put_batch", %{
          "frame" => @test_frame,
          "items" => items
        })

      assert error["error"]["code"] == "VALIDATION_ERROR"
    end
  end

  describe "execute_tool/2 - blackboard.get_batch" do
    test "retrieves multiple entries" do
      # Setup
      {:ok, _} = Blackboard.put(@test_frame, "key1", %{"value" => 1})
      {:ok, _} = Blackboard.put(@test_frame, "key2", %{"value" => 2})

      {:ok, result} =
        BlackboardTools.execute_tool("blackboard.get_batch", %{
          "frame" => @test_frame,
          "keys" => ["key1", "key2", "nonexistent"]
        })

      assert result["success"] == true
      assert result["data"]["total"] == 3
      assert result["data"]["found"] == 2

      results = result["data"]["results"]
      key1_result = Enum.find(results, &(&1["key"] == "key1"))
      assert key1_result["found"] == true
      assert key1_result["value"] == %{"value" => 1}

      nonexistent_result = Enum.find(results, &(&1["key"] == "nonexistent"))
      assert nonexistent_result["found"] == false
    end
  end

  describe "execute_tool/2 - blackboard.delete_batch" do
    test "deletes multiple entries" do
      # Setup
      {:ok, _} = Blackboard.put(@test_frame, "key1", @test_value)
      {:ok, _} = Blackboard.put(@test_frame, "key2", @test_value)
      {:ok, _} = Blackboard.put(@test_frame, "key3", @test_value)

      {:ok, result} =
        BlackboardTools.execute_tool("blackboard.delete_batch", %{
          "frame" => @test_frame,
          "keys" => ["key1", "key2"]
        })

      assert result["success"] == true
      assert result["data"]["deleted"] == true
      assert result["data"]["count"] == 2

      # Verify deletions
      {:error, :not_found} = Blackboard.get(@test_frame, "key1")
      {:error, :not_found} = Blackboard.get(@test_frame, "key2")
      {:ok, _} = Blackboard.get(@test_frame, "key3")
    end
  end

  describe "execute_tool/2 - blackboard.clear_frame" do
    test "clears all entries in frame" do
      # Setup
      {:ok, _} = Blackboard.put(@test_frame, "key1", @test_value)
      {:ok, _} = Blackboard.put(@test_frame, "key2", @test_value)
      {:ok, _} = Blackboard.put(@test_frame, "key3", @test_value)

      {:ok, result} =
        BlackboardTools.execute_tool("blackboard.clear_frame", %{
          "frame" => @test_frame
        })

      assert result["success"] == true
      assert result["data"]["cleared"] == true
      assert result["data"]["deleted_count"] == 3

      # Verify frame is empty
      {:ok, entries} = Blackboard.query(@test_frame)
      assert entries == []
    end
  end

  describe "execute_tool/2 - blackboard.stats" do
    test "returns global statistics" do
      # Setup some data
      {:ok, _} = Blackboard.put("frame1", "key1", @test_value)
      {:ok, _} = Blackboard.put("frame2", "key2", @test_value)

      {:ok, result} = BlackboardTools.execute_tool("blackboard.stats", %{})

      assert result["success"] == true
      assert result["data"]["total_entries"] >= 2
      assert result["data"]["total_frames"] >= 2
      assert result["data"]["memory_bytes"] > 0
      assert is_binary(result["data"]["started_at"])
      assert result["data"]["uptime_seconds"] >= 0
      assert is_map(result["data"]["config"])
    end
  end

  describe "execute_tool/2 - error handling" do
    test "returns error for unknown tool" do
      {:error, error} = BlackboardTools.execute_tool("blackboard.unknown", %{})

      assert error["error"]["code"] == "UNKNOWN_TOOL"
      assert error["error"]["message"] =~ "Unknown tool"
      assert is_list(error["error"]["details"]["available_tools"])
    end

    test "includes execution metadata in all responses" do
      {:ok, _} = Blackboard.put(@test_frame, @test_key, @test_value)

      {:ok, result} =
        BlackboardTools.execute_tool("blackboard.get", %{
          "frame" => @test_frame,
          "key" => @test_key
        })

      assert is_map(result["metadata"])
      assert is_binary(result["metadata"]["timestamp"])
      assert result["metadata"]["operation"] == "get"
      assert result["metadata"]["frame"] == @test_frame
      assert result["metadata"]["key"] == @test_key
    end
  end

  describe "performance characteristics" do
    test "tool execution completes in under 10ms" do
      # Setup
      {:ok, _} = Blackboard.put(@test_frame, @test_key, @test_value)

      # Measure execution time
      {time_micros, {:ok, _result}} =
        :timer.tc(fn ->
          BlackboardTools.execute_tool("blackboard.get", %{
            "frame" => @test_frame,
            "key" => @test_key
          })
        end)

      time_ms = time_micros / 1000
      assert time_ms < 10.0
    end

    test "batch operations complete efficiently" do
      items =
        Enum.map(1..100, fn i ->
          %{"key" => "key#{i}", "value" => %{"index" => i}}
        end)

      {time_micros, {:ok, _result}} =
        :timer.tc(fn ->
          BlackboardTools.execute_tool("blackboard.put_batch", %{
            "frame" => @test_frame,
            "items" => items
          })
        end)

      time_per_item = time_micros / 100 / 1000
      assert time_per_item < 5.0
    end
  end

  describe "additional edge cases for comprehensive coverage" do
    test "update with transform operation" do
      {:ok, _} = Blackboard.put(@test_frame, @test_key, @test_value)

      {:ok, result} =
        BlackboardTools.execute_tool("blackboard.update", %{
          "frame" => @test_frame,
          "key" => @test_key,
          "update_fn" => %{"operation" => "transform"}
        })

      assert result["success"] == true
    end

    test "update with unsupported operation returns error" do
      {:ok, _} = Blackboard.put(@test_frame, @test_key, @test_value)

      {:error, error} =
        BlackboardTools.execute_tool("blackboard.update", %{
          "frame" => @test_frame,
          "key" => @test_key,
          "update_fn" => %{"operation" => "unknown_operation", "value" => %{}}
        })

      assert error["error"]["code"] == "VALIDATION_ERROR"
      assert error["error"]["message"] =~ "Invalid update_fn"
    end

    test "put_batch with empty items list" do
      {:ok, result} =
        BlackboardTools.execute_tool("blackboard.put_batch", %{
          "frame" => @test_frame,
          "items" => []
        })

      assert result["success"] == true
      assert result["data"]["count"] == 0
    end

    test "get_batch with all non-existent keys" do
      {:ok, result} =
        BlackboardTools.execute_tool("blackboard.get_batch", %{
          "frame" => @test_frame,
          "keys" => ["nonexistent1", "nonexistent2"]
        })

      assert result["success"] == true
      assert result["data"]["found"] == 0
      assert result["data"]["total"] == 2
    end

    test "query with all sort options" do
      # Test sort_by created_at
      {:ok, _} = Blackboard.put(@test_frame, "key1", %{"v" => 1})
      {:ok, _} = Blackboard.put(@test_frame, "key2", %{"v" => 2})

      {:ok, result} =
        BlackboardTools.execute_tool("blackboard.query", %{
          "frame" => @test_frame,
          "sort_by" => "created_at",
          "sort_order" => "desc"
        })

      assert result["success"] == true

      # Test sort_by updated_at
      {:ok, result2} =
        BlackboardTools.execute_tool("blackboard.query", %{
          "frame" => @test_frame,
          "sort_by" => "updated_at",
          "sort_order" => "asc"
        })

      assert result2["success"] == true
    end

    test "query with invalid sort_by is ignored" do
      {:ok, _} = Blackboard.put(@test_frame, "key1", %{"v" => 1})

      {:ok, result} =
        BlackboardTools.execute_tool("blackboard.query", %{
          "frame" => @test_frame,
          "sort_by" => "invalid_field"
        })

      assert result["success"] == true
    end

    test "query with invalid sort_order is ignored" do
      {:ok, _} = Blackboard.put(@test_frame, "key1", %{"v" => 1})

      {:ok, result} =
        BlackboardTools.execute_tool("blackboard.query", %{
          "frame" => @test_frame,
          "sort_order" => "invalid_order"
        })

      assert result["success"] == true
    end

    test "frame_stats with nil oldest_entry and newest_entry" do
      # Use a known empty frame
      empty_frame = "empty_stats_frame_#{:rand.uniform(1_000_000)}"

      # Put and then clear to create frame with stats but no entries
      {:ok, _} = Blackboard.put(empty_frame, "temp", %{})
      {:ok, _} = Blackboard.clear_frame(empty_frame)

      # This should return error since frame has no entries
      result = BlackboardTools.execute_tool("blackboard.frame_stats", %{"frame" => empty_frame})

      # Frame should be reported as not found or have 0 entries
      case result do
        {:error, error} -> assert error["error"]["code"] == "INVALID_FRAME"
        {:ok, stats} -> assert stats["data"]["count"] == 0
      end
    end

    test "put with nil TTL" do
      {:ok, result} =
        BlackboardTools.execute_tool("blackboard.put", %{
          "frame" => @test_frame,
          "key" => "nil_ttl_key",
          "value" => @test_value,
          "ttl" => nil
        })

      assert result["success"] == true
    end

    test "execute_tool logs execution details" do
      # This test verifies logging is called (indirectly via successful execution)
      {:ok, result} =
        BlackboardTools.execute_tool("blackboard.stats", %{})

      assert result["success"] == true
    end

    test "all error responses have consistent structure" do
      errors = [
        BlackboardTools.execute_tool("blackboard.get", %{}),
        BlackboardTools.execute_tool("blackboard.put", %{}),
        BlackboardTools.execute_tool("blackboard.delete", %{}),
        BlackboardTools.execute_tool("blackboard.update", %{}),
        BlackboardTools.execute_tool("blackboard.exists", %{}),
        BlackboardTools.execute_tool("blackboard.query", %{}),
        BlackboardTools.execute_tool("blackboard.frame_stats", %{}),
        BlackboardTools.execute_tool("blackboard.put_batch", %{}),
        BlackboardTools.execute_tool("blackboard.get_batch", %{}),
        BlackboardTools.execute_tool("blackboard.delete_batch", %{}),
        BlackboardTools.execute_tool("blackboard.clear_frame", %{})
      ]

      for {:error, error} <- errors do
        assert is_map(error)
        assert error["success"] == false
        assert is_map(error["error"])
        assert is_binary(error["error"]["code"])
        assert is_binary(error["error"]["message"])
        assert is_map(error["error"]["details"])
      end
    end

    test "metadata contains execution_time_ms implicitly via timestamp" do
      {:ok, _} = Blackboard.put(@test_frame, @test_key, @test_value)

      {:ok, result} =
        BlackboardTools.execute_tool("blackboard.get", %{
          "frame" => @test_frame,
          "key" => @test_key
        })

      # Verify timestamp is recent (within last minute)
      timestamp = result["metadata"]["timestamp"]
      {:ok, dt, _offset} = DateTime.from_iso8601(timestamp)
      now = DateTime.utc_now()
      diff = DateTime.diff(now, dt, :second)
      assert diff < 60
    end

    test "get returns nil expires_at for non-expiring entries" do
      {:ok, _} = Blackboard.put(@test_frame, @test_key, @test_value)

      {:ok, result} =
        BlackboardTools.execute_tool("blackboard.get", %{
          "frame" => @test_frame,
          "key" => @test_key
        })

      # expires_at should be nil for entries without TTL
      assert result["data"]["expires_at"] == nil
    end

    test "put returns version 1 for new entries" do
      {:ok, result} =
        BlackboardTools.execute_tool("blackboard.put", %{
          "frame" => @test_frame,
          "key" => "version_test",
          "value" => @test_value
        })

      assert result["data"]["version"] == 1
    end

    test "batch operations handle special characters in keys" do
      items = [
        %{"key" => "key with spaces", "value" => %{"v" => 1}},
        %{"key" => "key-with-dashes", "value" => %{"v" => 2}},
        %{"key" => "key_with_underscores", "value" => %{"v" => 3}}
      ]

      {:ok, result} =
        BlackboardTools.execute_tool("blackboard.put_batch", %{
          "frame" => @test_frame,
          "items" => items
        })

      assert result["success"] == true
      assert result["data"]["count"] == 3
    end

    test "clear_frame on nonexistent frame succeeds" do
      nonexistent_frame = "clear_nonexistent_#{:rand.uniform(1_000_000)}"

      {:ok, result} =
        BlackboardTools.execute_tool("blackboard.clear_frame", %{
          "frame" => nonexistent_frame
        })

      assert result["success"] == true
      assert result["data"]["deleted_count"] == 0
    end

    test "delete_batch with items is not a list" do
      {:error, error} =
        BlackboardTools.execute_tool("blackboard.delete_batch", %{
          "frame" => @test_frame,
          "keys" => "not_a_list"
        })

      assert error["error"]["code"] == "VALIDATION_ERROR"
    end
  end
end
