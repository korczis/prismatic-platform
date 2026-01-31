defmodule PrismaticApi.Types.TypeCacheTest do
  @moduledoc """
  Comprehensive tests for Type Cache.
  NO MERCY, NO DOUBTS - 100% coverage mandate.
  """

  use ExUnit.Case, async: false

  alias PrismaticApi.Types.TypeCache

  setup do
    case GenServer.whereis(TypeCache) do
      nil -> start_supervised!(TypeCache)
      _pid -> :ok
    end

    # Clear cache before each test
    TypeCache.clear()

    :ok
  end

  describe "get/1" do
    test "returns :miss for non-existent key" do
      result = TypeCache.get({:type, :nonexistent})
      assert result == :miss
    end

    test "returns {:ok, value} for existing key" do
      TypeCache.put({:type, :existing}, %{schema: "test"})
      result = TypeCache.get({:type, :existing})
      assert result == {:ok, %{schema: "test"}}
    end
  end

  describe "put/2" do
    test "stores value in cache" do
      result = TypeCache.put({:type, :test}, %{schema: "test"})
      assert result == :ok
    end

    test "allows retrieval of stored value" do
      TypeCache.put({:type, :retrieve}, %{data: "value"})
      assert TypeCache.get({:type, :retrieve}) == {:ok, %{data: "value"}}
    end
  end

  describe "clear/0" do
    test "clears all cached values" do
      TypeCache.put({:type, :clear1}, "value1")
      TypeCache.put({:type, :clear2}, "value2")

      result = TypeCache.clear()
      assert result == :ok
      assert TypeCache.size() == 0
    end
  end

  describe "size/0" do
    test "returns 0 for empty cache" do
      TypeCache.clear()
      assert TypeCache.size() == 0
    end

    test "returns correct count after insertions" do
      TypeCache.clear()
      TypeCache.put(:key1, "value1")
      TypeCache.put(:key2, "value2")
      assert TypeCache.size() == 2
    end
  end

  describe "keys/0" do
    test "returns empty list for empty cache" do
      TypeCache.clear()
      assert TypeCache.keys() == []
    end

    test "returns list of keys" do
      TypeCache.clear()
      TypeCache.put(:key1, "value1")
      TypeCache.put(:key2, "value2")

      keys = TypeCache.keys()
      assert is_list(keys)
      assert :key1 in keys
      assert :key2 in keys
    end
  end
end
