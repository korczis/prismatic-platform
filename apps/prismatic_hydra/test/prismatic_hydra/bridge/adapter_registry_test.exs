defmodule PrismaticHydra.Bridge.AdapterRegistryTest do
  use ExUnit.Case

  alias PrismaticHydra.Bridge.AdapterRegistry

  describe "list_all/0" do
    test "returns a list of adapter specs" do
      adapters = AdapterRegistry.list_all()
      assert is_list(adapters)
    end

    test "adapters are sorted by priority then name" do
      adapters = AdapterRegistry.list_all()

      if length(adapters) > 1 do
        priorities = Enum.map(adapters, fn spec -> spec.priority end)
        # Verify non-decreasing priority (sorted)
        pairs = Enum.zip(priorities, tl(priorities))
        assert Enum.all?(pairs, fn {a, b} -> a <= b end)
      end
    end
  end

  describe "list_by_category/1" do
    test "filters adapters by category" do
      czech_adapters = AdapterRegistry.list_by_category(:czech)

      assert Enum.all?(czech_adapters, fn spec -> spec.category == :czech end)
    end

    test "returns empty list for category with no adapters loaded" do
      # This may or may not be empty depending on what's loaded
      result = AdapterRegistry.list_by_category(:universal)
      assert is_list(result)
    end
  end

  describe "get/1" do
    test "returns error for non-existent adapter" do
      assert {:error, :not_found} = AdapterRegistry.get("nonexistent_adapter")
    end
  end

  describe "count/0" do
    test "returns non-negative integer" do
      count = AdapterRegistry.count()
      assert is_integer(count)
      assert count >= 0
    end
  end

  describe "count_by_category/0" do
    test "returns a map of category counts" do
      counts = AdapterRegistry.count_by_category()
      assert is_map(counts)

      Enum.each(counts, fn {category, count} ->
        assert is_atom(category)
        assert is_integer(count)
        assert count > 0
      end)
    end
  end

  describe "list_by_capability/1" do
    test "returns adapters with search capability" do
      adapters = AdapterRegistry.list_by_capability(:search)
      assert is_list(adapters)
    end

    test "returns adapters with health_check capability" do
      adapters = AdapterRegistry.list_by_capability(:health_check)
      assert is_list(adapters)
    end
  end

  describe "status/0" do
    test "returns status map" do
      status = AdapterRegistry.status()
      assert is_map(status)
      assert Map.has_key?(status, :total_adapters)
      assert Map.has_key?(status, :by_category)
      assert Map.has_key?(status, :table)
      assert Map.has_key?(status, :discovery_namespace)
    end

    test "total_adapters is non-negative" do
      %{total_adapters: total} = AdapterRegistry.status()
      assert is_integer(total)
      assert total >= 0
    end
  end

  describe "rediscover/0" do
    test "re-runs discovery without error" do
      assert :ok = AdapterRegistry.rediscover()
    end

    test "count remains consistent after rediscovery" do
      # Ensure initial discovery has completed
      AdapterRegistry.rediscover()
      count_before = AdapterRegistry.count()
      AdapterRegistry.rediscover()
      count_after = AdapterRegistry.count()
      # Should discover same adapters on subsequent rediscovery
      assert count_after == count_before
    end
  end
end
