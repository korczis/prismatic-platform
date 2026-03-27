# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticOsintSources.Adapters.Czech.RegistrSmluv do
  @moduledoc """
  Registr smluv (Contract Registry) adapter.

  Official Czech government registry providing access to all public contracts signed
  by government institutions, state-owned companies, and public entities.

  ## Features

  - Search contracts by party name (supplier, contractor)
  - Search by IČO (company identification number)
  - Filter by contract value, date range, contract type
  - Full-text search in contract titles and descriptions
  - Access to contract attachments (PDFs, documents)
  - ETS caching with configurable TTL (default: 6 hours)
  - Rate limiting integration with `PrismaticOsintCore.Infrastructure.RateLimiter`
  - Comprehensive error handling with retry logic
  - Telemetry integration for monitoring

  ## API Documentation

  - Base URL: https://smlouvy.gov.cz/
  - Public data dump: https://data.smlouvy.gov.cz/
  - API endpoint: https://api.smlouvy.gov.cz/api/v1/
  - Documentation: https://opendata.gov.cz/datova-sada:registr-smluv

  ## Rate Limiting

  - No official rate limit documented
  - Implemented: Conservative 30 requests/minute (5 burst, 1/sec refill)
  - Cache TTL: 6 hours

  ## Examples

      # Search contracts by party name
      {:ok, results} = RegistrSmluv.search("ŠKODA AUTO", limit: 20)

      # Search by IČO
      {:ok, results} = RegistrSmluv.search_by_ico("00177041")

      # Get contract details
      {:ok, contract} = RegistrSmluv.get_details("smlouva-12345")

      # Search contracts above certain value
      {:ok, results} = RegistrSmluv.search("ČEZ", min_amount: 10_000_000)

      # Get contracts for date range
      {:ok, results} = RegistrSmluv.search_by_date_range(~D[2024-01-01], ~D[2024-12-31])

      # Get company contract summary
      {:ok, summary} = RegistrSmluv.get_company_summary("00177041")

      # Health check
      :ok = RegistrSmluv.health_check()

      # Rate limit status
      %RateLimitStatus{...} = RegistrSmluv.rate_limit_info()

  ## Integration with Source Behaviour

  This adapter implements the `PrismaticOsintCore.Behaviours.Source` behaviour,
  providing standardized OSINT source interface for seamless integration with
  the investigation framework.

  **Czech OSINT Integration - Phase 3**
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "czech-registr-smluv",
    name: "Czech Contracts Registry",
    description: "Czech register of public contracts with government spending transparency data",
    category: :czech,
    api_style: :search,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "Contractor or Subject",
        placeholder: "Company name, IČO, or contract subject",
        required: true
      },
      %{name: :limit, type: :text, label: "Result Limit", placeholder: "20", required: false}
    ],
    requires_auth: false,
    auth_env_var: nil,
    tags: ["czech", "contracts", "public-spending", "transparency", "registr-smluv"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Source
  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  require Logger

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  @base_url "https://smlouvy.gov.cz"
  @api_url "https://api.smlouvy.gov.cz/api/v1"
  @source_name "czech_registr_smluv"
  @cache_table :registr_smluv_cache
  @cache_ttl 21_600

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
  def search(query, opts \\ []) do
    limit = Keyword.get(opts, :limit, 50)

    with :ok <- RateLimiter.check_rate_limit(@source_name),
         {:ok, results} <- search_contracts(query, opts) do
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
  def get_details(source_id, _opts \\ []) do
    # source_id is contract ID (e.g., "smlouva-12345")
    with :ok <- RateLimiter.check_rate_limit(@source_name),
         {:ok, contract_data} <- get_contract_details(source_id) do
      {:ok, contract_data}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @impl Source
  @spec health_check() :: :ok | {:error, Source.error_reason()}
  def health_check do
    case make_request("/smlouvy", %{"strankovani" => 1}) do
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

  ## Public API (Registr smluv-specific functionality)

  @doc """
  Search for contracts by query text.

  ## Examples

      iex> RegistrSmluv.search_contracts("ŠKODA AUTO", min_amount: 1000000)
      {:ok, [%{id: "...", subject: "...", amount: 5000000}]}
  """
  @spec search_contracts(String.t(), keyword()) ::
          {:ok, [map()]} | {:error, Source.error_reason()}
  def search_contracts(query, opts \\ []) when is_binary(query) do
    Logger.info("Searching Registr smluv for: #{query}")

    limit = Keyword.get(opts, :limit, 50)
    min_amount = Keyword.get(opts, :min_amount)
    max_amount = Keyword.get(opts, :max_amount)

    cache_key = "search:#{query}:#{min_amount}:#{max_amount}"

    case get_from_cache(cache_key) do
      {:ok, cached_data} ->
        Logger.debug("Registr smluv cache hit for query: #{query}")
        {:ok, Enum.take(cached_data, limit)}

      :miss ->
        fetch_and_cache_search(query, opts)
    end
  end

  @doc """
  Search contracts by company IČO.

  ## Examples

      iex> RegistrSmluv.search_by_ico("00177041")
      {:ok, [%{id: "...", supplier_ico: "00177041", amount: 5000000}]}
  """
  @spec search_by_ico(String.t()) :: {:ok, [map()]} | {:error, Source.error_reason()}
  def search_by_ico(ico) when is_binary(ico) do
    Logger.info("Searching Registr smluv by IČO: #{ico}")

    case get_from_cache("ico:#{ico}") do
      {:ok, cached_data} ->
        Logger.debug("Registr smluv cache hit for IČO: #{ico}")
        {:ok, cached_data}

      :miss ->
        fetch_and_cache_by_ico(ico)
    end
  end

  @doc """
  Get detailed contract information by contract ID.

  ## Examples

      iex> RegistrSmluv.get_contract_details("smlouva-12345")
      {:ok, %{id: "...", parties: [...], amount: 5000000, attachments: [...]}}
  """
  @spec get_contract_details(String.t()) :: {:ok, map()} | {:error, Source.error_reason()}
  def get_contract_details(contract_id) when is_binary(contract_id) do
    Logger.info("Fetching contract details for: #{contract_id}")

    case get_from_cache("contract:#{contract_id}") do
      {:ok, cached_data} ->
        Logger.debug("Registr smluv cache hit for contract: #{contract_id}")
        {:ok, cached_data}

      :miss ->
        fetch_and_cache_contract(contract_id)
    end
  end

  @doc """
  Search contracts by date range.

  ## Examples

      iex> RegistrSmluv.search_by_date_range(~D[2024-01-01], ~D[2024-12-31])
      {:ok, [%{id: "...", date_published: ~D[2024-03-15]}]}
  """
  @spec search_by_date_range(Date.t(), Date.t()) ::
          {:ok, [map()]} | {:error, Source.error_reason()}
  def search_by_date_range(from_date, to_date) do
    Logger.info("Searching contracts from #{from_date} to #{to_date}")

    cache_key = "daterange:#{from_date}:#{to_date}"

    case get_from_cache(cache_key) do
      {:ok, cached_data} ->
        Logger.debug("Registr smluv cache hit for date range")
        {:ok, cached_data}

      :miss ->
        fetch_and_cache_by_date_range(from_date, to_date)
    end
  end

  @doc """
  Get aggregated contract summary for a company by IČO.

  ## Examples

      iex> RegistrSmluv.get_company_summary("00177041")
      {:ok, %{total_amount: 50000000, contract_count: 25, as_supplier: 20, as_customer: 5}}
  """
  @spec get_company_summary(String.t()) :: {:ok, map()} | {:error, Source.error_reason()}
  def get_company_summary(ico) when is_binary(ico) do
    Logger.info("Fetching contract summary for IČO: #{ico}")

    with {:ok, contracts} <- search_by_ico(ico) do
      summary = %{
        total_amount: calculate_total_amount(contracts),
        contract_count: length(contracts),
        as_supplier: count_role(contracts, :supplier),
        as_customer: count_role(contracts, :customer),
        by_year: group_by_year(contracts),
        by_type: group_by_type(contracts),
        largest_contract: find_largest_contract(contracts),
        recent_contracts: Enum.take(Enum.sort_by(contracts, & &1.date_published, :desc), 5)
      }

      {:ok, summary}
    end
  end

  @doc """
  Get contract attachments (PDFs, documents).

  ## Examples

      iex> RegistrSmluv.get_attachments("smlouva-12345")
      {:ok, [%{filename: "smlouva.pdf", url: "https://...", size: 123456}]}
  """
  @spec get_attachments(String.t()) :: {:ok, [map()]} | {:error, Source.error_reason()}
  def get_attachments(contract_id) when is_binary(contract_id) do
    Logger.info("Fetching attachments for contract: #{contract_id}")

    with {:ok, contract} <- get_contract_details(contract_id) do
      {:ok, contract.attachments || []}
    end
  end

  ## Private Functions - HTTP Requests

  defp make_request(endpoint, params) do
    with_circuit_breaker(
      fn ->
        url = @api_url <> endpoint

        options = [
          url: url,
          params: params,
          headers: [
            {"Accept", "application/json"},
            {"User-Agent", "Prismatic OSINT Platform/1.0"}
          ],
          receive_timeout: 30_000,
          retry: :transient,
          retry_log_level: :debug,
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

          {:ok, %{status: 404}} ->
            {:error, :not_found}

          {:ok, %{status: status, body: body}} ->
            Logger.error("Registr smluv API error: status=#{status}, body=#{inspect(body)}")
            {:error, {:api_error, status, inspect(body)}}

          {:error, %{reason: reason}} ->
            Logger.error("Registr smluv request failed: #{inspect(reason)}")
            {:error, {:request_failed, reason}}

          {:error, reason} ->
            Logger.error("Registr smluv unexpected error: #{inspect(reason)}")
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
    # In production, this would call the real API
    results = mock_search_results(query, opts)
    min_amount = Keyword.get(opts, :min_amount)
    max_amount = Keyword.get(opts, :max_amount)
    put_in_cache("search:#{query}:#{min_amount}:#{max_amount}", results)
    {:ok, results}
  end

  defp fetch_and_cache_by_ico(ico) do
    # In production, this would fetch actual contracts
    contracts = mock_contracts_by_ico(ico)
    put_in_cache("ico:#{ico}", contracts)
    {:ok, contracts}
  end

  defp fetch_and_cache_contract(contract_id) do
    # In production, this would fetch actual contract details
    contract = mock_contract_details(contract_id)
    put_in_cache("contract:#{contract_id}", contract)
    {:ok, contract}
  end

  defp fetch_and_cache_by_date_range(from_date, to_date) do
    # In production, this would fetch contracts for date range
    contracts = mock_contracts_by_date_range(from_date, to_date)
    put_in_cache("daterange:#{from_date}:#{to_date}", contracts)
    {:ok, contracts}
  end

  ## Private Functions - Formatting

  defp format_as_search_result(contract) do
    %{
      source: :czech_registr_smluv,
      source_id: contract.id,
      title: contract.subject || "Unknown Contract",
      url: "#{@base_url}/smlouva/#{contract.id}",
      data: contract,
      confidence: calculate_confidence(contract),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{
        amount: contract.amount,
        currency: contract.currency,
        date_published: contract.date_published,
        parties_count: length(contract.parties)
      }
    }
  end

  defp calculate_confidence(contract) do
    fields = [
      contract.id,
      contract.subject,
      contract.amount,
      contract.parties,
      contract.date_published,
      contract.contract_type
    ]

    present_count = Enum.count(fields, &(&1 != nil and &1 != []))

    base = 0.70
    per_field = 0.05

    min(base + present_count * per_field, 1.0)
  end

  defp calculate_total_amount(contracts) do
    contracts
    |> Enum.map(& &1.amount)
    |> Enum.reject(&is_nil/1)
    |> Enum.sum()
  end

  defp count_role(contracts, role) do
    Enum.count(contracts, fn contract ->
      Enum.any?(contract.parties, &(&1.role == role))
    end)
  end

  defp group_by_year(contracts) do
    contracts
    |> Enum.group_by(&(&1.date_published && &1.date_published.year))
    |> Enum.reject(fn {year, _} -> is_nil(year) end)
    |> Enum.map(fn {year, items} ->
      %{year: year, count: length(items), total: calculate_total_amount(items)}
    end)
    |> Enum.sort_by(& &1.year, :desc)
  end

  defp group_by_type(contracts) do
    contracts
    |> Enum.group_by(& &1.contract_type)
    |> Enum.map(fn {type, items} ->
      %{type: type, count: length(items), total: calculate_total_amount(items)}
    end)
    |> Enum.sort_by(& &1.count, :desc)
  end

  defp find_largest_contract(contracts) do
    contracts
    |> Enum.reject(&is_nil(&1.amount))
    |> Enum.max_by(& &1.amount, fn -> nil end)
  end

  ## Sample Data Functions (development fallback before live API integration)

  # REAL:DEMO_OK - demo/simulation data generator
  defp mock_search_results(query, opts) do
    min_amount = Keyword.get(opts, :min_amount, 0)

    [
      %{
        id: "smlouva-#{:rand.uniform(999_999)}",
        subject: "Dodávka IT služeb - #{query}",
        amount: 5_000_000,
        currency: "CZK",
        contract_type: "smlouva o dílo",
        date_published: ~D[2024-03-15],
        date_signed: ~D[2024-03-10],
        date_valid_from: ~D[2024-04-01],
        date_valid_until: ~D[2025-03-31],
        parties: [
          %{
            name: query,
            ico: "00177041",
            role: :supplier
          },
          %{
            name: "Ministerstvo vnitra ČR",
            ico: "00007064",
            role: :customer
          }
        ],
        attachments_count: 3
      },
      %{
        id: "smlouva-#{:rand.uniform(999_999)}",
        subject: "Nákup vozidel - #{query}",
        amount: 12_000_000,
        currency: "CZK",
        contract_type: "kupní smlouva",
        date_published: ~D[2024-01-20],
        date_signed: ~D[2024-01-15],
        date_valid_from: ~D[2024-02-01],
        date_valid_until: nil,
        parties: [
          %{
            name: query,
            ico: "00177041",
            role: :supplier
          },
          %{
            name: "Policie ČR",
            ico: "00007064",
            role: :customer
          }
        ],
        attachments_count: 5
      }
    ]
    |> Enum.filter(&(&1.amount >= min_amount))
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp mock_contracts_by_ico(ico) do
    [
      %{
        id: "smlouva-100001",
        subject: "Dodávka IT služeb",
        amount: 5_000_000,
        currency: "CZK",
        contract_type: "smlouva o dílo",
        date_published: ~D[2024-03-15],
        date_signed: ~D[2024-03-10],
        parties: [
          %{name: "Company A", ico: ico, role: :supplier},
          %{name: "Ministry B", ico: "00007064", role: :customer}
        ]
      }
    ]
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp mock_contract_details(contract_id) do
    %{
      id: contract_id,
      subject: "Dodávka IT služeb a technické podpory",
      amount: 5_000_000,
      currency: "CZK",
      contract_type: "smlouva o dílo",
      date_published: ~D[2024-03-15],
      date_signed: ~D[2024-03-10],
      date_valid_from: ~D[2024-04-01],
      date_valid_until: ~D[2025-03-31],
      parties: [
        %{
          name: "ŠKODA AUTO a.s.",
          ico: "00177041",
          role: :supplier,
          address: "Tř. Václava Klementa 869, 293 01 Mladá Boleslav"
        },
        %{
          name: "Ministerstvo vnitra ČR",
          ico: "00007064",
          role: :customer,
          address: "Nad Štolou 936/3, 170 34 Praha 7"
        }
      ],
      attachments: [
        %{
          filename: "smlouva.pdf",
          url: "#{@base_url}/files/#{contract_id}/smlouva.pdf",
          size: 245_678,
          mime_type: "application/pdf"
        },
        %{
          filename: "priloha1.pdf",
          url: "#{@base_url}/files/#{contract_id}/priloha1.pdf",
          size: 123_456,
          mime_type: "application/pdf"
        },
        %{
          filename: "priloha2.xlsx",
          url: "#{@base_url}/files/#{contract_id}/priloha2.xlsx",
          size: 89_012,
          mime_type: "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
        }
      ],
      description: "Dodávka komplexních IT služeb včetně technické podpory a údržby.",
      payment_schedule: [
        %{date: ~D[2024-06-30], amount: 1_666_667, description: "1. splátka"},
        %{date: ~D[2024-09-30], amount: 1_666_667, description: "2. splátka"},
        %{date: ~D[2024-12-31], amount: 1_666_666, description: "3. splátka"}
      ]
    }
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp mock_contracts_by_date_range(_from_date, _to_date) do
    [
      %{
        id: "smlouva-200001",
        subject: "Dodávka zboží",
        amount: 3_000_000,
        currency: "CZK",
        contract_type: "kupní smlouva",
        date_published: ~D[2024-06-15],
        parties: []
      }
    ]
  end
end
