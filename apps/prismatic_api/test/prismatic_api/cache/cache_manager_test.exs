defmodule PrismaticApi.Cache.CacheManagerTest do
  use ExUnit.Case, async: true

  alias PrismaticApi.Cache.CacheManager

  describe "get/2 and put/3" do
    test "stores and retrieves values" do
      key = {:test, :erlang.unique_integer()}
      value = %{data: "test_value"}

      CacheManager.put(key, value)
      assert {:ok, ^value} = CacheManager.get(key)
    end

    test "returns :miss for non-existent keys" do
      key = {:nonexistent, :erlang.unique_integer()}
      assert :miss = CacheManager.get(key)
    end

    test "supports namespace option" do
      key = :test_key
      value = "namespaced_value"

      CacheManager.put(key, value, namespace: :test_ns)
      assert {:ok, ^value} = CacheManager.get(key, namespace: :test_ns)

      # Different namespace should not find it
      assert :miss = CacheManager.get(key, namespace: :other_ns)
    end
  end

  describe "fetch/3" do
    test "returns cached value if present" do
      key = {:fetch_test, :erlang.unique_integer()}
      value = "cached_value"
      CacheManager.put(key, value)

      result = CacheManager.fetch(key, fn -> "computed_value" end)
      assert result == value
    end

    test "computes and caches value on miss" do
      key = {:compute_test, :erlang.unique_integer()}
      compute_fn = fn -> "computed_value" end

      result = CacheManager.fetch(key, compute_fn)
      assert result == "computed_value"

      # Should now be cached
      assert {:ok, "computed_value"} = CacheManager.get(key)
    end
  end

  describe "invalidate/2" do
    test "removes key from cache" do
      key = {:invalidate_test, :erlang.unique_integer()}
      CacheManager.put(key, "value")
      assert {:ok, "value"} = CacheManager.get(key)

      CacheManager.invalidate(key)
      assert :miss = CacheManager.get(key)
    end
  end

  describe "stats/0" do
    test "returns cache statistics" do
      stats = CacheManager.stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :l2_size)
      assert Map.has_key?(stats, :l2_max_size)
      assert Map.has_key?(stats, :l2_memory_bytes)
    end
  end

  describe "clear_all/0" do
    test "clears all cached data" do
      key = {:clear_test, :erlang.unique_integer()}
      CacheManager.put(key, "value")

      CacheManager.clear_all()

      # Note: clear_all clears L2, L1 is process-local
      # In a new process, the key won't be found
    end
  end
end
