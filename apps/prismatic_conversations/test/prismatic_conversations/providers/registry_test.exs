defmodule PrismaticConversations.Providers.RegistryTest do
  @moduledoc """
  Tests for the ETS-backed conversation provider registry.
  """
  use ExUnit.Case, async: false

  alias PrismaticConversations.Providers.Registry

  # A dedicated fake provider (distinct from Provider.ProviderTest's
  # FakeProvider) so these tests don't depend on registration order/timing
  # of another test module's @after_compile hook.
  defmodule RegistryTestFakeProvider do
    use PrismaticConversations.Providers.Provider

    register_provider(%{
      provider_id: "registry_test_fake",
      provider: "test",
      provider_variant: "fake_v1",
      status: :scaffold,
      capabilities: %{}
    })
  end

  describe "list_providers/0" do
    test "returns {:ok, list} with the fake provider registered via @after_compile" do
      assert {:ok, providers} = Registry.list_providers()
      assert is_list(providers)
      assert Enum.any?(providers, fn {module, _config} -> module == RegistryTestFakeProvider end)
    end
  end

  describe "get_provider/1" do
    test "finds a registered provider by provider_id" do
      assert {:ok, {RegistryTestFakeProvider, config}} = Registry.get_provider("registry_test_fake")
      assert config.provider == "test"
    end

    test "returns {:error, :not_found} for an unknown provider_id" do
      assert {:error, :not_found} = Registry.get_provider("definitely_not_registered")
    end
  end

  describe "register_provider/2" do
    test "returns {:error, :already_registered} for a duplicate provider_id" do
      assert {:error, :already_registered} =
               Registry.register_provider(RegistryTestFakeProvider, %{
                 provider_id: "registry_test_fake",
                 provider: "test",
                 provider_variant: "fake_v1"
               })
    end
  end

  describe "count_providers/0" do
    test "returns a non-negative integer that accounts for the fake provider" do
      count = Registry.count_providers()
      assert is_integer(count)
      assert count >= 1
    end
  end

  describe "refresh/0" do
    test "returns :ok and does not duplicate already-registered providers" do
      count_before = Registry.count_providers()
      assert Registry.refresh() == :ok
      assert Registry.count_providers() == count_before
    end
  end
end
