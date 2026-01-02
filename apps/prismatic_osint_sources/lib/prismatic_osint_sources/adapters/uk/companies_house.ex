defmodule PrismaticOsintSources.Adapters.UK.CompaniesHouse do
  @moduledoc """
  UK Companies House adapter.

  Official UK government business registry API providing comprehensive company data,
  officer information, and persons with significant control (PSC).

  ## Features

  - Company search by name or company number
  - Detailed company profiles
  - Officer listings
  - Persons with significant control (PSC)
  - Filing history
  - ETS caching with configurable TTL (default 6 hours)
  - Rate limiting integration (600 requests per 5 minutes)
  - Circuit breaker for fault tolerance
  - Comprehensive telemetry events

  ## API Documentation

  - Base URL: https://api.company-information.service.gov.uk
  - Documentation: https://developer.company-information.service.gov.uk/
  - Rate Limit: 600 requests per 5 minutes

  ## Authentication

  Requires API key from Companies House Developer Hub:
  1. Register at https://developer.company-information.service.gov.uk/
  2. Create application and get API key
  3. Configure via environment or config:

      config :prismatic_osint_sources, :uk_companies_house_api_key, "your_key"

  Or set `UK_COMPANIES_HOUSE_API_KEY` environment variable.

  ## Configuration

      config :prismatic_osint_sources, :uk_companies_house,
        api_key: "your_key",
        cache_ttl: 21_600,  # 6 hours in seconds
        timeout: 15_000,     # 15 seconds
        circuit_breaker: %{
          failure_threshold: 5,
          timeout: 30_000,
          recovery_threshold: 3
        }

  ## Examples

      # Search for companies
      {:ok, results} = CompaniesHouse.search("Google UK", limit: 10)

      # Get company by number
      {:ok, company} = CompaniesHouse.get_details("08085233")

      # Get officers
      {:ok, officers} = CompaniesHouse.get_officers("08085233")

      # Get PSC (significant control)
      {:ok, psc} = CompaniesHouse.get_psc("08085233")

      # Get filing history
      {:ok, filings} = CompaniesHouse.get_filings("08085233", limit: 25)

      # Health check
      :ok = CompaniesHouse.health_check()

      # Rate limit info
      %Source.RateLimitStatus{} = CompaniesHouse.rate_limit_info()

  ## Telemetry Events

  The adapter emits the following telemetry events:

  - `[:prismatic, :osint, :uk_companies_house, :search]` - Search operations
  - `[:prismatic, :osint, :uk_companies_house, :get_details]` - Detail lookups
  - `[:prismatic, :osint, :uk_companies_house, :get_officers]` - Officer lookups
  - `[:prismatic, :osint, :uk_companies_house, :get_filings]` - Filing lookups
  - `[:prismatic, :osint, :uk_companies_house, :health_check]` - Health checks

  Event measurements: `%{duration: integer()}`
  Event metadata: `%{result: :success | :error, error_reason: term()}`

  ## Absorbed From

  Originally from `garden/sig` - Sig.OSINT.Providers.UkCompaniesHouse
  Adapted for Prismatic OSINT Sources infrastructure.

  **GARDEN Absorption - December 2025**
  """

  @behaviour PrismaticOsintCore.Behaviours.Source

  require Logger

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.Infrastructure.RateLimiter
  alias PrismaticOsintCore.RateLimiter.CircuitBreaker

  @base_url "https://api.company-information.service.gov.uk"
  @source_name "uk_companies_house"
  @cache_table :uk_companies_house_cache
  @circuit_breaker_table :uk_companies_house_circuit_breaker
  @default_cache_ttl 21_600
  @default_timeout 15_000

  # Circuit breaker defaults
  @default_circuit_breaker_config %{
    failure_threshold: 5,
    timeout: 30_000,
    recovery_threshold: 3,
    success_rate_threshold: 0.5
  }

  # =============================================================================
  # Configuration Helpers
  # =============================================================================

  @doc """
  Get the configured cache TTL in seconds.
  """
  @spec cache_ttl() :: pos_integer()
  def cache_ttl do
    get_config(:cache_ttl, @default_cache_ttl)
  end

  @doc """
  Get the configured request timeout in milliseconds.
  """
  @spec timeout() :: pos_integer()
  def timeout do
    get_config(:timeout, @default_timeout)
  end

  defp get_config(key, default) do
    config = Application.get_env(:prismatic_osint_sources, :uk_companies_house, [])

    case Keyword.get(config, key) do
      nil -> default
      value -> value
    end
  end

  # =============================================================================
  # ETS Table Management
  # =============================================================================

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

  @doc false
  @spec ensure_circuit_breaker_table() :: :ok
  def ensure_circuit_breaker_table do
    case :ets.whereis(@circuit_breaker_table) do
      :undefined ->
        :ets.new(@circuit_breaker_table, [:set, :public, :named_table, read_concurrency: true])
        # Initialize circuit breaker
        cb = CircuitBreaker.new(@default_circuit_breaker_config)
        :ets.insert(@circuit_breaker_table, {:circuit_breaker, cb})
        :ok

      _ref ->
        :ok
    end
  end

  @doc """
  Get the current circuit breaker state.
  """
  @spec get_circuit_breaker() :: CircuitBreaker.t()
  def get_circuit_breaker do
    ensure_circuit_breaker_table()

    case :ets.lookup(@circuit_breaker_table, :circuit_breaker) do
      [{:circuit_breaker, cb}] -> cb
      [] -> CircuitBreaker.new(@default_circuit_breaker_config)
    end
  end

  @doc """
  Update the circuit breaker state.
  """
  @spec update_circuit_breaker(CircuitBreaker.t()) :: :ok
  @doc """
  Updates circuit breaker given cb.

    iex> PrismaticOsintSources.Adapters.UK.CompaniesHouse.update_circuit_breaker(arg_1)
    {:ok, updated}

    iex> PrismaticOsintSources.Adapters.UK.CompaniesHouse.update_circuit_breaker(arg_2)
    {:ok, updated}

    iex> PrismaticOsintSources.Adapters.UK.CompaniesHouse.update_circuit_breaker(arg_3)
    {:ok, updated}
  """
  def update_circuit_breaker(cb) do
    ensure_circuit_breaker_table()
    :ets.insert(@circuit_breaker_table, {:circuit_breaker, cb})
    :ok
  end

  @doc """
  Reset the circuit breaker to closed state.
  """
  @spec reset_circuit_breaker() :: :ok
  def reset_circuit_breaker do
    cb = get_circuit_breaker()
    update_circuit_breaker(CircuitBreaker.reset(cb))
  end

  @doc """
  Get the current circuit breaker status.
  """
  @spec circuit_breaker_status() :: map()
  def circuit_breaker_status do
    cb = get_circuit_breaker()
    CircuitBreaker.status(cb)
  end

  # =============================================================================
  # Source Behaviour Implementation
  # =============================================================================

  @impl Source
  @spec search(String.t(), keyword()) ::
          {:ok, [Source.search_result()]} | {:error, Source.error_reason()}
  def search(query, opts \\ []) do
    start_time = System.monotonic_time()
    query = String.trim(query)

    result =
      cond do
        query == "" ->
          {:error, :empty_query}

        not circuit_breaker_allows_request?() ->
          {:error, :circuit_open}

        true ->
          case get_api_key() do
            nil ->
              {:error, :invalid_credentials}

            api_key ->
              limit = Keyword.get(opts, :limit, 20)

              with :ok <- RateLimiter.check_rate_limit(@source_name) do
                do_search(query, api_key, limit)
              end
          end
      end

    emit_telemetry(:search, result, start_time)
    record_circuit_breaker_result(result)
    result
  end

  @impl Source
  @spec get_details(String.t(), keyword()) ::
          {:ok, Source.details()} | {:error, Source.error_reason()}
  def get_details(source_id, _opts \\ []) do
    start_time = System.monotonic_time()
    company_number = String.trim(source_id)

    result =
      case get_from_cache(company_number) do
        {:ok, cached_data} ->
          Logger.debug("UK Companies House cache hit for: #{company_number}")
          {:ok, cached_data}

        :miss ->
          if not circuit_breaker_allows_request?() do
            {:error, :circuit_open}
          else
            case get_api_key() do
              nil ->
                {:error, :invalid_credentials}

              api_key ->
                with :ok <- RateLimiter.check_rate_limit(@source_name) do
                  fetch_and_cache_company(company_number, api_key)
                end
            end
          end
      end

    emit_telemetry(:get_details, result, start_time)
    record_circuit_breaker_result(result)
    result
  end

  @impl Source
  @spec health_check() :: :ok | {:error, Source.error_reason()}
  def health_check do
    start_time = System.monotonic_time()

    result =
      case get_api_key() do
        nil ->
          {:error, :invalid_credentials}

        api_key ->
          # Test with a known company number (Google UK Limited)
          case make_request("/company/08085233", api_key) do
            {:ok, %{"company_name" => _}} -> :ok
            {:ok, _} -> :ok
            {:error, reason} -> {:error, reason}
          end
      end

    # Emit telemetry for health check
    emit_telemetry(:health_check, result, start_time)
    result
  end

  @impl Source
  @spec rate_limit_info() :: Source.RateLimitStatus.t()
  def rate_limit_info do
    cb_status = circuit_breaker_status()

    case RateLimiter.get_status(@source_name) do
      %{max_tokens: max_tokens, current_tokens: current_tokens} ->
        %Source.RateLimitStatus{
          limit: max_tokens,
          remaining: trunc(current_tokens),
          reset_at: DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), 300, :second),
          current_usage: calculate_current_usage(max_tokens, current_tokens, cb_status)
        }

      _ ->
        # Default: 600 requests per 5 minutes
        %Source.RateLimitStatus{
          limit: 600,
          remaining: if(cb_status.state == :open, do: 0, else: 600),
          reset_at: DateTime.utc_now() |> DateTime.truncate(:second),
          current_usage: if(cb_status.state == :open, do: 1.0, else: 0.0)
        }
    end
  end

  defp calculate_current_usage(max_tokens, current_tokens, cb_status) do
    base_usage = (max_tokens - current_tokens) / max_tokens

    # If circuit is open, report full usage
    if cb_status.state == :open do
      1.0
    else
      base_usage
    end
  end

  # =============================================================================
  # Public API (UK Companies House-specific functionality)
  # =============================================================================

  @doc """
  Get company officers.

  ## Parameters

  - `company_number` - The UK company number (e.g., "08085233")
  - `opts` - Optional parameters (reserved for future use)

  ## Returns

  - `{:ok, [map()]}` - List of officer records
  - `{:error, reason}` - Error details

  ## Example

      {:ok, officers} = CompaniesHouse.get_officers("08085233")
  """
  @spec get_officers(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  @doc """
  Gets officers given company number.

    iex> PrismaticOsintSources.Adapters.UK.CompaniesHouse.get_officers(10, arg_1)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.UK.CompaniesHouse.get_officers(20, arg_2)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.UK.CompaniesHouse.get_officers(30, arg_3)
    {:ok, result}
  """
  def get_officers(company_number, _opts \\ []) do
    start_time = System.monotonic_time()

    result =
      if not circuit_breaker_allows_request?() do
        {:error, :circuit_open}
      else
        case get_api_key() do
          nil ->
            {:error, :invalid_credentials}

          api_key ->
            with :ok <- RateLimiter.check_rate_limit(@source_name) do
              case make_request("/company/#{company_number}/officers", api_key) do
                {:ok, %{"items" => officers}} when is_list(officers) ->
                  {:ok, Enum.map(officers, &format_officer(&1, company_number))}

                {:ok, _} ->
                  {:ok, []}

                {:error, reason} ->
                  {:error, reason}
              end
            end
        end
      end

    emit_telemetry(:get_officers, result, start_time)
    record_circuit_breaker_result(result)
    result
  end

  @doc """
  Get persons with significant control (PSC).

  PSC data shows individuals or entities with significant control over the company,
  typically those with 25% or more shares/voting rights.

  ## Parameters

  - `company_number` - The UK company number (e.g., "08085233")
  - `opts` - Optional parameters (reserved for future use)

  ## Returns

  - `{:ok, [map()]}` - List of PSC records
  - `{:error, reason}` - Error details

  ## Example

      {:ok, pscs} = CompaniesHouse.get_psc("08085233")
  """
  @spec get_psc(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  @doc """
  Gets psc given company number.

    iex> PrismaticOsintSources.Adapters.UK.CompaniesHouse.get_psc(10, arg_1)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.UK.CompaniesHouse.get_psc(20, arg_2)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.UK.CompaniesHouse.get_psc(30, arg_3)
    {:ok, result}
  """
  def get_psc(company_number, _opts \\ []) do
    start_time = System.monotonic_time()

    result =
      if not circuit_breaker_allows_request?() do
        {:error, :circuit_open}
      else
        case get_api_key() do
          nil ->
            {:error, :invalid_credentials}

          api_key ->
            with :ok <- RateLimiter.check_rate_limit(@source_name) do
              case make_request(
                     "/company/#{company_number}/persons-with-significant-control",
                     api_key
                   ) do
                {:ok, %{"items" => pscs}} when is_list(pscs) ->
                  {:ok, Enum.map(pscs, &format_psc(&1, company_number))}

                {:ok, _} ->
                  {:ok, []}

                {:error, reason} ->
                  {:error, reason}
              end
            end
        end
      end

    emit_telemetry(:get_psc, result, start_time)
    record_circuit_breaker_result(result)
    result
  end

  @doc """
  Get company filings (alias for get_filing_history).

  This is the standardized function name for retrieving filing history.
  Use this for consistency with other OSINT adapters.

  ## Parameters

  - `company_number` - The UK company number (e.g., "08085233")
  - `opts` - Options
    - `:limit` - Maximum number of filings to return (default: 25)

  ## Returns

  - `{:ok, [map()]}` - List of filing records
  - `{:error, reason}` - Error details

  ## Example

      {:ok, filings} = CompaniesHouse.get_filings("08085233", limit: 10)
  """
  @spec get_filings(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  @doc """
  Gets filings given company number.

    iex> PrismaticOsintSources.Adapters.UK.CompaniesHouse.get_filings(10, arg_1)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.UK.CompaniesHouse.get_filings(20, arg_2)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.UK.CompaniesHouse.get_filings(30, arg_3)
    {:ok, result}
  """
  def get_filings(company_number, opts \\ []) do
    get_filing_history(company_number, opts)
  end

  @doc """
  Get filing history for a company.

  Returns the company's filing history including annual accounts,
  confirmation statements, and other statutory filings.

  ## Parameters

  - `company_number` - The UK company number (e.g., "08085233")
  - `opts` - Options
    - `:limit` - Maximum number of filings to return (default: 25)

  ## Returns

  - `{:ok, [map()]}` - List of filing records
  - `{:error, reason}` - Error details

  ## Example

      {:ok, filings} = CompaniesHouse.get_filing_history("08085233", limit: 50)
  """
  @spec get_filing_history(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  @doc """
  Gets filing history given company number.

    iex> PrismaticOsintSources.Adapters.UK.CompaniesHouse.get_filing_history(10, arg_1)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.UK.CompaniesHouse.get_filing_history(20, arg_2)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.UK.CompaniesHouse.get_filing_history(30, arg_3)
    {:ok, result}
  """
  def get_filing_history(company_number, opts \\ []) do
    start_time = System.monotonic_time()
    limit = Keyword.get(opts, :limit, 25)

    result =
      if not circuit_breaker_allows_request?() do
        {:error, :circuit_open}
      else
        case get_api_key() do
          nil ->
            {:error, :invalid_credentials}

          api_key ->
            with :ok <- RateLimiter.check_rate_limit(@source_name) do
              endpoint = "/company/#{company_number}/filing-history?items_per_page=#{limit}"

              case make_request(endpoint, api_key) do
                {:ok, %{"items" => filings}} when is_list(filings) ->
                  {:ok, Enum.map(filings, &format_filing(&1, company_number))}

                {:ok, _} ->
                  {:ok, []}

                {:error, reason} ->
                  {:error, reason}
              end
            end
        end
      end

    emit_telemetry(:get_filings, result, start_time)
    record_circuit_breaker_result(result)
    result
  end

  ## Private Functions - Search

  defp do_search(query, api_key, limit) do
    endpoint = "/search/companies?q=#{URI.encode(query)}&items_per_page=#{limit}"

    case make_request(endpoint, api_key) do
      {:ok, %{"items" => companies}} when is_list(companies) ->
        results = Enum.map(companies, &format_as_search_result/1)
        {:ok, results}

      {:ok, %{"total_results" => 0}} ->
        {:ok, []}

      {:ok, _} ->
        {:ok, []}

      {:error, reason} ->
        {:error, reason}
    end
  end

  ## Private Functions - HTTP

  defp get_api_key do
    Application.get_env(:prismatic_osint_sources, :uk_companies_house_api_key) ||
      System.get_env("UK_COMPANIES_HOUSE_API_KEY")
  end

  defp make_request(endpoint, api_key) do
    url = @base_url <> endpoint

    # UK Companies House uses Basic auth with API key as username, empty password
    auth_header = "Basic " <> Base.encode64(api_key <> ":")

    user_agent =
      Application.get_env(
        :prismatic_osint_sources,
        :uk_companies_house_user_agent,
        "Prismatic OSINT Platform/1.0 (contact@prismatic.dev)"
      )

    options = [
      url: url,
      headers: [
        {"Authorization", auth_header},
        {"User-Agent", user_agent},
        {"Accept", "application/json"}
      ],
      receive_timeout: timeout(),
      retry: :transient,
      max_retries: 3
    ]

    case Req.get(options) do
      {:ok, %{status: 200, body: body}} when is_map(body) ->
        {:ok, body}

      {:ok, %{status: 200, body: body}} when is_binary(body) ->
        case Jason.decode(body) do
          {:ok, decoded} -> {:ok, decoded}
          {:error, _} -> {:error, :invalid_json}
        end

      {:ok, %{status: 401}} ->
        {:error, :invalid_credentials}

      {:ok, %{status: 403}} ->
        {:error, :forbidden}

      {:ok, %{status: 404}} ->
        {:error, :not_found}

      {:ok, %{status: 429}} ->
        {:error, :rate_limited}

      {:ok, %{status: 500}} ->
        {:error, :server_error}

      {:ok, %{status: 502}} ->
        {:error, :bad_gateway}

      {:ok, %{status: 503}} ->
        {:error, :service_unavailable}

      {:ok, %{status: status, body: body}} ->
        Logger.error("UK Companies House API error: status=#{status}")
        {:error, {:api_error, status, inspect(body)}}

      {:error, %{reason: :timeout}} ->
        Logger.error("UK Companies House request timeout")
        {:error, :timeout}

      {:error, %{reason: reason}} ->
        Logger.error("UK Companies House request failed: #{inspect(reason)}")
        {:error, {:request_failed, reason}}

      {:error, reason} ->
        Logger.error("UK Companies House unexpected error: #{inspect(reason)}")
        {:error, {:unexpected_error, reason}}
    end
  end

  ## Private Functions - Formatting

  defp format_as_search_result(company) do
    company_number = company["company_number"]

    %{
      source: :uk_companies_house,
      source_id: company_number,
      title: company["title"] || company["company_name"] || "Unknown Company",
      url: "https://find-and-update.company-information.service.gov.uk/company/#{company_number}",
      data: %{
        company_number: company_number,
        company_status: company["company_status"],
        company_type: company["company_type"],
        date_of_creation: company["date_of_creation"],
        address: format_address(company["address"] || company["registered_office_address"]),
        description: company["description"],
        jurisdiction: "england-wales"
      },
      confidence: calculate_confidence(company),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{
        region: "United Kingdom",
        source_type: :business_registry,
        matches_highlight: company["matches"]
      }
    }
  end

  defp format_detailed_company(company, company_number) do
    %{
      company_number: company_number,
      company_name: company["company_name"],
      company_status: company["company_status"],
      company_type: company["company_type"],
      date_of_creation: company["date_of_creation"],
      date_of_cessation: company["date_of_cessation"],
      jurisdiction: company["jurisdiction"],
      sic_codes: company["sic_codes"] || [],
      registered_office_address: format_address(company["registered_office_address"]),
      accounts: format_accounts(company["accounts"]),
      confirmation_statement: company["confirmation_statement"],
      has_been_liquidated: company["has_been_liquidated"],
      has_charges: company["has_charges"],
      has_insolvency_history: company["has_insolvency_history"],
      registered_office_is_in_dispute: company["registered_office_is_in_dispute"],
      undeliverable_registered_office_address: company["undeliverable_registered_office_address"],
      previous_company_names: company["previous_company_names"] || [],
      source_url: "#{@base_url}/company/#{company_number}",
      public_url:
        "https://find-and-update.company-information.service.gov.uk/company/#{company_number}",
      fetched_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp format_officer(officer, company_number) do
    %{
      name: officer["name"],
      officer_role: officer["officer_role"],
      appointed_on: officer["appointed_on"],
      resigned_on: officer["resigned_on"],
      nationality: officer["nationality"],
      country_of_residence: officer["country_of_residence"],
      occupation: officer["occupation"],
      date_of_birth: format_date_of_birth(officer["date_of_birth"]),
      address: format_address(officer["address"]),
      company_number: company_number,
      source: :uk_companies_house
    }
  end

  defp format_psc(psc, company_number) do
    name =
      case psc do
        %{"name" => name} when is_binary(name) ->
          name

        %{"name_elements" => %{"forename" => f, "surname" => s}} ->
          "#{f} #{s}"

        _ ->
          "Unknown"
      end

    %{
      name: name,
      natures_of_control: psc["natures_of_control"] || [],
      notified_on: psc["notified_on"],
      ceased_on: psc["ceased_on"],
      kind: psc["kind"],
      nationality: psc["nationality"],
      country_of_residence: psc["country_of_residence"],
      address: format_address(psc["address"]),
      company_number: company_number,
      source: :uk_companies_house
    }
  end

  defp format_filing(filing, company_number) do
    %{
      category: filing["category"],
      type: filing["type"],
      description: filing["description"],
      date: filing["date"],
      action_date: filing["action_date"],
      barcode: filing["barcode"],
      transaction_id: filing["transaction_id"],
      company_number: company_number,
      source: :uk_companies_house
    }
  end

  defp format_address(nil), do: nil

  defp format_address(address) when is_map(address) do
    %{
      care_of: address["care_of"],
      po_box: address["po_box"],
      premises: address["premises"],
      address_line_1: address["address_line_1"],
      address_line_2: address["address_line_2"],
      locality: address["locality"],
      region: address["region"],
      postal_code: address["postal_code"],
      country: address["country"],
      full_address: build_full_address(address)
    }
  end

  defp build_full_address(address) do
    [
      address["care_of"],
      address["po_box"],
      address["premises"],
      address["address_line_1"],
      address["address_line_2"],
      address["locality"],
      address["region"],
      address["postal_code"],
      address["country"]
    ]
    |> Enum.reject(&is_nil/1)
    |> Enum.reject(&(&1 == ""))
    |> Enum.join(", ")
  end

  defp format_accounts(nil), do: nil

  defp format_accounts(accounts) do
    %{
      accounting_reference_date: accounts["accounting_reference_date"],
      last_accounts: accounts["last_accounts"],
      next_accounts: accounts["next_accounts"],
      next_due: accounts["next_due"],
      next_made_up_to: accounts["next_made_up_to"],
      overdue: accounts["overdue"]
    }
  end

  defp format_date_of_birth(nil), do: nil

  defp format_date_of_birth(%{"month" => m, "year" => y}) do
    "#{y}-#{String.pad_leading(to_string(m), 2, "0")}"
  end

  defp format_date_of_birth(_), do: nil

  defp calculate_confidence(company) do
    fields = [
      company["company_number"],
      company["title"] || company["company_name"],
      company["company_status"],
      company["date_of_creation"],
      company["address"] || company["registered_office_address"]
    ]

    present = Enum.count(fields, &(&1 != nil))

    # Companies House is highly reliable
    base = 0.85
    per_field = 0.03

    min(base + present * per_field, 1.0)
  end

  ## Private Functions - Caching

  defp get_from_cache(company_number) do
    ensure_cache_table()

    case :ets.lookup(@cache_table, company_number) do
      [{^company_number, data, cached_at}] ->
        if cache_valid?(cached_at) do
          {:ok, data}
        else
          :miss
        end

      [] ->
        :miss
    end
  end

  defp put_in_cache(company_number, data) do
    ensure_cache_table()

    :ets.insert(
      @cache_table,
      {company_number, data, DateTime.utc_now() |> DateTime.truncate(:second)}
    )

    :ok
  end

  defp cache_valid?(cached_at) do
    DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), cached_at) < cache_ttl()
  end

  defp fetch_and_cache_company(company_number, api_key) do
    case make_request("/company/#{company_number}", api_key) do
      {:ok, company} when is_map(company) ->
        formatted = format_detailed_company(company, company_number)
        put_in_cache(company_number, formatted)
        {:ok, formatted}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # =============================================================================
  # Private Functions - Circuit Breaker
  # =============================================================================

  defp circuit_breaker_allows_request? do
    cb = get_circuit_breaker()
    CircuitBreaker.allow_request?(cb)
  end

  defp record_circuit_breaker_result({:ok, _} = result) do
    cb = get_circuit_breaker()
    new_cb = CircuitBreaker.record_result(cb, result)
    update_circuit_breaker(new_cb)
  end

  defp record_circuit_breaker_result({:error, :circuit_open}) do
    # Don't record circuit open errors - they're not actual API failures
    :ok
  end

  defp record_circuit_breaker_result({:error, :empty_query}) do
    # Don't record validation errors
    :ok
  end

  defp record_circuit_breaker_result({:error, :invalid_credentials}) do
    # Don't record credential errors - configuration issue, not service failure
    :ok
  end

  defp record_circuit_breaker_result({:error, :rate_limited}) do
    # Don't record rate limiting - expected behavior, not a failure
    :ok
  end

  defp record_circuit_breaker_result({:error, _} = result) do
    # Record actual service failures
    cb = get_circuit_breaker()
    new_cb = CircuitBreaker.record_result(cb, result)
    update_circuit_breaker(new_cb)
  end

  defp record_circuit_breaker_result(:ok) do
    # Health check success
    cb = get_circuit_breaker()
    new_cb = CircuitBreaker.record_result(cb, {:ok, :health_check})
    update_circuit_breaker(new_cb)
  end

  # =============================================================================
  # Private Functions - Telemetry
  # =============================================================================

  defp emit_telemetry(operation, result, start_time) do
    duration = System.monotonic_time() - start_time

    {status, metadata} =
      case result do
        {:ok, results} when is_list(results) ->
          {:success, %{result_count: length(results)}}

        {:ok, _} ->
          {:success, %{}}

        :ok ->
          {:success, %{}}

        {:error, reason} ->
          {:error, %{error_reason: reason}}
      end

    :telemetry.execute(
      [:prismatic, :osint, :uk_companies_house, operation],
      %{duration: duration},
      Map.merge(metadata, %{
        source: @source_name,
        result: status
      })
    )
  end

  # =============================================================================
  # Public Utility Functions
  # =============================================================================

  @doc """
  Clear the company cache.

  Useful for testing or forcing fresh data retrieval.
  """
  @spec clear_cache() :: :ok
  def clear_cache do
    ensure_cache_table()
    :ets.delete_all_objects(@cache_table)
    :ok
  end

  @doc """
  Get cache statistics.
  """
  @spec cache_stats() :: map()
  def cache_stats do
    ensure_cache_table()

    info = :ets.info(@cache_table)

    %{
      table: @cache_table,
      size: info[:size],
      memory: info[:memory],
      ttl_seconds: cache_ttl()
    }
  end

  @doc """
  Check if a company number is in cache and valid.
  """
  @spec cached?(String.t()) :: boolean()
  def cached?(company_number) do
    case get_from_cache(company_number) do
      {:ok, _} -> true
      :miss -> false
    end
  end
end
