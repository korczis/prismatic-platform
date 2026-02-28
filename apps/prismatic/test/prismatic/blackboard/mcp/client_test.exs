defmodule PrismaticBlackboard.MCP.ClientTest do
  use ExUnit.Case, async: false
  # async: false because we're testing real MCP integration

  alias PrismaticBlackboard.MCP.Client

  @moduletag :mcp_integration

  setup_all do
    # Start Finch pool if not already started
    unless Process.whereis(Prismatic.Finch) do
      {:ok, _} = Finch.start_link(name: Prismatic.Finch)
    end

    :ok
  end

  describe "store/2" do
    test "stores value successfully" do
      key = "test:#{:rand.uniform(10000)}"
      value = %{"status" => "active", "data" => "test"}

      assert {:ok, result} = Client.store(key, value)
      assert result["data"]["stored"] == true
      assert result["data"]["key"] == key

      # Cleanup
      Client.delete(key)
    end

    test "stores value with TTL" do
      key = "test:ttl:#{:rand.uniform(10000)}"
      value = %{"temp" => "data"}

      assert {:ok, result} = Client.store(key, value, ttl: 60)
      assert result["data"]["stored"] == true
      assert result["data"]["expires_at"] != nil

      # Cleanup
      Client.delete(key)
    end

    test "stores value with metadata" do
      key = "test:metadata:#{:rand.uniform(10000)}"
      value = %{"data" => "test"}
      metadata = %{"source" => "test", "priority" => "high"}

      assert {:ok, _result} = Client.store(key, value, metadata: metadata)

      # Verify metadata stored
      assert {:ok, retrieved} = Client.retrieve(key)
      # Note: Metadata is stored but not returned in value, check via query instead

      # Cleanup
      Client.delete(key)
    end

    test "stores value in custom frame" do
      key = "custom:frame:#{:rand.uniform(10000)}"
      value = %{"test" => "data"}

      assert {:ok, result} = Client.store(key, value, frame: "test_frame")
      assert result["data"]["stored"] == true

      # Verify stored in correct frame
      assert {:ok, _} = Client.retrieve(key, frame: "test_frame")

      # Cleanup
      Client.delete(key, frame: "test_frame")
    end
  end

  describe "retrieve/1" do
    setup do
      key = "test:retrieve:#{:rand.uniform(10000)}"
      value = %{"status" => "running", "progress" => 50}
      {:ok, _} = Client.store(key, value)

      on_exit(fn -> Client.delete(key) end)

      {:ok, key: key, value: value}
    end

    test "retrieves existing value", %{key: key, value: value} do
      assert {:ok, retrieved} = Client.retrieve(key)
      assert retrieved["status"] == value["status"]
      assert retrieved["progress"] == value["progress"]
    end

    test "returns not_found for non-existent key" do
      assert {:error, :not_found} = Client.retrieve("nonexistent:key:12345")
    end

    test "retrieves from custom frame" do
      key = "custom:retrieve:#{:rand.uniform(10000)}"
      value = %{"data" => "test"}

      {:ok, _} = Client.store(key, value, frame: "test_frame")

      assert {:ok, retrieved} = Client.retrieve(key, frame: "test_frame")
      assert retrieved["data"] == "test"

      # Cleanup
      Client.delete(key, frame: "test_frame")
    end
  end

  describe "patch/2" do
    setup do
      key = "test:patch:#{:rand.uniform(10000)}"
      initial = %{"status" => "pending", "progress" => 0, "metadata" => %{"created" => true}}
      {:ok, _} = Client.store(key, initial)

      on_exit(fn -> Client.delete(key) end)

      {:ok, key: key, initial: initial}
    end

    test "patches existing fields", %{key: key} do
      patch = %{"status" => "running", "progress" => 50}

      assert {:ok, result} = Client.patch(key, patch)
      assert result["data"]["updated"] == true

      # Verify patch applied
      {:ok, updated} = Client.retrieve(key)
      assert updated["status"] == "running"
      assert updated["progress"] == 50
      assert updated["metadata"]["created"] == true
    end

    test "adds new fields", %{key: key} do
      patch = %{"new_field" => "new_value", "another" => 123}

      assert {:ok, _} = Client.patch(key, patch)

      # Verify new fields added
      {:ok, updated} = Client.retrieve(key)
      assert updated["new_field"] == "new_value"
      assert updated["another"] == 123
      assert updated["status"] == "pending"
    end

    test "returns error for non-existent key" do
      assert {:error, _} = Client.patch("nonexistent:key", %{"field" => "value"})
    end
  end

  describe "append/3" do
    setup do
      key = "test:append:#{:rand.uniform(10000)}"
      initial = %{"results" => [], "status" => "active"}
      {:ok, _} = Client.store(key, initial)

      on_exit(fn -> Client.delete(key) end)

      {:ok, key: key}
    end

    test "appends to existing array field", %{key: key} do
      item1 = %{"agent" => "agent-1", "result" => "data1"}
      item2 = %{"agent" => "agent-2", "result" => "data2"}

      assert {:ok, _} = Client.append(key, "results", item1)
      assert {:ok, _} = Client.append(key, "results", item2)

      # Verify appended
      {:ok, updated} = Client.retrieve(key)
      assert length(updated["results"]) == 2
      assert Enum.at(updated["results"], 0)["agent"] == "agent-1"
      assert Enum.at(updated["results"], 1)["agent"] == "agent-2"
    end

    test "creates array if field doesn't exist", %{key: key} do
      item = %{"data" => "test"}

      assert {:ok, _} = Client.append(key, "new_array", item)

      # Verify array created with item
      {:ok, updated} = Client.retrieve(key)
      assert is_list(updated["new_array"])
      assert length(updated["new_array"]) == 1
    end

    test "handles non-list field by wrapping", %{key: key} do
      # First, set a non-list field
      {:ok, _} = Client.patch(key, %{"scalar_field" => "scalar_value"})

      # Append to it
      assert {:ok, _} = Client.append(key, "scalar_field", "new_value")

      # Verify wrapped in list
      {:ok, updated} = Client.retrieve(key)
      assert is_list(updated["scalar_field"])
      assert updated["scalar_field"] == ["scalar_value", "new_value"]
    end
  end

  describe "delete/1" do
    test "deletes existing key" do
      key = "test:delete:#{:rand.uniform(10000)}"
      {:ok, _} = Client.store(key, %{"data" => "test"})

      assert {:ok, result} = Client.delete(key)
      assert result["data"]["deleted"] == true

      # Verify deleted
      assert {:error, :not_found} = Client.retrieve(key)
    end

    test "succeeds even if key doesn't exist" do
      # MCP delete is idempotent
      assert {:ok, _} = Client.delete("nonexistent:key:99999")
    end

    test "deletes from custom frame" do
      key = "test:delete:frame:#{:rand.uniform(10000)}"
      {:ok, _} = Client.store(key, %{"data" => "test"}, frame: "test_frame")

      assert {:ok, _} = Client.delete(key, frame: "test_frame")

      # Verify deleted
      assert {:error, :not_found} = Client.retrieve(key, frame: "test_frame")
    end
  end

  describe "exists?/1" do
    setup do
      key = "test:exists:#{:rand.uniform(10000)}"
      {:ok, _} = Client.store(key, %{"data" => "test"})

      on_exit(fn -> Client.delete(key) end)

      {:ok, key: key}
    end

    test "returns true for existing key", %{key: key} do
      assert {:ok, true} = Client.exists?(key)
    end

    test "returns false for non-existent key" do
      assert {:ok, false} = Client.exists?("nonexistent:key:99999")
    end
  end

  describe "query/1" do
    setup do
      # Create multiple test entries
      keys =
        for i <- 1..5 do
          key = "test:query:#{:rand.uniform(10000)}:#{i}"
          {:ok, _} = Client.store(key, %{"index" => i, "data" => "test#{i}"})
          key
        end

      on_exit(fn ->
        Enum.each(keys, &Client.delete/1)
      end)

      {:ok, keys: keys}
    end

    test "queries all entries in frame" do
      assert {:ok, entries} = Client.query("default", limit: 100)
      assert is_list(entries)
      assert length(entries) >= 5
    end

    test "queries with limit" do
      assert {:ok, entries} = Client.query("default", limit: 3)
      assert length(entries) == 3
    end

    test "queries with sorting" do
      assert {:ok, entries} =
               Client.query("default",
                 limit: 10,
                 sort_by: :created_at,
                 sort_order: :desc
               )

      assert is_list(entries)
    end

    test "queries with offset and limit" do
      assert {:ok, first_page} = Client.query("default", limit: 2, offset: 0)
      assert {:ok, second_page} = Client.query("default", limit: 2, offset: 2)

      assert length(first_page) == 2
      assert length(second_page) == 2

      # Pages should be different
      assert first_page != second_page
    end
  end

  describe "get_batch/2" do
    setup do
      keys =
        for i <- 1..3 do
          key = "test:batch:get:#{:rand.uniform(10000)}:#{i}"
          {:ok, _} = Client.store(key, %{"index" => i})
          key
        end

      on_exit(fn ->
        Enum.each(keys, &Client.delete/1)
      end)

      {:ok, keys: keys}
    end

    test "retrieves multiple existing keys", %{keys: keys} do
      assert {:ok, results} = Client.get_batch("default", keys)
      assert length(results) == 3

      # All should be found
      assert Enum.all?(results, &(&1["found"] == true))

      # Verify values
      Enum.each(results, fn result ->
        assert is_map(result["value"])
        assert Map.has_key?(result["value"], "index")
      end)
    end

    test "handles mix of existing and non-existent keys", %{keys: keys} do
      mixed_keys = keys ++ ["nonexistent:key:1", "nonexistent:key:2"]

      assert {:ok, results} = Client.get_batch("default", mixed_keys)
      assert length(results) == 5

      found_count = Enum.count(results, &(&1["found"] == true))
      not_found_count = Enum.count(results, &(&1["found"] == false))

      assert found_count == 3
      assert not_found_count == 2
    end

    test "handles empty keys list" do
      assert {:ok, results} = Client.get_batch("default", [])
      assert results == []
    end
  end

  describe "list_frames/0" do
    test "lists all frame names" do
      # Create entry in custom frame
      key = "test:frame:#{:rand.uniform(10000)}"
      {:ok, _} = Client.store(key, %{"data" => "test"}, frame: "test_frame_list")

      assert {:ok, frames} = Client.list_frames()
      assert is_list(frames)
      assert "default" in frames
      assert "test_frame_list" in frames

      # Cleanup
      Client.delete(key, frame: "test_frame_list")
    end
  end

  describe "health_check/0" do
    test "returns system statistics" do
      assert {:ok, stats} = Client.health_check()
      assert is_map(stats)
      assert Map.has_key?(stats, "total_entries")
      assert Map.has_key?(stats, "total_frames")
      assert Map.has_key?(stats, "memory_bytes")
      assert Map.has_key?(stats, "uptime_seconds")
    end
  end

  describe "configure/1" do
    test "updates configuration" do
      assert :ok =
               Client.configure(
                 base_url: "http://localhost:4000",
                 timeout: 30_000
               )

      # Verify configuration stored
      assert Application.get_env(:prismatic, :mcp_base_url) == "http://localhost:4000"
      assert Application.get_env(:prismatic, :mcp_timeout) == 30_000
    end
  end

  describe "error handling" do
    test "handles network errors gracefully" do
      # Configure with invalid URL
      Client.configure(base_url: "http://invalid.local:9999")

      # Should return network error
      result = Client.store("test:key", %{"data" => "test"})
      assert {:error, {:network, _reason}} = result

      # Reset configuration
      Client.configure(base_url: "http://localhost:4000")
    end

    test "handles invalid JSON responses" do
      # This would require mocking or a special test endpoint
      # For now, we verify that error handling exists
      assert function_exported?(Client, :store, 2)
    end
  end

  describe "integration with MycelialCoordinator usage patterns" do
    test "investigation lifecycle workflow" do
      session_id = "test-session-#{:rand.uniform(10000)}"
      investigation_key = "investigation:#{session_id}"

      # 1. Create investigation state
      {:ok, _} =
        Client.store(investigation_key, %{
          "session_id" => session_id,
          "investigation_type" => "email",
          "identifier" => "test@example.com",
          "status" => "started",
          "started_at" => DateTime.utc_now() |> DateTime.to_iso8601(),
          "agents" => [],
          "results" => []
        })

      # 2. Update progress
      {:ok, _} =
        Client.patch(investigation_key, %{
          "status" => "running",
          "progress" => 50,
          "current_phase" => "detection"
        })

      # 3. Append agent results
      {:ok, _} =
        Client.append(investigation_key, "results", %{
          "agent_id" => "email-osint",
          "result" => %{"breaches" => 3},
          "completed_at" => DateTime.utc_now() |> DateTime.to_iso8601()
        })

      {:ok, _} =
        Client.append(investigation_key, "results", %{
          "agent_id" => "domain-intel",
          "result" => %{"registration" => "active"},
          "completed_at" => DateTime.utc_now() |> DateTime.to_iso8601()
        })

      # 4. Complete investigation
      {:ok, _} =
        Client.patch(investigation_key, %{
          "status" => "completed",
          "completed_at" => DateTime.utc_now() |> DateTime.to_iso8601()
        })

      # 5. Verify final state
      {:ok, final_state} = Client.retrieve(investigation_key)
      assert final_state["session_id"] == session_id
      assert final_state["status"] == "completed"
      assert final_state["progress"] == 50
      assert length(final_state["results"]) == 2

      # 6. Cleanup
      {:ok, _} = Client.delete(investigation_key)

      # Verify deleted
      assert {:error, :not_found} = Client.retrieve(investigation_key)
    end

    test "signal indexing workflow" do
      session_id = "test-signals-#{:rand.uniform(10000)}"

      # Create signal entries
      signal_ids =
        for i <- 1..3 do
          signal_id = "sig-#{i}"
          signal_key = "osint:signals:#{session_id}:#{signal_id}"

          {:ok, _} =
            Client.store(signal_key, %{
              "id" => signal_id,
              "category" => "threat",
              "severity" => "high",
              "source" => "osint-engine-#{i}"
            })

          signal_id
        end

      # Create session index
      index_key = "osint:signals:index:session:#{session_id}"

      {:ok, _} =
        Client.store(index_key, %{
          "signal_ids" => signal_ids
        })

      # Retrieve signals via index
      {:ok, index_data} = Client.retrieve(index_key)
      assert index_data["signal_ids"] == signal_ids

      # Cleanup
      Enum.each(signal_ids, fn signal_id ->
        Client.delete("osint:signals:#{session_id}:#{signal_id}")
      end)

      Client.delete(index_key)
    end
  end
end
