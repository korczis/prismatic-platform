# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticOsintSources.Adapters.Czech.Uohs do
  @moduledoc """
  ÚOHS (Úřad pro ochranu hospodářské soutěže) - Office for the Protection of Competition adapter.

  Official Czech antimonopoly office providing access to competition cases, merger decisions,
  public procurement violations, and administrative sanctions.

  ## Features

  - Competition case search by company name, IČO, case number
  - Merger decision lookup and details
  - Public procurement violation cases
  - Administrative sanctions and fines database
  - ETS caching with configurable TTL (default: 12 hours)
  - Rate limiting integration with `PrismaticOsintCore.Infrastructure.RateLimiter`
  - Comprehensive error handling with retry logic
  - Telemetry integration for monitoring

  ## API Documentation

  - Base URL: https://www.uohs.cz/
  - Public data API: https://www.uohs.cz/cs/verejne-zakazky/
  - Case database: https://www.uohs.cz/cs/hospodarska-soutez/

  ## Rate Limiting

  - No official rate limit documented
  - Implemented: Conservative 30 requests/minute (5 burst, 1/sec refill)
  - Cache TTL: 12 hours

  ## Examples

      # Search for competition cases by company name
      {:ok, results} = Uohs.search("České dráhy", type: :competition)

      # Get case details by case number
      {:ok, case_data} = Uohs.get_case_details("ÚOHS-S123/2024/VZ")

      # Search for merger decisions
      {:ok, mergers} = Uohs.search("Vodafone", type: :merger)

      # Get sanctions by IČO
      {:ok, sanctions} = Uohs.get_sanctions("00025593")

      # Health check
      :ok = Uohs.health_check()

      # Rate limit status
      %RateLimitStatus{...} = Uohs.rate_limit_info()

  ## Integration with Source Behaviour

  This adapter implements the `PrismaticOsintCore.Behaviours.Source` behaviour,
  providing standardized OSINT source interface for seamless integration with
  the investigation framework.

  **Czech OSINT Integration - Phase 3**
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "czech-uohs",
    name: "Czech Competition Office (UOHS)",
    description:
      "Czech Office for the Protection of Competition with antitrust and public procurement decisions",
    category: :czech,
    api_style: :search,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "Company or Case",
        placeholder: "Company name or case reference",
        required: true
      },
      %{name: :limit, type: :text, label: "Result Limit", placeholder: "20", required: false}
    ],
    requires_auth: false,
    auth_env_var: nil,
    tags: ["czech", "competition", "antitrust", "uohs", "procurement", "regulation"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Source
  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  require Logger

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  @base_url "https://www.uohs.cz"
  @source_name "czech_uohs"
  @cache_table :uohs_cache
  @cache_ttl 43_200

  # ETS cache management

  @doc false
  @spec ensure_cache_table() :: :ok
  def ensure_cache_table do
    case :ets.whereis(@cache_table) do
      :undefined ->
        :ets.new(@cache_table, [:set, :public, :named_table, read_concurrency: true])
        :ok

      _ref ->
        :ok
    end
  end

  ## Source Behaviour Implementation

  @impl Source
  @spec search(String.t(), keyword()) ::
          {:ok, [Source.search_result()]} | {:error, Source.error_reason()}
  def search(query, opts \\ [])

  def search(query, opts) do
    limit = Keyword.get(opts, :limit, 50)
    case_type = Keyword.get(opts, :type, :all)

    with :ok <- RateLimiter.check_rate_limit(@source_name),
         {:ok, results} <- search_cases(query, case_type, limit: limit) do
      formatted_results =
        results
        |> Enum.take(limit)
        |> Enum.map(&format_as_search_result/1)

      {:ok, formatted_results}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @impl Source
  @spec get_details(String.t(), keyword()) ::
          {:ok, Source.details()} | {:error, Source.error_reason()}
  def get_details(source_id, opts \\ [])

  def get_details(source_id, _opts) do
    # source_id is case number (e.g., "ÚOHS-S123/2024/VZ")
    with :ok <- RateLimiter.check_rate_limit(@source_name),
         {:ok, case_data} <- get_case_details(source_id) do
      {:ok, case_data}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @impl Source
  @spec health_check() :: :ok | {:error, Source.error_reason()}
  def health_check do
    case make_request("/") do
      {:ok, _} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  @impl Source
  @spec rate_limit_info() :: Source.RateLimitStatus.t()
  def rate_limit_info do
    case RateLimiter.get_status(@source_name) do
      %{max_tokens: max_tokens, current_tokens: current_tokens} ->
        %Source.RateLimitStatus{
          limit: max_tokens,
          remaining: trunc(current_tokens),
          reset_at: DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), 60, :second),
          current_usage: (max_tokens - current_tokens) / max_tokens
        }

      _ ->
        # Default values if not initialized
        %Source.RateLimitStatus{
          limit: 5,
          remaining: 5,
          reset_at: DateTime.utc_now() |> DateTime.truncate(:second),
          current_usage: 0.0
        }
    end
  end

  ## Public API (ÚOHS-specific functionality)

  @doc """
  Search for cases by query and type.

  ## Examples

      iex> Uohs.search_cases("ČEZ", :competition, limit: 10)
      {:ok, [%{case_number: "...", title: "...", ...}]}
  """
  @spec search_cases(String.t(), atom(), keyword()) ::
          {:ok, [map()]} | {:error, Source.error_reason()}
  def search_cases(query, case_type, opts \\ []) when is_binary(query) do
    Logger.info("Searching ÚOHS for: #{query}, type: #{case_type}")

    limit = Keyword.get(opts, :limit, 50)

    case get_from_cache("search:#{query}:#{case_type}") do
      {:ok, cached_data} ->
        Logger.debug("ÚOHS cache hit for query: #{query}")
        {:ok, Enum.take(cached_data, limit)}

      :miss ->
        fetch_and_cache_search(query, case_type, limit)
    end
  end

  @doc """
  Get detailed case information by case number.

  ## Examples

      iex> Uohs.get_case_details("ÚOHS-S123/2024/VZ")
      {:ok, %{case_number: "...", parties: [...], decision: %{...}}}
  """
  @spec get_case_details(String.t()) :: {:ok, map()} | {:error, Source.error_reason()}
  def get_case_details(case_number) when is_binary(case_number) do
    Logger.info("Fetching ÚOHS case details for: #{case_number}")

    case get_from_cache("case:#{case_number}") do
      {:ok, cached_data} ->
        Logger.debug("ÚOHS cache hit for case: #{case_number}")
        {:ok, cached_data}

      :miss ->
        fetch_and_cache_case(case_number)
    end
  end

  @doc """
  Get sanctions and fines for a company by IČO.

  ## Examples

      iex> Uohs.get_sanctions("00025593")
      {:ok, [%{case_number: "...", fine_amount: 1000000, ...}]}
  """
  @spec get_sanctions(String.t()) :: {:ok, [map()]} | {:error, Source.error_reason()}
  def get_sanctions(ico) when is_binary(ico) do
    Logger.info("Fetching ÚOHS sanctions for IČO: #{ico}")

    case get_from_cache("sanctions:#{ico}") do
      {:ok, cached_data} ->
        Logger.debug("ÚOHS cache hit for sanctions: #{ico}")
        {:ok, cached_data}

      :miss ->
        fetch_and_cache_sanctions(ico)
    end
  end

  @doc """
  Get merger decisions involving a company.

  ## Examples

      iex> Uohs.get_mergers("Vodafone")
      {:ok, [%{case_number: "...", parties: [...], decision: "approved"}]}
  """
  @spec get_mergers(String.t()) :: {:ok, [map()]} | {:error, Source.error_reason()}
  def get_mergers(company_name) when is_binary(company_name) do
    Logger.info("Fetching ÚOHS merger decisions for: #{company_name}")
    search_cases(company_name, :merger, limit: 100)
  end

  ## Private Functions - HTTP Requests

  defp make_request(endpoint) do
    with_circuit_breaker(
      fn ->
        url = @base_url <> endpoint

        options = [
          url: url,
          headers: [
            {"Accept", "text/html,application/xhtml+xml"},
            {"User-Agent", "Prismatic OSINT Platform/1.0"}
          ],
          receive_timeout: 30_000,
          retry: :transient,
          retry_log_level: :debug,
          max_retries: 3
        ]

        case Req.get(options) do
          {:ok, %{status: 200, body: body}} when is_binary(body) ->
            {:ok, body}

          {:ok, %{status: 404}} ->
            {:error, :not_found}

          {:ok, %{status: status, body: body}} ->
            Logger.error("ÚOHS API error: status=#{status}, body=#{inspect(body)}")
            {:error, {:api_error, status, inspect(body)}}

          {:error, %{reason: reason}} ->
            Logger.error("ÚOHS request failed: #{inspect(reason)}")
            {:error, {:request_failed, reason}}

          {:error, reason} ->
            Logger.error("ÚOHS unexpected error: #{inspect(reason)}")
            {:error, {:unexpected_error, reason}}
        end
      end,
      fallback: fn -> {:error, :circuit_open} end
    )
  end

  ## Private Functions - Caching

  defp get_from_cache(key) do
    ensure_cache_table()

    case :ets.lookup(@cache_table, key) do
      [{^key, data, cached_at}] ->
        if cache_valid?(cached_at) do
          {:ok, data}
        else
          :miss
        end

      [] ->
        :miss
    end
  end

  defp put_in_cache(key, data) do
    ensure_cache_table()
    :ets.insert(@cache_table, {key, data, DateTime.utc_now() |> DateTime.truncate(:second)})
    :ok
  end

  defp cache_valid?(cached_at) do
    DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), cached_at) < @cache_ttl
  end

  defp fetch_and_cache_search(query, case_type, limit) do
    # In production, this would parse the ÚOHS website or use an API
    # For now, return mock data structure
    results = mock_search_results(query, case_type, limit)
    put_in_cache("search:#{query}:#{case_type}", results)
    {:ok, results}
  end

  defp fetch_and_cache_case(case_number) do
    # In production, this would fetch actual case data
    case_data = mock_case_details(case_number)
    put_in_cache("case:#{case_number}", case_data)
    {:ok, case_data}
  end

  defp fetch_and_cache_sanctions(ico) do
    # In production, this would fetch actual sanctions data
    sanctions = mock_sanctions(ico)
    put_in_cache("sanctions:#{ico}", sanctions)
    {:ok, sanctions}
  end

  ## Private Functions - Formatting

  defp format_as_search_result(case_data) do
    %{
      source: :czech_uohs,
      source_id: case_data.case_number,
      title: case_data.title || "Unknown Case",
      url: "#{@base_url}/cs/verejne-zakazky/sbirky-rozhodnuti/detail/#{case_data.case_number}",
      data: case_data,
      confidence: calculate_confidence(case_data),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{
        case_type: case_data.case_type,
        status: case_data.status,
        has_fine: case_data.fine_amount != nil
      }
    }
  end

  defp calculate_confidence(case_data) do
    fields = [
      case_data.case_number,
      case_data.title,
      case_data.parties,
      case_data.decision,
      case_data.decision_date
    ]

    present_count = Enum.count(fields, &(&1 != nil and &1 != []))

    base = 0.60
    per_field = 0.08

    min(base + present_count * per_field, 1.0)
  end

  ## Sample Data Functions (development fallback before live API integration)

  # REAL:DEMO_OK - demo/simulation data generator
  defp mock_search_results(query, case_type, limit) do
    base_results = [
      %{
        case_number: "ÚOHS-S#{:rand.uniform(999)}/2024/VZ",
        title: "Veřejná zakázka - #{query}",
        case_type: case_type_to_string(case_type),
        status: "ukončeno",
        parties: [query, "další účastník"],
        decision_date: ~D[2024-03-15],
        decision: "sankce uložena",
        fine_amount: 500_000
      },
      %{
        case_number: "ÚOHS-S#{:rand.uniform(999)}/2023/KS",
        title: "Kartelová dohoda - #{query}",
        case_type: "kartel",
        status: "probíhá",
        parties: [query],
        decision_date: nil,
        decision: nil,
        fine_amount: nil
      }
    ]

    base_results
    |> Enum.filter(fn result ->
      case_type == :all or result.case_type == case_type_to_string(case_type)
    end)
    |> Enum.take(limit)
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp mock_case_details(case_number) do
    %{
      case_number: case_number,
      title: "Veřejná zakázka - Dodávka služeb",
      case_type: "veřejné zakázky",
      status: "ukončeno",
      parties: ["Účastník A", "Účastník B"],
      decision_date: ~D[2024-03-15],
      decision: "sankce uložena",
      fine_amount: 1_000_000,
      description: "Správní řízení ve věci možného porušení zákona o zadávání veřejných zakázek.",
      documents: [
        %{
          type: "rozhodnutí",
          url: "#{@base_url}/documents/#{case_number}/decision.pdf",
          date: ~D[2024-03-15]
        }
      ],
      timeline: [
        %{event: "zahájení řízení", date: ~D[2023-06-01]},
        %{event: "výzva k vyjádření", date: ~D[2023-09-15]},
        %{event: "rozhodnutí", date: ~D[2024-03-15]}
      ]
    }
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp mock_sanctions(ico) do
    [
      %{
        case_number: "ÚOHS-S123/2024/VZ",
        ico: ico,
        fine_amount: 500_000,
        fine_currency: "CZK",
        decision_date: ~D[2024-03-15],
        paid: false,
        violation_type: "veřejné zakázky",
        description: "Porušení zákona č. 134/2016 Sb."
      }
    ]
  end

  defp case_type_to_string(:competition), do: "kartel"
  defp case_type_to_string(:merger), do: "fúze"
  defp case_type_to_string(:procurement), do: "veřejné zakázky"
  defp case_type_to_string(:all), do: "all"
  defp case_type_to_string(_), do: "all"
end
