defmodule PrismaticFlatzone.CacheTest do
  use ExUnit.Case, async: false

  alias PrismaticFlatzone.Cache

  setup do
    Cache.clear()
    :ok
  end

  describe "put/3 + get/1" do
    test "stores and retrieves data" do
      Cache.put("r1", %{units: 42}, 60_000)
      assert {:ok, %{units: 42}} = Cache.get("r1")
    end

    test "returns :not_cached for missing key" do
      assert {:error, :not_cached} = Cache.get("nonexistent")
    end

    test "returns :expired and removes entry when TTL exceeded" do
      Cache.put("r2", %{units: 1}, 1)
      Process.sleep(10)
      assert {:error, :expired} = Cache.get("r2")
      assert {:error, :not_cached} = Cache.get("r2")
    end
  end

  describe "invalidate/1" do
    test "removes entry regardless of TTL" do
      Cache.put("r3", %{units: 7}, 60_000)
      assert {:ok, _} = Cache.get("r3")
      Cache.invalidate("r3")
      assert {:error, :not_cached} = Cache.get("r3")
    end
  end

  describe "stats/0" do
    test "tracks hits, misses, puts, expirations, invalidations" do
      Cache.put("r4", %{units: 1}, 60_000)
      Cache.get("r4")
      Cache.get("missing")
      Cache.invalidate("r4")

      stats = Cache.stats()
      assert stats.puts >= 1
      assert stats.hits >= 1
      assert stats.misses >= 1
      assert stats.invalidations >= 1
    end
  end

  describe "clear/0" do
    test "removes all entries and resets stats" do
      Cache.put("r5", %{units: 1}, 60_000)
      Cache.put("r6", %{units: 2}, 60_000)
      Cache.clear()
      assert Cache.stats() == %{hits: 0, misses: 0, puts: 0, expirations: 0, invalidations: 0}
      assert {:error, :not_cached} = Cache.get("r5")
      assert {:error, :not_cached} = Cache.get("r6")
    end
  end
end
