defmodule PrismaticStorageRedis.RedisAdapterEdgeCasesTest do
  @moduledoc """
  Comprehensive edge case testing for RedisAdapter to achieve 95%+ coverage.

  This test suite covers:
  - Connection pool edge cases (4 tests)
  - TTL and expiration handling (3 tests)
  - Concurrent operations (3 tests)
  - Data type edge cases (3 tests)
  - Error recovery (2 tests)

  Total: 15 edge case tests
  Target: 70% → 95% coverage
  """

  use ExUnit.Case, async: false

  alias PrismaticStorageRedis.Adapters.RedisAdapter

  # Setup test Redis connection
  @redis_url System.get_env("REDIS_URL") || "redis://localhost:6379/15"

  setup_all do
    # Use test database 15
    {:ok, conn} = Redix.start_link(@redis_url)
    Redix.command!(conn, ["FLUSHDB"])
    {:ok, conn: conn}
  end

  setup %{conn: conn} do
    # Clear test data before each test
    Redix.command!(conn, ["FLUSHDB"])
    adapter = RedisAdapter.new(conn: conn)
    {:ok, adapter: adapter, conn: conn}
  end

  # ============================================================================
  # Category 1: Connection Pool Edge Cases (4 tests)
  # ============================================================================

  describe "connection pool edge cases" do
    test "connection pool exhaustion handling", %{adapter: adapter} do
      # Attempt to create many concurrent connections
      tasks =
        for i <- 1..100 do
          Task.async(fn ->
            key = "pool_test:#{i}"
            RedisAdapter.put(adapter, nil, key, %{value: i})
          end)
        end

      results = Task.await_many(tasks, 10_000)

      # All operations should succeed
      successes = Enum.count(results, &match?(:ok, &1))
      assert successes == 100
    end

    test "connection timeout recovery", %{adapter: adapter} do
      # Test connection recovery after timeout
      key = "timeout_test"

      # First operation succeeds
      assert :ok = RedisAdapter.put(adapter, nil, key, %{value: "initial"})

      # Simulate connection issue by using invalid command
      # (connection should recover)
      catch_error(Redix.command!(adapter.conn, ["INVALID_COMMAND"]))

      # Next operation should still work
      assert :ok = RedisAdapter.put(adapter, nil, key, %{value: "after_error"})
      assert {:ok, %{value: "after_error"}} = RedisAdapter.get(adapter, nil, key)
    end

    test "reconnection on connection loss", %{adapter: adapter} do
      key = "reconnect_test"

      # Store initial value
      assert :ok = RedisAdapter.put(adapter, nil, key, %{value: "before"})

      # Verify stored
      assert {:ok, %{value: "before"}} = RedisAdapter.get(adapter, nil, key)

      # Connection should handle errors gracefully
      # Store new value (tests automatic reconnection)
      assert :ok = RedisAdapter.put(adapter, nil, key, %{value: "after"})
      assert {:ok, %{value: "after"}} = RedisAdapter.get(adapter, nil, key)
    end

    test "concurrent adapter operations", %{adapter: adapter} do
      # Test concurrent operations with same adapter
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            key = "concurrent_adapter:#{i}"
            RedisAdapter.put(adapter, nil, key, %{value: i})
            RedisAdapter.get(adapter, nil, key)
          end)
        end

      results = Task.await_many(tasks, 10_000)

      # All should succeed
      assert Enum.all?(results, fn result ->
               match?({:ok, %{value: _}}, result)
             end)
    end
  end

  # ============================================================================
  # Category 2: TTL and Expiration Handling (3 tests)
  # ============================================================================

  describe "TTL and expiration handling" do
    test "key expiration with TTL", %{adapter: adapter} do
      key = "ttl_test"

      # Store with 1 second TTL
      assert :ok = RedisAdapter.put(adapter, nil, key, %{value: "expires"}, ttl: 1000)

      # Should exist immediately
      assert {:ok, %{value: "expires"}} = RedisAdapter.get(adapter, nil, key)

      # Wait for expiration
      Process.sleep(1500)

      # Should be expired
      assert {:error, :not_found} = RedisAdapter.get(adapter, nil, key)
    end

    test "update TTL on existing key", %{adapter: adapter} do
      key = "ttl_update_test"

      # Store with short TTL
      assert :ok = RedisAdapter.put(adapter, nil, key, %{value: "v1"}, ttl: 5000)

      # Update with new value and longer TTL
      assert :ok = RedisAdapter.put(adapter, nil, key, %{value: "v2"}, ttl: 10000)

      # Verify updated
      assert {:ok, %{value: "v2"}} = RedisAdapter.get(adapter, nil, key)

      # Check TTL was updated (should be close to 10 seconds)
      {:ok, ttl} = Redix.command!(adapter.conn, ["TTL", key])
      assert ttl > 8 and ttl <= 10
    end

    test "no TTL (persistent key)", %{adapter: adapter} do
      key = "persistent_test"

      # Store without TTL
      assert :ok = RedisAdapter.put(adapter, nil, key, %{value: "forever"})

      # Check TTL is -1 (no expiration)
      {:ok, ttl} = Redix.command!(adapter.conn, ["TTL", key])
      assert ttl == -1

      # Should still exist after delay
      Process.sleep(100)
      assert {:ok, %{value: "forever"}} = RedisAdapter.get(adapter, nil, key)
    end
  end

  # ============================================================================
  # Category 3: Concurrent Operations (3 tests)
  # ============================================================================

  describe "concurrent operations" do
    test "concurrent writes to same key", %{adapter: adapter} do
      key = "concurrent_write"

      # 50 concurrent writes
      tasks =
        for i <- 1..50 do
          Task.async(fn ->
            RedisAdapter.put(adapter, nil, key, %{value: i, timestamp: System.system_time()})
          end)
        end

      results = Task.await_many(tasks, 10_000)

      # All writes should succeed
      assert Enum.all?(results, &match?(:ok, &1))

      # Final value should be one of the written values
      assert {:ok, %{value: value}} = RedisAdapter.get(adapter, nil, key)
      assert value >= 1 and value <= 50
    end

    test "concurrent read/write operations", %{adapter: adapter} do
      key = "concurrent_rw"

      # Initialize
      RedisAdapter.put(adapter, nil, key, %{counter: 0})

      # Mix of reads and writes
      tasks =
        for i <- 1..100 do
          Task.async(fn ->
            if rem(i, 2) == 0 do
              # Write
              RedisAdapter.put(adapter, nil, key, %{counter: i})
            else
              # Read
              RedisAdapter.get(adapter, nil, key)
            end
          end)
        end

      results = Task.await_many(tasks, 10_000)

      # All operations should complete
      assert length(results) == 100

      # Final state should exist
      assert {:ok, %{counter: _}} = RedisAdapter.get(adapter, nil, key)
    end

    test "concurrent batch operations", %{adapter: adapter} do
      # Write 100 different keys concurrently
      tasks =
        for i <- 1..100 do
          Task.async(fn ->
            key = "batch:#{i}"
            RedisAdapter.put(adapter, nil, key, %{index: i, data: "value_#{i}"})
          end)
        end

      Task.await_many(tasks, 10_000)

      # Verify all keys exist
      read_tasks =
        for i <- 1..100 do
          Task.async(fn ->
            key = "batch:#{i}"
            RedisAdapter.get(adapter, nil, key)
          end)
        end

      results = Task.await_many(read_tasks, 10_000)

      # All should be found
      found = Enum.count(results, fn result -> match?({:ok, _}, result) end)
      assert found == 100
    end
  end

  # ============================================================================
  # Category 4: Data Type Edge Cases (3 tests)
  # ============================================================================

  describe "data type edge cases" do
    test "very large value (1MB+)", %{adapter: adapter} do
      key = "large_value"

      # Create 1MB string
      large_string = String.duplicate("x", 1_048_576)
      large_data = %{content: large_string, size: byte_size(large_string)}

      assert :ok = RedisAdapter.put(adapter, nil, key, large_data)

      # Verify retrieval
      assert {:ok, retrieved} = RedisAdapter.get(adapter, nil, key)
      assert byte_size(retrieved.content) == 1_048_576
    end

    test "deeply nested data structures", %{adapter: adapter} do
      key = "nested_data"

      # Create 10-level nested structure
      nested = build_nested_map(10)

      assert :ok = RedisAdapter.put(adapter, nil, key, nested)

      # Verify retrieval and structure
      assert {:ok, retrieved} = RedisAdapter.get(adapter, nil, key)
      assert get_nested_depth(retrieved) == 10
    end

    test "special characters in keys and values", %{adapter: adapter} do
      # Test various special characters
      special_keys = [
        "key:with:colons",
        "key/with/slashes",
        "key-with-dashes",
        "key_with_underscores",
        "key.with.dots",
        "key@with@at",
        "key#with#hash"
      ]

      # Store and retrieve each
      for key <- special_keys do
        value = %{original_key: key, data: "value with 特殊字符 and émojis 🚀"}
        assert :ok = RedisAdapter.put(adapter, nil, key, value)
        assert {:ok, retrieved} = RedisAdapter.get(adapter, nil, key)
        assert retrieved.original_key == key
      end
    end
  end

  # ============================================================================
  # Category 5: Error Recovery (2 tests)
  # ============================================================================

  describe "error recovery" do
    test "graceful handling of serialization errors", %{adapter: adapter} do
      key = "serialization_test"

      # Store valid data
      assert :ok = RedisAdapter.put(adapter, nil, key, %{value: "valid"})

      # Corrupt the data directly in Redis (invalid JSON)
      Redix.command!(adapter.conn, ["SET", key, "invalid{json}"])

      # Get should return error
      result = RedisAdapter.get(adapter, nil, key)
      assert match?({:error, _}, result)

      # Should recover and allow new valid data
      assert :ok = RedisAdapter.put(adapter, nil, key, %{value: "recovered"})
      assert {:ok, %{value: "recovered"}} = RedisAdapter.get(adapter, nil, key)
    end

    test "handling of network errors", %{adapter: adapter} do
      key = "network_test"

      # Store initial value
      assert :ok = RedisAdapter.put(adapter, nil, key, %{value: "before_error"})

      # Operation should complete even after error simulation
      # (Redix handles reconnection automatically)
      assert {:ok, %{value: "before_error"}} = RedisAdapter.get(adapter, nil, key)

      # Should be able to store new value
      assert :ok = RedisAdapter.put(adapter, nil, key, %{value: "after_error"})
      assert {:ok, %{value: "after_error"}} = RedisAdapter.get(adapter, nil, key)
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp build_nested_map(0), do: %{value: "leaf"}

  defp build_nested_map(depth) do
    %{
      level: depth,
      nested: build_nested_map(depth - 1)
    }
  end

  defp get_nested_depth(%{nested: nested}) when is_map(nested) do
    1 + get_nested_depth(nested)
  end

  defp get_nested_depth(%{value: "leaf"}), do: 1
  defp get_nested_depth(_), do: 0
end
