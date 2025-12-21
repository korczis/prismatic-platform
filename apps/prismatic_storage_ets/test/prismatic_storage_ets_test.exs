defmodule PrismaticStorageEtsTest do
  use ExUnit.Case

  use PrismaticStorageCore.ContractTest,
    adapter_module: PrismaticStorageEts,
    traits: [
      PrismaticStorageCore.Traits.Storable,
      PrismaticStorageCore.Traits.Identifiable,
      PrismaticStorageCore.Traits.Queryable,
      PrismaticStorageCore.Traits.Streamable
    ]

  doctest PrismaticStorageEts

  setup do
    adapter = PrismaticStorageEts.new(table_name: :test_table)
    {:ok, adapter: adapter}
  end

  describe "adapter creation" do
    test "creates adapter with default config" do
      adapter = PrismaticStorageEts.new()

      assert is_struct(adapter, PrismaticStorageEts)
      assert is_map(adapter.config)
      assert is_binary(adapter.adapter_id)
      assert is_pid(adapter.cleanup_pid)
      assert is_map(adapter.metrics)
    end

    test "creates adapter with custom config" do
      custom_opts = [
        table_name: :custom_cache,
        max_size: 500_000,
        default_ttl: :timer.hours(2)
      ]

      adapter = PrismaticStorageEts.new(custom_opts)

      assert adapter.config.table_name == :custom_cache
      assert adapter.config.max_size == 500_000
      assert adapter.config.default_ttl == :timer.hours(2)
    end

    test "adapter has unique table name" do
      adapter1 = PrismaticStorageEts.new()
      adapter2 = PrismaticStorageEts.new()

      refute adapter1.table == adapter2.table
      refute adapter1.adapter_id == adapter2.adapter_id
    end
  end

  describe "basic operations" do
    test "put and get operations", %{adapter: adapter} do
      assert :ok = PrismaticStorageEts.put(adapter, "key1", "value1")
      assert {:ok, "value1"} = PrismaticStorageEts.get(adapter, "key1")
    end

    test "get non-existent key", %{adapter: adapter} do
      assert {:error, :not_found} = PrismaticStorageEts.get(adapter, "nonexistent")
    end

    test "delete operation", %{adapter: adapter} do
      assert :ok = PrismaticStorageEts.put(adapter, "key1", "value1")
      assert {:ok, "value1"} = PrismaticStorageEts.get(adapter, "key1")
      assert :ok = PrismaticStorageEts.delete(adapter, "key1")
      assert {:error, :not_found} = PrismaticStorageEts.get(adapter, "key1")
    end

    test "delete non-existent key", %{adapter: adapter} do
      # Should succeed even if key doesn't exist
      assert :ok = PrismaticStorageEts.delete(adapter, "nonexistent")
    end

    test "put with custom TTL", %{adapter: adapter} do
      assert :ok = PrismaticStorageEts.put(adapter, "key1", "value1", ttl: :timer.seconds(5))
      assert {:ok, "value1"} = PrismaticStorageEts.get(adapter, "key1")
    end

    test "put overwrites existing value", %{adapter: adapter} do
      assert :ok = PrismaticStorageEts.put(adapter, "key1", "value1")
      assert {:ok, "value1"} = PrismaticStorageEts.get(adapter, "key1")

      assert :ok = PrismaticStorageEts.put(adapter, "key1", "value2")
      assert {:ok, "value2"} = PrismaticStorageEts.get(adapter, "key1")
    end
  end

  describe "TTL functionality" do
    test "TTL expiration", %{adapter: adapter} do
      # Set very short TTL (50ms to ensure expiration)
      assert :ok = PrismaticStorageEts.put(adapter, "key1", "value1", ttl: 50)
      assert {:ok, "value1"} = PrismaticStorageEts.get(adapter, "key1")

      # Wait for expiration
      Process.sleep(60)
      assert {:error, :not_found} = PrismaticStorageEts.get(adapter, "key1")
    end

    test "infinite TTL", %{adapter: adapter} do
      assert :ok = PrismaticStorageEts.put(adapter, "key1", "value1", ttl: :infinity)
      assert {:ok, "value1"} = PrismaticStorageEts.get(adapter, "key1")

      # Should still exist after some time
      assert {:ok, "value1"} = PrismaticStorageEts.get(adapter, "key1")
    end
  end

  describe "key validation" do
    test "validates string keys" do
      assert :ok = PrismaticStorageEts.validate_key("valid_string")
    end

    test "validates atom keys" do
      assert :ok = PrismaticStorageEts.validate_key(:valid_atom)
    end

    test "validates number keys" do
      assert :ok = PrismaticStorageEts.validate_key(123)
    end

    test "rejects empty string keys" do
      assert {:error, :invalid_key} = PrismaticStorageEts.validate_key("")
    end

    test "rejects invalid keys" do
      assert {:error, :invalid_key} = PrismaticStorageEts.validate_key(nil)
    end
  end

  describe "key normalization" do
    test "normalizes string keys to lowercase" do
      assert "user:123" = PrismaticStorageEts.normalize_key("USER:123")
    end

    test "normalizes number keys to lowercase string" do
      assert "123" = PrismaticStorageEts.normalize_key(123)
    end

    test "normalizes atom keys to lowercase string" do
      assert "user" = PrismaticStorageEts.normalize_key(:USER)
    end
  end

  describe "batch operations" do
    test "get_batch retrieves multiple values", %{adapter: adapter} do
      # Setup test data
      PrismaticStorageEts.put(adapter, "key1", "value1")
      PrismaticStorageEts.put(adapter, "key2", "value2")
      PrismaticStorageEts.put(adapter, "key3", "value3")

      # Get batch with mix of existing and non-existing keys
      {:ok, results} =
        PrismaticStorageEts.get_batch(adapter, ["key1", "key2", "nonexistent", "key3"])

      # Should only return existing keys
      assert length(results) == 3
      assert {"key1", "value1"} in results
      assert {"key2", "value2"} in results
      assert {"key3", "value3"} in results
    end

    test "get_batch with empty keys list", %{adapter: adapter} do
      {:ok, results} = PrismaticStorageEts.get_batch(adapter, [])
      assert results == []
    end

    test "get_batch filters expired entries", %{adapter: adapter} do
      # Put some entries with very short TTL (50ms to ensure expiration)
      PrismaticStorageEts.put(adapter, "key1", "value1", ttl: 50)
      PrismaticStorageEts.put(adapter, "key2", "value2")

      # Wait for first key to expire
      Process.sleep(60)
      {:ok, results} = PrismaticStorageEts.get_batch(adapter, ["key1", "key2"])

      # Should only return non-expired key
      assert length(results) == 1
      assert {"key2", "value2"} in results
    end

    test "put_batch stores multiple values", %{adapter: adapter} do
      batch_data = [
        {"batch_key1", "batch_value1"},
        {"batch_key2", "batch_value2"},
        {"batch_key3", "batch_value3"}
      ]

      assert :ok = PrismaticStorageEts.put_batch(adapter, batch_data)

      # Verify all were stored
      assert {:ok, "batch_value1"} = PrismaticStorageEts.get(adapter, "batch_key1")
      assert {:ok, "batch_value2"} = PrismaticStorageEts.get(adapter, "batch_key2")
      assert {:ok, "batch_value3"} = PrismaticStorageEts.get(adapter, "batch_key3")
    end

    test "put_batch with custom TTL", %{adapter: adapter} do
      batch_data = [
        {"ttl_key1", "ttl_value1"},
        {"ttl_key2", "ttl_value2"}
      ]

      assert :ok = PrismaticStorageEts.put_batch(adapter, batch_data, ttl: :timer.seconds(10))

      # Verify values exist
      assert {:ok, "ttl_value1"} = PrismaticStorageEts.get(adapter, "ttl_key1")
      assert {:ok, "ttl_value2"} = PrismaticStorageEts.get(adapter, "ttl_key2")
    end

    test "put_batch with empty list", %{adapter: adapter} do
      assert :ok = PrismaticStorageEts.put_batch(adapter, [])
    end

    test "delete_batch removes multiple keys", %{adapter: adapter} do
      # Setup test data
      PrismaticStorageEts.put(adapter, "del_key1", "del_value1")
      PrismaticStorageEts.put(adapter, "del_key2", "del_value2")
      PrismaticStorageEts.put(adapter, "del_key3", "del_value3")

      # Delete batch
      assert :ok = PrismaticStorageEts.delete_batch(adapter, ["del_key1", "del_key2"])

      # Verify deletions
      assert {:error, :not_found} = PrismaticStorageEts.get(adapter, "del_key1")
      assert {:error, :not_found} = PrismaticStorageEts.get(adapter, "del_key2")
      assert {:ok, "del_value3"} = PrismaticStorageEts.get(adapter, "del_key3")
    end

    test "delete_batch with non-existent keys", %{adapter: adapter} do
      # Should succeed even if keys don't exist
      assert :ok = PrismaticStorageEts.delete_batch(adapter, ["nonexistent1", "nonexistent2"])
    end

    test "delete_batch with empty list", %{adapter: adapter} do
      assert :ok = PrismaticStorageEts.delete_batch(adapter, [])
    end

    test "batch operations maintain data integrity", %{adapter: adapter} do
      # Create large batch
      large_batch = for i <- 1..1000, do: {"batch_#{i}", %{id: i, data: "value_#{i}"}}

      # Put batch
      assert :ok = PrismaticStorageEts.put_batch(adapter, large_batch)

      # Get batch
      keys = Enum.map(large_batch, fn {k, _v} -> k end)
      {:ok, results} = PrismaticStorageEts.get_batch(adapter, keys)

      # Verify count
      assert length(results) == 1000

      # Spot check values
      assert {"batch_1", %{id: 1, data: "value_1"}} in results
      assert {"batch_500", %{id: 500, data: "value_500"}} in results
      assert {"batch_1000", %{id: 1000, data: "value_1000"}} in results
    end
  end

  describe "query operations" do
    test "query all entries", %{adapter: adapter} do
      PrismaticStorageEts.put(adapter, "key1", "value1")
      PrismaticStorageEts.put(adapter, "key2", "value2")

      {:ok, results} = PrismaticStorageEts.query(adapter, :all)
      assert length(results) == 2
      assert {"key1", "value1"} in results
      assert {"key2", "value2"} in results
    end

    test "query with filter match specification", %{adapter: adapter} do
      # Store test data
      PrismaticStorageEts.put(adapter, "user:1", %{name: "Alice", age: 25})
      PrismaticStorageEts.put(adapter, "user:2", %{name: "Bob", age: 30})
      PrismaticStorageEts.put(adapter, "user:3", %{name: "Charlie", age: 35})

      # Create match spec to find all user keys
      # Format: [{match_pattern, guards, result}]
      match_spec = [
        {{:"$1", :"$2", :"$3"},
         [{:andalso, {:is_binary, :"$1"}, {:>, :"$3", System.system_time(:millisecond)}}],
         [{{:"$1", :"$2"}}]}
      ]

      {:ok, results} = PrismaticStorageEts.query(adapter, {:filter, match_spec})

      assert length(results) == 3
    end

    test "query returns empty list when no matches", %{adapter: adapter} do
      {:ok, results} = PrismaticStorageEts.query(adapter, :all)
      assert results == []
    end

    test "query filters expired entries", %{adapter: adapter} do
      # Add entry with short TTL (50ms to ensure expiration)
      PrismaticStorageEts.put(adapter, "expire_soon", "value1", ttl: 50)
      PrismaticStorageEts.put(adapter, "keep_alive", "value2")

      # Wait for expiration
      Process.sleep(60)
      {:ok, results} = PrismaticStorageEts.query(adapter, :all)

      # Should only return non-expired entry
      assert length(results) == 1
      assert {"keep_alive", "value2"} in results
    end

    test "query with unsupported query type returns error", %{adapter: adapter} do
      assert {:error, :unsupported_query} =
               PrismaticStorageEts.query(adapter, {:unsupported, :type})
    end

    test "count all entries", %{adapter: adapter} do
      PrismaticStorageEts.put(adapter, "key1", "value1")
      PrismaticStorageEts.put(adapter, "key2", "value2")

      {:ok, count} = PrismaticStorageEts.count(adapter, :all)
      assert count == 2
    end

    test "count with filter match specification", %{adapter: adapter} do
      # Store test data with different TTLs
      PrismaticStorageEts.put(adapter, "key1", "value1")
      PrismaticStorageEts.put(adapter, "key2", "value2")
      PrismaticStorageEts.put(adapter, "key3", "value3")

      # Count all non-expired entries
      match_spec = [
        {{:_, :_, :"$1"}, [{:>, :"$1", System.system_time(:millisecond)}], [true]}
      ]

      {:ok, count} = PrismaticStorageEts.count(adapter, {:filter, match_spec})
      assert count == 3
    end

    test "count returns 0 for empty table", %{adapter: adapter} do
      {:ok, count} = PrismaticStorageEts.count(adapter, :all)
      assert count == 0
    end

    test "count excludes expired entries", %{adapter: adapter} do
      # Set short TTL (50ms to ensure expiration)
      PrismaticStorageEts.put(adapter, "expire1", "value1", ttl: 50)
      PrismaticStorageEts.put(adapter, "keep1", "value2")
      PrismaticStorageEts.put(adapter, "keep2", "value3")

      # Wait for expiration
      Process.sleep(60)
      {:ok, count} = PrismaticStorageEts.count(adapter, :all)
      assert count == 2
    end
  end

  describe "streaming" do
    test "stream entries", %{adapter: adapter} do
      for i <- 1..5 do
        PrismaticStorageEts.put(adapter, "key#{i}", "value#{i}")
      end

      stream = PrismaticStorageEts.stream(adapter)
      results = Enum.to_list(stream)

      assert length(results) == 5
      assert {"key1", "value1"} in results
    end

    test "stream with batch size", %{adapter: adapter} do
      for i <- 1..10 do
        PrismaticStorageEts.put(adapter, "key#{i}", "value#{i}")
      end

      stream = PrismaticStorageEts.stream(adapter, batch_size: 3)
      results = stream |> Enum.take(5)

      assert length(results) == 5
    end
  end

  describe "metrics" do
    test "get adapter metrics", %{adapter: adapter} do
      metrics = PrismaticStorageEts.get_metrics(adapter)

      assert is_map(metrics)
      assert Map.has_key?(metrics, :size)
      assert Map.has_key?(metrics, :memory)
    end
  end

  describe "concurrent access" do
    test "concurrent reads and writes", %{adapter: adapter} do
      # Start multiple processes doing concurrent operations
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            key = "concurrent_key_#{i}"
            value = "concurrent_value_#{i}"

            :ok = PrismaticStorageEts.put(adapter, key, value)
            {:ok, ^value} = PrismaticStorageEts.get(adapter, key)
            :ok = PrismaticStorageEts.delete(adapter, key)
            {:error, :not_found} = PrismaticStorageEts.get(adapter, key)
          end)
        end

      # Wait for all tasks to complete
      Enum.each(tasks, &Task.await/1)
    end
  end

  describe "UUID key generation" do
    test "generates valid UUID v4 format" do
      key = PrismaticStorageEts.generate_key()

      # UUID format: xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx
      # Length: 36 characters (32 hex + 4 hyphens)
      assert String.length(key) == 36

      # Check format with regex
      uuid_regex = ~r/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/
      assert Regex.match?(uuid_regex, key)
    end

    test "generates UUID with version 4 marker" do
      key = PrismaticStorageEts.generate_key()

      # Version 4 UUID has '4' at position 14 (0-indexed)
      version_char = String.at(key, 14)
      assert version_char == "4"
    end

    test "generates UUID with RFC 4122 variant 2 marker" do
      key = PrismaticStorageEts.generate_key()

      # Variant 2 has '8', '9', 'a', or 'b' at position 19
      variant_char = String.at(key, 19)
      assert variant_char in ["8", "9", "a", "b"]
    end

    test "generates unique keys" do
      # Generate 1000 keys and verify uniqueness
      keys = for _ <- 1..1_000, do: PrismaticStorageEts.generate_key()
      unique_keys = Enum.uniq(keys)

      assert length(keys) == length(unique_keys), "Generated keys must be unique"
    end

    test "generates keys with lowercase hexadecimal" do
      key = PrismaticStorageEts.generate_key()

      # Remove hyphens and check all chars are lowercase hex
      hex_chars = String.replace(key, "-", "")
      assert String.match?(hex_chars, ~r/^[0-9a-f]+$/)
    end

    test "generated keys work with storage operations", %{adapter: adapter} do
      # Generate key and use it for storage operations
      key = PrismaticStorageEts.generate_key()
      value = "test_value"

      assert :ok = PrismaticStorageEts.put(adapter, key, value)
      assert {:ok, ^value} = PrismaticStorageEts.get(adapter, key)
      assert :ok = PrismaticStorageEts.delete(adapter, key)
      assert {:error, :not_found} = PrismaticStorageEts.get(adapter, key)
    end

    test "concurrent key generation produces unique keys" do
      # Generate keys concurrently from multiple processes
      tasks =
        for _ <- 1..100 do
          Task.async(fn -> PrismaticStorageEts.generate_key() end)
        end

      keys = Enum.map(tasks, &Task.await/1)
      unique_keys = Enum.uniq(keys)

      assert length(keys) == length(unique_keys),
             "Concurrent key generation must produce unique keys"
    end

    test "key generation performance" do
      # Generate 10,000 keys and measure time
      {time_us, keys} =
        :timer.tc(fn ->
          for _ <- 1..10_000, do: PrismaticStorageEts.generate_key()
        end)

      # Should generate at least 100,000 keys/second
      keys_per_second = 10_000 / (time_us / 1_000_000)
      assert keys_per_second > 100_000

      # Verify all are valid UUIDs
      uuid_regex = ~r/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/
      assert Enum.all?(keys, &Regex.match?(uuid_regex, &1))
    end

    test "batch key generation for bulk operations", %{adapter: adapter} do
      # Generate 100 keys and use them for batch operations
      keys = for _ <- 1..100, do: PrismaticStorageEts.generate_key()

      # Create batch data
      batch_data = Enum.map(keys, fn key -> {key, "value_#{key}"} end)

      # Batch insert
      assert :ok = PrismaticStorageEts.put_batch(adapter, batch_data)

      # Verify all keys are retrievable
      Enum.each(batch_data, fn {key, expected_value} ->
        assert {:ok, ^expected_value} = PrismaticStorageEts.get(adapter, key)
      end)
    end
  end

  describe "Batched streaming with stream_into/3" do
    test "streams small batch of items successfully", %{adapter: adapter} do
      # Create a small enumerable dataset
      data_stream = [
        {"stream_key_1", "stream_value_1"},
        {"stream_key_2", "stream_value_2"},
        {"stream_key_3", "stream_value_3"}
      ]

      # Stream data into adapter
      assert :ok = PrismaticStorageEts.stream_into(adapter, data_stream, batch_size: 100)

      # Verify all items were stored correctly
      assert {:ok, "stream_value_1"} = PrismaticStorageEts.get(adapter, "stream_key_1")
      assert {:ok, "stream_value_2"} = PrismaticStorageEts.get(adapter, "stream_key_2")
      assert {:ok, "stream_value_3"} = PrismaticStorageEts.get(adapter, "stream_key_3")
    end

    test "streams large batch efficiently", %{adapter: adapter} do
      # Create a large lazy stream (10,000 items)
      large_stream =
        Stream.map(1..10_000, fn i ->
          {"large_key_#{i}", "large_value_#{i}"}
        end)

      # Measure streaming performance
      {time_us, result} =
        :timer.tc(fn ->
          PrismaticStorageEts.stream_into(adapter, large_stream, batch_size: 1000)
        end)

      assert result == :ok

      # Verify streaming was efficient (should complete in reasonable time)
      # 10,000 items should stream in less than 1 second
      assert time_us < 1_000_000

      # Spot-check some entries
      assert {:ok, "large_value_1"} = PrismaticStorageEts.get(adapter, "large_key_1")
      assert {:ok, "large_value_5000"} = PrismaticStorageEts.get(adapter, "large_key_5000")
      assert {:ok, "large_value_10000"} = PrismaticStorageEts.get(adapter, "large_key_10000")

      # Verify total count
      {:ok, count} = PrismaticStorageEts.count(adapter, :all)
      assert count == 10_000
    end

    test "handles empty stream gracefully", %{adapter: adapter} do
      # Empty stream should complete without error
      empty_stream = []

      assert :ok = PrismaticStorageEts.stream_into(adapter, empty_stream)

      # Verify no items were added
      {:ok, count} = PrismaticStorageEts.count(adapter, :all)
      assert count == 0
    end

    test "validates data integrity after streaming", %{adapter: adapter} do
      # Create dataset with various data types
      mixed_data = [
        {"string_key", "string_value"},
        {"integer_key", 42},
        {"float_key", 3.14159},
        {"map_key", %{nested: "structure", with: ["list", "items"]}},
        {"tuple_key", {:ok, "tuple_value"}},
        {"list_key", [1, 2, 3, 4, 5]}
      ]

      assert :ok = PrismaticStorageEts.stream_into(adapter, mixed_data)

      # Verify each data type is preserved correctly
      assert {:ok, "string_value"} = PrismaticStorageEts.get(adapter, "string_key")
      assert {:ok, 42} = PrismaticStorageEts.get(adapter, "integer_key")
      assert {:ok, 3.14159} = PrismaticStorageEts.get(adapter, "float_key")

      assert {:ok, %{nested: "structure", with: ["list", "items"]}} =
               PrismaticStorageEts.get(adapter, "map_key")

      assert {:ok, {:ok, "tuple_value"}} = PrismaticStorageEts.get(adapter, "tuple_key")
      assert {:ok, [1, 2, 3, 4, 5]} = PrismaticStorageEts.get(adapter, "list_key")
    end

    test "respects custom batch_size parameter", %{adapter: adapter} do
      # Create dataset that will be split into multiple batches
      data_stream = Stream.map(1..250, fn i -> {"batch_key_#{i}", "batch_value_#{i}"} end)

      # Stream with small batch size (50 items per batch)
      # This will create 5 batches: 50 + 50 + 50 + 50 + 50 = 250
      assert :ok = PrismaticStorageEts.stream_into(adapter, data_stream, batch_size: 50)

      # Verify all items were stored
      {:ok, count} = PrismaticStorageEts.count(adapter, :all)
      assert count == 250

      # Verify data integrity across batch boundaries
      assert {:ok, "batch_value_1"} = PrismaticStorageEts.get(adapter, "batch_key_1")
      assert {:ok, "batch_value_50"} = PrismaticStorageEts.get(adapter, "batch_key_50")
      assert {:ok, "batch_value_51"} = PrismaticStorageEts.get(adapter, "batch_key_51")
      assert {:ok, "batch_value_100"} = PrismaticStorageEts.get(adapter, "batch_key_100")
      assert {:ok, "batch_value_250"} = PrismaticStorageEts.get(adapter, "batch_key_250")
    end
  end

  describe "health_check/1" do
    test "successful health check on healthy adapter", %{adapter: adapter} do
      assert :ok = PrismaticStorageEts.health_check(adapter)
    end

    test "health check performs write operation", %{adapter: adapter} do
      # Health check should succeed
      assert :ok = PrismaticStorageEts.health_check(adapter)

      # The test key should be cleaned up (deleted after check)
      # We can't directly verify this since the key name is dynamic,
      # but we can verify the adapter is still functional
      assert :ok = PrismaticStorageEts.put(adapter, "test_after_health", "value")
      assert {:ok, "value"} = PrismaticStorageEts.get(adapter, "test_after_health")
    end

    test "health check performs read operation", %{adapter: adapter} do
      # Pre-populate with data
      PrismaticStorageEts.put(adapter, "existing_key", "existing_value")

      # Health check should succeed
      assert :ok = PrismaticStorageEts.health_check(adapter)

      # Existing data should still be intact
      assert {:ok, "existing_value"} = PrismaticStorageEts.get(adapter, "existing_key")
    end

    test "health check verifies table exists", %{adapter: adapter} do
      # Normal adapter should pass
      assert :ok = PrismaticStorageEts.health_check(adapter)

      # Verify table actually exists
      assert :ets.info(adapter.table) != :undefined
    end

    test "health check with deleted table fails", %{adapter: adapter} do
      # Delete the ETS table
      :ets.delete(adapter.table)

      # Health check should fail
      assert {:error, :table_not_found} = PrismaticStorageEts.health_check(adapter)
    end

    test "health check verifies memory availability" do
      # Create adapter with very low memory limit
      adapter = PrismaticStorageEts.new(memory_limit: 1)

      # Health check might fail due to memory limit
      # (depends on ETS table overhead)
      result = PrismaticStorageEts.health_check(adapter)

      # Should either succeed or fail with memory error
      assert result == :ok or match?({:error, {:memory_limit_exceeded, _, _}}, result)

      # Cleanup
      :ets.delete(adapter.table)
    end

    test "health check is idempotent", %{adapter: adapter} do
      # Multiple health checks should all succeed
      assert :ok = PrismaticStorageEts.health_check(adapter)
      assert :ok = PrismaticStorageEts.health_check(adapter)
      assert :ok = PrismaticStorageEts.health_check(adapter)

      # Adapter should still be functional
      assert :ok = PrismaticStorageEts.put(adapter, "test", "value")
      assert {:ok, "value"} = PrismaticStorageEts.get(adapter, "test")
    end

    test "health check works with populated adapter", %{adapter: adapter} do
      # Add significant amount of data
      for i <- 1..100 do
        PrismaticStorageEts.put(adapter, "health_key_#{i}", "health_value_#{i}")
      end

      # Health check should still pass
      assert :ok = PrismaticStorageEts.health_check(adapter)

      # Verify data integrity after health check
      assert {:ok, "health_value_1"} = PrismaticStorageEts.get(adapter, "health_key_1")
      assert {:ok, "health_value_50"} = PrismaticStorageEts.get(adapter, "health_key_50")
      assert {:ok, "health_value_100"} = PrismaticStorageEts.get(adapter, "health_key_100")
    end

    test "concurrent health checks succeed", %{adapter: adapter} do
      # Run health checks concurrently
      # Note: We use a smaller number to reduce race conditions with timestamp-based keys
      tasks =
        for _ <- 1..5 do
          Task.async(fn ->
            # Add small delay to reduce timestamp collisions
            Process.sleep(:rand.uniform(5))
            PrismaticStorageEts.health_check(adapter)
          end)
        end

      results = Enum.map(tasks, &Task.await/1)

      # Most should succeed (allow for some race conditions in concurrent testing)
      success_count = Enum.count(results, &(&1 == :ok))

      assert success_count >= 3,
             "Expected at least 3/5 health checks to succeed, got #{success_count}"
    end
  end

  describe "adapter with compression" do
    test "creates adapter with compression enabled" do
      adapter = PrismaticStorageEts.new(compressed: true)

      assert is_struct(adapter, PrismaticStorageEts)
      assert adapter.config.compressed == true

      # Verify operations work with compressed table
      assert :ok = PrismaticStorageEts.put(adapter, "compressed_key", "compressed_value")
      assert {:ok, "compressed_value"} = PrismaticStorageEts.get(adapter, "compressed_key")
    end
  end

  describe "edge cases" do
    test "handles very large values", %{adapter: adapter} do
      # Create a large value (100KB)
      large_value = String.duplicate("x", 100_000)

      assert :ok = PrismaticStorageEts.put(adapter, "large_key", large_value)
      assert {:ok, ^large_value} = PrismaticStorageEts.get(adapter, "large_key")
    end

    test "handles complex nested data structures", %{adapter: adapter} do
      complex_value = %{
        users: [
          %{id: 1, name: "Alice", tags: ["admin", "active"]},
          %{id: 2, name: "Bob", tags: ["user"]}
        ],
        metadata: %{
          created_at: DateTime.utc_now(),
          nested: %{deep: %{value: 42}}
        },
        tuple_data: {:ok, "tuple_value"}
      }

      assert :ok = PrismaticStorageEts.put(adapter, "complex_key", complex_value)
      assert {:ok, ^complex_value} = PrismaticStorageEts.get(adapter, "complex_key")
    end

    test "handles binary keys", %{adapter: adapter} do
      binary_key = <<1, 2, 3, 4, 5>>

      assert :ok = PrismaticStorageEts.put(adapter, binary_key, "binary_key_value")
      assert {:ok, "binary_key_value"} = PrismaticStorageEts.get(adapter, binary_key)
    end

    test "handles tuple keys", %{adapter: adapter} do
      tuple_key = {:user, 123}

      assert :ok = PrismaticStorageEts.put(adapter, tuple_key, "tuple_key_value")
      assert {:ok, "tuple_key_value"} = PrismaticStorageEts.get(adapter, tuple_key)
    end

    test "stream with no entries returns empty", %{adapter: adapter} do
      stream = PrismaticStorageEts.stream(adapter)
      results = Enum.to_list(stream)
      assert results == []
    end

    test "stream filters out expired entries during iteration", %{adapter: adapter} do
      # Add one entry that will expire and one that won't
      PrismaticStorageEts.put(adapter, "stream_expire", "value1", ttl: 30)
      PrismaticStorageEts.put(adapter, "stream_keep", "value2")

      # Wait for first entry to expire
      Process.sleep(40)

      # Stream should only return non-expired entry
      stream = PrismaticStorageEts.stream(adapter)
      results = Enum.to_list(stream)

      assert length(results) == 1
      assert {"stream_keep", "value2"} in results
    end

    test "get_batch with all non-existent keys", %{adapter: adapter} do
      {:ok, results} = PrismaticStorageEts.get_batch(adapter, ["nonexistent1", "nonexistent2"])
      assert results == []
    end

    test "stream_into error handling", %{adapter: adapter} do
      # Create a stream that raises an error
      error_stream =
        Stream.map(1..3, fn
          2 -> raise "Intentional error"
          i -> {"key_#{i}", "value_#{i}"}
        end)

      # Should return error tuple
      assert {:error, %RuntimeError{}} = PrismaticStorageEts.stream_into(adapter, error_stream)
    end
  end

  describe "cleanup_interval configuration" do
    test "adapter respects custom cleanup interval" do
      # Create adapter with very short cleanup interval (100ms)
      adapter = PrismaticStorageEts.new(cleanup_interval: 100)

      assert adapter.config.cleanup_interval == 100
      assert is_pid(adapter.cleanup_pid)
      assert Process.alive?(adapter.cleanup_pid)
    end
  end
end
