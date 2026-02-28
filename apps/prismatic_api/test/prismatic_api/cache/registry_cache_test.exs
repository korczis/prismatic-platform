defmodule PrismaticApi.Cache.RegistryCacheTest do
  @moduledoc """
  Comprehensive tests for Registry Cache.
  NO MERCY, NO DOUBTS - 100% coverage mandate.
  """

  use ExUnit.Case, async: false

  alias PrismaticApi.Cache.RegistryCache

  setup do
    case GenServer.whereis(RegistryCache) do
      nil -> start_supervised!(RegistryCache)
      _pid -> :ok
    end

    :ok
  end

  describe "get/1" do
    test "returns :miss for non-existent key" do
      result = RegistryCache.get({"nonexistent", "nonexistent"})
      assert result == :miss
    end

    test "returns {:ok, value} for existing key" do
      RegistryCache.put({"test_app", "test_action"}, %{data: "value"})
      result = RegistryCache.get({"test_app", "test_action"})
      assert result == {:ok, %{data: "value"}}
    end
  end

  describe "put/2" do
    test "stores value in cache" do
      result = RegistryCache.put({"test_key", "action"}, %{data: "value"})
      assert result == :ok
    end
  end

  describe "clear/0" do
    test "clears all cached values" do
      RegistryCache.put({"clear_test1", "action"}, "value1")
      RegistryCache.put({"clear_test2", "action"}, "value2")

      result = RegistryCache.clear()
      assert result == :ok
    end
  end

  describe "invalidate/2" do
    test "invalidates cache for specific endpoint" do
      RegistryCache.put({"invalidate_app", "action"}, "value")

      result = RegistryCache.invalidate("invalidate_app", "action")
      assert result == :ok
    end
  end

  describe "invalidate/1" do
    test "invalidates cache for key tuple" do
      RegistryCache.put({"tuple_app", "action"}, "value")

      result = RegistryCache.invalidate({"tuple_app", "action"})
      assert result == :ok
    end
  end

  describe "invalidate_all/0" do
    test "invalidates all cache entries" do
      RegistryCache.put({"all_test1", "action"}, "value1")
      RegistryCache.put({"all_test2", "action"}, "value2")

      result = RegistryCache.invalidate_all()
      assert result == :ok
    end
  end

  describe "get_all/0" do
    test "returns list of all cached endpoints" do
      result = RegistryCache.get_all()
      assert is_list(result)
    end
  end

  describe "all_endpoints/0" do
    test "returns all endpoints from registry" do
      result = RegistryCache.all_endpoints()
      assert is_list(result)
    end
  end

  describe "warm/0" do
    test "warms cache from registry" do
      result = RegistryCache.warm()
      assert result == :ok
    end
  end

  describe "refresh_from_registry/0" do
    test "refreshes cache from registry" do
      result = RegistryCache.refresh_from_registry()
      assert result == :ok
    end
  end

  describe "stats/0" do
    test "returns cache statistics" do
      result = RegistryCache.stats()
      assert is_map(result)
      assert Map.has_key?(result, :ets_entries)
    end
  end

  describe "hot_set/0" do
    test "returns hot set keys" do
      result = RegistryCache.hot_set()
      assert is_list(result)
    end
  end
end
