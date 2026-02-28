defmodule PrismaticWeb.Redis.CacheTest do
  use ExUnit.Case, async: false

  alias PrismaticWeb.Redis.Cache

  @moduletag :redis

  setup do
    # Flush test namespace before each test
    if Cache.delete_pattern("*", namespace: "test_cache") == :ok do
      :ok
    end

    :ok
  end

  describe "basic operations" do
    test "put and get value" do
      key = "test_key_#{:rand.uniform(10_000)}"
      value = %{data: "test_value", number: 123}

      assert :ok = Cache.put(key, value, namespace: "test_cache", ttl: 60)
      assert {:ok, ^value} = Cache.get(key, namespace: "test_cache")
    end

    test "get non-existent key returns nil" do
      key = "nonexistent_#{:rand.uniform(10_000)}"
      assert {:ok, nil} = Cache.get(key, namespace: "test_cache")
    end

    test "put with TTL expires after time" do
      key = "expiring_key_#{:rand.uniform(10_000)}"
      value = "expires soon"

      assert :ok = Cache.put(key, value, namespace: "test_cache", ttl: 1)
      assert {:ok, ^value} = Cache.get(key, namespace: "test_cache")

      # Wait for expiration
      # Removed: # Removed: Process.sleep(1100) - ARCHER SUPREME elimination - ARCHER SUPREME elimination
      assert {:ok, nil} = Cache.get(key, namespace: "test_cache")
    end

    test "put with infinite TTL does not expire" do
      key = "permanent_#{:rand.uniform(10_000)}"
      value = "stays forever"

      assert :ok = Cache.put(key, value, namespace: "test_cache", ttl: :infinity)
      assert {:ok, ^value} = Cache.get(key, namespace: "test_cache")
    end

    test "delete removes key" do
      key = "delete_me_#{:rand.uniform(10_000)}"
      value = "will be deleted"

      assert :ok = Cache.put(key, value, namespace: "test_cache")
      assert {:ok, ^value} = Cache.get(key, namespace: "test_cache")

      assert :ok = Cache.delete(key, namespace: "test_cache")
      assert {:ok, nil} = Cache.get(key, namespace: "test_cache")
    end

    test "delete non-existent key succeeds" do
      key = "never_existed_#{:rand.uniform(10_000)}"
      assert :ok = Cache.delete(key, namespace: "test_cache")
    end

    test "exists? returns true for existing key" do
      key = "exists_#{:rand.uniform(10_000)}"
      value = "i exist"

      assert :ok = Cache.put(key, value, namespace: "test_cache")
      assert Cache.exists?(key, namespace: "test_cache") == true
    end

    test "exists? returns false for non-existent key" do
      key = "does_not_exist_#{:rand.uniform(10_000)}"
      assert Cache.exists?(key, namespace: "test_cache") == false
    end
  end

  describe "fetch operation" do
    test "fetch returns cached value on hit" do
      key = "fetch_hit_#{:rand.uniform(10_000)}"
      cached_value = "cached"

      assert :ok = Cache.put(key, cached_value, namespace: "test_cache")

      compute_called = ref = make_ref()

      {:ok, result} =
        Cache.fetch(
          key,
          fn ->
            send(self(), {compute_called, :should_not_be_called})
            "computed"
          end,
          namespace: "test_cache"
        )

      assert result == cached_value
      refute_received {^compute_called, :should_not_be_called}
    end

    test "fetch computes and caches on miss" do
      key = "fetch_miss_#{:rand.uniform(10_000)}"
      computed_value = "computed"

      {:ok, result} = Cache.fetch(key, fn -> computed_value end, namespace: "test_cache")

      assert result == computed_value
      assert {:ok, ^computed_value} = Cache.get(key, namespace: "test_cache")
    end
  end

  describe "atomic operations" do
    test "increment starts at 1 for new key" do
      key = "counter_new_#{:rand.uniform(10_000)}"
      assert {:ok, 1} = Cache.increment(key, namespace: "test_cache")
    end

    test "increment adds to existing counter" do
      key = "counter_existing_#{:rand.uniform(10_000)}"

      assert {:ok, 1} = Cache.increment(key, namespace: "test_cache")
      assert {:ok, 2} = Cache.increment(key, namespace: "test_cache")
      assert {:ok, 3} = Cache.increment(key, namespace: "test_cache")
    end

    test "increment by custom amount" do
      key = "counter_custom_#{:rand.uniform(10_000)}"

      assert {:ok, 5} = Cache.increment(key, by: 5, namespace: "test_cache")
      assert {:ok, 15} = Cache.increment(key, by: 10, namespace: "test_cache")
    end

    test "increment with TTL expires" do
      key = "counter_ttl_#{:rand.uniform(10_000)}"

      assert {:ok, 1} = Cache.increment(key, ttl: 1, namespace: "test_cache")
      # Removed: # Removed: Process.sleep(1100) - ARCHER SUPREME elimination - ARCHER SUPREME elimination
      # Reset to 1
      assert {:ok, 1} = Cache.increment(key, ttl: 1, namespace: "test_cache")
    end

    test "decrement reduces counter" do
      key = "decrement_#{:rand.uniform(10_000)}"

      assert {:ok, 10} = Cache.increment(key, by: 10, namespace: "test_cache")
      assert {:ok, 9} = Cache.decrement(key, namespace: "test_cache")
      assert {:ok, 4} = Cache.decrement(key, by: 5, namespace: "test_cache")
    end

    test "decrement can go negative" do
      key = "decrement_negative_#{:rand.uniform(10_000)}"

      assert {:ok, -1} = Cache.decrement(key, namespace: "test_cache")
      assert {:ok, -6} = Cache.decrement(key, by: 5, namespace: "test_cache")
    end
  end

  describe "batch operations" do
    test "put_many stores multiple keys" do
      keys = %{
        "user:1" => %{name: "Alice", age: 30},
        "user:2" => %{name: "Bob", age: 25},
        "user:3" => %{name: "Charlie", age: 35}
      }

      assert :ok = Cache.put_many(keys, namespace: "test_cache")

      assert {:ok, %{name: "Alice", age: 30}} = Cache.get("user:1", namespace: "test_cache")
      assert {:ok, %{name: "Bob", age: 25}} = Cache.get("user:2", namespace: "test_cache")
      assert {:ok, %{name: "Charlie", age: 35}} = Cache.get("user:3", namespace: "test_cache")
    end

    test "get_many retrieves multiple keys" do
      # Setup
      Cache.put("item:a", "value_a", namespace: "test_cache")
      Cache.put("item:b", "value_b", namespace: "test_cache")
      Cache.put("item:c", "value_c", namespace: "test_cache")

      {:ok, results} = Cache.get_many(["item:a", "item:b", "item:c"], namespace: "test_cache")

      assert results == %{
               "item:a" => "value_a",
               "item:b" => "value_b",
               "item:c" => "value_c"
             }
    end

    test "get_many skips non-existent keys" do
      Cache.put("exists:1", "value1", namespace: "test_cache")
      Cache.put("exists:2", "value2", namespace: "test_cache")

      {:ok, results} = Cache.get_many(["exists:1", "nonexistent", "exists:2"], namespace: "test_cache")

      assert results == %{
               "exists:1" => "value1",
               "exists:2" => "value2"
             }
    end
  end

  describe "pattern deletion" do
    test "delete_pattern removes matching keys" do
      # Setup keys
      Cache.put("user:123:profile", "data1", namespace: "test_cache")
      Cache.put("user:123:settings", "data2", namespace: "test_cache")
      Cache.put("user:456:profile", "data3", namespace: "test_cache")

      # Delete user:123:* keys
      assert :ok = Cache.delete_pattern("user:123:*", namespace: "test_cache")

      # Verify deletions
      assert {:ok, nil} = Cache.get("user:123:profile", namespace: "test_cache")
      assert {:ok, nil} = Cache.get("user:123:settings", namespace: "test_cache")

      # Verify other keys remain
      assert {:ok, "data3"} = Cache.get("user:456:profile", namespace: "test_cache")
    end

    test "delete_pattern with wildcard removes all in namespace" do
      Cache.put("key1", "val1", namespace: "test_cache")
      Cache.put("key2", "val2", namespace: "test_cache")
      Cache.put("key3", "val3", namespace: "test_cache")

      assert :ok = Cache.delete_pattern("*", namespace: "test_cache")

      assert {:ok, nil} = Cache.get("key1", namespace: "test_cache")
      assert {:ok, nil} = Cache.get("key2", namespace: "test_cache")
      assert {:ok, nil} = Cache.get("key3", namespace: "test_cache")
    end
  end

  describe "namespace isolation" do
    test "different namespaces are isolated" do
      key = "shared_key"

      assert :ok = Cache.put(key, "value_ns1", namespace: "ns1")
      assert :ok = Cache.put(key, "value_ns2", namespace: "ns2")

      assert {:ok, "value_ns1"} = Cache.get(key, namespace: "ns1")
      assert {:ok, "value_ns2"} = Cache.get(key, namespace: "ns2")
    end

    test "delete in one namespace does not affect others" do
      key = "shared_key"

      Cache.put(key, "value1", namespace: "ns1")
      Cache.put(key, "value2", namespace: "ns2")

      Cache.delete(key, namespace: "ns1")

      assert {:ok, nil} = Cache.get(key, namespace: "ns1")
      assert {:ok, "value2"} = Cache.get(key, namespace: "ns2")
    end
  end

  describe "data types" do
    test "stores and retrieves strings" do
      assert :ok = Cache.put("str", "hello", namespace: "test_cache")
      assert {:ok, "hello"} = Cache.get("str", namespace: "test_cache")
    end

    test "stores and retrieves integers" do
      assert :ok = Cache.put("int", 42, namespace: "test_cache")
      assert {:ok, 42} = Cache.get("int", namespace: "test_cache")
    end

    test "stores and retrieves floats" do
      assert :ok = Cache.put("float", 3.14, namespace: "test_cache")
      assert {:ok, 3.14} = Cache.get("float", namespace: "test_cache")
    end

    test "stores and retrieves maps" do
      data = %{key: "value", nested: %{deep: true}}
      assert :ok = Cache.put("map", data, namespace: "test_cache")
      assert {:ok, ^data} = Cache.get("map", namespace: "test_cache")
    end

    test "stores and retrieves lists" do
      data = [1, 2, 3, "four", %{five: 5}]
      assert :ok = Cache.put("list", data, namespace: "test_cache")
      assert {:ok, ^data} = Cache.get("list", namespace: "test_cache")
    end

    test "stores and retrieves tuples" do
      data = {:ok, "result", 123}
      assert :ok = Cache.put("tuple", data, namespace: "test_cache")
      assert {:ok, ^data} = Cache.get("tuple", namespace: "test_cache")
    end

    test "stores and retrieves atoms" do
      data = :some_atom
      assert :ok = Cache.put("atom", data, namespace: "test_cache")
      assert {:ok, ^data} = Cache.get("atom", namespace: "test_cache")
    end

    test "stores and retrieves complex nested structures" do
      data = %{
        users: [
          %{id: 1, name: "Alice", tags: [:admin, :active]},
          %{id: 2, name: "Bob", tags: [:user]}
        ],
        metadata: {:version, 1, %{created_at: ~U[2024-01-01 00:00:00Z]}}
      }

      assert :ok = Cache.put("complex", data, namespace: "test_cache")
      assert {:ok, ^data} = Cache.get("complex", namespace: "test_cache")
    end
  end

  describe "edge cases" do
    test "handles empty string key" do
      assert :ok = Cache.put("", "value", namespace: "test_cache")
      assert {:ok, "value"} = Cache.get("", namespace: "test_cache")
    end

    test "handles very long keys" do
      long_key = String.duplicate("a", 1000)
      assert :ok = Cache.put(long_key, "value", namespace: "test_cache")
      assert {:ok, "value"} = Cache.get(long_key, namespace: "test_cache")
    end

    test "handles very large values" do
      large_value = %{data: String.duplicate("x", 100_000)}
      assert :ok = Cache.put("large", large_value, namespace: "test_cache")
      assert {:ok, ^large_value} = Cache.get("large", namespace: "test_cache")
    end

    test "handles nil value" do
      assert :ok = Cache.put("nil_val", nil, namespace: "test_cache")
      assert {:ok, nil} = Cache.get("nil_val", namespace: "test_cache")
    end

    test "handles empty map" do
      assert :ok = Cache.put("empty_map", %{}, namespace: "test_cache")
      assert {:ok, %{}} = Cache.get("empty_map", namespace: "test_cache")
    end

    test "handles empty list" do
      assert :ok = Cache.put("empty_list", [], namespace: "test_cache")
      assert {:ok, []} = Cache.get("empty_list", namespace: "test_cache")
    end
  end

  describe "concurrency" do
    test "concurrent increments are atomic" do
      key = "concurrent_counter_#{:rand.uniform(10_000)}"

      # Spawn 10 processes each incrementing 10 times
      tasks =
        for _ <- 1..10 do
          Task.async(fn ->
            for _ <- 1..10 do
              Cache.increment(key, namespace: "test_cache")
            end
          end)
        end

      # Wait for all tasks
      Enum.each(tasks, &Task.await/1)

      # Final count should be exactly 100
      {:ok, count} = Cache.get(key, namespace: "test_cache")
      assert count == 100
    end

    test "concurrent put/get operations are safe" do
      key = "concurrent_key_#{:rand.uniform(10_000)}"

      # One writer
      writer =
        Task.async(fn ->
          for i <- 1..100 do
            Cache.put(key, i, namespace: "test_cache")
          end
        end)

      # Multiple readers
      readers =
        for _ <- 1..5 do
          Task.async(fn ->
            for _ <- 1..100 do
              Cache.get(key, namespace: "test_cache")
            end
          end)
        end

      # All should complete without errors
      Task.await(writer)
      Enum.each(readers, &Task.await/1)
    end
  end
end
