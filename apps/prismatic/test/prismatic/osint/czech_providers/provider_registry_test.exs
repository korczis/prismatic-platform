defmodule Prismatic.OSINT.CzechProviders.ProviderRegistryTest do
  @moduledoc """
  Registration, lookup, metrics and circuit-breaker reads of the Czech provider
  registry.

  REGRESSION (#2110): `get_provider_count/0` was `:ets.info(t, :size) || 0`.
  A registry that is not running has no table, `:ets.info/2` answers
  `:undefined`, and `||` keeps it, so the "count" was the atom `:undefined`.

  REGRESSION (#2139): `get_provider/1` and `get_all_providers/0` matched a row
  shape the registry never stores and raised for every registered provider.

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

    # REGRESSION (#2139): both readers matched a 5-tuple
    # `{id, provider, metadata, status, metrics}`, but `register_provider/1`
    # stores `{id, provider, registered_at, status}`. get_provider/1 raised
    # CaseClauseError and get_all_providers/0 FunctionClauseError for any
    # registered provider.
    test "get_provider/1 returns a registered provider", %{id: id, provider: provider} do
      :ok = ProviderRegistry.register(provider)

      assert {:ok, %{id: ^id, category: :b17_test_category}} = ProviderRegistry.get_provider(id)
      assert {:error, :not_found} = ProviderRegistry.get_provider("no-such-provider")
    end

    test "get_all_providers/0 includes a registered provider and skips query-cache rows", %{
      id: id,
      provider: provider
    } do
      :ok = ProviderRegistry.register(provider)

      # The same table holds query-cache rows of another shape (see
      # cache_query_result/2); they are not providers.
      cache_row = {{:cache, "b24-#{id}"}, :b24_cached_result, DateTime.utc_now()}
      true = :ets.insert(:czech_provider_registry, cache_row)

      providers = ProviderRegistry.get_all_providers()

      assert Enum.any?(providers, &match?(%{id: ^id}, &1))
      refute :b24_cached_result in providers
      assert Enum.all?(providers, &(is_map(&1) and Map.has_key?(&1, :id)))
    end

    # REGRESSION (#2139): the provider count was the table size, so every
    # query-cache row written by a successful query counted as a provider.
    test "query-cache rows do not count as providers", %{provider: provider} do
      :ok = ProviderRegistry.register(provider)
      count = ProviderRegistry.get_provider_count()
      assert %{provider_count: ^count} = ProviderRegistry.get_stats()

      cache_row = {{:cache, "b24-count"}, :b24_cached_result, DateTime.utc_now()}
      true = :ets.insert(:czech_provider_registry, cache_row)

      assert ProviderRegistry.get_provider_count() == count
      assert %{provider_count: ^count} = ProviderRegistry.get_stats()
    end

    test "an unknown provider has no metrics and a closed circuit" do
      assert {:error, :not_found} = ProviderRegistry.get_provider_metrics("no-such-provider")
      assert ProviderRegistry.get_circuit_breaker_state("no-such-provider") == :closed
    end
  end
end
