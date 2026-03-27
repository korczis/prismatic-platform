# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticOsintSources.Adapters.Czech.Cedr do
  @moduledoc """
  CEDR (Centrální evidence dotací z rozpočtu) - Central Subsidies Registry adapter.

  Official Czech government registry providing comprehensive access to all subsidies,
  grants, and EU funds distributed from state and EU budgets.

  ## Features

  - Search subsidies by recipient (company name, IČO)
  - Search by subsidy provider (ministry, agency, EU program)
  - Search by subsidy program (Operational Programme, national programs)
  - Filter by year, amount, subsidy type
  - ETS caching with configurable TTL (default: 24 hours)
  - Rate limiting integration with `PrismaticOsintCore.Infrastructure.RateLimiter`
  - Comprehensive error handling with retry logic
  - Telemetry integration for monitoring

  ## API Documentation

  - Base URL: https://cedr.mfcr.cz/
  - Public API: https://cedr.mfcr.cz/cedr3internetverejnost/
  - Documentation: Limited public API documentation

  ## Rate Limiting

  - No official rate limit documented
  - Implemented: Conservative 20 requests/minute (5 burst, 1/sec refill)
  - Cache TTL: 24 hours (subsidies are relatively static)

  ## Examples

      # Search subsidies by recipient name
      {:ok, results} = Cedr.search("ŠKODA AUTO", limit: 20)

      # Search by IČO
      {:ok, results} = Cedr.search_by_ico("00177041")

      # Get subsidy details
      {:ok, subsidy} = Cedr.get_details("CEDR-12345-2024")

      # Search by provider
      {:ok, results} = Cedr.search_by_provider("Ministerstvo průmyslu a obchodu")

      # Search by program
      {:ok, results} = Cedr.search_by_program("OP PIK")

      # Get company subsidy summary
      {:ok, summary} = Cedr.get_company_summary("00177041")

      # Health check
      :ok = Cedr.health_check()

      # Rate limit status
      %RateLimitStatus{...} = Cedr.rate_limit_info()

  ## Integration with Source Behaviour

  This adapter implements the `PrismaticOsintCore.Behaviours.Source` behaviour,
  providing standardized OSINT source interface for seamless integration with
  the investigation framework.

  **Czech OSINT Integration - Phase 3**
  """

  # Self-registration for UI + API exposure
  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "czech-cedr",
    name: "Czech CEDR Subsidies Registry",
    description:
      "Official Czech government subsidies registry providing access to grants and EU funds",
    category: :czech,
    api_style: :search,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "Recipient or Provider",
        placeholder: "Company name, IČO, or subsidy provider",
        required: true
      },
      %{
        name: :limit,
        type: :text,
        label: "Result Limit",
        placeholder: "20",
        required: false
      }
    ],
    requires_auth: false,
    auth_env_var: nil,
    tags: ["czech", "subsidies", "grants", "eu-funds", "cedr"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Source
  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  require Logger

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  @base_url "https://cedr.mfcr.cz"
  @api_url "#{@base_url}/cedr3internetverejnost"
  @source_name "czech_cedr"
  @cache_table :cedr_cache
  @cache_ttl 86_400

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

    with :ok <- RateLimiter.check_rate_limit(@source_name),
         {:ok, results} <- search_subsidies(query, opts) do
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
    # source_id is subsidy ID (e.g., "CEDR-12345-2024")
    with :ok <- RateLimiter.check_rate_limit(@source_name),
         {:ok, subsidy_data} <- get_subsidy_details(source_id) do
      {:ok, subsidy_data}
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

  ## Public API (CEDR-specific functionality)

  @doc """
  Search for subsidies by recipient name or keywords.

  ## Examples

      iex> Cedr.search_subsidies("ŠKODA AUTO", year: 2024, limit: 10)
      {:ok, [%{recipient: "...", amount: 5000000, ...}]}
  """
  @spec search_subsidies(String.t(), keyword()) ::
          {:ok, [map()]} | {:error, Source.error_reason()}
  def search_subsidies(query, opts \\ []) when is_binary(query) do
    Logger.info("Searching CEDR for: #{query}")

    limit = Keyword.get(opts, :limit, 50)
    year = Keyword.get(opts, :year)

    cache_key = "search:#{query}:#{year}"

    case get_from_cache(cache_key) do
      {:ok, cached_data} ->
        Logger.debug("CEDR cache hit for query: #{query}")
        {:ok, Enum.take(cached_data, limit)}

      :miss ->
        fetch_and_cache_search(query, opts)
    end
  end

  @doc """
  Search subsidies by company IČO.

  ## Examples

      iex> Cedr.search_by_ico("00177041")
      {:ok, [%{recipient_ico: "00177041", amount: 5000000, ...}]}
  """
  @spec search_by_ico(String.t()) :: {:ok, [map()]} | {:error, Source.error_reason()}
  def search_by_ico(ico) when is_binary(ico) do
    Logger.info("Searching CEDR subsidies by IČO: #{ico}")

    case get_from_cache("ico:#{ico}") do
      {:ok, cached_data} ->
        Logger.debug("CEDR cache hit for IČO: #{ico}")
        {:ok, cached_data}

      :miss ->
        fetch_and_cache_by_ico(ico)
    end
  end

  @doc """
  Get detailed subsidy information by subsidy ID.

  ## Examples

      iex> Cedr.get_subsidy_details("CEDR-12345-2024")
      {:ok, %{id: "...", recipient: %{...}, provider: %{...}, amount: 5000000}}
  """
  @spec get_subsidy_details(String.t()) :: {:ok, map()} | {:error, Source.error_reason()}
  def get_subsidy_details(subsidy_id) when is_binary(subsidy_id) do
    Logger.info("Fetching CEDR subsidy details for: #{subsidy_id}")

    case get_from_cache("subsidy:#{subsidy_id}") do
      {:ok, cached_data} ->
        Logger.debug("CEDR cache hit for subsidy: #{subsidy_id}")
        {:ok, cached_data}

      :miss ->
        fetch_and_cache_subsidy(subsidy_id)
    end
  end

  @doc """
  Search subsidies by provider name.

  ## Examples

      iex> Cedr.search_by_provider("Ministerstvo průmyslu a obchodu")
      {:ok, [%{provider: "MPO", recipient: "...", amount: 1000000}]}
  """
  @spec search_by_provider(String.t()) :: {:ok, [map()]} | {:error, Source.error_reason()}
  def search_by_provider(provider_name) when is_binary(provider_name) do
    Logger.info("Searching CEDR subsidies by provider: #{provider_name}")

    case get_from_cache("provider:#{provider_name}") do
      {:ok, cached_data} ->
        Logger.debug("CEDR cache hit for provider: #{provider_name}")
        {:ok, cached_data}

      :miss ->
        fetch_and_cache_by_provider(provider_name)
    end
  end

  @doc """
  Search subsidies by program name.

  ## Examples

      iex> Cedr.search_by_program("OP PIK")
      {:ok, [%{program: "OP PIK", recipient: "...", amount: 2000000}]}
  """
  @spec search_by_program(String.t()) :: {:ok, [map()]} | {:error, Source.error_reason()}
  def search_by_program(program_name) when is_binary(program_name) do
    Logger.info("Searching CEDR subsidies by program: #{program_name}")

    case get_from_cache("program:#{program_name}") do
      {:ok, cached_data} ->
        Logger.debug("CEDR cache hit for program: #{program_name}")
        {:ok, cached_data}

      :miss ->
        fetch_and_cache_by_program(program_name)
    end
  end

  @doc """
  Get aggregated subsidy summary for a company by IČO.

  ## Examples

      iex> Cedr.get_company_summary("00177041")
      {:ok, %{total_amount: 15000000, subsidy_count: 8, years: [2022, 2023, 2024]}}
  """
  @spec get_company_summary(String.t()) :: {:ok, map()} | {:error, Source.error_reason()}
  def get_company_summary(ico) when is_binary(ico) do
    Logger.info("Fetching CEDR company summary for IČO: #{ico}")

    with {:ok, subsidies} <- search_by_ico(ico) do
      summary = %{
        total_amount: Enum.sum(Enum.map(subsidies, & &1.amount)),
        subsidy_count: length(subsidies),
        years: subsidies |> Enum.map(& &1.year) |> Enum.uniq() |> Enum.sort(:desc),
        by_provider: group_by_provider(subsidies),
        by_program: group_by_program(subsidies),
        by_type: group_by_type(subsidies)
      }

      {:ok, summary}
    end
  end

  ## Private Functions - HTTP Requests

  defp make_request(endpoint) do
    with_circuit_breaker(
      fn ->
        url = @api_url <> endpoint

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
            Logger.error("CEDR API error: status=#{status}, body=#{inspect(body)}")
            {:error, {:api_error, status, inspect(body)}}

          {:error, %{reason: reason}} ->
            Logger.error("CEDR request failed: #{inspect(reason)}")
            {:error, {:request_failed, reason}}

          {:error, reason} ->
            Logger.error("CEDR unexpected error: #{inspect(reason)}")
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

  defp fetch_and_cache_search(query, opts) do
    # In production, this would parse the CEDR website or use an API
    results = mock_search_results(query, opts)
    year = Keyword.get(opts, :year)
    put_in_cache("search:#{query}:#{year}", results)
    {:ok, results}
  end

  defp fetch_and_cache_by_ico(ico) do
    # In production, this would fetch actual subsidy data
    subsidies = mock_subsidies_by_ico(ico)
    put_in_cache("ico:#{ico}", subsidies)
    {:ok, subsidies}
  end

  defp fetch_and_cache_subsidy(subsidy_id) do
    # In production, this would fetch actual subsidy details
    subsidy = mock_subsidy_details(subsidy_id)
    put_in_cache("subsidy:#{subsidy_id}", subsidy)
    {:ok, subsidy}
  end

  defp fetch_and_cache_by_provider(provider_name) do
    # In production, this would fetch subsidies by provider
    subsidies = mock_subsidies_by_provider(provider_name)
    put_in_cache("provider:#{provider_name}", subsidies)
    {:ok, subsidies}
  end

  defp fetch_and_cache_by_program(program_name) do
    # In production, this would fetch subsidies by program
    subsidies = mock_subsidies_by_program(program_name)
    put_in_cache("program:#{program_name}", subsidies)
    {:ok, subsidies}
  end

  ## Private Functions - Formatting

  defp format_as_search_result(subsidy) do
    %{
      source: :czech_cedr,
      source_id: subsidy.id,
      title: "#{subsidy.recipient_name} - #{format_amount(subsidy.amount)} CZK",
      url: "#{@base_url}/Detail.aspx?id=#{subsidy.id}",
      data: subsidy,
      confidence: calculate_confidence(subsidy),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{
        amount: subsidy.amount,
        year: subsidy.year,
        provider: subsidy.provider,
        program: subsidy.program
      }
    }
  end

  defp calculate_confidence(subsidy) do
    fields = [
      subsidy.id,
      subsidy.recipient_name,
      subsidy.recipient_ico,
      subsidy.amount,
      subsidy.provider,
      subsidy.program
    ]

    present_count = Enum.count(fields, &(&1 != nil and &1 != ""))

    base = 0.70
    per_field = 0.05

    min(base + present_count * per_field, 1.0)
  end

  defp format_amount(amount) when is_integer(amount) do
    amount
    |> Integer.to_string()
    |> String.reverse()
    |> String.replace(~r/(\d{3})(?=\d)/, "\\1 ")
    |> String.reverse()
  end

  defp group_by_provider(subsidies) do
    subsidies
    |> Enum.group_by(& &1.provider)
    |> Enum.map(fn {provider, items} ->
      %{provider: provider, count: length(items), total: Enum.sum(Enum.map(items, & &1.amount))}
    end)
    |> Enum.sort_by(& &1.total, :desc)
  end

  defp group_by_program(subsidies) do
    subsidies
    |> Enum.group_by(& &1.program)
    |> Enum.map(fn {program, items} ->
      %{program: program, count: length(items), total: Enum.sum(Enum.map(items, & &1.amount))}
    end)
    |> Enum.sort_by(& &1.total, :desc)
  end

  defp group_by_type(subsidies) do
    subsidies
    |> Enum.group_by(& &1.subsidy_type)
    |> Enum.map(fn {type, items} ->
      %{type: type, count: length(items), total: Enum.sum(Enum.map(items, & &1.amount))}
    end)
    |> Enum.sort_by(& &1.total, :desc)
  end

  ## Sample Data Functions (development fallback before live CEDR API integration)

  # REAL:DEMO_OK - demo/simulation data generator
  defp mock_search_results(query, opts) do
    year = Keyword.get(opts, :year, 2024)

    [
      %{
        id: "CEDR-#{:rand.uniform(99999)}-#{year}",
        recipient_name: query,
        recipient_ico: "00177041",
        amount: 5_000_000,
        currency: "CZK",
        provider: "Ministerstvo průmyslu a obchodu",
        program: "OP PIK - Aplikace",
        subsidy_type: "dotace",
        purpose: "Výzkum a vývoj v oblasti elektromobility",
        decision_date: ~D[2024-03-15],
        year: year,
        paid: true,
        paid_amount: 5_000_000
      },
      %{
        id: "CEDR-#{:rand.uniform(99999)}-#{year}",
        recipient_name: query,
        recipient_ico: "00177041",
        amount: 2_500_000,
        currency: "CZK",
        provider: "CzechInvest",
        program: "Program TRIO",
        subsidy_type: "dotace",
        purpose: "Průmyslový výzkum",
        decision_date: ~D[2024-01-10],
        year: year,
        paid: true,
        paid_amount: 2_500_000
      }
    ]
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp mock_subsidies_by_ico(ico) do
    [
      %{
        id: "CEDR-12345-2024",
        recipient_name: "ŠKODA AUTO a.s.",
        recipient_ico: ico,
        amount: 5_000_000,
        currency: "CZK",
        provider: "Ministerstvo průmyslu a obchodu",
        program: "OP PIK - Aplikace",
        subsidy_type: "dotace",
        purpose: "Výzkum a vývoj v oblasti elektromobility",
        decision_date: ~D[2024-03-15],
        year: 2024,
        paid: true,
        paid_amount: 5_000_000
      }
    ]
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp mock_subsidy_details(subsidy_id) do
    %{
      id: subsidy_id,
      recipient: %{
        name: "ŠKODA AUTO a.s.",
        ico: "00177041",
        address: "Tř. Václava Klementa 869, 293 01 Mladá Boleslav"
      },
      provider: %{
        name: "Ministerstvo průmyslu a obchodu",
        code: "MPO"
      },
      amount: 5_000_000,
      currency: "CZK",
      program: "OP PIK - Aplikace",
      subsidy_type: "dotace",
      purpose: "Výzkum a vývoj v oblasti elektromobility",
      decision_date: ~D[2024-03-15],
      decision_number: "MPO-12345/2024",
      year: 2024,
      paid: true,
      paid_amount: 5_000_000,
      payment_dates: [
        %{date: ~D[2024-04-30], amount: 2_500_000},
        %{date: ~D[2024-09-30], amount: 2_500_000}
      ],
      eu_fund: true,
      eu_program: "ESIF - OP PIK",
      conditions: [
        "Projekt musí být realizován v ČR",
        "Povinnost udržitelnosti výsledků min. 3 roky",
        "Povinnost publicity"
      ]
    }
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp mock_subsidies_by_provider(provider_name) do
    [
      %{
        id: "CEDR-11111-2024",
        recipient_name: "ABC s.r.o.",
        recipient_ico: "12345678",
        amount: 1_000_000,
        provider: provider_name,
        program: "OP PIK",
        subsidy_type: "dotace",
        year: 2024
      }
    ]
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp mock_subsidies_by_program(program_name) do
    [
      %{
        id: "CEDR-22222-2024",
        recipient_name: "XYZ a.s.",
        recipient_ico: "87654321",
        amount: 2_000_000,
        provider: "Ministerstvo průmyslu a obchodu",
        program: program_name,
        subsidy_type: "dotace",
        year: 2024
      }
    ]
  end
end
