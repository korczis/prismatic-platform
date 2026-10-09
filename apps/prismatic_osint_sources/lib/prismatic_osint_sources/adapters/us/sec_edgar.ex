defmodule PrismaticOsintSources.Adapters.US.SecEdgar do
  @moduledoc """
  SEC EDGAR (Electronic Data Gathering, Analysis, and Retrieval) adapter.

  US Securities and Exchange Commission's database for public company filings,
  financial statements, and ownership information.

  ## Features

  - Company search by name, ticker, or CIK
  - Detailed company facts (XBRL data)
  - Recent filings and submissions
  - Relationship extraction from filings
  - ETS caching with 6-hour TTL
  - Rate limiting (10 requests/second per SEC guidelines)

  ## API Documentation

  - Base URL: https://data.sec.gov
  - Search URL: https://www.sec.gov/cgi-bin/browse-edgar
  - Documentation: https://www.sec.gov/developer

  ## Rate Limiting

  - SEC guideline: Max 10 requests per second
  - Implemented: 60 requests/minute with burst
  - User-Agent header REQUIRED (SEC policy)

  ## Examples

      # Search by company name
      {:ok, results} = SecEdgar.search("Apple Inc", limit: 10)

      # Search by ticker
      {:ok, results} = SecEdgar.search("AAPL")

      # Search by CIK
      {:ok, results} = SecEdgar.search("320193")

      # Get detailed company info
      {:ok, company} = SecEdgar.get_details("320193")

      # Get recent filings
      {:ok, filings} = SecEdgar.get_filings("320193")

      # Health check
      :ok = SecEdgar.health_check()

  ## Absorbed From

  Originally from `garden/sig` - Sig.OSINT.Providers.SecEdgar
  Adapted for Prismatic OSINT Sources infrastructure.

  **GARDEN Absorption - December 2025**
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "us-sec-edgar",
    name: "US SEC EDGAR",
    description: "US Securities and Exchange Commission EDGAR filings and company disclosures",
    category: :us,
    api_style: :search,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "Company or CIK",
        placeholder: "Apple Inc or 0000320193",
        required: true
      },
      %{
        name: :filing_type,
        type: :text,
        label: "Filing Type",
        placeholder: "10-K, 10-Q, 8-K",
        required: false
      }
    ],
    requires_auth: false,
    auth_env_var: nil,
    tags: ["us", "sec", "edgar", "filings", "securities", "company"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Source

  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  require Logger

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  @base_url "https://data.sec.gov"
  @search_url "https://www.sec.gov/cgi-bin/browse-edgar"
  @source_name "us_sec_edgar"
  @cache_table :sec_edgar_cache
  @cache_ttl 21_600
  @timeout 15_000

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
    query = String.trim(query)

    if query == "" do
      {:error, :empty_query}
    else
      limit = Keyword.get(opts, :limit, 10)

      with :ok <- RateLimiter.check_rate_limit(@source_name) do
        # Try company search + CIK search if applicable
        company_results = search_companies(query)
        cik_results = if potential_cik?(query), do: search_by_cik(query), else: []

        all_results =
          (company_results ++ cik_results)
          |> Enum.uniq_by(& &1.source_id)
          |> Enum.take(limit)

        {:ok, all_results}
      end
    end
  end

  @impl Source
  @spec get_details(String.t(), keyword()) ::
          {:ok, Source.details()} | {:error, Source.error_reason()}
  def get_details(source_id, _opts \\ []) do
    cik = normalize_cik(source_id)

    case get_from_cache(cik) do
      {:ok, cached_data} ->
        Logger.debug("SEC EDGAR cache hit for CIK: #{cik}")
        {:ok, cached_data}

      :miss ->
        with :ok <- RateLimiter.check_rate_limit(@source_name) do
          fetch_and_cache_company(cik)
        end
    end
  end

  @impl Source
  @spec health_check() :: :ok | {:error, Source.error_reason()}
  def health_check do
    # Test API with a known CIK (Apple Inc)
    url = "#{@base_url}/api/xbrl/companyfacts/CIK0000320193.json"

    case make_request(url) do
      {:ok, %{"entityName" => _}} -> :ok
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
        %Source.RateLimitStatus{
          limit: 60,
          remaining: 60,
          reset_at: DateTime.utc_now() |> DateTime.truncate(:second),
          current_usage: 0.0
        }
    end
  end

  ## Public API (SEC EDGAR-specific functionality)

  @doc """
  Get recent filings for a company.

  Returns list of SEC filings (10-K, 10-Q, 8-K, etc.)
  """
  @spec get_filings(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def get_filings(cik, opts \\ []) do
    normalized_cik = normalize_cik(cik)
    limit = Keyword.get(opts, :limit, 20)

    with :ok <- RateLimiter.check_rate_limit(@source_name) do
      url = "#{@base_url}/submissions/CIK#{normalized_cik}.json"

      case make_request(url) do
        {:ok, %{"filings" => %{"recent" => filings}}} ->
          documents = format_filings(filings, normalized_cik, limit)
          {:ok, documents}

        {:ok, _} ->
          {:ok, []}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  @doc """
  Get company facts (XBRL financial data).
  """
  @spec get_company_facts(String.t()) :: {:ok, map()} | {:error, term()}
  def get_company_facts(cik) do
    normalized_cik = normalize_cik(cik)

    with :ok <- RateLimiter.check_rate_limit(@source_name) do
      url = "#{@base_url}/api/xbrl/companyfacts/CIK#{normalized_cik}.json"

      case make_request(url) do
        {:ok, facts} -> {:ok, facts}
        {:error, reason} -> {:error, reason}
      end
    end
  end

  ## Private Functions - Search

  defp search_companies(query) do
    params = [
      action: "getcompany",
      company: query,
      type: "",
      dateb: "",
      owner: "include",
      output: "atom",
      count: "10"
    ]

    url = "#{@search_url}?" <> URI.encode_query(params)

    case make_request(url, accept: "application/atom+xml") do
      {:ok, body} when is_binary(body) ->
        parse_atom_search_response(body)

      {:ok, _} ->
        []

      {:error, reason} ->
        Logger.warning("SEC EDGAR company search failed: #{inspect(reason)}")
        []
    end
  end

  defp search_by_cik(cik) do
    normalized = normalize_cik(cik)
    url = "#{@base_url}/api/xbrl/companyfacts/CIK#{normalized}.json"

    case make_request(url) do
      {:ok, %{"entityName" => name, "cik" => company_cik} = facts} ->
        [
          format_as_search_result(%{
            cik: company_cik,
            name: name,
            tickers: facts["tickers"] || [],
            sic: facts["sic"],
            sic_description: facts["sicDescription"]
          })
        ]

      {:ok, _} ->
        []

      {:error, _} ->
        []
    end
  end

  defp potential_cik?(query) do
    Regex.match?(~r/^\d{1,10}$/, query)
  end

  defp normalize_cik(cik) when is_binary(cik) do
    cik
    |> String.trim()
    |> String.pad_leading(10, "0")
  end

  defp normalize_cik(cik) when is_integer(cik) do
    normalize_cik(to_string(cik))
  end

  ## Private Functions - HTTP

  defp make_request(url, opts \\ []) do
    with_circuit_breaker(
      fn -> perform_http_request(url, opts) end,
      fallback: fn -> {:error, :circuit_open} end
    )
  end

  defp perform_http_request(url, opts) do
    accept = Keyword.get(opts, :accept, "application/json")

    user_agent =
      Application.get_env(
        :prismatic_osint_sources,
        :sec_user_agent,
        "Prismatic OSINT Platform/1.0 (contact@prismatic.dev)"
      )

    options = [
      url: url,
      headers: [
        {"User-Agent", user_agent},
        {"Accept", accept},
        {"Accept-Encoding", "gzip, deflate"}
      ],
      # Req >= 0.6.1 no longer decompresses unless asked; this request advertises gzip itself.
      compressed: true,
      receive_timeout: @timeout,
      retry: :transient,
      retry_log_level: :debug,
      max_retries: 3
    ]

    case Req.get(options) do
      {:ok, %{status: 200, body: body}} when is_map(body) ->
        {:ok, body}

      {:ok, %{status: 200, body: body}} when is_binary(body) ->
        # Try to decode as JSON, otherwise return raw
        case Jason.decode(body) do
          {:ok, decoded} -> {:ok, decoded}
          {:error, _} -> {:ok, body}
        end

      {:ok, %{status: 404}} ->
        {:error, :not_found}

      {:ok, %{status: 429}} ->
        {:error, :rate_limited}

      {:ok, %{status: status, body: body}} ->
        Logger.error("SEC EDGAR API error: status=#{status}")
        {:error, {:api_error, status, inspect(body)}}

      {:error, %{reason: reason}} ->
        Logger.error("SEC EDGAR request failed: #{inspect(reason)}")
        {:error, {:request_failed, reason}}

      {:error, reason} ->
        Logger.error("SEC EDGAR unexpected error: #{inspect(reason)}")
        {:error, {:unexpected_error, reason}}
    end
  end

  ## Private Functions - Parsing

  defp parse_atom_search_response(xml_body) do
    # Simple regex-based parsing for Atom feed
    # SEC returns company entries in Atom format
    company_pattern =
      ~r{<company[^>]*>.*?<conformed-name>([^<]+)</conformed-name>.*?<cik>(\d+)</cik>.*?</company>}s

    Regex.scan(company_pattern, xml_body)
    |> Enum.map(fn [_full, name, cik] ->
      format_as_search_result(%{
        cik: String.to_integer(cik),
        name: String.trim(name),
        tickers: [],
        sic: nil,
        sic_description: nil
      })
    end)
  rescue
    e in [RuntimeError, ArgumentError, MatchError, FunctionClauseError] ->
      Logger.warning("Failed to parse SEC EDGAR Atom response: #{Exception.message(e)}")
      []
  end

  ## Private Functions - Formatting

  defp format_as_search_result(entity) do
    cik_str = to_string(entity.cik) |> String.pad_leading(10, "0")

    %{
      source: :us_sec_edgar,
      source_id: cik_str,
      title: entity.name || "Unknown Company",
      url: "https://www.sec.gov/cgi-bin/browse-edgar?action=getcompany&CIK=#{cik_str}",
      data: %{
        cik: entity.cik,
        name: entity.name,
        tickers: entity.tickers || [],
        sic_code: entity.sic,
        sic_description: entity.sic_description,
        entity_type: :public_company,
        jurisdiction: "US"
      },
      confidence: calculate_confidence(entity),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{
        region: "United States",
        source_type: :financial_regulatory,
        has_filings: true
      }
    }
  end

  defp format_detailed_entity(facts, cik) do
    %{
      cik: facts["cik"],
      cik_str: cik,
      name: facts["entityName"],
      tickers: facts["tickers"] || [],
      exchanges: facts["exchanges"] || [],
      sic_code: facts["sic"],
      sic_description: facts["sicDescription"],
      entity_type: facts["entityType"],
      fiscal_year_end: facts["fiscalYearEnd"],
      category: facts["category"],
      state_of_incorporation: facts["stateOfIncorporation"],
      insider_transaction_for_owner_exists: facts["insiderTransactionForOwnerExists"],
      insider_transaction_for_issuer_exists: facts["insiderTransactionForIssuerExists"],
      source_url: "#{@base_url}/api/xbrl/companyfacts/CIK#{cik}.json",
      sec_url: "https://www.sec.gov/cgi-bin/browse-edgar?action=getcompany&CIK=#{cik}",
      fetched_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp format_filings(filings, cik, limit) when is_map(filings) do
    form_list = filings["form"] || []
    filing_date_list = filings["filingDate"] || []
    accession_number_list = filings["accessionNumber"] || []
    primary_document_list = filings["primaryDocument"] || []
    description_list = filings["primaryDocDescription"] || []

    # Zip and format
    [form_list, filing_date_list, accession_number_list, primary_document_list, description_list]
    |> Enum.zip()
    |> Enum.take(limit)
    |> Enum.with_index()
    |> Enum.map(fn {{form, filing_date, accession, doc, desc}, idx} ->
      accession_clean = String.replace(accession, "-", "")

      %{
        id: "sec_filing_#{idx}_#{cik}",
        form_type: form,
        filing_date: filing_date,
        accession_number: accession,
        primary_document: doc,
        description: desc,
        url: "https://www.sec.gov/Archives/edgar/data/#{cik}/#{accession_clean}/#{doc}",
        cik: cik,
        source: :us_sec_edgar
      }
    end)
  end

  defp format_filings(_, _, _), do: []

  defp calculate_confidence(entity) do
    fields = [entity.name, entity.cik, entity.tickers, entity.sic]
    present = Enum.count(fields, &(&1 != nil and &1 != []))

    # SEC is highly reliable source
    base = 0.80
    per_field = 0.05

    min(base + present * per_field, 1.0)
  end

  ## Private Functions - Caching

  defp get_from_cache(cik) do
    ensure_cache_table()

    case :ets.lookup(@cache_table, cik) do
      [{^cik, data, cached_at}] ->
        if cache_valid?(cached_at) do
          {:ok, data}
        else
          :miss
        end

      [] ->
        :miss
    end
  end

  defp put_in_cache(cik, data) do
    ensure_cache_table()
    :ets.insert(@cache_table, {cik, data, DateTime.utc_now() |> DateTime.truncate(:second)})
    :ok
  end

  defp cache_valid?(cached_at) do
    DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), cached_at) < @cache_ttl
  end

  defp fetch_and_cache_company(cik) do
    url = "#{@base_url}/api/xbrl/companyfacts/CIK#{cik}.json"

    case make_request(url) do
      {:ok, %{"entityName" => _} = facts} ->
        formatted = format_detailed_entity(facts, cik)
        put_in_cache(cik, formatted)
        {:ok, formatted}

      {:ok, _} ->
        {:error, :invalid_response}

      {:error, reason} ->
        {:error, reason}
    end
  end
end
