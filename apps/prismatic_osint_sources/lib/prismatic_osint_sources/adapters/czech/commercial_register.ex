defmodule PrismaticOsintSources.Adapters.Czech.CommercialRegister do
  @moduledoc """
  Production-grade Czech Commercial Register client.

  Connects to https://or.justice.cz/ias/ui/rejstrik to search and retrieve
  company information from the official Czech business registry.

  ## Features

  - **Complete OR API** - Search by name/IČO, get company details
  - **ETS Caching** - 6-hour TTL for company data
  - **Rate Limiting** - 2 seconds between requests (conservative)
  - **Source Behaviour** - Full compliance with unified OSINT interface
  - **Health Monitoring** - Automatic health checks
  - **Production HTML Parsing** - Robust Floki-based extraction
  - **Circuit Breaker** - 3 failures, 60s timeout

  ## API Endpoints

  - Search: https://or.justice.cz/ias/ui/rejstrik-$firma
  - Detail: https://or.justice.cz/ias/ui/rejstrik-firma/{id}

  ## Data Retrieved

  - Company name, IČO (company ID), DIČ (tax ID)
  - Legal form, registration date and court
  - Registered office address
  - Business activities
  - Statutory body (executives, board members)
  - Shareholders and ownership structure
  - Share capital information

  ## Examples

      alias PrismaticOsintSources.Adapters.Czech.CommercialRegister

      # Search by company name
      {:ok, companies} = CommercialRegister.search("ACME s.r.o.")

      # Get company details
      {:ok, details} = CommercialRegister.get_details("12345678")

      # Health check
      :ok = CommercialRegister.health_check()
  """

  @behaviour PrismaticOsintCore.Behaviours.Source

  alias PrismaticOsintCore.Infrastructure.RateLimiter
  require Logger

  @source_name "czech_or"
  @base_url "https://or.justice.cz/ias/ui"
  @search_endpoint "#{@base_url}/rejstrik-$firma"

  # ETS cache configuration
  @cache_table :or_cache
  @cache_ttl :timer.hours(6)

  # Circuit breaker configuration
  @circuit_breaker_key :or_circuit_breaker
  @circuit_breaker_threshold 3
  @circuit_breaker_timeout 60_000

  ## Source Behaviour Implementation

  @impl true
  @spec search(Ecto.Query.t(), list()) :: term()
  @doc """
  Executes search.

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.search(arg_1, arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.search(arg_2, arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.search(arg_3, arg_3)
    result
  """
  def search(query, opts \\ []) do
    case String.trim(query) do
      "" ->
        {:error, :empty_query}

      trimmed_query ->
        search_type = Keyword.get(opts, :search_type, :auto_detect)
        actual_search_type = determine_search_type(trimmed_query, search_type)

        Logger.info("Commercial Register search (#{actual_search_type}): #{trimmed_query}")

        with :ok <- check_circuit_breaker(),
             :ok <- RateLimiter.check_rate_limit(@source_name),
             {:ok, companies} <- do_search(trimmed_query, actual_search_type) do
          results = Enum.map(companies, &format_search_result/1)
          {:ok, results}
        else
          {:error, :rate_limited} = error ->
            Logger.info("Commercial Register rate limited")
            error

          {:error, :circuit_open} = error ->
            Logger.warning("Commercial Register circuit breaker is open")
            error

          {:error, reason} = error ->
            record_failure()
            Logger.error("Commercial Register search failed: #{inspect(reason)}")
            error
        end
    end
  end

  @impl true
  @spec get_details(String.t() | integer(), list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Gets details given source id.

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.get_details("id_1", arg_1)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.get_details("id_2", arg_2)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.get_details("id_3", arg_3)
    {:ok, result}
  """
  def get_details(source_id, _opts \\ []) do
    case String.trim(source_id) do
      "" ->
        {:error, :invalid_source_id}

      company_id ->
        Logger.info("Commercial Register detail fetch: #{company_id}")

        # ARCHER SUPREME v6 FIX: Check if it's an ICO and resolve to subjektId
        resolved_id = resolve_ico_to_subjekt_id(company_id)

        # Check ETS cache first
        cache_key = "detail:#{resolved_id}"

        case :ets.lookup(@cache_table, cache_key) do
          [{^cache_key, cached_details, timestamp}] ->
            if System.monotonic_time(:millisecond) - timestamp < @cache_ttl do
              Logger.debug("Commercial Register cache hit for: #{resolved_id}")
              {:ok, cached_details}
            else
              :ets.delete(@cache_table, cache_key)
              fetch_and_cache_details(resolved_id, cache_key)
            end

          [] ->
            fetch_and_cache_details(resolved_id, cache_key)
        end
    end
  end

  # ARCHER SUPREME v6: Helper to resolve ICO to subjektId
  defp resolve_ico_to_subjekt_id(company_id) do
    # Check if company_id looks like an ICO (8 digits)
    case String.match?(company_id, ~r/^\d{8}$/) do
      true ->
        Logger.debug("Resolving ICO #{company_id} to subjektId")
        # It's an ICO - need to search first to get subjektId
        case search(company_id, search_type: :ico) do
          {:ok, [first_result | _]} ->
            # Extract the subjektId from search results
            sid =
              Map.get(first_result, :source_id) ||
                get_in(first_result, [:data, :company_id]) ||
                company_id

            Logger.info("Resolved ICO #{company_id} to subjektId #{sid}")
            sid

          {:ok, []} ->
            Logger.warning("No results found for ICO #{company_id}, using as-is")
            company_id

          {:error, reason} ->
            Logger.warning("Error resolving ICO #{company_id}: #{inspect(reason)}, using as-is")
            company_id
        end

      false ->
        # Already a subjektId or other format
        company_id
    end
  end

  @impl true
  def health_check do
    case Req.get(@base_url, receive_timeout: 10_000) do
      {:ok, %Req.Response{status: status}} when status in 200..299 ->
        reset_circuit_breaker()
        :ok

      {:ok, %Req.Response{status: status}} ->
        Logger.warning("Commercial Register health check failed with status: #{status}")
        {:error, {:http_error, status}}

      {:error, reason} ->
        Logger.error("Commercial Register health check failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @impl true
  def rate_limit_info do
    case RateLimiter.get_status(@source_name) do
      %{max_tokens: max_tokens, current_tokens: current_tokens} ->
        %PrismaticOsintCore.Behaviours.Source.RateLimitStatus{
          limit: max_tokens,
          remaining: trunc(current_tokens),
          reset_at: DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), 1, :second),
          current_usage: (max_tokens - current_tokens) / max_tokens
        }

      _ ->
        %PrismaticOsintCore.Behaviours.Source.RateLimitStatus{
          limit: 10,
          remaining: 10,
          reset_at: DateTime.utc_now() |> DateTime.truncate(:second),
          current_usage: 0.0
        }
    end
  end

  ## Public Convenience Functions

  @doc """
  Search for companies by name.
  """
  @spec search_by_name(String.t()) :: term()
  @doc """
  Executes search by name.

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.search_by_name("name_1")
    result

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.search_by_name("name_2")
    result

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.search_by_name("name_3")
    result
  """
  def search_by_name(company_name), do: search(company_name, search_type: :name)

  @doc """
  Search for company by IČO (Czech company ID).
  """
  @spec search_by_ico(term()) :: term()
  @doc """
  Executes search by ico.

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.search_by_ico(arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.search_by_ico(arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.search_by_ico(arg_3)
    result
  """
  def search_by_ico(ico), do: search(ico, search_type: :ico)

  @doc """
  Get detailed company information.
  """
  @spec get_company_details(String.t() | integer()) :: {:ok, term()} | {:error, term()}
  @doc """
  Gets company details given company id.

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.get_company_details("id_1")
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.get_company_details("id_2")
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.get_company_details("id_3")
    {:ok, result}
  """
  def get_company_details(company_id), do: get_details(company_id)

  @doc """
  Get beneficial owners for a company.

  Returns structured ownership data including:
  - Name
  - Role
  - Share count and value
  - Ownership percentage
  - Appointment date
  - Verification status

  ## Examples

      iex> CommercialRegister.get_beneficial_owners("28433203")
      {:ok, [
        %{
          name: "Mgr. David Thoma",
          role: "jednatel",
          shares: 5,
          share_value: 40_000,
          ownership_pct: 100.0,
          appointment_date: ~D[2016-03-14],
          verified: true,
          verification_sources: [:commercial_register],
          confidence: :high
        }
      ]}
  """
  @spec get_beneficial_owners(String.t() | integer(), list()) :: {:ok, term()} | {:error, term()}
  def get_beneficial_owners(company_id, opts \\ []) do
    # Check if company_id looks like an ICO (8 digits) vs subjektId
    subjekt_id =
      case String.match?(company_id, ~r/^\d{8}$/) do
        true ->
          # It's an ICO - need to search first to get subjektId
          case search(company_id, search_type: :ico) do
            {:ok, [%{data: %{company_id: sid}} | _]} -> sid
            # No results, try with ICO anyway
            {:ok, []} -> company_id
            # Error, try with ICO anyway
            {:error, _} -> company_id
          end

        false ->
          # Already a subjektId or other format
          company_id
      end

    with {:ok, details} <- get_details(subjekt_id, opts) do
      owners = extract_structured_beneficial_owners(details)
      {:ok, owners}
    end
  end

  ## Private Implementation

  def init do
    # Create ETS cache table
    :ets.new(@cache_table, [
      :set,
      :named_table,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])

    Logger.info("Commercial Register client initialized with ETS caching")
  end

  # Made public for testing
  @doc false
  @spec determine_search_type(Ecto.Query.t(), atom()) :: term()
  @doc """
  Executes determine search type.

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.determine_search_type(arg_1, :value)
    result

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.determine_search_type(arg_2, :value)
    result

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.determine_search_type(arg_3, :value)
    result
  """
  def determine_search_type(query, :auto_detect) do
    # IČO is 8 digits, possibly with spaces
    if String.replace(query, ~r/\s/, "") |> String.match?(~r/^\d{8}$/) do
      :ico
    else
      :name
    end
  end

  def determine_search_type(_query, search_type), do: search_type

  defp do_search(query, search_type) do
    params = build_search_params(query, search_type)

    case Req.get(@search_endpoint, params: params, receive_timeout: 30_000) do
      {:ok, %Req.Response{status: 200, body: html_body}} ->
        record_success()
        # 200 with empty table or "no results" message = no results (not error)
        parse_search_results(html_body, query)

      {:ok, %Req.Response{status: 404}} ->
        # 404 typically means no results in this context
        record_success()
        Logger.info("No companies found for: #{query}")
        {:ok, []}

      {:ok, %Req.Response{status: status}} when status in 400..499 ->
        # 4xx client errors (except 404) - might be bad query
        Logger.warning("Commercial Register client error #{status} for: #{query}")
        {:error, {:http_error, status}}

      {:ok, %Req.Response{status: status}} when status in 500..599 ->
        # 5xx server errors - actual error
        Logger.error("Commercial Register server error #{status} for: #{query}")
        {:error, {:http_error, status}}

      {:ok, %Req.Response{status: status}} ->
        # Other status codes
        Logger.warning("Commercial Register unexpected status #{status} for: #{query}")
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp build_search_params(query, :name) do
    [
      {"subjektNazev", sanitize_query(query)},
      {"typHledani", "STARTS_WITH"}
    ]
  end

  defp build_search_params(query, :ico) do
    sanitized_ico = String.replace(query, ~r/\D/, "")
    [{"ico", sanitized_ico}]
  end

  # Made public for testing
  @doc false
  @spec sanitize_query(Ecto.Query.t()) :: term()
  @doc """
  Executes sanitize query.

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.sanitize_query(arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.sanitize_query(arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.sanitize_query(arg_3)
    result
  """
  def sanitize_query(query) do
    query
    |> String.trim()
    |> String.replace(~r/[^\p{L}\p{N}\s\-\.]/u, "")
    |> String.slice(0..100)
  end

  defp fetch_and_cache_details(company_id, cache_key) do
    with :ok <- check_circuit_breaker(),
         :ok <- RateLimiter.check_rate_limit(@source_name),
         {:ok, details} <- do_get_details(company_id) do
      # Cache the result
      timestamp = System.monotonic_time(:millisecond)
      :ets.insert(@cache_table, {cache_key, details, timestamp})
      Logger.debug("Commercial Register cached details for: #{company_id}")

      {:ok, details}
    else
      {:error, :rate_limited} = error ->
        Logger.info("Commercial Register rate limited")
        error

      {:error, :circuit_open} = error ->
        Logger.warning("Commercial Register circuit breaker is open")
        error

      {:error, reason} = error ->
        record_failure()
        Logger.error("Commercial Register detail fetch failed: #{inspect(reason)}")
        error
    end
  end

  defp do_get_details(company_id) do
    # Use the query parameter format: rejstrik-firma.vysledky?subjektId=X&typ=PLATNY
    detail_url = "#{@base_url}/rejstrik-firma.vysledky"
    params = [{"subjektId", company_id}, {"typ", "PLATNY"}]

    case Req.get(detail_url, params: params, receive_timeout: 30_000) do
      {:ok, %Req.Response{status: 200, body: html_body}} ->
        record_success()
        parse_company_details(html_body, company_id)

      {:ok, %Req.Response{status: 404}} ->
        {:error, :not_found}

      {:ok, %Req.Response{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Made public for testing
  @doc false
  @spec format_search_result(term()) :: term()
  @doc """
  Executes format search result.

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.format_search_result(arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.format_search_result(arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.format_search_result(arg_3)
    result
  """
  def format_search_result(company) do
    %{
      source: :czech_or,
      source_id: company.company_id,
      title: "#{company.company_name} (#{company.legal_form})",
      url: "#{@base_url}/rejstrik-firma.vysledky?subjektId=#{company.company_id}&typ=PLATNY",
      data: %{
        company_id: company.company_id,
        company_name: company.company_name,
        ico: company.ico,
        legal_form: company.legal_form,
        registration_court: company.registration_court,
        status: company.status
      },
      confidence: calculate_confidence(company),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{
        source: "Commercial Register",
        data_type: "company_registration",
        last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    }
  end

  # Made public for testing
  @doc false
  @spec calculate_confidence(term()) :: number()
  @doc """
  Calculates confidence given company.

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.calculate_confidence(arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.calculate_confidence(arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.calculate_confidence(arg_3)
    result
  """
  def calculate_confidence(company) do
    base_confidence = 0.8

    confidence_adjustments = [
      if(company.ico && String.match?(company.ico, ~r/^\d{8}$/), do: 0.15, else: 0.0),
      if(company.legal_form && company.legal_form != "unknown", do: 0.05, else: 0.0)
    ]

    (base_confidence + Enum.sum(confidence_adjustments))
    |> min(1.0)
    |> Float.round(2)
  end

  ## HTML Parsing Functions

  defp parse_search_results(html, search_term) when is_binary(html) do
    Logger.debug("CommercialRegister parsing search results for: #{search_term}")

    case Floki.parse_document(html) do
      {:ok, document} ->
        # Check for "no results" messages first
        if has_no_results_message?(document) do
          Logger.info("CommercialRegister: No results found for: #{search_term}")
          {:ok, []}
        else
          results =
            document
            |> Floki.find(
              "table.company-results tbody tr, table.search-results tbody tr, tr.company-row"
            )
            |> Enum.map(&extract_company_from_row/1)
            |> Enum.reject(&is_nil/1)

          # If no table rows found, check if we got a detail page instead
          results =
            if Enum.empty?(results) do
              extract_company_from_detail_page(document)
            else
              results
            end

          # Log drift fingerprint if no results found but page structure suggests there should be
          if Enum.empty?(results) and has_search_form?(document) do
            log_drift_fingerprint(html, document, search_term)
          end

          Logger.info(
            "CommercialRegister parsed #{length(results)} companies for: #{search_term}"
          )

          {:ok, results}
        end

      {:error, reason} ->
        log_drift_fingerprint(html, nil, search_term)
        Logger.error("CommercialRegister search parsing failed: #{inspect(reason)}")
        {:error, {:parse_error, reason}}
    end
  end

  # Check for explicit "no results" messages in Czech
  defp has_no_results_message?(document) do
    no_results_selectors = [
      ".no-results",
      ".zadne-vysledky",
      ".empty-results",
      "#noResults",
      ".info-message"
    ]

    no_results_patterns = [
      ~r/nebyl\s+nalezen/i,
      ~r/nebyly\s+nalezeny/i,
      ~r/žádné\s+výsledky/i,
      ~r/zadne\s+vysledky/i,
      ~r/no\s+results/i,
      ~r/nenalezeno/i
    ]

    # Check selectors
    has_selector =
      Enum.any?(no_results_selectors, fn selector ->
        case Floki.find(document, selector) do
          [] -> false
          _ -> true
        end
      end)

    # Check text patterns
    body_text = Floki.text(document)

    has_pattern =
      Enum.any?(no_results_patterns, fn pattern ->
        Regex.match?(pattern, body_text)
      end)

    has_selector or has_pattern
  end

  # Check if page has a search form (indicates valid page structure)
  defp has_search_form?(document) do
    case Floki.find(document, "form, input[type='search'], input[name*='hledani']") do
      [] -> false
      _ -> true
    end
  end

  # Made public for testing
  @doc false
  @spec log_drift_fingerprint(term(), term(), term()) :: term()
  @doc """
  Executes log drift fingerprint.

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.log_drift_fingerprint(arg_1, arg_1, arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.log_drift_fingerprint(arg_2, arg_2, arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.log_drift_fingerprint(arg_3, arg_3, arg_3)
    result
  """
  def log_drift_fingerprint(html, document, search_term) do
    title =
      if document do
        document |> Floki.find("title") |> Floki.text() |> String.slice(0, 100)
      else
        "PARSE_FAILED"
      end

    tables =
      if document do
        document |> Floki.find("table") |> length()
      else
        0
      end

    forms =
      if document do
        document |> Floki.find("form") |> length()
      else
        0
      end

    body_length = String.length(html)

    key_selectors = check_key_selectors(document)

    Logger.warning("HTML drift detected for Commercial Register",
      search_term: search_term,
      fingerprint: %{
        title: title,
        tables: tables,
        forms: forms,
        body_length: body_length,
        key_selectors_found: key_selectors
      }
    )
  end

  # Check which key selectors are present in the document
  defp check_key_selectors(nil), do: %{}

  defp check_key_selectors(document) do
    selectors = [
      {"table.company-results", "company_results_table"},
      {"table.search-results", "search_results_table"},
      {"tr.company-row", "company_row"},
      {"a[href*='subjektId=']", "subjekt_id_link"},
      {"a[href*='detail']", "detail_link"},
      {".div-table", "div_table"},
      {"form", "form"},
      {"input[name*='ico']", "ico_input"},
      {"input[name*='nazev']", "name_input"}
    ]

    Enum.reduce(selectors, %{}, fn {selector, key}, acc ->
      found =
        case Floki.find(document, selector) do
          [] -> false
          _ -> true
        end

      Map.put(acc, key, found)
    end)
  end

  # Extract company info from a detail page (when search redirects directly to detail)
  defp extract_company_from_detail_page(document) do
    # Look for links with subjektId parameter
    subjekt_id =
      document
      |> Floki.find("a[href*='subjektId=']")
      |> List.first()
      |> case do
        nil ->
          nil

        link ->
          href = Floki.attribute(link, "href") |> List.first()
          extract_id_from_url(href)
      end

    if subjekt_id && subjekt_id != "UNKNOWN_#{:rand.uniform(99999)}" do
      # Extract company details from the page
      company_name =
        extract_text(document, "strong.left, th:contains('Název subjektu:') + td strong")

      ico =
        extract_text(document, "th:contains('IČO:') + td strong")
        |> then(fn ico -> if ico, do: String.replace(ico, ~r/\s+/, ""), else: nil end)

      if company_name do
        [
          %{
            company_id: subjekt_id,
            company_name: company_name,
            ico: ico || "unknown",
            legal_form: "unknown",
            registration_court: "unknown",
            status: "active",
            source_url: @search_endpoint
          }
        ]
      else
        []
      end
    else
      []
    end
  end

  defp extract_company_from_row(row) do
    cells = Floki.find(row, "td")

    if length(cells) >= 3 do
      %{
        company_id: extract_company_id(row),
        company_name: extract_text_from_element(Enum.at(cells, 0)),
        ico: extract_text_from_element(Enum.at(cells, 1)),
        legal_form: extract_text_from_element(Enum.at(cells, 2)) || "unknown",
        registration_court: extract_text_from_element(Enum.at(cells, 3)),
        status: extract_text_from_element(Enum.at(cells, 4)) || "active",
        source_url: @search_endpoint
      }
    else
      nil
    end
  end

  # Made public for testing
  @doc false
  @spec extract_company_id(term()) :: term()
  @doc """
  Executes extract company id.

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.extract_company_id(arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.extract_company_id(arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.extract_company_id(arg_3)
    result
  """
  def extract_company_id(row) do
    # Primary: Look for links with subjektId query parameter
    case Floki.find(row, "a[href*='subjektId=']") do
      [link | _] ->
        href = Floki.attribute(link, "href") |> List.first()

        if href do
          extract_id_from_url(href)
        else
          fallback_extract_company_id(row)
        end

      _ ->
        fallback_extract_company_id(row)
    end
  end

  # Fallback extraction methods when primary subjektId link not found
  defp fallback_extract_company_id(row) do
    # Fallback 1: Try any link with detail in URL
    case Floki.find(row, "a[href*='detail']") do
      [link | _] ->
        href = Floki.attribute(link, "href") |> List.first()

        if href do
          extract_id_from_url(href)
        else
          fallback_extract_from_any_link(row)
        end

      _ ->
        fallback_extract_from_any_link(row)
    end
  end

  defp fallback_extract_from_any_link(row) do
    # Fallback 2: Try any anchor tag with href containing numbers
    case Floki.find(row, "a[href]") do
      [link | _] ->
        href = Floki.attribute(link, "href") |> List.first()

        if href do
          case Regex.run(~r/(?:subjektId=|\/|=)(\d+)/, href) do
            [_, id] -> id
            _ -> "UNKNOWN_#{:rand.uniform(99999)}"
          end
        else
          "UNKNOWN_#{:rand.uniform(99999)}"
        end

      _ ->
        "UNKNOWN_#{:rand.uniform(99999)}"
    end
  end

  # Made public for testing
  @doc false
  @spec extract_id_from_url(String.t()) :: term()
  @doc """
  Executes extract id from url.

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.extract_id_from_url("https://example.com/1")
    result

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.extract_id_from_url("https://example.com/2")
    result

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.extract_id_from_url("https://example.com/3")
    result
  """
  def extract_id_from_url(url) do
    # Try to extract subjektId from query parameter (primary format)
    case Regex.run(~r/subjektId=(\d+)/, url) do
      [_, id] ->
        id

      _ ->
        # Fallback: try old detail URL format
        case Regex.run(~r/detail[\/=](\w+)/, url) do
          [_, id] -> id
          _ -> "UNKNOWN_#{:rand.uniform(99999)}"
        end
    end
  end

  defp parse_company_details(html, company_id) when is_binary(html) do
    Logger.debug("CommercialRegister parsing company details for: #{company_id}")

    case Floki.parse_document(html) do
      {:ok, document} ->
        details = %{
          company_id: company_id,
          company_name:
            extract_text(document, ".company-name, .detail-name, h1.name") || "Unknown Company",
          ico: extract_text(document, ".ico, .company-ico, td.ico"),
          dic: extract_text(document, ".dic, .company-dic, td.dic"),
          legal_form: extract_text(document, ".legal-form, .company-type, td.type") || "unknown",
          registration_date:
            parse_date(extract_text(document, ".registration-date, .reg-date, td.registration")),
          registration_court:
            extract_text(document, ".registration-court, .court, td.court") ||
              "Unknown Court",
          registered_office:
            extract_text(document, ".registered-office, .address, td.address") ||
              "Unknown Address",
          business_activities:
            extract_text(document, ".business-activities, .activities, .przedmet") ||
              "Not specified",
          share_capital: parse_share_capital(document),
          statutory_body: extract_statutory_body(document),
          shareholders: extract_shareholders(document),
          other_facts: extract_other_facts(document),
          status: extract_text(document, ".status, .company-status, td.status") || "active",
          fetched_at: DateTime.utc_now() |> DateTime.truncate(:second),
          source_url: "#{@base_url}/rejstrik-firma.vysledky?subjektId=#{company_id}&typ=PLATNY"
        }

        Logger.info("CommercialRegister successfully parsed details for: #{company_id}")
        {:ok, details}

      {:error, reason} ->
        Logger.error(
          "CommercialRegister detail parsing failed for #{company_id}: #{inspect(reason)}"
        )

        {:error, {:parse_error, reason}}
    end
  end

  defp extract_text(document, selectors) when is_binary(selectors) do
    document
    |> Floki.find(selectors)
    |> List.first()
    |> extract_text_from_element()
  end

  # Made public for testing
  @doc false
  @spec extract_text_from_element(atom()) :: term()
  @doc """
  Executes extract text from element.

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.extract_text_from_element(:value)
    result

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.extract_text_from_element(:value)
    result

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.extract_text_from_element(:value)
    result
  """
  def extract_text_from_element(nil), do: nil

  def extract_text_from_element(element) do
    element
    |> Floki.text()
    |> String.trim()
    |> case do
      "" -> nil
      text -> text
    end
  end

  # Made public for testing
  @doc false
  @spec parse_date(atom()) :: {:ok, term()} | {:error, term()}
  @doc """
  Parses date.

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.parse_date(:value)
    {:ok, parsed}

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.parse_date(:value)
    {:ok, parsed}

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.parse_date(:value)
    {:ok, parsed}
  """
  def parse_date(nil), do: nil
  def parse_date(""), do: nil

  def parse_date(date_string) when is_binary(date_string) do
    # Try ISO format first
    case Regex.run(~r/(\d{4})-(\d{1,2})-(\d{1,2})/, date_string) do
      [_, year, month, day] ->
        case Date.new(
               String.to_integer(year),
               String.to_integer(month),
               String.to_integer(day)
             ) do
          {:ok, date} -> date
          _ -> nil
        end

      _ ->
        # Try European formats
        formats = [
          ~r/(\d{1,2})\.(\d{1,2})\.(\d{4})/,
          ~r/(\d{1,2})\/(\d{1,2})\/(\d{4})/
        ]

        Enum.find_value(formats, fn regex ->
          case Regex.run(regex, date_string) do
            [_full, day, month, year] ->
              case Date.new(
                     String.to_integer(year),
                     String.to_integer(month),
                     String.to_integer(day)
                   ) do
                {:ok, date} -> date
                _ -> nil
              end

            _ ->
              nil
          end
        end)
    end
  end

  # Made public for testing
  @doc false
  @spec try_parse_date_parts(term(), term(), term(), term()) :: term()
  @doc """
  Executes try parse date parts.

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.try_parse_date_parts(arg_1, arg_1, arg_1, arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.try_parse_date_parts(arg_2, arg_2, arg_2, arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.try_parse_date_parts(arg_3, arg_3, arg_3, arg_3)
    result
  """
  def try_parse_date_parts(regex, part1, part2, part3) do
    # Check if it's ISO format by looking at the regex source
    regex_source = Regex.source(regex)

    is_iso_format =
      String.contains?(regex_source, "(\\d{4})") && String.starts_with?(regex_source, "(\\d{4})")

    if is_iso_format do
      # ISO format: YYYY-MM-DD
      case Date.new(
             String.to_integer(part1),
             String.to_integer(part2),
             String.to_integer(part3)
           ) do
        {:ok, date} -> date
        _ -> nil
      end
    else
      # European format: DD.MM.YYYY or DD/MM/YYYY
      case Date.new(
             String.to_integer(part3),
             String.to_integer(part2),
             String.to_integer(part1)
           ) do
        {:ok, date} -> date
        _ -> nil
      end
    end
  end

  # Made public for testing
  @doc false
  @spec parse_share_capital(term()) :: {:ok, term()} | {:error, term()}
  @doc """
  Parses share capital given document.

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.parse_share_capital(arg_1)
    {:ok, parsed}

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.parse_share_capital(arg_2)
    {:ok, parsed}

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.parse_share_capital(arg_3)
    {:ok, parsed}
  """
  def parse_share_capital(document) do
    capital_text =
      extract_text(document, ".share-capital, .capital, td.capital, .zakladni-kapital")

    case capital_text do
      nil ->
        Decimal.new("0")

      text ->
        case Regex.run(~r/(\d[\d\s]*\d|\d+)/, text) do
          [_, number_str] ->
            number_str
            |> String.replace(~r/\s/, "")
            |> Decimal.new()

          _ ->
            Decimal.new("0")
        end
    end
  end

  defp extract_statutory_body(document) do
    executives =
      document
      |> Floki.find(".executive, .statutory-body tr, .jednatel")
      |> Enum.map(&extract_text_from_element/1)
      |> Enum.reject(&is_nil/1)

    %{executives: executives}
  end

  defp extract_shareholders(document) do
    # Czech Commercial Register uses div.vr-child sections for each shareholder
    # Look for sections containing "Společník:" (Shareholder:)
    shareholder_sections =
      document
      |> Floki.find("div.vr-child")
      |> Enum.filter(fn section ->
        text = Floki.text(section)
        String.contains?(text, "Společník:")
      end)

    structured =
      shareholder_sections
      |> Enum.map(&extract_structured_shareholder_from_section/1)
      |> Enum.reject(&is_nil/1)

    # Extract basic list for backward compatibility
    owners =
      Enum.map(structured, fn s -> Map.get(s, :name) end)
      |> Enum.reject(&is_nil/1)

    %{
      owners: owners,
      structured_owners: structured
    }
  end

  # Extract shareholder from a Czech Commercial Register vr-child section
  defp extract_structured_shareholder_from_section(section) do
    # Extract all text content for parsing
    full_text = Floki.text(section)

    # Extract name - look for Czech names (can include titles like Mgr., Ing., etc.)
    # Names in Czech Commercial Register are typically in CAPS or with titles
    name =
      section
      |> Floki.find("span")
      |> Enum.map(&Floki.text/1)
      |> Enum.map(&String.trim/1)
      |> Enum.find(fn text ->
        # Look for patterns like "Mgr. DAVID THOMA" or "DAVID THOMA" or "David Novák"
        # Typical Czech name pattern: optional title, first name, last name
        String.length(text) >= 5 &&
          String.match?(
            text,
            ~r/^(?:[A-Z][a-z]+\.?\s+)?[A-ZÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ][A-ZÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ\s]+$/
          )
      end)

    # Extract ownership percentage from "Obchodní podíl: X%"
    ownership_pct =
      case Regex.run(~r/Obchodní podíl:\s*(\d+(?:[.,]\d+)?)\s*%/, full_text) do
        [_, pct_str] ->
          normalized = String.replace(pct_str, ",", ".")

          if String.contains?(normalized, ".") do
            String.to_float(normalized)
          else
            String.to_integer(normalized) * 1.0
          end

        _ ->
          nil
      end

    # Extract capital contribution from "Vklad: X,- Kč"
    share_value =
      case Regex.run(~r/Vklad:\s*([\d\s]+)(?:,-)?\s*Kč/, full_text) do
        [_, value_str] ->
          value_str
          |> String.replace(~r/\s/, "")
          |> String.to_integer()

        _ ->
          nil
      end

    if name do
      %{
        name: String.trim(name),
        role: "společník",
        shares: nil,
        share_value: share_value,
        ownership_pct: ownership_pct,
        appointment_date: nil,
        raw_data: %{
          full_text: full_text
        }
      }
    else
      nil
    end
  end

  # Made public for testing
  @doc false
  @spec extract_structured_shareholder(term()) :: term()
  @doc """
  Executes extract structured shareholder.

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.extract_structured_shareholder(arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.extract_structured_shareholder(arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.extract_structured_shareholder(arg_3)
    result
  """
  def extract_structured_shareholder(element) do
    # Extract name
    name = extract_text(element, ".shareholder-name, .owner-name, .jmeno, td:first-child")

    # Extract role
    role = extract_text(element, ".shareholder-role, .funkce, .position") || "společník"

    # Extract share information
    shares_text = extract_text(element, ".shares, .podil, .share-count")
    share_value_text = extract_text(element, ".share-value, .vklad, .nominal-value")

    # Parse shares and values
    shares = parse_share_count(shares_text)
    share_value = parse_monetary_value(share_value_text)

    # Extract ownership percentage
    ownership_pct_text = extract_text(element, ".ownership-pct, .ownership, .podil-procent")
    ownership_pct = parse_percentage(ownership_pct_text)

    # Extract appointment date
    appointment_text = extract_text(element, ".appointment-date, .vznik, .appointed")
    appointment_date = parse_date(appointment_text)

    # Build structured owner data if we have meaningful information
    if name do
      %{
        name: clean_name(name),
        role: role,
        shares: shares,
        share_value: share_value,
        ownership_pct: ownership_pct || calculate_ownership_percentage(shares, share_value),
        appointment_date: appointment_date,
        raw_data: %{
          shares_text: shares_text,
          share_value_text: share_value_text,
          ownership_text: ownership_pct_text
        }
      }
    else
      nil
    end
  end

  defp extract_structured_beneficial_owners(details) do
    shareholders = Map.get(details, :shareholders, %{})
    structured = Map.get(shareholders, :structured_owners, [])
    owners = Map.get(shareholders, :owners, [])
    statutory = Map.get(details, :statutory_body, %{})
    executives = Map.get(statutory, :executives, [])
    share_capital = Map.get(details, :share_capital, Decimal.new("0"))

    # Start with structured shareholders if available
    beneficial_owners =
      if Enum.empty?(structured) do
        # Fall back to parsing unstructured data
        parse_unstructured_owners(owners, executives, share_capital)
      else
        # Enhance structured data with verification
        Enum.map(structured, &enhance_owner_data(&1, share_capital))
      end

    # Add executives who are also owners
    executive_owners = identify_executive_owners(executives, beneficial_owners)

    # Combine and deduplicate
    (beneficial_owners ++ executive_owners)
    |> Enum.uniq_by(&Map.get(&1, :name))
    |> calculate_final_ownership_percentages(share_capital)
  end

  defp parse_unstructured_owners(owners, executives, _share_capital) do
    Enum.map(owners, fn owner_text ->
      # Parse owner text which might contain: "Name - shares/amount/percentage"
      parsed = parse_owner_text(owner_text)

      %{
        name: parsed.name,
        role: if(parsed.name in executives, do: "jednatel/společník", else: "společník"),
        shares: parsed.shares,
        share_value: parsed.share_value,
        ownership_pct: parsed.ownership_pct,
        appointment_date: nil,
        verified: false,
        verification_sources: [:commercial_register],
        confidence: :medium
      }
    end)
  end

  # Made public for testing
  @doc false
  @spec parse_owner_text(String.t()) :: {:ok, term()} | {:error, term()}
  @doc """
  Parses owner text given text.

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.parse_owner_text(arg_1)
    {:ok, parsed}

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.parse_owner_text(arg_2)
    {:ok, parsed}

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.parse_owner_text(arg_3)
    {:ok, parsed}
  """
  def parse_owner_text(text) do
    # Common patterns in Czech register:
    # "Jméno Příjmení - 5 kusů akcií"
    # "Jméno Příjmení - vklad: 40 000 Kč"
    # "Jméno Příjmení - 100%"

    parts = String.split(text, ~r/[-–]/, parts: 2)
    name = String.trim(List.first(parts, text))
    info = String.trim(List.last(parts, ""))

    shares = parse_share_count(info)
    share_value = parse_monetary_value(info)
    ownership_pct = parse_percentage(info)

    %{
      name: clean_name(name),
      shares: shares,
      share_value: share_value,
      ownership_pct: ownership_pct
    }
  end

  # Made public for testing
  @doc false
  @spec parse_share_count(atom()) :: {:ok, term()} | {:error, term()}
  @doc """
  Parses share count.

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.parse_share_count(:value)
    {:ok, parsed}

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.parse_share_count(:value)
    {:ok, parsed}

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.parse_share_count(:value)
    {:ok, parsed}
  """
  def parse_share_count(nil), do: nil

  def parse_share_count(text) do
    case Regex.run(~r/(\d+)\s*(?:kus|ks|akci[íe]|shares?)/i, text) do
      [_, count] -> String.to_integer(count)
      _ -> nil
    end
  end

  # Made public for testing
  @doc false
  @spec parse_monetary_value(atom()) :: {:ok, term()} | {:error, term()}
  @doc """
  Parses monetary value.

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.parse_monetary_value(:value)
    {:ok, parsed}

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.parse_monetary_value(:value)
    {:ok, parsed}

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.parse_monetary_value(:value)
    {:ok, parsed}
  """
  def parse_monetary_value(nil), do: nil

  def parse_monetary_value(text) do
    case Regex.run(~r/([\d\s]+)\s*(?:Kč|CZK|,-)/i, text) do
      [_, amount] ->
        amount
        |> String.replace(~r/\s/, "")
        |> String.to_integer()

      _ ->
        nil
    end
  end

  # Made public for testing
  @doc false
  @spec parse_percentage(atom()) :: {:ok, term()} | {:error, term()}
  @doc """
  Parses percentage.

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.parse_percentage(:value)
    {:ok, parsed}

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.parse_percentage(:value)
    {:ok, parsed}

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.parse_percentage(:value)
    {:ok, parsed}
  """
  def parse_percentage(nil), do: nil

  def parse_percentage(text) do
    case Regex.run(~r/([\d,.]+)\s*%/, text) do
      [_, pct] ->
        pct
        |> String.replace(",", ".")
        |> Float.parse()
        |> case do
          {value, _} -> Float.round(value, 2)
          :error -> nil
        end

      _ ->
        nil
    end
  end

  # Made public for testing
  @doc false
  @spec clean_name(String.t()) :: term()
  @doc """
  Executes clean name.

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.clean_name("name_1")
    result

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.clean_name("name_2")
    result

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.clean_name("name_3")
    result
  """
  def clean_name(name) do
    name
    |> String.trim()
    |> String.replace(~r/\s+/, " ")
  end

  defp calculate_ownership_percentage(nil, _), do: nil
  defp calculate_ownership_percentage(_, nil), do: nil

  defp calculate_ownership_percentage(shares, share_value)
       when is_integer(shares) and shares > 0 and is_number(share_value) and share_value > 0 do
    # This function is called by calculate_final_ownership_percentages
    # which properly handles the share_capital calculation
    # For now, return nil to let the final calculation handle it
    nil
  end

  defp calculate_ownership_percentage(_, _), do: nil

  # Made public for testing
  @doc false
  @spec enhance_owner_data(term(), term()) :: term()
  @doc """
  Executes enhance owner data.

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.enhance_owner_data(arg_1, arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.enhance_owner_data(arg_2, arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.enhance_owner_data(arg_3, arg_3)
    result
  """
  def enhance_owner_data(owner, share_capital) do
    Map.merge(owner, %{
      verified: true,
      verification_sources: [:commercial_register],
      confidence: determine_confidence(owner),
      share_capital_total: share_capital
    })
  end

  # Made public for testing
  @doc false
  @spec determine_confidence(term()) :: term()
  @doc """
  Executes determine confidence.

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.determine_confidence(arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.determine_confidence(arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.determine_confidence(arg_3)
    result
  """
  def determine_confidence(owner) do
    cond do
      Map.get(owner, :ownership_pct) && Map.get(owner, :shares) && Map.get(owner, :share_value) ->
        :high

      Map.get(owner, :ownership_pct) || Map.get(owner, :share_value) ->
        :medium

      true ->
        :low
    end
  end

  # Made public for testing
  @doc false
  @spec identify_executive_owners(list(), list()) :: term()
  @doc """
  Executes identify executive owners.

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.identify_executive_owners(arg_1, arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.identify_executive_owners(arg_2, arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.identify_executive_owners(arg_3, arg_3)
    result
  """
  def identify_executive_owners(executives, owners) do
    owner_names = Enum.map(owners, &Map.get(&1, :name))

    executives
    |> Enum.filter(&(&1 not in owner_names))
    |> Enum.map(fn executive ->
      %{
        name: executive,
        role: "jednatel",
        shares: nil,
        share_value: nil,
        ownership_pct: nil,
        appointment_date: nil,
        verified: true,
        verification_sources: [:commercial_register],
        confidence: :medium
      }
    end)
  end

  # Made public for testing
  @doc false
  @spec calculate_final_ownership_percentages(list(), term()) :: number()
  @doc """
  Calculates final ownership percentages given owners and given share capital.

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.calculate_final_ownership_percentages(arg_1, arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.calculate_final_ownership_percentages(arg_2, arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.CommercialRegister.calculate_final_ownership_percentages(arg_3, arg_3)
    result
  """
  def calculate_final_ownership_percentages(owners, share_capital) do
    # ARCHER SUPREME v3.0: Always aggregate shares by owner name (fix for HOPAX nil share_capital issue)
    # When same person owns multiple basic shares, we need to sum them up
    # This is essential even when share_capital is nil or zero
    aggregate_ownership_by_name(owners, share_capital)
  end

  # ARCHER SUPREME v2.0: Aggregate multiple shares owned by same person
  defp aggregate_ownership_by_name(owners, share_capital) do
    # Group owners by normalized name
    owners_by_name =
      Enum.group_by(owners, fn owner ->
        (Map.get(owner, :name) || "")
        |> String.trim()
        |> String.upcase()
        |> String.replace(~r/\s+/, " ")
      end)

    # For each unique owner, sum their share values and calculate percentage
    Enum.map(owners_by_name, fn {_normalized_name, owner_shares} ->
      # Take the first owner record as template
      primary_owner = List.first(owner_shares)

      # Sum all share values for this owner
      total_share_value =
        owner_shares
        |> Enum.map(&(Map.get(&1, :share_value) || 0))
        |> Enum.sum()

      # Calculate ownership percentage
      ownership_pct =
        if total_share_value > 0 and share_capital != nil and not Decimal.eq?(share_capital, 0) do
          Float.round(total_share_value / Decimal.to_float(share_capital) * 100, 2)
        else
          # ARCHER SUPREME v4.0: Prefer already-extracted ownership_pct from source data
          # Only fallback to calculation if ownership_pct is nil
          existing_pct = Map.get(primary_owner, :ownership_pct)

          cond do
            existing_pct != nil ->
              # Use the percentage from source data (Justice.cz, OR, etc.)
              existing_pct

            total_share_value > 0 ->
              # FALLBACK: When share_capital is nil/zero but we have shares, assume 100%
              # This handles edge cases where share_capital isn't extracted
              100.0

            true ->
              0.0
          end
        end

      # Return aggregated owner record
      Map.merge(primary_owner, %{
        share_value: total_share_value,
        ownership_pct: ownership_pct,
        shares_count: length(owner_shares),
        aggregated: true
      })
    end)
  end

  ## Circuit Breaker Implementation

  # Made public for testing
  @doc false
  def check_circuit_breaker do
    case Process.get(@circuit_breaker_key) do
      {failures, last_failure} when failures >= @circuit_breaker_threshold ->
        time_since_failure = System.monotonic_time(:millisecond) - last_failure

        if time_since_failure >= @circuit_breaker_timeout do
          Logger.info("Commercial Register circuit breaker timeout expired, allowing request")
          :ok
        else
          {:error, :circuit_open}
        end

      _ ->
        :ok
    end
  end

  defp record_success do
    Process.put(@circuit_breaker_key, {0, nil})
  end

  # Made public for testing
  @doc false
  def record_failure do
    case Process.get(@circuit_breaker_key) do
      {failures, _} ->
        new_failures = failures + 1
        Process.put(@circuit_breaker_key, {new_failures, System.monotonic_time(:millisecond)})

        if new_failures >= @circuit_breaker_threshold do
          Logger.error(
            "Commercial Register circuit breaker opened after #{new_failures} failures"
          )
        end

      nil ->
        Process.put(@circuit_breaker_key, {1, System.monotonic_time(:millisecond)})
    end
  end

  # ARCHER SUPREME v5.0: EMERGENCY FIX - Enhanced extraction for detail page structure
  # CRITICAL ISSUES FIXED:
  # 1. v4.0 didn't properly extract from detail page table structure
  # 2. Handle empty "Ostatní skutečnosti" sections gracefully
  # 3. Search multiple sections for court-related information
  defp extract_other_facts(document) do
    # Strategy 1: Extract from specific "Ostatní skutečnosti" section structure
    ostatni_facts = extract_ostatni_skutecnosti_section(document)

    # Strategy 2: Search for court-related content anywhere in document
    court_content = extract_court_related_content(document)

    # Strategy 3: Look in other potential sections
    other_sections = extract_from_legal_sections(document)

    # Combine all findings, prioritizing specific section if found
    all_facts =
      [ostatni_facts, court_content, other_sections]
      |> Enum.reject(&(&1 == "" or is_nil(&1)))
      |> Enum.uniq()
      |> Enum.join(" | ")
      |> String.trim()

    case all_facts do
      "" -> ""
      text -> text
    end
  end

  # v5.0: Extract from the specific "Ostatní skutečnosti" table structure
  defp extract_ostatni_skutecnosti_section(document) do
    # Look for the specific Czech registry table structure
    # Pattern: div-table > div-row with "Ostatní skutečnosti" header
    document
    |> Floki.find(".div-table .div-row")
    |> Enum.find_value("", fn row ->
      # Check if this row contains the header
      header_text =
        row
        |> Floki.find(".vr-hlavicka, .div-cell:first-child")
        |> Floki.text()
        |> String.trim()
        |> String.downcase()

      if String.contains?(header_text, "ostatní skutečnosti") or
           String.contains?(header_text, "ostatni skutecnosti") do
        # Extract value from the data cell
        value =
          row
          |> Floki.find("#udajVypis, .div-cell:last-child")
          |> Floki.text()
          |> String.trim()

        # Return value if not empty
        case value do
          "" -> nil
          text -> text
        end
      else
        nil
      end
    end)
  end

  # v5.0: Enhanced court-related content extraction
  defp extract_court_related_content(document) do
    # Enhanced patterns for Czech court terminology
    court_patterns = [
      # Court rulings
      ~r/na\s+z[áa]klad[ěe]\s+rozsudku/i,
      ~r/rozsudku.*krajsk/i,
      ~r/krajsk[ýy].*soud/i,
      ~r/soudní.*rozhodnutí/i,
      ~r/pravomocn[ýy]/i,

      # Bans and restrictions
      ~r/z[áa]kaz.*p[řr]ij[íi]mat.*dotac/i,
      ~r/nem[ůu][žz]e.*p[řr]ij[íi]mat/i,
      ~r/\d+\s*let.*z[áa]kaz/i,
      ~r/z[áa]kaz.*\d+\s*let/i,
      ~r/dotac.*z[áa]kaz/i,
      ~r/subvenc.*z[áa]kaz/i,

      # Legal references
      ~r/ref\.\s*[čc]\./i,
      ~r/sp\.?\s*zn\./i,
      ~r/[čc]\.\s*j\./i,

      # Criminal proceedings
      ~r/trestn[íi].*[řr][íi]zen[íi]/i,
      ~r/odsouzen/i,
      ~r/trest/i,

      # Specific courts
      ~r/ostrav/i,
      ~r/olomouc/i,
      ~r/vysok[ýy].*soud/i
    ]

    # Get all substantial text blocks
    all_text_blocks =
      document
      |> Floki.find("div, p, td, span, section, article, .div-cell")
      |> Enum.map(&Floki.text/1)
      |> Enum.map(&String.trim/1)
      |> Enum.filter(fn text -> String.length(text) > 20 end)

    # Find blocks with multiple court-related patterns (higher confidence)
    court_blocks =
      all_text_blocks
      |> Enum.filter(fn text ->
        matching_count =
          Enum.count(court_patterns, fn pattern ->
            Regex.match?(pattern, text)
          end)

        # Require at least 2 patterns for higher confidence
        matching_count >= 2
      end)
      |> Enum.uniq()
      |> Enum.join(" | ")

    court_blocks
  end

  # v5.0: Look in other sections that might contain legal information
  defp extract_from_legal_sections(document) do
    # Czech registry might have court info in various sections
    section_selectors = [
      ".legal-notes",
      ".court-decisions",
      ".restrictions",
      ".poznamky",
      ".omezeni",
      ".soudni-rozhodnuti",
      ".upozorneni",
      ".varovani",
      "[class*='court']",
      "[class*='soud']",
      "[class*='legal']",
      "[class*='zakaz']",
      "[id*='court']",
      "[id*='soud']",
      "[id*='legal']"
    ]

    section_selectors
    |> Enum.map(fn selector ->
      document
      |> Floki.find(selector)
      |> Floki.text()
      |> String.trim()
    end)
    |> Enum.reject(&(&1 == ""))
    |> Enum.uniq()
    |> Enum.join(" | ")
  end

  # Made public for testing
  @doc false
  def reset_circuit_breaker do
    Process.put(@circuit_breaker_key, {0, nil})
  end
end
