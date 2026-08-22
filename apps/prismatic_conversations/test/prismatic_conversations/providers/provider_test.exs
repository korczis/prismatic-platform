defmodule PrismaticConversations.Providers.ProviderTest do
  @moduledoc """
  Tests for the Provider behaviour's self-registration macro and
  compile-time config validation.
  """
  use ExUnit.Case, async: true

  alias PrismaticConversations.Providers.Provider

  describe "__validate_config__!/1" do
    test "accepts a config with all required fields" do
      config = %{provider_id: "test", provider: "test", provider_variant: "test_v1"}
      assert Provider.__validate_config__!(config) == :ok
    end

    test "accepts a config with a valid status" do
      config = %{provider_id: "test", provider: "test", provider_variant: "test_v1", status: :scaffold}
      assert Provider.__validate_config__!(config) == :ok
    end

    test "raises without a string provider_id" do
      config = %{provider: "test", provider_variant: "test_v1"}

      assert_raise ArgumentError, ~r/provider_id/, fn ->
        Provider.__validate_config__!(config)
      end
    end

    test "raises without a string provider" do
      config = %{provider_id: "test", provider_variant: "test_v1"}

      assert_raise ArgumentError, ~r/:provider\b/, fn ->
        Provider.__validate_config__!(config)
      end
    end

    test "raises without a string provider_variant" do
      config = %{provider_id: "test", provider: "test"}

      assert_raise ArgumentError, ~r/provider_variant/, fn ->
        Provider.__validate_config__!(config)
      end
    end

    test "raises on an invalid status" do
      config = %{provider_id: "test", provider: "test", provider_variant: "test_v1", status: :bogus}

      assert_raise ArgumentError, ~r/:status/, fn ->
        Provider.__validate_config__!(config)
      end
    end
  end

  describe "register_provider/1 self-registration (integration)" do
    defmodule FakeProvider do
      use PrismaticConversations.Providers.Provider

      register_provider(%{
        provider_id: "provider_test_fake",
        provider: "test",
        provider_variant: "fake_v1",
        status: :scaffold,
        capabilities: %{bulk_import: false}
      })
    end

    test "provider_id/0 and capabilities/0 are generated from the config" do
      assert FakeProvider.provider_id() == "provider_test_fake"
      assert FakeProvider.capabilities() == %{bulk_import: false}
    end

    test "the module registers itself in Providers.Registry via @after_compile" do
      assert {:ok, {FakeProvider, config}} =
               PrismaticConversations.Providers.Registry.get_provider("provider_test_fake")

      assert config.provider_id == "provider_test_fake"
    end
  end
end
