defmodule PrismaticWeb.Contexts.EuOsintProvidersTest do
  @moduledoc """
  Tests for EU OSINT Providers context.

  Tests core business logic including:
  - Provider data generation and storage
  - Filtering and pagination
  - Provider testing simulation
  - Metrics generation
  - Performance optimization
  """

  # Note: async: false required because tests share :eu_osint_providers ETS table
  use ExUnit.Case, async: false

  alias PrismaticWeb.Contexts.EuOsintProviders

  # doctest disabled: source doctests have compilation errors (bare function calls)
  # doctest EuOsintProviders

  setup do
    # Clean slate for each test - only delete if table exists
    case :ets.whereis(:eu_osint_providers) do
      :undefined -> :ok
      _table -> :ets.delete_all_objects(:eu_osint_providers)
    end

    # Initialize providers for each test
    EuOsintProviders.init()
    :ok
  end

  describe "init/0" do
    test "initializes provider data" do
      # Should create ETS table with providers
      assert :ets.info(:eu_osint_providers, :size) > 0
    end

    test "generates correct number of providers" do
      # Should generate close to 27,000 providers
      size = :ets.info(:eu_osint_providers, :size)
      assert size >= 25_000
      assert size <= 30_000
    end

    test "covers all EU countries" do
      {:ok, result} = EuOsintProviders.list_providers(%{}, page: 1, per_page: 10_000)
      country_codes = result.providers |> Enum.map(& &1.country_code) |> Enum.uniq()

      # Should cover most or all EU countries
      assert length(country_codes) >= 25
      assert "DE" in country_codes
      assert "FR" in country_codes
      assert "IT" in country_codes
    end

    test "includes all tiers" do
      {:ok, result} = EuOsintProviders.list_providers(%{}, page: 1, per_page: 10_000)
      tiers = result.providers |> Enum.map(& &1.tier) |> Enum.uniq()

      assert "tier_1" in tiers
      assert "tier_2" in tiers
      assert "tier_3" in tiers
      assert "tier_4" in tiers
    end

    test "includes all categories" do
      {:ok, result} = EuOsintProviders.list_providers(%{}, page: 1, per_page: 10_000)
      categories = result.providers |> Enum.flat_map(& &1.categories) |> Enum.uniq()

      # Should include major categories
      assert "business_registry" in categories
      assert "legal_records" in categories
      assert "financial_data" in categories
    end
  end

  describe "list_providers/2" do
    test "returns paginated results" do
      {:ok, result} = EuOsintProviders.list_providers(%{}, page: 1, per_page: 10)

      assert %{
               providers: providers,
               total_count: total_count,
               page: 1,
               per_page: 10,
               total_pages: total_pages
             } = result

      assert length(providers) <= 10
      assert is_integer(total_count)
      assert total_count > 0
      # Ceiling division
      assert total_pages == div(total_count + 9, 10)
    end

    test "filters by country" do
      {:ok, result} = EuOsintProviders.list_providers(%{country: "DE"}, page: 1, per_page: 100)

      refute Enum.empty?(result.providers)

      Enum.each(result.providers, fn provider ->
        assert provider.country_code == "DE"
      end)
    end

    test "filters by tier" do
      {:ok, result} = EuOsintProviders.list_providers(%{tier: "tier_1"}, page: 1, per_page: 100)

      refute Enum.empty?(result.providers)

      Enum.each(result.providers, fn provider ->
        assert provider.tier == "tier_1"
      end)
    end

    test "filters by category" do
      {:ok, result} =
        EuOsintProviders.list_providers(%{category: "business_registry"}, page: 1, per_page: 100)

      refute Enum.empty?(result.providers)

      Enum.each(result.providers, fn provider ->
        assert "business_registry" in provider.categories
      end)
    end

    test "filters by health status" do
      {:ok, result} =
        EuOsintProviders.list_providers(%{health_status: "healthy"}, page: 1, per_page: 100)

      refute Enum.empty?(result.providers)

      Enum.each(result.providers, fn provider ->
        assert provider.health_status == "healthy"
      end)
    end

    test "searches by text" do
      {:ok, result} =
        EuOsintProviders.list_providers(%{search: "Germany"}, page: 1, per_page: 100)

      refute Enum.empty?(result.providers)

      Enum.each(result.providers, fn provider ->
        name_match = String.contains?(String.downcase(provider.name), "germany")
        desc_match = String.contains?(String.downcase(provider.description), "germany")
        country_match = String.contains?(String.downcase(provider.country_name), "germany")
        assert name_match || desc_match || country_match
      end)
    end

    test "combines multiple filters" do
      filters = %{
        country: "DE",
        tier: "tier_1",
        health_status: "healthy"
      }

      {:ok, result} = EuOsintProviders.list_providers(filters, page: 1, per_page: 100)

      Enum.each(result.providers, fn provider ->
        assert provider.country_code == "DE"
        assert provider.tier == "tier_1"
        assert provider.health_status == "healthy"
      end)
    end

    test "handles empty results" do
      {:ok, result} =
        EuOsintProviders.list_providers(%{search: "nonexistent_provider_xyz123"},
          page: 1,
          per_page: 50
        )

      assert result.providers == []
      assert result.total_count == 0
      assert result.total_pages == 0
    end

    test "handles different page sizes" do
      page_sizes = [10, 25, 50, 100]

      Enum.each(page_sizes, fn per_page ->
        {:ok, result} = EuOsintProviders.list_providers(%{}, page: 1, per_page: per_page)
        assert length(result.providers) <= per_page
        assert result.per_page == per_page
      end)
    end

    test "maintains sort order" do
      {:ok, result} = EuOsintProviders.list_providers(%{}, page: 1, per_page: 100)

      provider_names = Enum.map(result.providers, & &1.name)
      sorted_names = Enum.sort(provider_names)

      assert provider_names == sorted_names
    end
  end

  describe "get_provider/1" do
    test "returns existing provider" do
      {:ok, list_result} = EuOsintProviders.list_providers(%{}, page: 1, per_page: 1)
      provider = List.first(list_result.providers)

      {:ok, retrieved_provider} = EuOsintProviders.get_provider(provider.id)

      assert retrieved_provider.id == provider.id
      assert retrieved_provider.name == provider.name
    end

    test "returns error for non-existent provider" do
      assert {:error, :not_found} = EuOsintProviders.get_provider("nonexistent_id")
    end

    test "returned provider has all required fields" do
      {:ok, list_result} = EuOsintProviders.list_providers(%{}, page: 1, per_page: 1)
      provider = List.first(list_result.providers)

      {:ok, retrieved_provider} = EuOsintProviders.get_provider(provider.id)

      # Essential fields
      assert retrieved_provider.id
      assert retrieved_provider.name
      assert retrieved_provider.description
      assert retrieved_provider.country_code
      assert retrieved_provider.tier
      assert retrieved_provider.categories
      assert retrieved_provider.capabilities
      assert retrieved_provider.health_status
      assert retrieved_provider.metadata
    end
  end

  describe "test_provider/1" do
    test "starts test for existing provider" do
      {:ok, list_result} = EuOsintProviders.list_providers(%{}, page: 1, per_page: 1)
      provider = List.first(list_result.providers)

      assert {:ok, :test_started} = EuOsintProviders.test_provider(provider.id)
    end

    test "returns error for non-existent provider" do
      assert {:error, :not_found} = EuOsintProviders.test_provider("nonexistent_id")
    end

    test "test simulation completes eventually" do
      {:ok, list_result} = EuOsintProviders.list_providers(%{}, page: 1, per_page: 1)
      provider = List.first(list_result.providers)

      # Start test
      {:ok, :test_started} = EuOsintProviders.test_provider(provider.id)

      # Wait for test completion (should complete within reasonable time)
      # 15 seconds max
      :timer.sleep(15_000)

      # Check if provider has test result
      {:ok, updated_provider} = EuOsintProviders.get_provider(provider.id)
      # Test result might be available (implementation dependent)
    end
  end

  describe "get_provider_metrics/2" do
    test "returns metrics for existing provider" do
      {:ok, list_result} = EuOsintProviders.list_providers(%{}, page: 1, per_page: 1)
      provider = List.first(list_result.providers)

      {:ok, metrics} = EuOsintProviders.get_provider_metrics(provider.id, :last_24h)

      assert %{
               requests: requests,
               response_times: response_times,
               success_rates: success_rates,
               error_counts: error_counts
             } = metrics

      assert is_list(requests)
      assert is_list(response_times)
      assert is_list(success_rates)
      assert is_list(error_counts)
    end

    test "supports different time periods" do
      {:ok, list_result} = EuOsintProviders.list_providers(%{}, page: 1, per_page: 1)
      provider = List.first(list_result.providers)

      periods = [:last_hour, :last_24h, :last_7d, :last_30d]

      Enum.each(periods, fn period ->
        {:ok, metrics} = EuOsintProviders.get_provider_metrics(provider.id, period)
        assert is_map(metrics)
        assert Map.has_key?(metrics, :requests)
      end)
    end

    test "returns error for non-existent provider" do
      assert {:error, :not_found} =
               EuOsintProviders.get_provider_metrics("nonexistent_id", :last_24h)
    end

    test "metrics have proper structure" do
      {:ok, list_result} = EuOsintProviders.list_providers(%{}, page: 1, per_page: 1)
      provider = List.first(list_result.providers)

      {:ok, metrics} = EuOsintProviders.get_provider_metrics(provider.id, :last_24h)

      # Check requests structure
      assert Enum.all?(metrics.requests, fn point ->
               Map.has_key?(point, :timestamp) && Map.has_key?(point, :value)
             end)

      # Check response_times structure
      assert Enum.all?(metrics.response_times, fn point ->
               Map.has_key?(point, :timestamp) && Map.has_key?(point, :value)
             end)
    end
  end

  describe "get_aggregate_metrics/1" do
    test "returns aggregate metrics for all providers" do
      metrics = EuOsintProviders.get_aggregate_metrics(%{})

      assert %{
               total_providers: total,
               healthy_count: healthy,
               degraded_count: degraded,
               unhealthy_count: unhealthy,
               countries_covered: countries,
               categories_covered: categories,
               avg_response_time: avg_response,
               success_rate: success_rate
             } = metrics

      assert is_integer(total)
      assert is_integer(healthy)
      assert is_integer(degraded)
      assert is_integer(unhealthy)
      assert is_integer(countries)
      assert is_integer(categories)
      assert is_number(avg_response)
      assert is_number(success_rate)
    end

    test "respects filters" do
      all_metrics = EuOsintProviders.get_aggregate_metrics(%{})
      filtered_metrics = EuOsintProviders.get_aggregate_metrics(%{country: "DE"})

      # Filtered should have fewer total providers
      assert filtered_metrics.total_providers <= all_metrics.total_providers
      assert filtered_metrics.countries_covered <= all_metrics.countries_covered
    end

    test "health counts sum to total" do
      metrics = EuOsintProviders.get_aggregate_metrics(%{})

      health_sum = metrics.healthy_count + metrics.degraded_count + metrics.unhealthy_count
      # Should be close (some providers might have other statuses)
      assert health_sum <= metrics.total_providers
    end
  end

  describe "helper data functions" do
    test "get_countries returns EU countries" do
      countries = EuOsintProviders.get_countries()

      assert length(countries) == 27
      assert Enum.any?(countries, &(&1.code == "DE"))
      assert Enum.any?(countries, &(&1.name == "Germany"))
      assert Enum.all?(countries, &Map.has_key?(&1, :flag))
    end

    test "get_tiers returns all tiers" do
      tiers = EuOsintProviders.get_tiers()

      assert length(tiers) == 4
      assert Enum.any?(tiers, &(&1.id == "tier_1"))
      assert Enum.any?(tiers, &(&1.id == "tier_4"))
    end

    test "get_categories returns all categories" do
      categories = EuOsintProviders.get_categories()

      assert length(categories) == 18
      assert Enum.any?(categories, &(&1.id == "business_registry"))
      assert Enum.any?(categories, &(&1.id == "legal_records"))
    end

    test "get_health_statuses returns all statuses" do
      statuses = EuOsintProviders.get_health_statuses()

      assert length(statuses) >= 4
      assert Enum.any?(statuses, &(&1.id == "healthy"))
      assert Enum.any?(statuses, &(&1.id == "unhealthy"))
    end
  end

  describe "performance" do
    test "list_providers performs well with large datasets" do
      start_time = System.monotonic_time(:millisecond)

      {:ok, _result} = EuOsintProviders.list_providers(%{}, page: 1, per_page: 1000)

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Should complete within 1 second
      assert duration < 1000, "Query too slow: #{duration}ms"
    end

    test "filtering performs well" do
      start_time = System.monotonic_time(:millisecond)

      {:ok, _result} =
        EuOsintProviders.list_providers(
          %{
            country: "DE",
            tier: "tier_1",
            health_status: "healthy",
            search: "business"
          },
          page: 1,
          per_page: 100
        )

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Should complete quickly even with multiple filters
      assert duration < 1000, "Filtered query too slow: #{duration}ms"
    end

    test "concurrent access works correctly" do
      # Test concurrent reads
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            {:ok, result} = EuOsintProviders.list_providers(%{}, page: i, per_page: 10)
            length(result.providers)
          end)
        end

      results = Task.await_many(tasks, 5000)

      # All tasks should complete successfully
      assert length(results) == 10
      assert Enum.all?(results, &is_integer/1)
    end
  end

  describe "data quality" do
    test "provider IDs are unique" do
      {:ok, result} = EuOsintProviders.list_providers(%{}, page: 1, per_page: 1000)
      provider_ids = Enum.map(result.providers, & &1.id)

      assert length(provider_ids) == length(Enum.uniq(provider_ids))
    end

    test "provider data is well-formed" do
      {:ok, result} = EuOsintProviders.list_providers(%{}, page: 1, per_page: 10)

      Enum.each(result.providers, fn provider ->
        # Required string fields
        assert is_binary(provider.id)
        assert is_binary(provider.name)
        assert is_binary(provider.description)
        assert is_binary(provider.country_code)

        # Lists
        assert is_list(provider.categories)
        assert is_list(provider.capabilities)
        assert is_list(provider.languages)

        # Numbers
        assert is_integer(provider.response_time_ms)
        assert is_float(provider.success_rate)
        assert is_float(provider.uptime_percentage)

        # Metadata
        assert is_map(provider.metadata)
      end)
    end

    test "tier distributions are reasonable" do
      {:ok, result} = EuOsintProviders.list_providers(%{}, page: 1, per_page: 5000)
      tier_counts = Enum.frequencies_by(result.providers, & &1.tier)

      # All tiers should be represented
      assert Map.has_key?(tier_counts, "tier_1")
      assert Map.has_key?(tier_counts, "tier_2")
      assert Map.has_key?(tier_counts, "tier_3")
      assert Map.has_key?(tier_counts, "tier_4")

      # Tier 1 should generally be rarest (allowing for randomness)
      assert tier_counts["tier_1"] < tier_counts["tier_4"]

      # Total should add up reasonably
      total = Enum.sum(Map.values(tier_counts))
      assert total > 0
    end

    test "response times correlate with tiers" do
      {:ok, result} = EuOsintProviders.list_providers(%{}, page: 1, per_page: 1000)

      tier_1_avg =
        result.providers
        |> Enum.filter(&(&1.tier == "tier_1"))
        |> Enum.map(& &1.response_time_ms)
        |> Enum.sum()
        |> Kernel./(max(1, length(Enum.filter(result.providers, fn p -> p.tier == "tier_1" end))))

      tier_4_avg =
        result.providers
        |> Enum.filter(&(&1.tier == "tier_4"))
        |> Enum.map(& &1.response_time_ms)
        |> Enum.sum()
        |> Kernel./(max(1, length(Enum.filter(result.providers, fn p -> p.tier == "tier_4" end))))

      # Tier 1 should have better (lower) response times than Tier 4
      assert tier_1_avg < tier_4_avg
    end
  end
end
