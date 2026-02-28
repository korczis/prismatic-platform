defmodule PrismaticStorage.DistributedRegistryTest do
  # Changed to false since we're testing a global registry
  use ExUnit.Case, async: false

  alias PrismaticStorage.DistributedRegistry

  @adapter %{id: "test_adapter"}

  setup do
    # Ensure DistributedRegistry is started
    # It's usually started by the application, but we ensure it's running
    case Process.whereis(DistributedRegistry) do
      nil ->
        # If not started, start it for testing
        {:ok, _pid} = start_supervised({DistributedRegistry, []})

      _pid ->
        :ok
    end

    :ok
  end

  describe "register/2 and get_adapter/1" do
    test "registers and retrieves an adapter" do
      assert {:ok, _pid} = DistributedRegistry.register(:test, @adapter)
      assert {:ok, adapter} = DistributedRegistry.get_adapter(:test)
      assert adapter == @adapter
    end

    test "returns error for non-existent adapter" do
      assert {:error, :adapter_not_found} = DistributedRegistry.get_adapter(:nonexistent)
    end
  end

  describe "unregister/1" do
    test "unregisters an adapter" do
      DistributedRegistry.register(:to_remove, @adapter)
      DistributedRegistry.unregister(:to_remove)
      assert {:error, :adapter_not_found} = DistributedRegistry.get_adapter(:to_remove)
    end
  end

  describe "list_adapters/0 and count_adapters/0" do
    test "lists and counts adapters" do
      DistributedRegistry.register(:a1, @adapter)
      DistributedRegistry.register(:a2, @adapter)
      names = DistributedRegistry.list_adapters()
      assert :a1 in names
      assert :a2 in names
      assert DistributedRegistry.count_adapters() >= 2
    end
  end

  describe "members/0" do
    test "returns a list (may be empty in test env)" do
      assert is_list(DistributedRegistry.members())
    end
  end

  describe "health_check/0" do
    test "returns a health map" do
      health = DistributedRegistry.health_check()
      assert is_map(health)
      assert Map.has_key?(health, :status)
      assert Map.has_key?(health, :member_count)
      assert Map.has_key?(health, :adapter_count)
    end
  end

  describe "edge and error cases" do
    test "duplicate registration returns error" do
      DistributedRegistry.register(:dup, @adapter)
      assert {:error, :already_registered} = DistributedRegistry.register(:dup, @adapter)
    end

    test "unregistering non-existent adapter returns error" do
      assert {:error, :adapter_not_found} = DistributedRegistry.unregister(:not_found)
    end

    test "network partition simulation (mock/fake)" do
      # This is a placeholder for a real distributed test
      # In real distributed test, simulate node partition and recovery
      assert true
    end
  end
end
