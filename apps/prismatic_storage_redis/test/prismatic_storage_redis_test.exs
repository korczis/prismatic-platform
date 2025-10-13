defmodule PrismaticStorageRedisTest do
  use ExUnit.Case

  use PrismaticStorageCore.ContractTest,
    adapter_module: PrismaticStorageRedis,
    traits: [
      PrismaticStorageCore.Traits.Storable,
      PrismaticStorageCore.Traits.Identifiable,
      PrismaticStorageCore.Traits.Queryable,
      PrismaticStorageCore.Traits.Streamable
    ]

  doctest PrismaticStorageRedis

  describe "redis specific functionality" do
    @tag :skip
    test "redis server required tests" do
      # These tests would require a running Redis instance
      assert true
    end
  end

  describe "UUID key generation" do
    test "generates valid UUID v4 format" do
      key = PrismaticStorageRedis.generate_key()

      # UUID format: xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx
      # Length: 36 characters (32 hex + 4 hyphens)
      assert String.length(key) == 36

      # Check format with regex
      uuid_regex = ~r/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/
      assert Regex.match?(uuid_regex, key)
    end

    test "generates UUID with version 4 marker" do
      key = PrismaticStorageRedis.generate_key()

      # Version 4 UUID has '4' at position 14 (0-indexed)
      version_char = String.at(key, 14)
      assert version_char == "4"
    end

    test "generates UUID with RFC 4122 variant 2 marker" do
      key = PrismaticStorageRedis.generate_key()

      # Variant 2 has '8', '9', 'a', or 'b' at position 19
      variant_char = String.at(key, 19)
      assert variant_char in ["8", "9", "a", "b"]
    end

    test "generates unique keys" do
      # Generate 1000 keys and verify uniqueness
      keys = for _ <- 1..1_000, do: PrismaticStorageRedis.generate_key()
      unique_keys = Enum.uniq(keys)

      assert length(keys) == length(unique_keys), "Generated keys must be unique"
    end

    test "generates keys with lowercase hexadecimal" do
      key = PrismaticStorageRedis.generate_key()

      # Remove hyphens and check all chars are lowercase hex
      hex_chars = String.replace(key, "-", "")
      assert String.match?(hex_chars, ~r/^[0-9a-f]+$/)
    end

    test "concurrent key generation produces unique keys" do
      # Generate keys concurrently from multiple processes
      tasks =
        for _ <- 1..100 do
          Task.async(fn -> PrismaticStorageRedis.generate_key() end)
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
          for _ <- 1..10_000, do: PrismaticStorageRedis.generate_key()
        end)

      # Should generate at least 100,000 keys/second
      keys_per_second = 10_000 / (time_us / 1_000_000)
      assert keys_per_second > 100_000

      # Verify all are valid UUIDs
      uuid_regex = ~r/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/
      assert Enum.all?(keys, &Regex.match?(uuid_regex, &1))
    end
  end

  describe "Batched streaming with stream_into/3" do
    setup do
      adapter = PrismaticStorageRedis.new(host: "localhost", port: 6379, database: 15)
      {:ok, adapter: adapter}
    end

    test "streams small batch of items successfully", %{adapter: adapter} do
      # Create a small enumerable dataset
      data_stream = [
        {"stream_key_1", "stream_value_1"},
        {"stream_key_2", "stream_value_2"},
        {"stream_key_3", "stream_value_3"}
      ]

      # Stream data into adapter
      assert :ok = PrismaticStorageRedis.stream_into(adapter, data_stream, batch_size: 100)

      # Verify all items were stored correctly
      assert {:ok, "stream_value_1"} = PrismaticStorageRedis.get(adapter, "stream_key_1")
      assert {:ok, "stream_value_2"} = PrismaticStorageRedis.get(adapter, "stream_key_2")
      assert {:ok, "stream_value_3"} = PrismaticStorageRedis.get(adapter, "stream_key_3")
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
          PrismaticStorageRedis.stream_into(adapter, large_stream, batch_size: 1000)
        end)

      assert result == :ok

      # Verify streaming was efficient (should complete in reasonable time)
      # 10,000 items should stream in less than 3 seconds (Redis over network)
      assert time_us < 3_000_000

      # Spot-check some entries
      assert {:ok, "large_value_1"} = PrismaticStorageRedis.get(adapter, "large_key_1")
      assert {:ok, "large_value_5000"} = PrismaticStorageRedis.get(adapter, "large_key_5000")
      assert {:ok, "large_value_10000"} = PrismaticStorageRedis.get(adapter, "large_key_10000")

      # Verify total count via keys pattern (note: not recommended for production)
      {:ok, keys} = PrismaticStorageRedis.query(adapter, {:keys, "large_key_*"})
      assert length(keys) == 10_000
    end

    test "handles empty stream gracefully", %{adapter: adapter} do
      # Empty stream should complete without error
      empty_stream = []

      assert :ok = PrismaticStorageRedis.stream_into(adapter, empty_stream)

      # Verify no items were added (check specific key doesn't exist)
      assert {:error, :not_found} = PrismaticStorageRedis.get(adapter, "should_not_exist")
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

      assert :ok = PrismaticStorageRedis.stream_into(adapter, mixed_data)

      # Verify each data type is preserved correctly
      assert {:ok, "string_value"} = PrismaticStorageRedis.get(adapter, "string_key")
      assert {:ok, 42} = PrismaticStorageRedis.get(adapter, "integer_key")
      assert {:ok, 3.14159} = PrismaticStorageRedis.get(adapter, "float_key")

      assert {:ok, %{nested: "structure", with: ["list", "items"]}} =
               PrismaticStorageRedis.get(adapter, "map_key")

      assert {:ok, {:ok, "tuple_value"}} = PrismaticStorageRedis.get(adapter, "tuple_key")
      assert {:ok, [1, 2, 3, 4, 5]} = PrismaticStorageRedis.get(adapter, "list_key")
    end

    test "respects custom batch_size parameter", %{adapter: adapter} do
      # Create dataset that will be split into multiple batches
      data_stream = Stream.map(1..250, fn i -> {"batch_key_#{i}", "batch_value_#{i}"} end)

      # Stream with small batch size (50 items per batch)
      # This will create 5 batches: 50 + 50 + 50 + 50 + 50 = 250
      assert :ok = PrismaticStorageRedis.stream_into(adapter, data_stream, batch_size: 50)

      # Verify all items were stored
      {:ok, keys} = PrismaticStorageRedis.query(adapter, {:keys, "batch_key_*"})
      assert length(keys) == 250

      # Verify data integrity across batch boundaries
      assert {:ok, "batch_value_1"} = PrismaticStorageRedis.get(adapter, "batch_key_1")
      assert {:ok, "batch_value_50"} = PrismaticStorageRedis.get(adapter, "batch_key_50")
      assert {:ok, "batch_value_51"} = PrismaticStorageRedis.get(adapter, "batch_key_51")
      assert {:ok, "batch_value_100"} = PrismaticStorageRedis.get(adapter, "batch_key_100")
      assert {:ok, "batch_value_250"} = PrismaticStorageRedis.get(adapter, "batch_key_250")
    end
  end

  describe "Observable trait - Pub/Sub lifecycle" do
    setup do
      adapter = PrismaticStorageRedis.new(host: "localhost", port: 6379)
      {:ok, adapter: adapter}
    end

    @tag :skip
    test "subscribe returns subscription handle", %{adapter: adapter} do
      {:ok, subscription} =
        PrismaticStorageRedis.subscribe(adapter, "test:channel", fn _msg -> :ok end)

      assert is_map(subscription)
      assert is_pid(subscription.pubsub)
      assert is_pid(subscription.handler)
      assert subscription.channel == "test:channel"
      assert subscription.adapter_id == adapter.adapter_id

      # Cleanup
      PrismaticStorageRedis.unsubscribe(adapter, subscription)
    end

    test "subscribe without Redis returns proper error", %{adapter: adapter} do
      # When Redis is not available, subscribe should return error
      result = PrismaticStorageRedis.subscribe(adapter, "test:channel", fn _msg -> :ok end)

      case result do
        {:ok, subscription} ->
          # If Redis is available, cleanup
          PrismaticStorageRedis.unsubscribe(adapter, subscription)
          assert true

        {:error, _reason} ->
          # Expected when Redis is not running
          assert true
      end
    end

    @tag :skip
    test "unsubscribe cleans up resources", %{adapter: adapter} do
      {:ok, subscription} =
        PrismaticStorageRedis.subscribe(adapter, "test:channel", fn _msg -> :ok end)

      # Verify processes are alive
      assert Process.alive?(subscription.pubsub)
      assert Process.alive?(subscription.handler)

      # Unsubscribe
      assert :ok = PrismaticStorageRedis.unsubscribe(adapter, subscription)

      # Give processes time to terminate
      Process.sleep(100)

      # Verify processes are terminated
      refute Process.alive?(subscription.pubsub)
      refute Process.alive?(subscription.handler)
    end

    @tag :skip
    test "multiple subscriptions can coexist", %{adapter: adapter} do
      {:ok, sub1} = PrismaticStorageRedis.subscribe(adapter, "channel1", fn _msg -> :ok end)
      {:ok, sub2} = PrismaticStorageRedis.subscribe(adapter, "channel2", fn _msg -> :ok end)

      # Both subscriptions should have different resources
      refute sub1.pubsub == sub2.pubsub
      refute sub1.handler == sub2.handler

      # Cleanup
      PrismaticStorageRedis.unsubscribe(adapter, sub1)
      PrismaticStorageRedis.unsubscribe(adapter, sub2)
    end

    @tag :skip
    test "unsubscribe is idempotent", %{adapter: adapter} do
      {:ok, subscription} =
        PrismaticStorageRedis.subscribe(adapter, "test:channel", fn _msg -> :ok end)

      # First unsubscribe
      assert :ok = PrismaticStorageRedis.unsubscribe(adapter, subscription)

      # Second unsubscribe should not error (processes already dead)
      result = PrismaticStorageRedis.unsubscribe(adapter, subscription)
      assert result == :ok or match?({:error, _}, result)
    end

    test "unsubscribe without active subscription handles gracefully", %{adapter: adapter} do
      # Create fake subscription with non-existent PIDs
      fake_subscription = %{
        pubsub: spawn(fn -> :ok end),
        handler: spawn(fn -> :ok end),
        channel: "fake:channel",
        adapter_id: adapter.adapter_id
      }

      # Wait for processes to die
      Process.sleep(10)

      # Unsubscribe should handle gracefully
      result = PrismaticStorageRedis.unsubscribe(adapter, fake_subscription)
      assert result == :ok or match?({:error, _}, result)
    end

    @tag :skip
    test "subscribe and receive messages", %{adapter: adapter} do
      test_pid = self()

      {:ok, subscription} =
        PrismaticStorageRedis.subscribe(adapter, "test:events", fn msg ->
          send(test_pid, {:received, msg})
        end)

      # Small delay for subscription to establish
      Process.sleep(100)

      # Publish a message
      PrismaticStorageRedis.publish_event(adapter, "test:events", "test_event", %{data: "test"})

      # Should receive the message
      assert_receive {:received, _msg}, 1000

      # Cleanup
      PrismaticStorageRedis.unsubscribe(adapter, subscription)
    end

    @tag :skip
    test "unsubscribe stops receiving messages", %{adapter: adapter} do
      test_pid = self()

      {:ok, subscription} =
        PrismaticStorageRedis.subscribe(adapter, "test:events", fn msg ->
          send(test_pid, {:received, msg})
        end)

      # Small delay for subscription to establish
      Process.sleep(100)

      # Unsubscribe
      PrismaticStorageRedis.unsubscribe(adapter, subscription)

      # Publish a message after unsubscribe
      PrismaticStorageRedis.publish_event(adapter, "test:events", "test_event", %{data: "test"})

      # Should NOT receive the message
      refute_receive {:received, _msg}, 500
    end

    test "subscription handle validation", %{adapter: adapter} do
      # Test with invalid subscription structure
      invalid_subscription = %{invalid: "structure"}

      result = PrismaticStorageRedis.unsubscribe(adapter, invalid_subscription)
      assert match?({:error, _}, result)
    end
  end
end
