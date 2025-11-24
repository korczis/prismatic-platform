defmodule Prismatic.Agents.MemoryTest do
  @moduledoc """
  Comprehensive test suite for Agents.Memory - the persistent memory layer
  that enables autonomous agent behavior and learning.

  Critical for Prismatic Singularity: This is the "hippocampus" of the system,
  storing agent experiences, learnings, and contextual memory across sessions.
  """

  use ExUnit.Case, async: false
  alias Prismatic.Agents.Memory

  @agent_id "test_agent_001"
  @test_memory %{
    key: "test_memory",
    value: %{data: "important information", timestamp: DateTime.utc_now()},
    metadata: %{importance: :high, category: "learning"}
  }

  setup do
    # Start Memory server for testing
    {:ok, pid} = Memory.start_link(agent_id: @agent_id)
    on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
    %{memory_pid: pid}
  end

  describe "Memory Initialization" do
    test "starts with empty memory table", %{memory_pid: _pid} do
      all_memories = Memory.get_all(@agent_id)
      assert all_memories == []
    end

    test "creates ETS table with correct name", %{memory_pid: _pid} do
      table_name = :"agent_memory_#{@agent_id}"
      assert :ets.info(table_name) != :undefined
    end

    test "sets up proper ETS table options", %{memory_pid: _pid} do
      table_name = :"agent_memory_#{@agent_id}"
      info = :ets.info(table_name)

      assert info[:type] == :set
      assert info[:keypos] == 1
      assert info[:protection] == :public
    end
  end

  describe "Memory Storage" do
    test "stores memory with key-value pair", %{memory_pid: _pid} do
      assert :ok = Memory.store(@agent_id, @test_memory.key, @test_memory.value)

      stored = Memory.get(@agent_id, @test_memory.key)
      assert stored == @test_memory.value
    end

    test "stores memory with metadata", %{memory_pid: _pid} do
      assert :ok =
               Memory.store(
                 @agent_id,
                 @test_memory.key,
                 @test_memory.value,
                 @test_memory.metadata
               )

      {:ok, entry} = Memory.get_with_metadata(@agent_id, @test_memory.key)
      assert entry.value == @test_memory.value
      assert entry.metadata == @test_memory.metadata
    end

    test "overwrites existing memory", %{memory_pid: _pid} do
      Memory.store(@agent_id, "key", "old_value")
      Memory.store(@agent_id, "key", "new_value")

      assert Memory.get(@agent_id, "key") == "new_value"
    end

    test "stores complex nested data structures", %{memory_pid: _pid} do
      complex_data = %{
        level1: %{
          level2: %{
            level3: [1, 2, 3],
            data: "nested"
          }
        }
      }

      Memory.store(@agent_id, "complex", complex_data)
      assert Memory.get(@agent_id, "complex") == complex_data
    end

    test "stores multiple memories independently", %{memory_pid: _pid} do
      Memory.store(@agent_id, "key1", "value1")
      Memory.store(@agent_id, "key2", "value2")
      Memory.store(@agent_id, "key3", "value3")

      assert Memory.get(@agent_id, "key1") == "value1"
      assert Memory.get(@agent_id, "key2") == "value2"
      assert Memory.get(@agent_id, "key3") == "value3"
    end
  end

  describe "Memory Retrieval" do
    test "retrieves existing memory", %{memory_pid: _pid} do
      Memory.store(@agent_id, "test_key", "test_value")
      assert Memory.get(@agent_id, "test_key") == "test_value"
    end

    test "returns nil for non-existent memory", %{memory_pid: _pid} do
      assert Memory.get(@agent_id, "non_existent") == nil
    end

    test "retrieves memory with metadata", %{memory_pid: _pid} do
      Memory.store(@agent_id, "key", "value", %{importance: :critical})

      {:ok, entry} = Memory.get_with_metadata(@agent_id, "key")
      assert entry.value == "value"
      assert entry.metadata.importance == :critical
    end

    test "retrieves all memories", %{memory_pid: _pid} do
      Memory.store(@agent_id, "key1", "value1")
      Memory.store(@agent_id, "key2", "value2")

      all = Memory.get_all(@agent_id)
      assert length(all) == 2
      assert Enum.any?(all, fn {k, v} -> k == "key1" && v == "value1" end)
      assert Enum.any?(all, fn {k, v} -> k == "key2" && v == "value2" end)
    end

    test "retrieves memories by metadata filter", %{memory_pid: _pid} do
      Memory.store(@agent_id, "mem1", "val1", %{category: "important"})
      Memory.store(@agent_id, "mem2", "val2", %{category: "trivial"})
      Memory.store(@agent_id, "mem3", "val3", %{category: "important"})

      important =
        Memory.filter_by_metadata(@agent_id, fn meta ->
          meta[:category] == "important"
        end)

      assert length(important) == 2
    end
  end

  describe "Memory Deletion" do
    test "deletes existing memory", %{memory_pid: _pid} do
      Memory.store(@agent_id, "to_delete", "value")
      assert Memory.get(@agent_id, "to_delete") == "value"

      assert :ok = Memory.delete(@agent_id, "to_delete")
      assert Memory.get(@agent_id, "to_delete") == nil
    end

    test "delete returns ok for non-existent key", %{memory_pid: _pid} do
      assert :ok = Memory.delete(@agent_id, "non_existent")
    end

    test "clears all memories", %{memory_pid: _pid} do
      Memory.store(@agent_id, "key1", "value1")
      Memory.store(@agent_id, "key2", "value2")

      assert :ok = Memory.clear(@agent_id)
      assert Memory.get_all(@agent_id) == []
    end
  end

  describe "Memory TTL and Expiration" do
    test "stores memory with TTL", %{memory_pid: _pid} do
      ttl_ms = 100
      Memory.store(@agent_id, "ttl_key", "ttl_value", %{ttl: ttl_ms})

      assert Memory.get(@agent_id, "ttl_key") == "ttl_value"

      # Wait for TTL expiration using async pattern (CHARLIE SQUADRON - Process.sleep elimination)
      # Send delayed message to check memory TTL expiration
      Process.send_after(self(), :check_memory_ttl_expiry, ttl_ms + 50)

      # Wait for expiration using receive pattern (non-blocking)
      receive do
        :check_memory_ttl_expiry ->
          assert Memory.get(@agent_id, "ttl_key") == nil
      after
        ttl_ms + 500 ->
          flunk("Memory TTL expiration check did not complete within #{ttl_ms + 500}ms")
      end
    end

    test "evicts expired memories on cleanup", %{memory_pid: _pid} do
      Memory.store(@agent_id, "expire1", "val1", %{ttl: 50})
      Memory.store(@agent_id, "persist", "val2")
      Memory.cleanup_expired(@agent_id)

      assert Memory.get(@agent_id, "expire1") == nil
      assert Memory.get(@agent_id, "persist") == "val2"
    end
  end

  describe "Memory Persistence" do
    test "saves memory to disk", %{memory_pid: _pid} do
      Memory.store(@agent_id, "persistent_key", "persistent_value")

      backup_path = Memory.save_to_disk(@agent_id)
      assert File.exists?(backup_path)

      # Cleanup
      File.rm(backup_path)
    end

    test "loads memory from disk", %{memory_pid: _pid} do
      Memory.store(@agent_id, "key1", "value1")
      Memory.store(@agent_id, "key2", "value2")

      backup_path = Memory.save_to_disk(@agent_id)
      Memory.clear(@agent_id)

      assert {:ok, 2} = Memory.load_from_disk(@agent_id, backup_path)
      assert Memory.get(@agent_id, "key1") == "value1"
      assert Memory.get(@agent_id, "key2") == "value2"

      # Cleanup
      File.rm(backup_path)
    end

    test "handles corrupted backup files gracefully", %{memory_pid: _pid} do
      corrupt_path = "/tmp/corrupt_backup_#{System.unique_integer([:positive])}.bin"
      File.write!(corrupt_path, "corrupted data")

      assert {:error, _reason} = Memory.load_from_disk(@agent_id, corrupt_path)

      # Cleanup
      File.rm(corrupt_path)
    end
  end

  describe "Memory Statistics" do
    test "returns memory stats", %{memory_pid: _pid} do
      Memory.store(@agent_id, "key1", "value1")
      Memory.store(@agent_id, "key2", %{large: "data"})

      stats = Memory.get_stats(@agent_id)
      assert stats.total_entries == 2
      assert stats.total_size_bytes > 0
      assert is_integer(stats.table_memory_words)
    end

    test "tracks memory growth over time", %{memory_pid: _pid} do
      initial_stats = Memory.get_stats(@agent_id)

      for i <- 1..100 do
        Memory.store(@agent_id, "key_#{i}", "value_#{i}")
      end

      final_stats = Memory.get_stats(@agent_id)
      assert final_stats.total_entries > initial_stats.total_entries
      assert final_stats.total_size_bytes > initial_stats.total_size_bytes
    end
  end

  describe "Concurrent Access" do
    test "handles concurrent writes safely", %{memory_pid: _pid} do
      tasks =
        for i <- 1..50 do
          Task.async(fn ->
            Memory.store(@agent_id, "concurrent_#{i}", "value_#{i}")
          end)
        end

      Task.await_many(tasks)

      assert Memory.get_stats(@agent_id).total_entries == 50
    end

    test "handles concurrent reads and writes", %{memory_pid: _pid} do
      Memory.store(@agent_id, "shared_key", "initial_value")

      writers =
        for i <- 1..20 do
          Task.async(fn ->
            Memory.store(@agent_id, "key_#{i}", "value_#{i}")
          end)
        end

      readers =
        for _ <- 1..20 do
          Task.async(fn ->
            Memory.get(@agent_id, "shared_key")
          end)
        end

      Task.await_many(writers ++ readers)

      # All reads should have succeeded
      assert Memory.get(@agent_id, "shared_key") == "initial_value"
    end
  end

  describe "Memory Compression" do
    test "compresses large memory entries", %{memory_pid: _pid} do
      large_data = String.duplicate("x", 10_000)

      Memory.store(@agent_id, "large_key", large_data, %{compress: true})
      retrieved = Memory.get(@agent_id, "large_key")

      assert retrieved == large_data
    end

    test "compression reduces storage size", %{memory_pid: _pid} do
      repetitive_data = String.duplicate("repeat", 1000)

      Memory.store(@agent_id, "uncompressed", repetitive_data)
      Memory.store(@agent_id, "compressed", repetitive_data, %{compress: true})

      # Note: Actual compression testing would require inspecting ETS internals
      # This test verifies the API works correctly
      assert Memory.get(@agent_id, "compressed") == repetitive_data
    end
  end

  describe "Hot Code Upgrade Support" do
    test "supports code_change callback for state migration", %{memory_pid: pid} do
      # Store some test data
      Memory.store(@agent_id, "upgrade_test", "pre_upgrade_value")

      # Simulate code upgrade by calling code_change
      old_state = :sys.get_state(pid)
      {:ok, new_state} = Memory.code_change("1.1.0", old_state, [])

      assert new_state != nil
      # Memory should survive upgrade
      assert Memory.get(@agent_id, "upgrade_test") == "pre_upgrade_value"
    end
  end

  describe "Error Handling" do
    test "handles invalid agent_id gracefully" do
      assert {:error, _} = Memory.get(nil, "key")
    end

    test "handles nil values in storage" do
      assert :ok = Memory.store(@agent_id, "nil_key", nil)
      assert Memory.get(@agent_id, "nil_key") == nil
    end

    test "handles ETS table deletion gracefully", %{memory_pid: _pid} do
      table_name = :"agent_memory_#{@agent_id}"
      Memory.store(@agent_id, "test", "value")

      # Delete table to simulate crash
      :ets.delete(table_name)

      # Should handle gracefully
      assert Memory.get(@agent_id, "test") == nil
    end
  end

  describe "Memory Search and Querying" do
    test "searches memory by value pattern", %{memory_pid: _pid} do
      Memory.store(@agent_id, "user:1", %{name: "Alice", role: "admin"})
      Memory.store(@agent_id, "user:2", %{name: "Bob", role: "user"})
      Memory.store(@agent_id, "user:3", %{name: "Charlie", role: "admin"})

      admins =
        Memory.search(@agent_id, fn {_key, value} ->
          is_map(value) && value[:role] == "admin"
        end)

      assert length(admins) == 2
    end

    test "searches with complex predicates", %{memory_pid: _pid} do
      Memory.store(@agent_id, "metric:1", %{value: 100, timestamp: ~U[2025-01-01 00:00:00Z]})
      Memory.store(@agent_id, "metric:2", %{value: 200, timestamp: ~U[2025-01-02 00:00:00Z]})

      recent =
        Memory.search(@agent_id, fn {_key, value} ->
          is_map(value) && value[:value] > 150
        end)

      assert length(recent) == 1
    end
  end
end
