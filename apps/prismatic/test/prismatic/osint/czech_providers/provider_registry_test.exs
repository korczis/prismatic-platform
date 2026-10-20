defmodule Prismatic.OSINT.CzechProviders.ProviderRegistryTest do
  @moduledoc """
  Registration, lookup, metrics and circuit-breaker reads of the Czech provider
  registry.

  REGRESSION (#2110): `get_provider_count/0` was `:ets.info(t, :size) || 0`.
  A registry that is not running has no table, `:ets.info/2` answers
  `:undefined`, and `||` keeps it, so the "count" was the atom `:undefined`.

  No supervisor starts `ProviderRegistry`; it owns fixed, named tables, so this
  module is synchronous and starts the registry itself where a test needs one.
  """

  use ExUnit.Case, async: false

  alias Prismatic.OSINT.CzechProviders.{ProviderRegistry, ProviderSpecs}

  describe "without a running registry" do
    test "get_provider_count/0 is nil, never :undefined" do
      assert Process.whereis(ProviderRegistry) == nil
      assert ProviderRegistry.get_provider_count() == nil
    end
  end

  describe "a running registry" do
    setup do
      start_supervised!(ProviderRegistry)

      id = "test-provider-#{System.unique_integer([:positive])}"

      provider =
        ProviderSpecs.get_all_providers()
        |> hd()
        |> Map.merge(%{id: id, category: :b17_test_category, capabilities: [:b17_test_lookup]})

      {:ok, id: id, provider: provider}
    end

    test "register/2 adds a provider that the indexes find", %{id: id, provider: provider} do
      before = ProviderRegistry.get_provider_count()
      assert is_integer(before)

      assert :ok = ProviderRegistry.register(provider)
      assert ProviderRegistry.get_provider_count() == before + 1

      assert {:ok, by_category} =
               ProviderRegistry.get_providers_by_category(:b17_test_category,
                 min_quality: 0.0,
                 exclude_circuit_open: false
               )

      assert Enum.any?(by_category, &(&1.id == id))

      assert {:ok, by_capability} =
               ProviderRegistry.get_providers_by_capability(:b17_test_lookup, min_quality: 0.0)

      assert Enum.any?(by_capability, &(&1.id == id))

      assert {:error, :category_not_found} =
               ProviderRegistry.get_providers_by_category(:no_such_category)
    end

    test "update_metrics/2 is reflected in get_provider_metrics/1", %{
      id: id,
      provider: provider
    } do
      :ok = ProviderRegistry.register(provider)
      assert {:ok, %{total_requests: 0}} = ProviderRegistry.get_provider_metrics(id)
      assert ProviderRegistry.get_circuit_breaker_state(id) == :closed

      :ok = ProviderRegistry.update_metrics(id, {:success, 120})
      # update_metrics/2 is a cast; get_stats/0 is a call handled after it.
      assert %{provider_count: count} = ProviderRegistry.get_stats()
      assert is_integer(count)

      assert {:ok, %{total_requests: 1, success_count: 1}} =
               ProviderRegistry.get_provider_metrics(id)
    end

    test "an unknown provider has no metrics and a closed circuit" do
      assert {:error, :not_found} = ProviderRegistry.get_provider_metrics("no-such-provider")
      assert ProviderRegistry.get_circuit_breaker_state("no-such-provider") == :closed
    end
  end
end
