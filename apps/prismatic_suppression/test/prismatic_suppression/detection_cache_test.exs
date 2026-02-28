defmodule PrismaticSuppression.DetectionCacheTest do
  use ExUnit.Case, async: true

  alias PrismaticSuppression.DetectionCache

  setup do
    # Ensure ETS tables exist
    for table <- [
          :prismatic_suppression_detection_cache,
          :prismatic_suppression_detection_cache_meta
        ] do
      if :ets.whereis(table) == :undefined do
        :ets.new(table, [:named_table, :public, :set])
      end
    end

    # Clear any existing data to isolate tests
    :ets.delete_all_objects(:prismatic_suppression_detection_cache)
    :ets.delete_all_objects(:prismatic_suppression_detection_cache_meta)
    :ok
  end

  # ---------------------------------------------------------------------------
  # put/3 and get/1
  # ---------------------------------------------------------------------------

  describe "put/3 and get/1" do
    test "stores and retrieves a value" do
      assert :ok = DetectionCache.put("key1", "value1")
      assert {:ok, "value1"} = DetectionCache.get("key1")
    end

    test "stores complex values" do
      value = %{data: [1, 2, 3], nested: %{a: :b}}
      assert :ok = DetectionCache.put(:complex, value)
      assert {:ok, ^value} = DetectionCache.get(:complex)
    end

    test "returns nil for non-existent key" do
      assert nil == DetectionCache.get("nonexistent")
    end

    test "overwrites existing key" do
      DetectionCache.put("k", "v1")
      DetectionCache.put("k", "v2")
      assert {:ok, "v2"} = DetectionCache.get("k")
    end

    test "stores with custom TTL" do
      assert :ok = DetectionCache.put("ttl_key", "val", ttl: 7200)
      assert {:ok, "val"} = DetectionCache.get("ttl_key")
    end
  end

  # ---------------------------------------------------------------------------
  # get/1 - TTL expiration
  # ---------------------------------------------------------------------------

  describe "get/1 with TTL" do
    test "returns nil for expired entries" do
      # Insert with 0 second TTL -- immediately expired
      now = DateTime.utc_now()
      past = DateTime.add(now, -10, :second)

      :ets.insert(
        :prismatic_suppression_detection_cache,
        {"expired_key", "value", past, 1}
      )

      assert nil == DetectionCache.get("expired_key")
    end
  end

  # ---------------------------------------------------------------------------
  # delete/1
  # ---------------------------------------------------------------------------

  describe "delete/1" do
    test "removes an existing key" do
      DetectionCache.put("del_key", "val")
      assert {:ok, "val"} = DetectionCache.get("del_key")

      assert :ok = DetectionCache.delete("del_key")
      assert nil == DetectionCache.get("del_key")
    end

    test "succeeds even when key does not exist" do
      assert :ok = DetectionCache.delete("ghost")
    end
  end

  # ---------------------------------------------------------------------------
  # clear/0
  # ---------------------------------------------------------------------------

  describe "clear/0" do
    test "removes all entries" do
      DetectionCache.put("a", 1)
      DetectionCache.put("b", 2)
      DetectionCache.put("c", 3)

      assert :ok = DetectionCache.clear()
      assert nil == DetectionCache.get("a")
      assert nil == DetectionCache.get("b")
      assert nil == DetectionCache.get("c")
    end
  end

  # ---------------------------------------------------------------------------
  # exists?/1
  # ---------------------------------------------------------------------------

  describe "exists?/1" do
    test "returns true for existing key" do
      DetectionCache.put("exists_key", "val")
      assert DetectionCache.exists?("exists_key") == true
    end

    test "returns false for non-existent key" do
      assert DetectionCache.exists?("nope") == false
    end

    test "returns false for expired key" do
      past = DateTime.add(DateTime.utc_now(), -100, :second)

      :ets.insert(
        :prismatic_suppression_detection_cache,
        {"exp_key", "val", past, 1}
      )

      assert DetectionCache.exists?("exp_key") == false
    end
  end

  # ---------------------------------------------------------------------------
  # fetch/3
  # ---------------------------------------------------------------------------

  describe "fetch/3" do
    test "returns cached value without computing" do
      DetectionCache.put("fetch_key", 42)
      result = DetectionCache.fetch("fetch_key", fn -> 99 end)
      assert result == 42
    end

    test "computes and caches when key is missing" do
      result = DetectionCache.fetch("new_fetch", fn -> 123 end)
      assert result == 123
      assert {:ok, 123} = DetectionCache.get("new_fetch")
    end

    test "passes options to put" do
      result = DetectionCache.fetch("ttl_fetch", fn -> "val" end, ttl: 7200)
      assert result == "val"
    end
  end

  # ---------------------------------------------------------------------------
  # stats/0
  # ---------------------------------------------------------------------------

  describe "stats/0" do
    test "returns expected keys" do
      stats = DetectionCache.stats()
      assert Map.has_key?(stats, :entries)
      assert Map.has_key?(stats, :max_entries)
      assert Map.has_key?(stats, :memory_bytes)
      assert Map.has_key?(stats, :memory_mb)
      assert Map.has_key?(stats, :total_accesses)
      assert Map.has_key?(stats, :hit_rate)
      assert Map.has_key?(stats, :default_ttl_seconds)
    end

    test "entries count reflects stored items" do
      DetectionCache.put("s1", "v1")
      DetectionCache.put("s2", "v2")
      stats = DetectionCache.stats()
      assert stats.entries >= 2
    end

    test "memory values are non-negative" do
      stats = DetectionCache.stats()
      assert stats.memory_bytes >= 0
      assert stats.memory_mb >= 0.0
    end

    test "hit_rate is a float" do
      stats = DetectionCache.stats()
      assert is_float(stats.hit_rate)
    end
  end
end
