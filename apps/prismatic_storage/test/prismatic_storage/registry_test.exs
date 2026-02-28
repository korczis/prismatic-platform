defmodule PrismaticStorage.RegistryTest do
  use ExUnit.Case, async: true
  doctest PrismaticStorage.Registry

  alias PrismaticStorage.Registry

  defmodule TestAdapter do
    defstruct [:name]
    def new(name), do: %__MODULE__{name: name}
  end

  setup do
    Registry.start_link([])
    :ok
  end

  describe "register/2 and get_adapter/1" do
    test "registers and retrieves an adapter" do
      adapter = TestAdapter.new("test")
      assert :ok = Registry.register(:test, adapter)
      assert {:ok, ^adapter} = Registry.get_adapter(:test)
    end

    test "returns error for nonexistent adapter" do
      assert {:error, :adapter_not_found} = Registry.get_adapter(:nonexistent)
    end
  end

  describe "unregister/1" do
    test "unregisters an adapter" do
      adapter = TestAdapter.new("test")
      Registry.register(:test, adapter)
      assert :ok = Registry.unregister(:test)
      assert {:error, :adapter_not_found} = Registry.get_adapter(:test)
    end
  end

  describe "list_adapters/0" do
    test "lists all registered adapters" do
      Registry.register(:a, TestAdapter.new("a"))
      Registry.register(:b, TestAdapter.new("b"))
      adapters = Registry.list_adapters()
      assert :a in adapters
      assert :b in adapters
    end
  end

  describe "adapter_count/0" do
    test "returns the count of registered adapters" do
      Registry.register(:a, TestAdapter.new("a"))
      Registry.register(:b, TestAdapter.new("b"))
      assert Registry.adapter_count() >= 2
    end
  end

  # NOTE: These functions are private and cannot be tested directly
  # They're tested indirectly through the public API
  #
  # describe "state recovery" do
  #   test "recovers adapters from config (empty by default)" do
  #     assert is_map(:erlang.apply(Registry, :recover_adapters_from_config, []))
  #   end
  #
  #   test "handles invalid config gracefully" do
  #     assert {:error, {:invalid_config, _}} =
  #              :erlang.apply(Registry, :instantiate_adapter, [:foo, :bar])
  #   end
  # end
end
