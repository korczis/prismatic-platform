defmodule PrismaticOverride.PatternCacheTest do
  use ExUnit.Case, async: true

  alias PrismaticOverride.PatternCache

  setup do
    ensure_tables()
    clear_tables()
    :ok
  end

  defp ensure_tables do
    if :ets.whereis(:prismatic_override_pattern_cache) == :undefined do
      :ets.new(:prismatic_override_pattern_cache, [:named_table, :public, :set])
    end

    if :ets.whereis(:prismatic_override_pattern_cache_meta) == :undefined do
      :ets.new(:prismatic_override_pattern_cache_meta, [:named_table, :public, :set])
    end
  end

  defp clear_tables do
    :ets.delete_all_objects(:prismatic_override_pattern_cache)
    :ets.delete_all_objects(:prismatic_override_pattern_cache_meta)
  end

  describe "get/1" do
    test "returns nil for non-existent key" do
      assert nil == PatternCache.get(:nonexistent_key)
    end

    test "returns {:ok, value} for existing key" do
      PatternCache.put(:test_key, "test_value")
      assert {:ok, "test_value"} = PatternCache.get(:test_key)
    end

    test "returns nil for expired entry" do
      # Insert with 0 second TTL (immediately expired)
      PatternCache.put(:expired_key, "expired_value", ttl: 0)
      Process.sleep(10)

      assert nil == PatternCache.get(:expired_key)
    end

    test "updates access metadata on get" do
      PatternCache.put(:access_key, "value")

      # First access
      {:ok, _} = PatternCache.get(:access_key)
      Process.sleep(10)

      # Second access
      {:ok, _} = PatternCache.get(:access_key)

      [{:access_key, meta}] = :ets.lookup(:prismatic_override_pattern_cache_meta, :access_key)
      assert meta.access_count >= 2
    end

    test "supports string keys" do
      PatternCache.put("string_key", "string_value")
      assert {:ok, "string_value"} = PatternCache.get("string_key")
    end

    test "supports atom keys" do
      PatternCache.put(:atom_key, "atom_value")
      assert {:ok, "atom_value"} = PatternCache.get(:atom_key)
    end

    test "supports complex values" do
      complex_value = %{
        patterns: [:a, :b, :c],
        confidence: 0.95,
        nested: %{data: "test"}
      }

      PatternCache.put(:complex_key, complex_value)
      assert {:ok, ^complex_value} = PatternCache.get(:complex_key)
    end
  end

  describe "put/3" do
    test "stores key-value pair" do
      assert :ok = PatternCache.put(:put_test, "value")
      assert {:ok, "value"} = PatternCache.get(:put_test)
    end

    test "overwrites existing value" do
      PatternCache.put(:overwrite_key, "original")
      PatternCache.put(:overwrite_key, "updated")

      assert {:ok, "updated"} = PatternCache.get(:overwrite_key)
    end

    test "stores metadata with entry" do
      PatternCache.put(:meta_key, "value")

      [{:meta_key, meta}] = :ets.lookup(:prismatic_override_pattern_cache_meta, :meta_key)
      assert %DateTime{} = meta.inserted_at
      assert %DateTime{} = meta.last_accessed_at
      assert meta.access_count == 1
    end

    test "supports custom TTL" do
      PatternCache.put(:custom_ttl, "value", ttl: 3600)

      [{:custom_ttl, _value, _inserted_at, ttl}] =
        :ets.lookup(:prismatic_override_pattern_cache, :custom_ttl)

      assert ttl == 3600
    end

    test "uses default TTL when not specified" do
      PatternCache.put(:default_ttl, "value")

      [{:default_ttl, _value, _inserted_at, ttl}] =
        :ets.lookup(:prismatic_override_pattern_cache, :default_ttl)

      # Default is 1800 seconds (30 minutes)
      assert ttl == 1800
    end

    test "stores list values" do
      PatternCache.put(:list_key, [1, 2, 3])
      assert {:ok, [1, 2, 3]} = PatternCache.get(:list_key)
    end

    test "stores tuple values" do
      PatternCache.put(:tuple_key, {:ok, "result"})
      assert {:ok, {:ok, "result"}} = PatternCache.get(:tuple_key)
    end
  end

  describe "delete/1" do
    test "removes key from cache" do
      PatternCache.put(:delete_key, "to_delete")
      assert {:ok, "to_delete"} = PatternCache.get(:delete_key)

      assert :ok = PatternCache.delete(:delete_key)
      assert nil == PatternCache.get(:delete_key)
    end

    test "removes metadata for key" do
      PatternCache.put(:delete_meta, "value")
      PatternCache.delete(:delete_meta)

      assert [] = :ets.lookup(:prismatic_override_pattern_cache_meta, :delete_meta)
    end

    test "returns :ok for non-existent key" do
      assert :ok = PatternCache.delete(:never_existed)
    end
  end

  describe "clear/0" do
    test "removes all entries" do
      PatternCache.put(:clear_1, "value1")
      PatternCache.put(:clear_2, "value2")
      PatternCache.put(:clear_3, "value3")

      assert :ok = PatternCache.clear()
      assert nil == PatternCache.get(:clear_1)
      assert nil == PatternCache.get(:clear_2)
      assert nil == PatternCache.get(:clear_3)
    end

    test "clears metadata too" do
      PatternCache.put(:clear_meta, "value")
      PatternCache.clear()

      assert :ets.info(:prismatic_override_pattern_cache_meta, :size) == 0
    end

    test "returns :ok on empty cache" do
      assert :ok = PatternCache.clear()
    end
  end

  describe "stats/0" do
    test "returns stats map with expected keys" do
      stats = PatternCache.stats()

      assert Map.has_key?(stats, :entries)
      assert Map.has_key?(stats, :max_entries)
      assert Map.has_key?(stats, :memory_bytes)
      assert Map.has_key?(stats, :default_ttl_seconds)
    end

    test "reports correct entry count" do
      PatternCache.clear()
      assert PatternCache.stats().entries == 0

      PatternCache.put(:stat1, "v1")
      PatternCache.put(:stat2, "v2")

      stats = PatternCache.stats()
      assert stats.entries == 2
    end

    test "reports max_entries configuration" do
      stats = PatternCache.stats()
      assert stats.max_entries == 5_000
    end

    test "reports default_ttl_seconds configuration" do
      stats = PatternCache.stats()
      assert stats.default_ttl_seconds == 1800
    end

    test "reports memory usage as positive integer" do
      PatternCache.put(:mem_test, String.duplicate("data", 100))
      stats = PatternCache.stats()
      assert is_integer(stats.memory_bytes)
      assert stats.memory_bytes > 0
    end
  end

  describe "expiration behavior" do
    test "entry is accessible before TTL expires" do
      PatternCache.put(:ttl_active, "active", ttl: 60)
      assert {:ok, "active"} = PatternCache.get(:ttl_active)
    end

    test "entry returns nil after TTL expires" do
      PatternCache.put(:ttl_expired, "expired", ttl: 0)
      Process.sleep(10)
      assert nil == PatternCache.get(:ttl_expired)
    end

    test "expired entry is cleaned up on access" do
      PatternCache.put(:cleanup_on_access, "value", ttl: 0)
      Process.sleep(10)

      # Access triggers cleanup
      PatternCache.get(:cleanup_on_access)

      # Verify entry was deleted from both tables
      assert [] = :ets.lookup(:prismatic_override_pattern_cache, :cleanup_on_access)
      assert [] = :ets.lookup(:prismatic_override_pattern_cache_meta, :cleanup_on_access)
    end
  end

  describe "concurrent access patterns" do
    test "handles rapid sequential put and get operations" do
      for i <- 1..100 do
        key = :"rapid_#{i}"
        PatternCache.put(key, i)
        assert {:ok, ^i} = PatternCache.get(key)
      end
    end

    test "handles overwrite cycles" do
      for i <- 1..50 do
        PatternCache.put(:cycle_key, i)
      end

      {:ok, final_value} = PatternCache.get(:cycle_key)
      assert final_value == 50
    end
  end
end
