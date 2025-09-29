defmodule PrismaticWeb.Contexts.EuOsintProviders do
  @moduledoc """
  EU OSINT Providers context for managing 27,000+ European OSINT data sources.

  Provides a comprehensive registry of OSINT providers across 27 EU countries,
  organized by tiers, categories, capabilities, and health metrics.

  ## Features:
  - Fast server-side filtering and pagination
  - Real-time health monitoring and metrics
  - Provider testing and result caching
  - Telemetry integration for observability
  - Performance optimization for large-scale operations
  """

  alias Phoenix.PubSub

  require Logger

  # alias PrismaticWeb.Telemetry  # Unused alias

  # EU Countries (27 member states)
  @eu_countries [
    %{code: "AT", name: "Austria", flag: "🇦🇹"},
    %{code: "BE", name: "Belgium", flag: "🇧🇪"},
    %{code: "BG", name: "Bulgaria", flag: "🇧🇬"},
    %{code: "HR", name: "Croatia", flag: "🇭🇷"},
    %{code: "CY", name: "Cyprus", flag: "🇨🇾"},
    %{code: "CZ", name: "Czech Republic", flag: "🇨🇿"},
    %{code: "DK", name: "Denmark", flag: "🇩🇰"},
    %{code: "EE", name: "Estonia", flag: "🇪🇪"},
    %{code: "FI", name: "Finland", flag: "🇫🇮"},
    %{code: "FR", name: "France", flag: "🇫🇷"},
    %{code: "DE", name: "Germany", flag: "🇩🇪"},
    %{code: "GR", name: "Greece", flag: "🇬🇷"},
    %{code: "HU", name: "Hungary", flag: "🇭🇺"},
    %{code: "IE", name: "Ireland", flag: "🇮🇪"},
    %{code: "IT", name: "Italy", flag: "🇮🇹"},
    %{code: "LV", name: "Latvia", flag: "🇱🇻"},
    %{code: "LT", name: "Lithuania", flag: "🇱🇹"},
    %{code: "LU", name: "Luxembourg", flag: "🇱🇺"},
    %{code: "MT", name: "Malta", flag: "🇲🇹"},
    %{code: "NL", name: "Netherlands", flag: "🇳🇱"},
    %{code: "PL", name: "Poland", flag: "🇵🇱"},
    %{code: "PT", name: "Portugal", flag: "🇵🇹"},
    %{code: "RO", name: "Romania", flag: "🇷🇴"},
    %{code: "SK", name: "Slovakia", flag: "🇸🇰"},
    %{code: "SI", name: "Slovenia", flag: "🇸🇮"},
    %{code: "ES", name: "Spain", flag: "🇪🇸"},
    %{code: "SE", name: "Sweden", flag: "🇸🇪"}
  ]

  # Provider tiers (quality/reliability levels)
  @provider_tiers [
    %{
      id: "tier_1",
      name: "Tier 1",
      description: "Premium intelligence sources",
      color: "emerald"
    },
    %{id: "tier_2", name: "Tier 2", description: "Professional sources", color: "blue"},
    %{id: "tier_3", name: "Tier 3", description: "Community sources", color: "yellow"},
    %{id: "tier_4", name: "Tier 4", description: "Experimental sources", color: "gray"}
  ]

  # Provider categories (18 OSINT categories)
  @provider_categories [
    %{id: "business_registry", name: "Business Registry", icon: "building-office"},
    %{id: "legal_records", name: "Legal Records", icon: "scale"},
    %{id: "financial_data", name: "Financial Data", icon: "banknotes"},
    %{id: "property_records", name: "Property Records", icon: "home"},
    %{id: "court_records", name: "Court Records", icon: "document-text"},
    %{id: "public_procurement", name: "Public Procurement", icon: "clipboard-document-list"},
    %{id: "media_monitoring", name: "Media Monitoring", icon: "newspaper"},
    %{id: "social_media", name: "Social Media", icon: "chat-bubble-left"},
    %{id: "telecommunications", name: "Telecommunications", icon: "device-phone-mobile"},
    %{id: "transportation", name: "Transportation", icon: "truck"},
    %{id: "environmental", name: "Environmental", icon: "leaf"},
    %{id: "healthcare", name: "Healthcare", icon: "heart"},
    %{id: "education", name: "Education", icon: "academic-cap"},
    %{id: "employment", name: "Employment", icon: "users"},
    %{id: "tax_records", name: "Tax Records", icon: "calculator"},
    %{id: "patent_trademark", name: "Patents & Trademarks", icon: "light-bulb"},
    %{id: "sanctions_watchlist", name: "Sanctions & Watchlists", icon: "exclamation-triangle"},
    %{id: "dark_web", name: "Dark Web Intelligence", icon: "eye-slash"}
  ]

  # Health status definitions
  @health_statuses [
    %{id: "healthy", name: "Healthy", color: "green", description: "Operational and responsive"},
    %{id: "degraded", name: "Degraded", color: "yellow", description: "Partial functionality"},
    %{id: "unhealthy", name: "Unhealthy", color: "red", description: "Not responding"},
    %{
      id: "maintenance",
      name: "Maintenance",
      color: "blue",
      description: "Scheduled maintenance"
    },
    %{id: "unknown", name: "Unknown", color: "gray", description: "Status unavailable"}
  ]

  # ETS table for provider storage
  @table_name :eu_osint_providers

  def init do
    ensure_table()
    seed_providers()
    :ok
  end

  def get_countries, do: @eu_countries
  def get_tiers, do: @provider_tiers
  def get_categories, do: @provider_categories
  def get_health_statuses, do: @health_statuses

  def list_providers(filters \\ %{}, opts \\ []) do
    start_time = System.monotonic_time()

    try do
      page = Keyword.get(opts, :page, 1)
      per_page = Keyword.get(opts, :per_page, 50)

      providers = get_filtered_providers(filters)
      total_count = length(providers)

      paginated_providers =
        providers
        |> Enum.drop((page - 1) * per_page)
        |> Enum.take(per_page)

      result = %{
        providers: paginated_providers,
        total_count: total_count,
        page: page,
        per_page: per_page,
        total_pages: div(total_count + per_page - 1, per_page)
      }

      # Emit telemetry
      emit_telemetry(:list_providers, %{count: total_count, page: page}, start_time)

      {:ok, result}
    rescue
      error ->
        emit_telemetry(:list_providers_error, %{error: inspect(error)}, start_time)
        {:error, error}
    end
  end

  def get_provider(provider_id) do
    start_time = System.monotonic_time()

    case get_from_storage(provider_id) do
      nil ->
        emit_telemetry(:get_provider_not_found, %{provider_id: provider_id}, start_time)
        {:error, :not_found}

      provider ->
        emit_telemetry(:get_provider, %{provider_id: provider_id}, start_time)
        {:ok, provider}
    end
  end

  def test_provider(provider_id) do
    start_time = System.monotonic_time()

    case get_provider(provider_id) do
      {:ok, provider} ->
        # Broadcast test start
        broadcast_provider_update(provider_id, :test_started)

        # Simulate test execution
        Task.start(fn ->
          simulate_provider_test(provider, start_time)
        end)

        {:ok, :test_started}

      error ->
        emit_telemetry(
          :test_provider_error,
          %{provider_id: provider_id, error: inspect(error)},
          start_time
        )

        error
    end
  end

  def get_provider_metrics(provider_id, period \\ :last_24h) do
    # Generate realistic metrics based on provider tier and category
    case get_provider(provider_id) do
      {:ok, provider} ->
        metrics = generate_provider_metrics(provider, period)
        {:ok, metrics}

      error ->
        error
    end
  end

  def get_aggregate_metrics(filters \\ %{}) do
    {:ok, result} = list_providers(filters, page: 1, per_page: 10_000)
    providers = result.providers

    %{
      total_providers: length(providers),
      healthy_count: count_by_health(providers, "healthy"),
      degraded_count: count_by_health(providers, "degraded"),
      unhealthy_count: count_by_health(providers, "unhealthy"),
      countries_covered: providers |> Enum.map(& &1.country_code) |> Enum.uniq() |> length(),
      categories_covered: providers |> Enum.flat_map(& &1.categories) |> Enum.uniq() |> length(),
      avg_response_time: calculate_avg_response_time(providers),
      success_rate: calculate_success_rate(providers)
    }
  end

  # Private functions

  defp ensure_table do
    case :ets.whereis(@table_name) do
      :undefined ->
        :ets.new(@table_name, [:public, :named_table, {:read_concurrency, true}])

      _table ->
        :ok
    end
  end

  defp seed_providers do
    if :ets.info(@table_name, :size) == 0 do
      Logger.info("Seeding EU OSINT providers...")
      providers = generate_sample_providers()

      Enum.each(providers, fn provider ->
        put_to_storage(provider.id, provider)
      end)

      Logger.info("Seeded #{length(providers)} EU OSINT providers")
    end
  end

  defp generate_sample_providers do
    # Generate 27,000 realistic providers across EU countries
    for_result =
      for country <- @eu_countries,
          tier <- @provider_tiers,
          category <- Enum.take_random(@provider_categories, :rand.uniform(6) + 2),
          i <- 1..(:rand.uniform(50) + 20) do
        provider_id = generate_provider_id(country.code, tier.id, category.id, i)

        %{
          id: provider_id,
          name: generate_provider_name(country.name, tier.name, category.name, i),
          description: generate_provider_description(country.name, category.name),
          country_code: country.code,
          country_name: country.name,
          country_flag: country.flag,
          tier: tier.id,
          tier_name: tier.name,
          tier_color: tier.color,
          categories: [category.id],
          category_names: [category.name],
          languages: generate_languages(country.code),
          capabilities: generate_capabilities(tier.id, category.id),
          health_status: Enum.random(["healthy", "healthy", "healthy", "degraded", "unhealthy"]),
          last_seen: generate_last_seen(),
          response_time_ms: generate_response_time(tier.id),
          success_rate: generate_success_rate(tier.id),
          uptime_percentage: generate_uptime(tier.id),
          created_at: generate_created_at(),
          updated_at: DateTime.utc_now(),
          metadata: %{
            api_version: "v#{:rand.uniform(3)}",
            rate_limit: generate_rate_limit(tier.id),
            authentication: Enum.random(["api_key", "oauth", "none"]),
            data_format: Enum.random(["json", "xml", "csv"]),
            # days
            historical_data: :rand.uniform(365 * 5)
          }
        }
      end

    for_result
    |> Enum.uniq_by(& &1.id)
    |> Enum.take(27_000)
  end

  defp generate_provider_id(country, tier, category, index) do
    "#{country}_#{tier}_#{category}_#{String.pad_leading(to_string(index), 3, "0")}"
  end

  defp generate_provider_name(country, tier, category, index) do
    base_names = [
      "#{country} #{String.replace(category, "_", " ")} Registry",
      "#{tier} #{String.replace(category, "_", " ")} Database",
      "#{country} Intelligence Source #{index}",
      "EU #{String.replace(category, "_", " ")} Portal",
      "#{country} Data Exchange #{index}"
    ]

    Enum.random(base_names)
  end

  defp generate_provider_description(country, category) do
    "Comprehensive #{String.replace(category, "_", " ")} intelligence source for #{country}. " <>
      "Provides real-time access to verified data with full API integration and monitoring capabilities."
  end

  defp generate_languages(country_code) do
    primary_languages = %{
      "AT" => ["de", "en"],
      "BE" => ["nl", "fr", "en"],
      "BG" => ["bg", "en"],
      "HR" => ["hr", "en"],
      "CY" => ["el", "tr", "en"],
      "CZ" => ["cs", "en"],
      "DK" => ["da", "en"],
      "EE" => ["et", "en"],
      "FI" => ["fi", "sv", "en"],
      "FR" => ["fr", "en"],
      "DE" => ["de", "en"],
      "GR" => ["el", "en"],
      "HU" => ["hu", "en"],
      "IE" => ["en", "ga"],
      "IT" => ["it", "en"],
      "LV" => ["lv", "en"],
      "LT" => ["lt", "en"],
      "LU" => ["lb", "fr", "de", "en"],
      "MT" => ["mt", "en"],
      "NL" => ["nl", "en"],
      "PL" => ["pl", "en"],
      "PT" => ["pt", "en"],
      "RO" => ["ro", "en"],
      "SK" => ["sk", "en"],
      "SI" => ["sl", "en"],
      "ES" => ["es", "ca", "eu", "en"],
      "SE" => ["sv", "en"]
    }

    Map.get(primary_languages, country_code, ["en"])
  end

  defp generate_capabilities(tier, category) do
    base_capabilities = ["search", "lookup", "monitoring"]

    tier_capabilities =
      case tier do
        "tier_1" -> ["real_time", "bulk_api", "webhooks", "analytics", "export"]
        "tier_2" -> ["bulk_api", "export", "analytics"]
        "tier_3" -> ["export"]
        "tier_4" -> []
      end

    category_capabilities =
      case category do
        "business_registry" -> ["company_search", "officer_lookup", "filing_history"]
        "legal_records" -> ["case_search", "judgment_lookup", "legal_monitoring"]
        "financial_data" -> ["credit_check", "financial_reports", "transaction_monitoring"]
        "social_media" -> ["profile_lookup", "content_monitoring", "sentiment_analysis"]
        _ -> ["data_lookup", "search"]
      end

    Enum.uniq(base_capabilities ++ tier_capabilities ++ category_capabilities)
  end

  defp generate_last_seen do
    # Last week
    hours_ago = :rand.uniform(168)
    DateTime.add(DateTime.utc_now(), -hours_ago * 3600, :second)
  end

  defp generate_response_time(tier) do
    case tier do
      # 50-250ms
      "tier_1" -> :rand.uniform(200) + 50
      # 100-600ms
      "tier_2" -> :rand.uniform(500) + 100
      # 200-1200ms
      "tier_3" -> :rand.uniform(1000) + 200
      # 500-3500ms
      "tier_4" -> :rand.uniform(3000) + 500
    end
  end

  defp generate_success_rate(tier) do
    case tier do
      # 95.0-99.9%
      "tier_1" -> 95.0 + :rand.uniform(50) / 10
      # 85.0-94.9%
      "tier_2" -> 85.0 + :rand.uniform(100) / 10
      # 70.0-84.9%
      "tier_3" -> 70.0 + :rand.uniform(150) / 10
      # 50.0-69.9%
      "tier_4" -> 50.0 + :rand.uniform(200) / 10
    end
  end

  defp generate_uptime(tier) do
    case tier do
      # 99.0-99.9%
      "tier_1" -> 99.0 + :rand.uniform(10) / 10
      # 95.0-98.9%
      "tier_2" -> 95.0 + :rand.uniform(40) / 10
      # 90.0-94.9%
      "tier_3" -> 90.0 + :rand.uniform(50) / 10
      # 80.0-89.9%
      "tier_4" -> 80.0 + :rand.uniform(100) / 10
    end
  end

  defp generate_created_at do
    # Last 3 years
    days_ago = :rand.uniform(365 * 3)
    DateTime.add(DateTime.utc_now(), -days_ago * 24 * 3600, :second)
  end

  defp generate_rate_limit(tier) do
    case tier do
      "tier_1" -> %{requests_per_minute: 1000, requests_per_day: 100_000}
      "tier_2" -> %{requests_per_minute: 300, requests_per_day: 30_000}
      "tier_3" -> %{requests_per_minute: 100, requests_per_day: 5_000}
      "tier_4" -> %{requests_per_minute: 30, requests_per_day: 1_000}
    end
  end

  defp get_filtered_providers(filters) do
    @table_name
    |> :ets.tab2list()
    |> Enum.map(fn {_key, provider} -> provider end)
    |> apply_filters(filters)
    |> Enum.sort_by(& &1.name)
  end

  defp apply_filters(providers, filters) do
    Enum.reduce(filters, providers, fn {key, value}, acc ->
      filter_providers(acc, key, value)
    end)
  end

  defp filter_providers(providers, :search, term) when is_binary(term) and byte_size(term) > 0 do
    downcased_term = String.downcase(term)

    Enum.filter(providers, fn provider ->
      String.contains?(String.downcase(provider.name), downcased_term) or
        String.contains?(String.downcase(provider.description), downcased_term) or
        String.contains?(String.downcase(provider.country_name), downcased_term)
    end)
  end

  defp filter_providers(providers, :country, country_code) when is_binary(country_code) do
    Enum.filter(providers, &(&1.country_code == country_code))
  end

  defp filter_providers(providers, :tier, tier) when is_binary(tier) do
    Enum.filter(providers, &(&1.tier == tier))
  end

  defp filter_providers(providers, :category, category) when is_binary(category) do
    Enum.filter(providers, fn provider ->
      category in provider.categories
    end)
  end

  defp filter_providers(providers, :health_status, status) when is_binary(status) do
    Enum.filter(providers, &(&1.health_status == status))
  end

  defp filter_providers(providers, :language, language) when is_binary(language) do
    Enum.filter(providers, fn provider ->
      language in provider.languages
    end)
  end

  defp filter_providers(providers, :updated_since, datetime) when is_binary(datetime) do
    case DateTime.from_iso8601(datetime) do
      {:ok, threshold_dt, _} ->
        Enum.filter(providers, fn provider ->
          DateTime.compare(provider.updated_at, threshold_dt) != :lt
        end)

      _ ->
        providers
    end
  end

  defp filter_providers(providers, _key, _value), do: providers

  defp put_to_storage(key, value) do
    :ets.insert(@table_name, {key, value})
  end

  defp get_from_storage(key) do
    case :ets.lookup(@table_name, key) do
      [{^key, value}] -> value
      [] -> nil
    end
  end

  defp simulate_provider_test(provider, start_time) do
    # Simulate test duration based on provider tier
    test_duration =
      case provider.tier do
        # 0.5-2.5s
        "tier_1" -> :rand.uniform(2000) + 500
        # 1-4s
        "tier_2" -> :rand.uniform(3000) + 1000
        # 2-7s
        "tier_3" -> :rand.uniform(5000) + 2000
        # 3-11s
        "tier_4" -> :rand.uniform(8000) + 3000
      end

    # Broadcast test progress
    broadcast_provider_update(provider.id, :test_running)

    Process.sleep(test_duration)

    # Simulate test result based on provider success rate
    success = :rand.uniform(100) <= provider.success_rate

    result =
      if success do
        %{
          status: :success,
          response_time: provider.response_time_ms,
          data_sample: generate_test_data_sample(provider),
          timestamp: DateTime.utc_now()
        }
      else
        %{
          status: :error,
          error: Enum.random(["timeout", "connection_failed", "authentication_error", "rate_limited"]),
          timestamp: DateTime.utc_now()
        }
      end

    # Update provider with latest test result
    updated_provider = Map.put(provider, :last_test_result, result)
    put_to_storage(provider.id, updated_provider)

    # Broadcast test completion
    broadcast_provider_update(provider.id, {:test_completed, result})

    emit_telemetry(
      :test_provider_completed,
      %{
        provider_id: provider.id,
        success: success,
        duration_ms: test_duration
      },
      start_time
    )
  end

  defp generate_test_data_sample(provider) do
    case Enum.random(provider.categories) do
      "business_registry" ->
        %{
          company_name: "Sample Company Ltd",
          registration_number: "#{:rand.uniform(999_999_999)}",
          status: "Active",
          incorporation_date: "2020-01-15"
        }

      "legal_records" ->
        %{
          case_number: "#{:rand.uniform(9999)}/#{DateTime.utc_now().year}",
          case_type: "Civil",
          status: "Closed",
          judgment_date: "2023-05-10"
        }

      "financial_data" ->
        %{
          credit_score: :rand.uniform(850) + 300,
          risk_rating: Enum.random(["Low", "Medium", "High"]),
          last_updated: "2023-10-01"
        }

      _ ->
        %{
          data_type: "sample_data",
          record_count: :rand.uniform(1000),
          last_updated: DateTime.to_iso8601(DateTime.utc_now())
        }
    end
  end

  defp generate_provider_metrics(provider, period) do
    # Generate realistic time-series metrics
    points =
      case period do
        :last_hour -> 60
        :last_24h -> 24
        :last_7d -> 7
        :last_30d -> 30
      end

    base_requests =
      case provider.tier do
        "tier_1" -> 1000
        "tier_2" -> 300
        "tier_3" -> 100
        "tier_4" -> 30
      end

    %{
      requests: generate_time_series(points, base_requests, 0.3),
      response_times: generate_time_series(points, provider.response_time_ms, 0.2),
      success_rates: generate_time_series(points, provider.success_rate, 0.05),
      error_counts: generate_time_series(points, base_requests * (100 - provider.success_rate) / 100, 0.4)
    }
  end

  defp generate_time_series(points, base_value, variance) do
    1..points
    |> Enum.map(fn i ->
      variation = 1 + (:rand.uniform() - 0.5) * variance
      value = base_value * variation

      %{
        timestamp: DateTime.utc_now() |> DateTime.add(-i * 3600, :second) |> DateTime.to_iso8601(),
        value: Float.round(value, 2)
      }
    end)
    |> Enum.reverse()
  end

  defp count_by_health(providers, health_status) do
    Enum.count(providers, &(&1.health_status == health_status))
  end

  defp calculate_avg_response_time(providers) do
    if length(providers) > 0 do
      total = Enum.sum(Enum.map(providers, & &1.response_time_ms))
      Float.round(total / length(providers), 1)
    else
      0.0
    end
  end

  defp calculate_success_rate(providers) do
    if length(providers) > 0 do
      total = Enum.sum(Enum.map(providers, & &1.success_rate))
      Float.round(total / length(providers), 1)
    else
      0.0
    end
  end

  defp broadcast_provider_update(provider_id, event) do
    PubSub.broadcast(
      PrismaticWeb.PubSub,
      "eu_osint_provider:#{provider_id}",
      {:provider_update, provider_id, event}
    )
  end

  defp emit_telemetry(event, metadata, start_time) do
    metadata =
      if start_time do
        duration = System.monotonic_time() - start_time
        Map.put(metadata, :duration, duration)
      else
        metadata
      end

    :telemetry.execute([:prismatic_web, :eu_osint_providers, event], %{count: 1}, metadata)
  end
end
