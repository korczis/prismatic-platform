defmodule PrismaticOsintSources.Adapters.Sanctions.UnSanctionsPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticOsintSources.Adapters.Sanctions.UNSanctions.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: false
  use ExUnitProperties

  @moduletag :property


  setup do
    # Initialize circuit breaker ETS table
    unless :ets.whereis(:circuit_breaker_cache) != :undefined do
      :ets.new(:circuit_breaker_cache, [:named_table, :public, read_concurrency: true])
    end

    # Clear any cached data before each test
    try do
      :persistent_term.erase({:un_sanctions_cache, "un_sanctions_list"})
    rescue
      _ -> :ok
    end

    # Pre-populate cache with test data to avoid HTTP calls
    entries = [
      %{
        un_id: "UN-001",
        name: "Test Entity",
        type: :entity,
        committee: "UN Security Council",
        similarity_score: 0.0,
        aliases: [],
        nationalities: [],
        addresses: [],
        dates_of_birth: [],
        places_of_birth: [],
        documents: [],
        listing_date: nil,
        comments: nil,
        name_normalized: "test entity"
      }
    ]

    expires_at = DateTime.add(DateTime.utc_now(), 3600, :second)
    :persistent_term.put({:un_sanctions_cache, "un_sanctions_list"}, {entries, expires_at})

    :ok
  end

  property "search/2 satisfies properties" do
    check all(
            query <- StreamData.string(:alphanumeric, min_length: 1),
            limit <- StreamData.integer(1..100)
          ) do
      result = PrismaticOsintSources.Adapters.Sanctions.UNSanctions.search(query, limit: limit)
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end
  end

  property "get_details/2 satisfies properties" do
    check all(source_id <- StreamData.string(:alphanumeric, min_length: 1)) do
      result = PrismaticOsintSources.Adapters.Sanctions.UNSanctions.get_details(source_id)
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end
  end

  property "screen_individual/2 satisfies properties" do
    check all(name <- StreamData.string(:alphanumeric, min_length: 1)) do
      result = PrismaticOsintSources.Adapters.Sanctions.UNSanctions.screen_individual(name)
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]

      case result do
        {:ok, screening} ->
          assert is_boolean(screening.match)
          assert screening.confidence in [:high, :medium, :low, :none]
          assert is_list(screening.matches)

        {:error, _} ->
          :ok
      end
    end
  end

  property "screen_entity/2 satisfies properties" do
    check all(name <- StreamData.string(:alphanumeric, min_length: 1)) do
      result = PrismaticOsintSources.Adapters.Sanctions.UNSanctions.screen_entity(name)
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]

      case result do
        {:ok, screening} ->
          assert is_boolean(screening.match)
          assert screening.confidence in [:high, :medium, :low, :none]
          assert is_list(screening.matches)

        {:error, _} ->
          :ok
      end
    end
  end

  property "get_full_list/1 satisfies properties" do
    check all(_ <- StreamData.constant(nil)) do
      result = PrismaticOsintSources.Adapters.Sanctions.UNSanctions.get_full_list()
      assert match?({:ok, list} when is_list(list), result)
    end
  end

  property "get_sanctions_entry/1 satisfies properties" do
    check all(un_id <- StreamData.string(:alphanumeric, min_length: 1)) do
      result = PrismaticOsintSources.Adapters.Sanctions.UNSanctions.get_sanctions_entry(un_id)
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end
  end
end
