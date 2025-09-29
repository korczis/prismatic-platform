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
end
