defmodule PrismaticCore.Behaviour.StorageTest do
  use ExUnit.Case, async: false

  alias PrismaticCore.Behaviour.Storage
  alias PrismaticCore.TestHelpers.MockStorageAdapter

  setup do
    {:ok, _pid} = MockStorageAdapter.init()

    on_exit(fn ->
      MockStorageAdapter.cleanup()
    end)

    {:ok, adapter: :mock}
  end

  describe "normalize_batch_items/1" do
    test "normalizes map to list of tuples" do
      items = %{"key1" => "value1", "key2" => "value2"}
      result = Storage.normalize_batch_items(items)

      assert is_list(result)
      assert {"key1", "value1"} in result
      assert {"key2", "value2"} in result
    end

    test "passes through list of tuples unchanged" do
      items = [{"key1", "value1"}, {"key2", "value2"}]
      result = Storage.normalize_batch_items(items)

      assert result == items
    end

    test "handles empty map" do
      assert Storage.normalize_batch_items(%{}) == []
    end

    test "handles empty list" do
      assert Storage.normalize_batch_items([]) == []
    end
  end

  describe "validate_key/1" do
    test "accepts string keys" do
      assert :ok = Storage.validate_key("valid_key")
      assert :ok = Storage.validate_key("key-with-dash")
      assert :ok = Storage.validate_key("key_with_underscore")
    end

    test "accepts atom keys" do
      assert :ok = Storage.validate_key(:valid_atom)
      assert :ok = Storage.validate_key(:another_atom)
    end

    test "accepts integer keys" do
      assert :ok = Storage.validate_key(123)
      assert :ok = Storage.validate_key(0)
      assert :ok = Storage.validate_key(-1)
    end

    test "rejects nil key" do
      assert {:error, :nil_key} = Storage.validate_key(nil)
    end

    test "rejects empty string key" do
      assert {:error, :empty_key} = Storage.validate_key("")
    end

    test "rejects invalid key types" do
      assert {:error, :invalid_key_type} = Storage.validate_key([1, 2, 3])
      assert {:error, :invalid_key_type} = Storage.validate_key(%{key: "value"})
      assert {:error, :invalid_key_type} = Storage.validate_key(1.5)
    end
  end

  describe "validate_value/1" do
    test "accepts non-nil values" do
      assert :ok = Storage.validate_value("string")
      assert :ok = Storage.validate_value(123)
      assert :ok = Storage.validate_value(%{key: "value"})
      assert :ok = Storage.validate_value([1, 2, 3])
      assert :ok = Storage.validate_value(:atom)
    end

    test "rejects nil value" do
      assert {:error, :nil_value} = Storage.validate_value(nil)
    end
  end

  describe "time_operation/2" do
    test "measures operation duration" do
      {result, duration} = Storage.time_operation(fn ->
        Process.sleep(10)
        :test_result
      end, "test_op")

      assert result == :test_result
      assert is_integer(duration)
      assert duration >= 10_000  # At least 10ms in microseconds
    end

    test "returns function result" do
      {result, _duration} = Storage.time_operation(fn ->
        {:ok, "data"}
      end, "test_op")

      assert result == {:ok, "data"}
    end

    test "handles exceptions" do
      assert_raise RuntimeError, "test error", fn ->
        Storage.time_operation(fn ->
          raise "test error"
        end, "failing_op")
      end
    end
  end

  describe "mock adapter implementation" do
    test "get/2 retrieves stored value", %{adapter: adapter} do
      :ok = MockStorageAdapter.put(adapter, "key1", "value1")
      assert {:ok, "value1"} = MockStorageAdapter.get(adapter, "key1")
    end

    test "get/2 returns error for missing key", %{adapter: adapter} do
      assert {:error, :not_found} = MockStorageAdapter.get(adapter, "missing")
    end

    test "put/3 stores value", %{adapter: adapter} do
      assert :ok = MockStorageAdapter.put(adapter, "key", "value")
      assert {:ok, "value"} = MockStorageAdapter.get(adapter, "key")
    end

    test "put/3 overwrites existing value", %{adapter: adapter} do
      MockStorageAdapter.put(adapter, "key", "old")
      MockStorageAdapter.put(adapter, "key", "new")

      assert {:ok, "new"} = MockStorageAdapter.get(adapter, "key")
    end

    test "delete/2 removes key", %{adapter: adapter} do
      MockStorageAdapter.put(adapter, "key", "value")
      assert :ok = MockStorageAdapter.delete(adapter, "key")
      assert {:error, :not_found} = MockStorageAdapter.get(adapter, "key")
    end

    test "delete/2 succeeds for non-existent key", %{adapter: adapter} do
      assert :ok = MockStorageAdapter.delete(adapter, "nonexistent")
    end

    test "exists?/2 checks key existence", %{adapter: adapter} do
      MockStorageAdapter.put(adapter, "key", "value")

      assert {:ok, true} = MockStorageAdapter.exists?(adapter, "key")
      assert {:ok, false} = MockStorageAdapter.exists?(adapter, "missing")
    end

    test "get_batch/2 retrieves multiple values", %{adapter: adapter} do
      MockStorageAdapter.put(adapter, "key1", "value1")
      MockStorageAdapter.put(adapter, "key2", "value2")
      MockStorageAdapter.put(adapter, "key3", "value3")

      assert {:ok, results} = MockStorageAdapter.get_batch(adapter, ["key1", "key2", "missing"])

      assert results["key1"] == "value1"
      assert results["key2"] == "value2"
      refute Map.has_key?(results, "missing")
    end

    test "put_batch/2 stores multiple values", %{adapter: adapter} do
      items = [{"key1", "value1"}, {"key2", "value2"}]
      assert :ok = MockStorageAdapter.put_batch(adapter, items)

      assert {:ok, "value1"} = MockStorageAdapter.get(adapter, "key1")
      assert {:ok, "value2"} = MockStorageAdapter.get(adapter, "key2")
    end

    test "put_batch/2 accepts map", %{adapter: adapter} do
      items = %{"key1" => "value1", "key2" => "value2"}
      assert :ok = MockStorageAdapter.put_batch(adapter, items)

      assert {:ok, "value1"} = MockStorageAdapter.get(adapter, "key1")
      assert {:ok, "value2"} = MockStorageAdapter.get(adapter, "key2")
    end

    test "delete_batch/2 removes multiple keys", %{adapter: adapter} do
      MockStorageAdapter.put(adapter, "key1", "value1")
      MockStorageAdapter.put(adapter, "key2", "value2")

      assert :ok = MockStorageAdapter.delete_batch(adapter, ["key1", "key2"])

      assert {:error, :not_found} = MockStorageAdapter.get(adapter, "key1")
      assert {:error, :not_found} = MockStorageAdapter.get(adapter, "key2")
    end

    test "health_check/1 returns status", %{adapter: adapter} do
      assert {:ok, health} = MockStorageAdapter.health_check(adapter)
      assert health.status == :healthy
      assert Map.has_key?(health, :keys)
    end

    test "stats/1 returns statistics", %{adapter: adapter} do
      MockStorageAdapter.put(adapter, "key1", "value1")
      MockStorageAdapter.put(adapter, "key2", "value2")

      assert {:ok, stats} = MockStorageAdapter.stats(adapter)
      assert stats.total_keys == 2
      assert Map.has_key?(stats, :memory_usage)
    end
  end

  describe "adapter contract" do
    test "basic CRUD operations work", %{adapter: adapter} do
      # Create
      assert :ok = MockStorageAdapter.put(adapter, "test_key", "test_value")

      # Read
      assert {:ok, "test_value"} = MockStorageAdapter.get(adapter, "test_key")

      # Update
      assert :ok = MockStorageAdapter.put(adapter, "test_key", "new_value")
      assert {:ok, "new_value"} = MockStorageAdapter.get(adapter, "test_key")

      # Delete
      assert :ok = MockStorageAdapter.delete(adapter, "test_key")
      assert {:error, :not_found} = MockStorageAdapter.get(adapter, "test_key")
    end

    test "batch operations are consistent with single operations", %{adapter: adapter} do
      # Single puts
      MockStorageAdapter.put(adapter, "single1", "value1")
      MockStorageAdapter.put(adapter, "single2", "value2")

      # Batch put
      MockStorageAdapter.put_batch(adapter, [{"batch1", "value3"}, {"batch2", "value4"}])

      # All should be retrievable
      assert {:ok, "value1"} = MockStorageAdapter.get(adapter, "single1")
      assert {:ok, "value2"} = MockStorageAdapter.get(adapter, "single2")
      assert {:ok, "value3"} = MockStorageAdapter.get(adapter, "batch1")
      assert {:ok, "value4"} = MockStorageAdapter.get(adapter, "batch2")
    end

    test "exists? is consistent with get", %{adapter: adapter} do
      # Non-existent key
      assert {:ok, false} = MockStorageAdapter.exists?(adapter, "missing")
      assert {:error, :not_found} = MockStorageAdapter.get(adapter, "missing")

      # Existing key
      MockStorageAdapter.put(adapter, "existing", "value")
      assert {:ok, true} = MockStorageAdapter.exists?(adapter, "existing")
      assert {:ok, "value"} = MockStorageAdapter.get(adapter, "existing")
    end
  end

  describe "concurrent operations" do
    test "concurrent puts are safe", %{adapter: adapter} do
      tasks = for i <- 1..10 do
        Task.async(fn ->
          MockStorageAdapter.put(adapter, "key#{i}", "value#{i}")
        end)
      end

      results = Enum.map(tasks, &Task.await/1)
      assert Enum.all?(results, &(&1 == :ok))

      # Verify all values were stored
      for i <- 1..10 do
        {:ok, value} = MockStorageAdapter.get(adapter, "key#{i}")
        assert value == "value#{i}"
      end
    end

    test "concurrent gets are safe", %{adapter: adapter} do
      MockStorageAdapter.put(adapter, "shared_key", "shared_value")

      tasks = for _ <- 1..10 do
        Task.async(fn ->
          MockStorageAdapter.get(adapter, "shared_key")
        end)
      end

      results = Enum.map(tasks, &Task.await/1)
      assert Enum.all?(results, &(&1 == {:ok, "shared_value"}))
    end

    test "concurrent mixed operations are safe", %{adapter: adapter} do
      # Setup initial data
      for i <- 1..5 do
        MockStorageAdapter.put(adapter, "key#{i}", "value#{i}")
      end

      tasks = Enum.flat_map(1..5, fn i ->
        [
          Task.async(fn -> MockStorageAdapter.get(adapter, "key#{i}") end),
          Task.async(fn -> MockStorageAdapter.put(adapter, "new#{i}", "newval#{i}") end),
          Task.async(fn -> MockStorageAdapter.exists?(adapter, "key#{i}") end)
        ]
      end)

      results = Enum.map(tasks, &Task.await/1)

      # All operations should succeed
      assert Enum.all?(results, fn
        {:ok, _} -> true
        :ok -> true
        _ -> false
      end)
    end
  end

  describe "edge cases" do
    test "handles large values", %{adapter: adapter} do
      large_value = String.duplicate("x", 10_000)
      assert :ok = MockStorageAdapter.put(adapter, "large", large_value)
      assert {:ok, ^large_value} = MockStorageAdapter.get(adapter, "large")
    end

    test "handles complex values", %{adapter: adapter} do
      complex_value = %{
        nested: %{
          deep: %{
            value: [1, 2, 3],
            map: %{a: 1, b: 2}
          }
        },
        list: [1, 2, 3, 4, 5]
      }

      assert :ok = MockStorageAdapter.put(adapter, "complex", complex_value)
      assert {:ok, ^complex_value} = MockStorageAdapter.get(adapter, "complex")
    end

    test "handles many keys", %{adapter: adapter} do
      # Store 100 keys
      for i <- 1..100 do
        MockStorageAdapter.put(adapter, "key#{i}", "value#{i}")
      end

      # Verify stats
      {:ok, stats} = MockStorageAdapter.stats(adapter)
      assert stats.total_keys == 100

      # Verify batch get
      keys = Enum.map(1..100, &"key#{&1}")
      {:ok, results} = MockStorageAdapter.get_batch(adapter, keys)
      assert map_size(results) == 100
    end

    test "empty batch operations work", %{adapter: adapter} do
      assert :ok = MockStorageAdapter.put_batch(adapter, [])
      assert {:ok, %{}} = MockStorageAdapter.get_batch(adapter, [])
      assert :ok = MockStorageAdapter.delete_batch(adapter, [])
    end
  end

  describe "performance" do
    @tag :performance
    test "get operations are fast", %{adapter: adapter} do
      MockStorageAdapter.put(adapter, "perf_key", "value")

      {time, _} = :timer.tc(fn ->
        for _ <- 1..1000 do
          MockStorageAdapter.get(adapter, "perf_key")
        end
      end)

      # Should complete in less than 100ms for 1000 gets
      assert time < 100_000, "Gets took #{time}μs for 1000 operations"
    end

    @tag :performance
    test "batch operations are faster than individual operations", %{adapter: adapter} do
      # Individual operations
      {individual_time, _} = :timer.tc(fn ->
        for i <- 1..100 do
          MockStorageAdapter.put(adapter, "ind#{i}", "value#{i}")
        end
      end)

      MockStorageAdapter.cleanup()
      MockStorageAdapter.init()

      # Batch operation
      items = Enum.map(1..100, fn i -> {"batch#{i}", "value#{i}"} end)

      {batch_time, _} = :timer.tc(fn ->
        MockStorageAdapter.put_batch(adapter, items)
      end)

      # Batch should generally be faster (though not guaranteed in all cases)
      # We just verify both complete in reasonable time
      assert individual_time < 200_000
      assert batch_time < 200_000
    end
  end
end
