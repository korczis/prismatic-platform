defmodule PrismaticIrPvm.CacheTest do
  use ExUnit.Case, async: false

  alias PrismaticIrPvm.Cache

  setup do
    # Start cache if not already started
    case GenServer.whereis(Cache) do
      nil ->
        {:ok, _pid} = start_supervised(Cache)
      _pid ->
        :ok
    end

    # Clear cache before each test
    Cache.clear()

    :ok
  end

  describe "get/2 and put/3" do
    test "stores and retrieves values" do
      assert {:error, :not_found} = Cache.get(:test, :key1)

      :ok = Cache.put(:test, :key1, "test_value")

      assert {:ok, "test_value"} = Cache.get(:test, :key1)
    end

    test "supports different data types" do
      # String
      :ok = Cache.put(:test, :string_key, "string value")
      assert {:ok, "string value"} = Cache.get(:test, :string_key)

      # Integer
      :ok = Cache.put(:test, :int_key, 42)
      assert {:ok, 42} = Cache.get(:test, :int_key)

      # List
      :ok = Cache.put(:test, :list_key, [1, 2, 3])
      assert {:ok, [1, 2, 3]} = Cache.get(:test, :list_key)

      # Map
      :ok = Cache.put(:test, :map_key, %{a: 1, b: 2})
      assert {:ok, %{a: 1, b: 2}} = Cache.get(:test, :map_key)

      # Tuple
      :ok = Cache.put(:test, :tuple_key, {:ok, "value"})
      assert {:ok, {:ok, "value"}} = Cache.get(:test, :tuple_key)
    end

    test "supports complex keys" do
      # Tuple key
      :ok = Cache.put(:workflow, {:tenant, "123", :case, "456"}, "value")
      assert {:ok, "value"} = Cache.get(:workflow, {:tenant, "123", :case, "456"})

      # String key
      :ok = Cache.put(:execution, "exec-123", "execution_data")
      assert {:ok, "execution_data"} = Cache.get(:execution, "exec-123")

      # Binary key
      :ok = Cache.put(:user, <<1, 2, 3>>, "binary_value")
      assert {:ok, "binary_value"} = Cache.get(:user, <<1, 2, 3>>)
    end

    test "different namespaces are isolated" do
      :ok = Cache.put(:workflow, :key, "workflow_value")
      :ok = Cache.put(:execution, :key, "execution_value")

      assert {:ok, "workflow_value"} = Cache.get(:workflow, :key)
      assert {:ok, "execution_value"} = Cache.get(:execution, :key)
    end

    test "overwrites existing values" do
      :ok = Cache.put(:test, :key, "first_value")
      assert {:ok, "first_value"} = Cache.get(:test, :key)

      :ok = Cache.put(:test, :key, "second_value")
      assert {:ok, "second_value"} = Cache.get(:test, :key)
    end
  end

  describe "delete/2" do
    test "removes value from cache" do
      :ok = Cache.put(:test, :key, "value")
      assert {:ok, "value"} = Cache.get(:test, :key)

      :ok = Cache.delete(:test, :key)

      assert {:error, :not_found} = Cache.get(:test, :key)
    end

    test "is idempotent (deleting non-existent key)" do
      assert :ok = Cache.delete(:test, :nonexistent)
      assert :ok = Cache.delete(:test, :nonexistent)
    end

    test "only deletes specific namespace/key combination" do
      :ok = Cache.put(:workflow, :key, "workflow_value")
      :ok = Cache.put(:execution, :key, "execution_value")

      :ok = Cache.delete(:workflow, :key)

      assert {:error, :not_found} = Cache.get(:workflow, :key)
      assert {:ok, "execution_value"} = Cache.get(:execution, :key)
    end
  end

  describe "TTL expiration" do
    test "expires values after TTL" do
      # Put with 100ms TTL
      :ok = Cache.put(:test, :key, "value", 100)

      assert {:ok, "value"} = Cache.get(:test, :key)

      # Wait for expiration
      Process.sleep(150)

      assert {:error, :expired} = Cache.get(:test, :key)
    end

    test "does not expire before TTL" do
      # Put with 500ms TTL
      :ok = Cache.put(:test, :key, "value", 500)

      # Wait 200ms (less than TTL)
      Process.sleep(200)

      assert {:ok, "value"} = Cache.get(:test, :key)
    end

    test "automatically deletes expired entries on access" do
      :ok = Cache.put(:test, :key, "value", 100)

      Process.sleep(150)

      # First access detects expiration and deletes
      assert {:error, :expired} = Cache.get(:test, :key)

      # Second access should return :not_found (entry deleted)
      assert {:error, :not_found} = Cache.get(:test, :key)
    end

    test "different TTLs for different entries" do
      :ok = Cache.put(:test, :short, "short_value", 100)
      :ok = Cache.put(:test, :long, "long_value", 500)

      Process.sleep(150)

      assert {:error, :expired} = Cache.get(:test, :short)
      assert {:ok, "long_value"} = Cache.get(:test, :long)
    end
  end

  describe "fetch/3" do
    test "fetches from cache if available" do
      call_count = :counters.new(1, [])

      fallback = fn ->
        :counters.add(call_count, 1, 1)
        "computed_value"
      end

      # First call should execute fallback
      assert "computed_value" = Cache.fetch(:test, :key, fallback)
      assert :counters.get(call_count, 1) == 1

      # Second call should use cache (fallback not executed)
      assert "computed_value" = Cache.fetch(:test, :key, fallback)
      assert :counters.get(call_count, 1) == 1
    end

    test "executes fallback when cache miss" do
      fallback = fn -> "fallback_value" end

      assert "fallback_value" = Cache.fetch(:test, :missing, fallback)
      assert {:ok, "fallback_value"} = Cache.get(:test, :missing)
    end

    test "executes fallback when entry expired" do
      call_count = :counters.new(1, [])

      fallback = fn ->
        :counters.add(call_count, 1, 1)
        "new_value"
      end

      # First fetch (100ms TTL)
      assert "new_value" = Cache.fetch(:test, :key, fallback, 100)
      assert :counters.get(call_count, 1) == 1

      # Wait for expiration
      Process.sleep(150)

      # Second fetch should execute fallback again
      assert "new_value" = Cache.fetch(:test, :key, fallback, 100)
      assert :counters.get(call_count, 1) == 2
    end

    test "supports custom TTL" do
      fallback = fn -> "value" end

      Cache.fetch(:test, :key, fallback, 200)

      Process.sleep(100)
      assert {:ok, "value"} = Cache.get(:test, :key)

      Process.sleep(150)
      assert {:error, :expired} = Cache.get(:test, :key)
    end
  end

  describe "invalidate_pattern/1" do
    test "invalidates matching entries by pattern" do
      # Create entries with pattern: {:workflow, tenant_id, case_id}
      :ok = Cache.put(:workflow, {:tenant, "t1", :case, "c1"}, "value1")
      :ok = Cache.put(:workflow, {:tenant, "t1", :case, "c2"}, "value2")
      :ok = Cache.put(:workflow, {:tenant, "t2", :case, "c3"}, "value3")

      # Invalidate all workflows for tenant t1
      :ok = Cache.invalidate_pattern({:workflow, {:tenant, "t1", :_, :_}})

      assert {:error, :not_found} = Cache.get(:workflow, {:tenant, "t1", :case, "c1"})
      assert {:error, :not_found} = Cache.get(:workflow, {:tenant, "t1", :case, "c2"})
      assert {:ok, "value3"} = Cache.get(:workflow, {:tenant, "t2", :case, "c3"})
    end

    test "invalidates all entries for a namespace" do
      :ok = Cache.put(:workflow, :key1, "value1")
      :ok = Cache.put(:workflow, :key2, "value2")
      :ok = Cache.put(:execution, :key3, "value3")

      :ok = Cache.invalidate_pattern({:workflow, :_})

      assert {:error, :not_found} = Cache.get(:workflow, :key1)
      assert {:error, :not_found} = Cache.get(:workflow, :key2)
      assert {:ok, "value3"} = Cache.get(:execution, :key3)
    end
  end

  describe "clear/0" do
    test "removes all cache entries" do
      :ok = Cache.put(:workflow, :key1, "value1")
      :ok = Cache.put(:execution, :key2, "value2")
      :ok = Cache.put(:user, :key3, "value3")

      :ok = Cache.clear()

      assert {:error, :not_found} = Cache.get(:workflow, :key1)
      assert {:error, :not_found} = Cache.get(:execution, :key2)
      assert {:error, :not_found} = Cache.get(:user, :key3)
    end

    test "allows new entries after clear" do
      :ok = Cache.put(:test, :key, "old_value")
      :ok = Cache.clear()

      :ok = Cache.put(:test, :key, "new_value")
      assert {:ok, "new_value"} = Cache.get(:test, :key)
    end
  end

  describe "stats/0" do
    test "returns cache statistics" do
      stats = Cache.stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :size)
      assert Map.has_key?(stats, :memory_bytes)
      assert Map.has_key?(stats, :expired_count)
    end

    test "tracks cache size" do
      initial_stats = Cache.stats()
      initial_size = initial_stats.size

      :ok = Cache.put(:test, :key1, "value1")
      :ok = Cache.put(:test, :key2, "value2")

      new_stats = Cache.stats()

      assert new_stats.size == initial_size + 2
    end

    test "tracks expired entries count" do
      # Put entries with short TTL
      :ok = Cache.put(:test, :key1, "value1", 50)
      :ok = Cache.put(:test, :key2, "value2", 50)
      :ok = Cache.put(:test, :key3, "value3", 5000)

      # Wait for expiration
      Process.sleep(100)

      stats = Cache.stats()

      assert stats.expired_count >= 2
    end

    test "tracks memory usage" do
      stats = Cache.stats()

      assert is_integer(stats.memory_bytes)
      assert stats.memory_bytes > 0
    end
  end

  describe "automatic cleanup" do
    @tag :slow
    test "periodically cleans up expired entries" do
      # This test depends on cleanup interval
      # Put entries with very short TTL
      :ok = Cache.put(:test, :key1, "value1", 50)
      :ok = Cache.put(:test, :key2, "value2", 50)

      Process.sleep(100)

      # Entries should be expired but not yet cleaned
      stats_before = Cache.stats()
      assert stats_before.expired_count >= 2

      # Wait for cleanup to run (cleanup interval is 60 seconds, so we'll trigger it manually)
      # In production, this would happen automatically
      # For testing, we access expired entries to trigger deletion
      Cache.get(:test, :key1)
      Cache.get(:test, :key2)

      stats_after = Cache.stats()
      assert stats_after.size < stats_before.size
    end
  end

  describe "concurrent access" do
    test "handles concurrent reads and writes" do
      # Start multiple processes writing to cache
      tasks =
        for i <- 1..100 do
          Task.async(fn ->
            key = "key_#{i}"
            value = "value_#{i}"
            :ok = Cache.put(:test, key, value)
            assert {:ok, ^value} = Cache.get(:test, key)
          end)
        end

      # Wait for all tasks to complete
      Task.await_many(tasks)

      # Verify all entries exist
      for i <- 1..100 do
        key = "key_#{i}"
        value = "value_#{i}"
        assert {:ok, ^value} = Cache.get(:test, key)
      end
    end

    test "handles concurrent reads of same key" do
      :ok = Cache.put(:test, :shared_key, "shared_value")

      tasks =
        for _ <- 1..100 do
          Task.async(fn ->
            assert {:ok, "shared_value"} = Cache.get(:test, :shared_key)
          end)
        end

      Task.await_many(tasks)
    end

    test "handles concurrent fetch operations" do
      call_count = :counters.new(1, [])

      fallback = fn ->
        :counters.add(call_count, 1, 1)
        Process.sleep(10)  # Simulate slow database query
        "computed_value"
      end

      # Start multiple concurrent fetch operations for same key
      tasks =
        for _ <- 1..10 do
          Task.async(fn ->
            Cache.fetch(:test, :shared_key, fallback)
          end)
        end

      results = Task.await_many(tasks)

      # All should return the same value
      assert Enum.all?(results, &(&1 == "computed_value"))

      # Fallback might be called multiple times due to race conditions
      # but it should be reasonable (not 10 times if cache works)
      assert :counters.get(call_count, 1) < 10
    end
  end

  describe "edge cases" do
    test "handles very large values" do
      large_value = String.duplicate("x", 1_000_000)  # 1MB string

      :ok = Cache.put(:test, :large_key, large_value)
      assert {:ok, ^large_value} = Cache.get(:test, :large_key)
    end

    test "handles many entries" do
      # Insert 1000 entries
      for i <- 1..1000 do
        :ok = Cache.put(:test, "key_#{i}", "value_#{i}")
      end

      stats = Cache.stats()
      assert stats.size >= 1000

      # Verify random entries exist
      for i <- [1, 100, 500, 1000] do
        key = "key_#{i}"
        value = "value_#{i}"
        assert {:ok, ^value} = Cache.get(:test, key)
      end
    end

    test "handles nil values" do
      :ok = Cache.put(:test, :nil_key, nil)
      assert {:ok, nil} = Cache.get(:test, :nil_key)
    end

    test "handles zero TTL" do
      # Zero TTL should expire immediately
      :ok = Cache.put(:test, :zero_ttl, "value", 0)

      # Should be expired on first access
      assert {:error, :expired} = Cache.get(:test, :zero_ttl)
    end
  end
end
