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
  end

  describe "TTL functionality" do
    test "TTL expiration", %{adapter: adapter} do
      # Set very short TTL
      assert :ok = PrismaticStorageEts.put(adapter, "key1", "value1", ttl: 10)
      assert {:ok, "value1"} = PrismaticStorageEts.get(adapter, "key1")

      # Wait for expiration
      Process.sleep(15)
      assert {:error, :not_found} = PrismaticStorageEts.get(adapter, "key1")
    end

    test "infinite TTL", %{adapter: adapter} do
      assert :ok = PrismaticStorageEts.put(adapter, "key1", "value1", ttl: :infinity)
      assert {:ok, "value1"} = PrismaticStorageEts.get(adapter, "key1")

      # Should still exist after some time
      Process.sleep(50)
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

  describe "query operations" do
    test "query all entries", %{adapter: adapter} do
      PrismaticStorageEts.put(adapter, "key1", "value1")
      PrismaticStorageEts.put(adapter, "key2", "value2")

      {:ok, results} = PrismaticStorageEts.query(adapter, :all)
      assert length(results) == 2
      assert {"key1", "value1"} in results
      assert {"key2", "value2"} in results
    end

    test "count all entries", %{adapter: adapter} do
      PrismaticStorageEts.put(adapter, "key1", "value1")
      PrismaticStorageEts.put(adapter, "key2", "value2")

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
end
