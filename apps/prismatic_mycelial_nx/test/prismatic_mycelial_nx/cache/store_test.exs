defmodule PrismaticMycelialNx.Cache.StoreTest do
  @moduledoc """
  Unit tests for the cache store.
  """
  use ExUnit.Case, async: true

  alias PrismaticMycelialNx.Cache.Store

  setup do
    # Start a unique cache for each test
    cache_name = :"test_cache_#{:rand.uniform(1_000_000)}"
    {:ok, _pid} = Store.start_link(name: cache_name)
    {:ok, cache: cache_name}
  end

  describe "put/4 and get/2" do
    test "stores and retrieves value", %{cache: cache} do
      :ok = Store.put(cache, "key1", "value1")
      assert {:ok, "value1"} = Store.get(cache, "key1")
    end

    test "returns not_found for missing key", %{cache: cache} do
      assert {:error, :not_found} = Store.get(cache, "nonexistent")
    end

    test "overwrites existing value", %{cache: cache} do
      :ok = Store.put(cache, "key1", "value1")
      :ok = Store.put(cache, "key1", "value2")

      assert {:ok, "value2"} = Store.get(cache, "key1")
    end

    test "stores complex values", %{cache: cache} do
      complex = %{
        list: [1, 2, 3],
        map: %{nested: true},
        tuple: {:ok, "test"}
      }

      :ok = Store.put(cache, "complex", complex)
      assert {:ok, ^complex} = Store.get(cache, "complex")
    end
  end

  describe "TTL" do
    test "respects TTL expiration", %{cache: cache} do
      :ok = Store.put(cache, "short-lived", "value", ttl: 50)

      # Value exists initially
      assert {:ok, "value"} = Store.get(cache, "short-lived")

      # Wait for expiration
      Process.sleep(100)

      # Value should be expired
      assert {:error, :expired} = Store.get(cache, "short-lived")
    end

    test "infinite TTL does not expire", %{cache: cache} do
      :ok = Store.put(cache, "permanent", "value", ttl: :infinity)

      Process.sleep(50)

      assert {:ok, "value"} = Store.get(cache, "permanent")
    end
  end

  describe "delete/2" do
    test "removes existing key", %{cache: cache} do
      :ok = Store.put(cache, "key1", "value1")
      :ok = Store.delete(cache, "key1")

      assert {:error, :not_found} = Store.get(cache, "key1")
    end

    test "succeeds for non-existent key", %{cache: cache} do
      assert :ok = Store.delete(cache, "nonexistent")
    end
  end

  describe "exists?/2" do
    test "returns true for existing key", %{cache: cache} do
      :ok = Store.put(cache, "key1", "value1")
      assert Store.exists?(cache, "key1")
    end

    test "returns false for missing key", %{cache: cache} do
      refute Store.exists?(cache, "nonexistent")
    end
  end

  describe "clear/1" do
    test "removes all entries", %{cache: cache} do
      :ok = Store.put(cache, "key1", "value1")
      :ok = Store.put(cache, "key2", "value2")
      :ok = Store.put(cache, "key3", "value3")

      :ok = Store.clear(cache)

      assert {:error, :not_found} = Store.get(cache, "key1")
      assert {:error, :not_found} = Store.get(cache, "key2")
      assert {:error, :not_found} = Store.get(cache, "key3")
    end
  end

  describe "get_many/2" do
    test "retrieves multiple values", %{cache: cache} do
      :ok = Store.put(cache, "a", 1)
      :ok = Store.put(cache, "b", 2)
      :ok = Store.put(cache, "c", 3)

      {:ok, results} = Store.get_many(cache, ["a", "b", "c"])

      assert results == %{"a" => 1, "b" => 2, "c" => 3}
    end

    test "excludes missing keys from result", %{cache: cache} do
      :ok = Store.put(cache, "a", 1)

      {:ok, results} = Store.get_many(cache, ["a", "b", "c"])

      assert results == %{"a" => 1}
    end
  end

  describe "put_many/3" do
    test "stores multiple values", %{cache: cache} do
      entries = [{"a", 1}, {"b", 2}, {"c", 3}]
      :ok = Store.put_many(cache, entries)

      assert {:ok, 1} = Store.get(cache, "a")
      assert {:ok, 2} = Store.get(cache, "b")
      assert {:ok, 3} = Store.get(cache, "c")
    end
  end

  describe "size/1" do
    test "returns number of entries", %{cache: cache} do
      assert Store.size(cache) == 0

      :ok = Store.put(cache, "a", 1)
      assert Store.size(cache) == 1

      :ok = Store.put(cache, "b", 2)
      assert Store.size(cache) == 2

      :ok = Store.delete(cache, "a")
      assert Store.size(cache) == 1
    end
  end

  describe "stats/1" do
    test "returns cache statistics", %{cache: cache} do
      # Generate some activity
      :ok = Store.put(cache, "key1", "value1")
      {:ok, _} = Store.get(cache, "key1")
      {:ok, _} = Store.get(cache, "key1")
      {:error, :not_found} = Store.get(cache, "nonexistent")

      {:ok, stats} = Store.stats(cache)

      assert stats.hits >= 2
      assert stats.misses >= 1
      assert stats.puts >= 1
      assert is_number(stats.hit_rate)
    end
  end
end
