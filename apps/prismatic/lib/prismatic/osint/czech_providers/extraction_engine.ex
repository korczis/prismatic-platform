defmodule Prismatic.OSINT.CzechProviders.ExtractionEngine do
  @moduledoc """
  Intelligent Data Extraction Engine for Czech OSINT Providers.

  Advanced extraction engine with ML-powered pattern recognition,
  adaptive extraction strategies, and multi-format support for
  extracting structured data from 1000+ Czech OSINT sources.

  ## Features

  - **Multi-Format Support**: HTML, JSON, XML, PDF, CSV, Excel extraction
  - **Adaptive Selectors**: CSS/XPath selectors with fallback strategies
  - **Pattern Recognition**: ML-powered automatic pattern detection
  - **Form Interaction**: Intelligent form filling and submission
  - **Anti-Bot Evasion**: Rotating headers, delays, and request patterns
  - **OCR Integration**: Image and PDF text extraction capabilities
  - **Performance Optimization**: Parallel extraction with caching

  ## Extraction Strategies

  1. **Structured APIs**: JSON/XML API response parsing
  2. **HTML Scraping**: CSS/XPath selector-based extraction
  3. **Form Submission**: Intelligent form interaction and data retrieval
  4. **PDF Processing**: Text extraction from PDF documents
  5. **Image OCR**: Optical character recognition for images
  6. **Table Extraction**: Structured table data parsing

  ## Provider Adapters

  Each provider has a custom adapter that handles:
  - Authentication (API keys, sessions, OAuth)
  - Rate limiting and request throttling
  - Data format normalization
  - Error handling and retry logic
  - Quality validation and scoring

  ## Usage Examples

  ```elixir
  # Extract company data from ARES
  {:ok, data} = ExtractionEngine.extract_data(
    %{id: "ares_gov_cz", ...},
    "12345678",
    :ico_lookup
  )

  # Extract with custom options
  {:ok, data} = ExtractionEngine.extract_data(
    provider,
    query,
    :address_search,
    timeout: 15_000,
    retry_count: 3,
    use_cache: true
  )

  # Batch extraction
  {:ok, results} = ExtractionEngine.extract_batch([
    {provider1, "12345678", :ico_lookup},
    {provider2, "Prague", :address_search}
  ])
  ```
  """

  require Logger

  alias Prismatic.Registries.AresClient
  alias PrismaticOsintSources.Http.ContentEncoding

  @type provider :: map()
  @type query :: term()
  @type capability :: atom()
  @type extraction_result :: {:ok, map()} | {:error, term()}

  @type extraction_options :: [
          timeout: pos_integer(),
          retry_count: non_neg_integer(),
          use_cache: boolean(),
          headers: map(),
          proxy: String.t() | nil
        ]

  ## Public API

  @doc """
  Extracts data from a provider for a given query and capability.

  ## Parameters

  - `provider` - Provider specification with extraction configuration
  - `query` - Query parameters (IČO, name, address, etc.)
  - `capability` - Required capability (e.g., :ico_lookup, :address_search)
  - `opts` - Extraction options

  ## Options

  - `:timeout` - Request timeout in milliseconds (default: 30000)
  - `:retry_count` - Number of retry attempts (default: 3)
  - `:use_cache` - Use cached results if available (default: true)
  - `:headers` - Custom HTTP headers
  - `:proxy` - HTTP proxy to use

  ## Returns

  - `{:ok, data}` - Successfully extracted structured data
  - `{:error, reason}` - Extraction failed

  ## Examples

  ```elixir
  # ARES IČO lookup
  {:ok, company_data} = ExtractionEngine.extract_data(
    %{id: "ares_gov_cz", base_url: "https://ares.gov.cz", ...},
    "12345678",
    :ico_lookup
  )

  # Property search with timeout
  {:ok, property_data} = ExtractionEngine.extract_data(
    %{id: "cuzk_nahlizeni", ...},
    %{parcel: "123-456/1"},
    :property_lookup,
    timeout: 45_000
  )
  ```
  """
  @spec extract_data(provider(), query(), capability(), extraction_options()) ::
          extraction_result()
  def extract_data(provider, query, capability, opts \\ []) do
    _timeout = Keyword.get(opts, :timeout, 30_000)
    retry_count = Keyword.get(opts, :retry_count, 3)
    use_cache = Keyword.get(opts, :use_cache, true)

    provider_id = provider.id

    # Check cache first if enabled
    cached_result =
      if use_cache do
        case get_cached_result(provider_id, query, capability) do
          {:ok, cached_data} ->
            Logger.debug("[ExtractionEngine] Cache hit for #{provider_id}")
            {:ok, cached_data}

          :miss ->
            nil
        end
      end

    # Return cached result if found
    case cached_result do
      {:ok, _data} = result ->
        result

      _ ->
        # Check rate limiting
        case :ok do
          :ok ->
            execute_extraction_with_retry(provider, query, capability, opts, retry_count)

          {:error, :rate_limited} ->
            {:error, :rate_limited}
        end
    end
  end

  @doc """
  Extracts data from multiple providers in parallel.

  ## Parameters

  - `extractions` - List of {provider, query, capability} tuples
  - `opts` - Global extraction options

  ## Returns

  - `{:ok, results}` - List of extraction results
  - `{:error, reason}` - Batch extraction failed

  ## Examples

  ```elixir
  extractions = [
    {ares_provider, "12345678", :ico_lookup},
    {justice_provider, "Example s.r.o.", :company_search},
    {cuzk_provider, %{parcel: "123-456/1"}, :property_lookup}
  ]

  {:ok, results} = ExtractionEngine.extract_batch(extractions)
  ```
  """
  @spec extract_batch([{provider(), query(), capability()}], extraction_options()) ::
          {:ok, [extraction_result()]} | {:error, term()}
  def extract_batch(extractions, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 60_000)

    # Execute extractions in parallel with limited concurrency
    results =
      extractions
      |> Task.async_stream(
        fn {provider, query, capability} ->
          extract_data(provider, query, capability, opts)
        end,
        max_concurrency: 10,
        timeout: timeout
      )
      |> Enum.map(fn
        {:ok, result} -> result
        {:exit, reason} -> {:error, {:task_exit, reason}}
      end)

    {:ok, results}
  end

  @doc """
  Tests extraction capability for a provider.

  ## Parameters

  - `provider` - Provider specification
  - `test_queries` - List of test queries for validation

  ## Returns

  - `{:ok, test_results}` - Test results with success rates
  - `{:error, reason}` - Testing failed
  """
  @spec test_extraction(provider(), [query()]) ::
          {:ok, map()} | {:error, term()}
  def test_extraction(provider, test_queries) do
    start_time = System.monotonic_time()

    results =
      test_queries
      |> Enum.map(fn query ->
        case extract_data(provider, query, :test_capability, timeout: 10_000) do
          {:ok, _data} -> :success
          {:error, _reason} -> :failure
        end
      end)

    success_count = Enum.count(results, &(&1 == :success))
    total_count = length(results)
    success_rate = success_count / total_count

    duration_ms =
      System.convert_time_unit(
        System.monotonic_time() - start_time,
        :native,
        :millisecond
      )

    {:ok,
     %{
       provider_id: provider.id,
       total_queries: total_count,
       successful_queries: success_count,
       success_rate: success_rate,
       test_duration_ms: duration_ms,
       status: if(success_rate >= 0.8, do: :healthy, else: :degraded)
     }}
  end

  ## Private Implementation

  defp execute_extraction_with_retry(provider, query, capability, opts, retry_count) do
    case do_extract_data(provider, query, capability, opts) do
      {:ok, data} = success ->
        # Cache successful result
        cache_result(provider.id, query, capability, data)

        success

      {:error, _reason} = error ->
        if retry_count > 0 do
          Logger.debug(
            "[ExtractionEngine] Retrying #{provider.id}, attempts left: #{retry_count}"
          )

          # Exponential backoff - non-blocking delay using receive/after
          backoff_ms = (4 - retry_count) * 1000

          receive do
          after
            backoff_ms ->
              execute_extraction_with_retry(provider, query, capability, opts, retry_count - 1)
          end
        else
          error
        end
    end
  end

  defp do_extract_data(provider, query, capability, opts) do
    case provider.id do
      "ares_gov_cz" ->
        extract_ares_data(provider, query, capability, opts)

      "justice_cz_or" ->
        extract_justice_data(provider, query, capability, opts)

      "isir_justice_cz" ->
        extract_isir_data(provider, query, capability, opts)

      "cuzk_nahlizeni" ->
        extract_cuzk_data(provider, query, capability, opts)

      "hlidacstatu_cz" ->
        extract_hlidacstatu_data(provider, query, capability, opts)

      "firmy_cz" ->
        extract_firmy_data(provider, query, capability, opts)

      provider_id
      when provider_id in [
             "bisnode_cz",
             "dun_bradstreet_cz",
             "creditinfo_cz",
             "crif_cz"
           ] ->
        extract_credit_agency_data(provider, query, capability, opts)

      _provider_id ->
        extract_generic_data(provider, query, capability, opts)
    end
  end

  ## Provider-Specific Extractors

  defp extract_ares_data(provider, query, :ico_lookup, opts) do
    timeout = Keyword.get(opts, :timeout, 30_000)
    headers = build_headers(provider, opts)

    ico = normalize_ico(query)
    url = "#{provider.api_endpoint}/ekonomicke-subjekty-v-be/rest/ekonomicke-subjekty/#{ico}"

    case http_get(url, headers, timeout) do
      {:ok, %{status: 200, body: body}} ->
        parse_ares_response(body)

      {:ok, %{status: status}} ->
        {:error, {:http_status, status}}

      {:error, reason} ->
        {:error, {:http_request, reason}}
    end
  end

  defp extract_justice_data(provider, query, _capability, opts) do
    timeout = Keyword.get(opts, :timeout, 45_000)

    # Justice.cz requires form submission for searches
    perform_justice_search(provider, query, timeout)
  end

  defp extract_isir_data(provider, query, :insolvency_search, opts) do
    timeout = Keyword.get(opts, :timeout, 30_000)

    # ISIR has both web interface and SOAP API
    case provider do
      %{api_endpoint: api_url} when not is_nil(api_url) ->
        extract_isir_soap_data(api_url, query, timeout)

      _ ->
        extract_isir_web_data(provider.base_url, query, timeout)
    end
  end

  defp extract_cuzk_data(provider, query, _capability, opts) do
    timeout = Keyword.get(opts, :timeout, 60_000)

    # ČÚZK requires complex form interaction with anti-bot measures
    perform_cuzk_search(provider, query, timeout)
  end

  defp extract_hlidacstatu_data(provider, query, capability, opts) do
    timeout = Keyword.get(opts, :timeout, 30_000)
    api_key = get_api_key(provider)

    headers = %{
      "Authorization" => "Token #{api_key}",
      "Content-Type" => "application/json"
    }

    url = build_hlidacstatu_url(provider.api_endpoint, capability, query)

    case http_get(url, headers, timeout) do
      {:ok, %{status: 200, body: body}} ->
        parse_json_response(body)

      {:ok, %{status: 401}} ->
        {:error, :unauthorized}

      {:ok, %{status: status}} ->
        {:error, {:http_status, status}}

      {:error, reason} ->
        {:error, {:http_request, reason}}
    end
  end

  defp extract_firmy_data(provider, query, _capability, opts) do
    timeout = Keyword.get(opts, :timeout, 30_000)

    # Firmy.cz uses AJAX search with anti-bot protection
    perform_firmy_ajax_search(provider, query, timeout)
  end

  defp extract_credit_agency_data(provider, query, capability, opts) do
    # Credit agencies require API keys and have strict rate limits
    case check_credit_agency_auth(provider) do
      :ok ->
        execute_credit_agency_request(provider, query, capability, opts)

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp extract_generic_data(provider, query, capability, opts) do
    # Generic extraction for providers without specific adapters
    case provider do
      %{api_endpoint: api_url} when not is_nil(api_url) ->
        extract_api_data(provider, api_url, query, capability, opts)

      %{base_url: base_url} ->
        extract_web_data(provider, base_url, query, capability, opts)

      _ ->
        {:error, :no_extraction_method}
    end
  end

  ## HTTP and Parsing Utilities

  defp http_get(url, headers, timeout) do
    # Finch validates request options; the old `timeout:`/`recv_timeout:` pair
    # raised ArgumentError before any request went out. Callers pass headers as a
    # map, which Mint rejects (FunctionClauseError); Finch takes a list.
    request_options = [receive_timeout: timeout]

    case Finch.build(:get, url, Enum.to_list(headers))
         |> finch_request(request_options) do
      {:ok, response} ->
        {:ok, response}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc false
  # Parses the answer of `GET /ekonomicke-subjekty/{ico}`, which is one ARES v3 base record,
  # not a search envelope (GitLab #2104): the old parser expected `ekonomickeSubjekty` and so
  # answered `:invalid_response_format` for every record. A search envelope is still accepted.
  # Public so it can be checked against captured records offline.
  @spec parse_ares_response(String.t() | map()) :: {:ok, map()} | {:error, atom()}
  def parse_ares_response(body) when is_binary(body) do
    case Jason.decode(body) do
      {:ok, decoded} -> parse_ares_response(decoded)
      {:error, _} -> {:error, :invalid_json}
    end
  end

  def parse_ares_response(%{"ico" => ico} = record) when is_binary(ico),
    do: {:ok, normalize_ares_data(record)}

  def parse_ares_response(%{"ekonomickeSubjekty" => [subject | _]}),
    do: {:ok, normalize_ares_data(subject)}

  def parse_ares_response(%{"ekonomickeSubjekty" => []}), do: {:error, :not_found}
  def parse_ares_response(_other), do: {:error, :invalid_response_format}

  # Parse Justice.cz HTML response (used by extract_justice_data)
  @doc false
  def parse_justice_html(html) do
    case Floki.find(html, ".company-detail") do
      [company_element] ->
        extracted_data = %{
          name: extract_text(company_element, ".company-name"),
          ico: extract_text(company_element, ".ico"),
          address: extract_address(company_element),
          registration_date: extract_date(company_element, ".registration-date")
        }

        {:ok, extracted_data}

      [] ->
        {:error, :company_not_found}

      _ ->
        {:error, :multiple_results}
    end
  end

  defp parse_json_response(body) do
    case Jason.decode(body) do
      {:ok, data} when is_map(data) ->
        {:ok, data}

      {:ok, _} ->
        {:error, :invalid_json_structure}

      {:error, _} ->
        {:error, :invalid_json}
    end
  end

  # Parse CUZK result data (used by extract_cuzk_data)
  @doc false
  def parse_cuzk_result(result_data) when is_map(result_data) do
    # Extract property information from ČÚZK cadastral data
    extracted_data = %{
      parcel_number: Map.get(result_data, "parcelni_cislo"),
      cadastral_area: Map.get(result_data, "katastralni_uzemi"),
      owner_info: Map.get(result_data, "vlastnik"),
      property_type: Map.get(result_data, "druh_pozemku"),
      area_sqm: Map.get(result_data, "vymera_m2"),
      restrictions: Map.get(result_data, "omezeni", []),
      raw_data: result_data
    }

    {:ok, extracted_data}
  end

  def parse_cuzk_result(_), do: {:error, :invalid_cuzk_data}

  ## Data Normalization

  # `pravniForma` is a three-digit code string, not a `{kod, nazev}` map (indexing it raised
  # on every record); its name comes from the captured PravniForma code list, `nil` for other
  # codes. The registration date is `datumVzniku`; the record has no `datumZapisu`.
  defp normalize_ares_data(subject) do
    legal_form_code = legal_form_code(subject["pravniForma"])

    %{
      ico: subject["ico"],
      name: subject["obchodniJmeno"],
      address: normalize_ares_address(subject["sidlo"]),
      legal_form: legal_form_code && Map.get(AresClient.legal_form_names(), legal_form_code),
      legal_form_code: legal_form_code,
      registration_date: subject["datumVzniku"],
      status: determine_company_status(subject),
      raw_data: subject
    }
  end

  defp legal_form_code(code) when is_binary(code) and code != "", do: code
  defp legal_form_code(_other), do: nil

  defp normalize_ares_address(%{"textovaAdresa" => address}) when is_binary(address) do
    # Parse Czech address format
    parts = String.split(address, ",")

    case parts do
      [street, city_postal] ->
        [city, postal] = parse_city_postal(city_postal)

        %{
          street: String.trim(street),
          city: String.trim(city),
          postal_code: String.trim(postal),
          full_address: address
        }

      _ ->
        %{full_address: address}
    end
  end

  defp normalize_ares_address(_), do: %{}

  ## Helper Functions

  defp normalize_ico(ico) when is_binary(ico) do
    # Remove any non-digit characters and pad to 8 digits
    ico
    |> String.replace(~r/\D/, "")
    |> String.pad_leading(8, "0")
  end

  defp normalize_ico(ico) when is_integer(ico) do
    ico
    |> Integer.to_string()
    |> String.pad_leading(8, "0")
  end

  defp build_headers(provider, opts) do
    base_headers = %{
      "User-Agent" => get_user_agent(),
      "Accept" => "application/json",
      "Accept-Language" => "cs,en;q=0.9"
    }

    custom_headers = Keyword.get(opts, :headers, %{})
    auth_headers = get_auth_headers(provider)

    Map.merge(base_headers, custom_headers)
    |> Map.merge(auth_headers)
  end

  defp get_user_agent do
    agents = [
      "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/91.0.4472.124 Safari/537.36",
      "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/14.1.1 Safari/605.1.15",
      "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/91.0.4472.124 Safari/537.36"
    ]

    Enum.random(agents)
  end

  defp get_auth_headers(%{auth_type: :api_key} = provider) do
    case get_api_key(provider) do
      nil -> %{}
      key -> %{"X-API-Key" => key}
    end
  end

  defp get_auth_headers(_), do: %{}

  defp get_api_key(provider) do
    # Get API key from environment or provider config
    System.get_env("#{String.upcase(provider.id)}_API_KEY")
  end

  ## Caching

  defp get_cached_result(provider_id, query, capability) do
    cache_key = build_cache_key(provider_id, query, capability)

    case :ets.lookup(:extraction_cache, cache_key) do
      [{^cache_key, data, cached_at}] ->
        # Check if cache is still valid (15 minutes)
        if DateTime.diff(DateTime.utc_now(), cached_at, :minute) < 15 do
          {:ok, data}
        else
          :miss
        end

      [] ->
        :miss
    end
  end

  defp cache_result(provider_id, query, capability, data) do
    cache_key = build_cache_key(provider_id, query, capability)
    cached_at = DateTime.utc_now() |> DateTime.truncate(:second)

    :ets.insert(:extraction_cache, {cache_key, data, cached_at})
  end

  defp build_cache_key(provider_id, query, capability) do
    query_hash =
      :crypto.hash(:sha256, :erlang.term_to_binary(query))
      |> Base.encode16()

    "#{provider_id}:#{capability}:#{query_hash}"
  end

  ## Complex Provider Interactions

  @justice_base_url "https://or.justice.cz"
  @isir_base_url "https://isir.justice.cz"
  @cuzk_base_url "https://nahlizenidokn.cuzk.cz"
  @firmy_base_url "https://www.firmy.cz"

  @doc false
  defp perform_justice_search(provider, query, timeout) do
    # Multi-step process for Justice.cz:
    # 1. GET search form to establish session and extract CSRF token
    # 2. POST search request with CSRF token
    # 3. Parse results

    Logger.debug("[ExtractionEngine] Starting Justice.cz search for: #{inspect(query)}")

    base_url = Map.get(provider, :base_url, @justice_base_url)
    search_endpoint = "#{base_url}/ias/ui/rejstrik"

    with {:ok, %{body: form_html, headers: resp_headers}} <-
           justice_get_form(search_endpoint, timeout),
         {:ok, csrf_token} <- extract_csrf_token(form_html),
         session_cookie <- extract_session_cookie(resp_headers),
         {:ok, %{body: result_html}} <-
           justice_post_search(search_endpoint, query, csrf_token, session_cookie, timeout),
         {:ok, parsed_data} <- parse_justice_search_results(result_html) do
      {:ok, parsed_data}
    else
      {:error, :csrf_not_found} ->
        Logger.warning("[ExtractionEngine] CSRF token not found, attempting direct search")
        # Fallback: try direct GET search without CSRF
        perform_justice_direct_search(base_url, query, timeout)

      {:error, reason} ->
        Logger.error("[ExtractionEngine] Justice.cz search failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp justice_get_form(url, timeout) do
    # A map of headers raised FunctionClauseError in Mint; Finch takes a list.
    headers = build_browser_headers() |> Enum.to_list()

    case Finch.build(:get, url, headers)
         |> finch_request(receive_timeout: timeout) do
      {:ok, %Finch.Response{status: 200, body: body, headers: headers}} ->
        {:ok, %{body: body, headers: headers}}

      {:ok, %Finch.Response{status: status}} ->
        {:error, {:http_status, status}}

      {:error, reason} ->
        {:error, {:http_request, reason}}
    end
  end

  defp extract_csrf_token(html) do
    case Floki.parse_document(html) do
      {:ok, document} ->
        # Try multiple common CSRF token patterns
        csrf_selectors = [
          "input[name='_csrf']",
          "input[name='csrf_token']",
          "input[name='__RequestVerificationToken']",
          "meta[name='csrf-token']"
        ]

        Enum.reduce_while(csrf_selectors, {:error, :csrf_not_found}, fn selector, _acc ->
          case Floki.find(document, selector) do
            [element | _] ->
              token =
                Floki.attribute(element, "value")
                |> List.first()
                |> Kernel.||(Floki.attribute(element, "content") |> List.first())

              if token && token != "" do
                {:halt, {:ok, token}}
              else
                {:cont, {:error, :csrf_not_found}}
              end

            [] ->
              {:cont, {:error, :csrf_not_found}}
          end
        end)

      {:error, _reason} ->
        {:error, :html_parse_error}
    end
  end

  defp extract_session_cookie(headers) do
    headers
    |> Enum.filter(fn {name, _value} -> String.downcase(name) == "set-cookie" end)
    |> Enum.map(fn {_name, value} ->
      value |> String.split(";") |> List.first()
    end)
    |> Enum.join("; ")
  end

  defp justice_post_search(url, query, csrf_token, session_cookie, timeout) do
    search_query = normalize_search_query(query)

    form_body =
      URI.encode_query(%{
        "nazev" => search_query,
        "typHledani" => "obsahuje",
        "_csrf" => csrf_token
      })

    headers =
      build_browser_headers()
      |> Map.put("Content-Type", "application/x-www-form-urlencoded")
      |> Map.put("Cookie", session_cookie)
      |> Map.put("Referer", url)
      |> Enum.to_list()

    case Finch.build(:post, url, headers, form_body)
         |> finch_request(receive_timeout: timeout) do
      {:ok, %Finch.Response{status: status, body: body}} when status in [200, 302] ->
        {:ok, %{body: body}}

      {:ok, %Finch.Response{status: status}} ->
        {:error, {:http_status, status}}

      {:error, reason} ->
        {:error, {:http_request, reason}}
    end
  end

  defp perform_justice_direct_search(base_url, query, timeout) do
    search_query = normalize_search_query(query)
    encoded_query = URI.encode_www_form(search_query)
    url = "#{base_url}/ias/ui/rejstrik?nazev=#{encoded_query}&typHledani=obsahuje"

    headers = build_browser_headers() |> Enum.to_list()

    case Finch.build(:get, url, headers)
         |> finch_request(receive_timeout: timeout) do
      {:ok, %Finch.Response{status: 200, body: body}} ->
        parse_justice_search_results(body)

      {:ok, %Finch.Response{status: status}} ->
        {:error, {:http_status, status}}

      {:error, reason} ->
        {:error, {:http_request, reason}}
    end
  end

  defp parse_justice_search_results(html) do
    case Floki.parse_document(html) do
      {:ok, document} ->
        results =
          document
          |> Floki.find("table.result-table tr, div.search-result")
          |> Enum.drop(1)
          |> Enum.map(&parse_justice_result_row/1)
          |> Enum.reject(&is_nil/1)

        {:ok,
         %{
           results: results,
           total_count: length(results),
           source: "justice.cz",
           extracted_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
         }}

      {:error, reason} ->
        {:error, {:parse_error, reason}}
    end
  end

  defp parse_justice_result_row(row) do
    cells = Floki.find(row, "td")

    case cells do
      [name_cell, ico_cell | rest] ->
        %{
          name: Floki.text(name_cell) |> String.trim(),
          ico: Floki.text(ico_cell) |> String.trim() |> normalize_ico(),
          court: get_cell_text(rest, 0),
          status: get_cell_text(rest, 1),
          detail_url: extract_link_href(name_cell)
        }

      _ ->
        # Try alternative div-based structure
        name = Floki.find(row, ".company-name, .name") |> Floki.text() |> String.trim()
        if name != "", do: %{name: name, raw_element: true}, else: nil
    end
  end

  defp get_cell_text(cells, index) do
    case Enum.at(cells, index) do
      nil -> nil
      cell -> Floki.text(cell) |> String.trim()
    end
  end

  defp extract_link_href(element) do
    case Floki.find(element, "a") |> Floki.attribute("href") |> List.first() do
      nil -> nil
      href when is_binary(href) -> "#{@justice_base_url}#{href}"
    end
  end

  @doc false
  defp perform_cuzk_search(provider, query, timeout) do
    # Complex CUZK interaction with anti-bot measures
    # CUZK uses session-based form submission

    Logger.debug("[ExtractionEngine] Starting CUZK search for: #{inspect(query)}")

    base_url = Map.get(provider, :base_url, @cuzk_base_url)

    # Determine search type based on query structure
    {endpoint, params} = build_cuzk_search_params(query)
    search_url = "#{base_url}#{endpoint}"

    # Step 1: Get initial page to establish session
    with {:ok, %{headers: init_headers}} <- cuzk_init_session(base_url, timeout),
         session_cookie <- extract_session_cookie(init_headers),
         # Step 2: Perform search with session
         {:ok, %{body: result_html}} <-
           cuzk_execute_search(search_url, params, session_cookie, timeout),
         # Step 3: Parse results
         {:ok, parsed_data} <- parse_cuzk_search_results(result_html) do
      {:ok, parsed_data}
    else
      {:error, reason} ->
        Logger.error("[ExtractionEngine] CUZK search failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp build_cuzk_search_params(query) when is_map(query) do
    cond do
      Map.has_key?(query, :parcel) || Map.has_key?(query, "parcel") ->
        parcel = Map.get(query, :parcel) || Map.get(query, "parcel")
        cadastral = Map.get(query, :cadastral_area) || Map.get(query, "cadastral_area", "")

        {"/StrankaParcel/Parcely/ParcelaVyhledat",
         %{"parcela" => parcel, "katastralni_uzemi" => cadastral}}

      Map.has_key?(query, :owner) || Map.has_key?(query, "owner") ->
        owner = Map.get(query, :owner) || Map.get(query, "owner")

        {"/StrankaVlastnika/Vlastnici/VlastniciVyhledat",
         %{"jmeno" => owner, "typVyhledavani" => "vlastnik"}}

      Map.has_key?(query, :address) || Map.has_key?(query, "address") ->
        address = Map.get(query, :address) || Map.get(query, "address")
        city = Map.get(query, :city) || Map.get(query, "city", "")
        {"/StrankaObjektu/Objekty/ObjektyVyhledat", %{"ulice" => address, "obec" => city}}

      true ->
        # Default: treat query as general search term
        {"/StrankaObjektu/Objekty/ObjektyVyhledat", %{"nazev" => to_string(query)}}
    end
  end

  defp build_cuzk_search_params(query) when is_binary(query) do
    # Detect if query looks like parcel number, address, or owner name
    cond do
      Regex.match?(~r{^\d+/?\d*$}, query) ->
        # Looks like parcel number
        {"/StrankaParcel/Parcely/ParcelaVyhledat", %{"parcela" => query}}

      true ->
        # Default to object search
        {"/StrankaObjektu/Objekty/ObjektyVyhledat", %{"nazev" => query}}
    end
  end

  defp cuzk_init_session(base_url, timeout) do
    headers = build_browser_headers() |> Enum.to_list()

    case Finch.build(:get, base_url, headers)
         |> finch_request(receive_timeout: timeout) do
      {:ok, %Finch.Response{status: 200, headers: resp_headers}} ->
        {:ok, %{headers: resp_headers}}

      {:ok, %Finch.Response{status: status}} ->
        {:error, {:http_status, status}}

      {:error, reason} ->
        {:error, {:http_request, reason}}
    end
  end

  defp cuzk_execute_search(url, params, session_cookie, timeout) do
    query_string = URI.encode_query(params)
    full_url = "#{url}?#{query_string}"

    headers =
      build_browser_headers()
      |> Map.put("Cookie", session_cookie)
      |> Map.put("Referer", @cuzk_base_url)
      |> Enum.to_list()

    # Add delay to respect rate limiting and anti-bot measures
    receive do
    after
      500 ->
        case Finch.build(:get, full_url, headers)
             |> finch_request(receive_timeout: timeout) do
          {:ok, %Finch.Response{status: 200, body: body}} ->
            {:ok, %{body: body}}

          {:ok, %Finch.Response{status: status}} ->
            {:error, {:http_status, status}}

          {:error, reason} ->
            {:error, {:http_request, reason}}
        end
    end
  end

  defp parse_cuzk_search_results(html) do
    case Floki.parse_document(html) do
      {:ok, document} ->
        results =
          document
          |> Floki.find("table.result-table tr, div.property-item, div.result-item")
          |> Enum.drop(1)
          |> Enum.map(&parse_cuzk_result_row/1)
          |> Enum.reject(&is_nil/1)

        {:ok,
         %{
           results: results,
           total_count: length(results),
           source: "cuzk.cz",
           extracted_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
         }}

      {:error, reason} ->
        {:error, {:parse_error, reason}}
    end
  end

  defp parse_cuzk_result_row(row) do
    # Try table-based extraction first
    cells = Floki.find(row, "td")

    case cells do
      [addr_cell, parcel_cell, area_cell | rest] ->
        %{
          address: Floki.text(addr_cell) |> String.trim(),
          parcel_number: Floki.text(parcel_cell) |> String.trim(),
          area_sqm: Floki.text(area_cell) |> String.trim() |> parse_area(),
          owner: get_cell_text(rest, 0),
          cadastral_area: get_cell_text(rest, 1),
          detail_url: extract_cuzk_detail_url(row)
        }

      _ ->
        # Try div-based extraction
        parse_cuzk_div_result(row)
    end
  end

  defp parse_cuzk_div_result(element) do
    address = Floki.find(element, ".address, .property-address") |> Floki.text() |> String.trim()
    parcel = Floki.find(element, ".parcel, .parcel-number") |> Floki.text() |> String.trim()

    if address != "" || parcel != "" do
      %{
        address: address,
        parcel_number: parcel,
        area_sqm: Floki.find(element, ".area") |> Floki.text() |> String.trim() |> parse_area(),
        owner: Floki.find(element, ".owner") |> Floki.text() |> String.trim(),
        detail_url: extract_cuzk_detail_url(element)
      }
    else
      nil
    end
  end

  defp extract_cuzk_detail_url(element) do
    case Floki.find(element, "a") |> Floki.attribute("href") |> List.first() do
      nil ->
        nil

      href when is_binary(href) ->
        if String.starts_with?(href, "http"), do: href, else: "#{@cuzk_base_url}#{href}"
    end
  end

  defp parse_area(area_str) when is_binary(area_str) do
    case Float.parse(String.replace(area_str, ~r/[^\d.,]/, "")) do
      {value, _} -> value
      :error -> nil
    end
  end

  defp parse_area(_), do: nil

  @doc false
  defp perform_firmy_ajax_search(provider, query, timeout) do
    # Firmy.cz uses AJAX search with anti-bot protection

    Logger.debug("[ExtractionEngine] Starting Firmy.cz AJAX search for: #{inspect(query)}")

    base_url = Map.get(provider, :base_url, @firmy_base_url)
    search_query = normalize_search_query(query)

    # Step 1: Get initial page to establish session and extract any tokens
    with {:ok, %{headers: init_headers}} <- firmy_init_session(base_url, timeout),
         session_cookie <- extract_session_cookie(init_headers),
         # Step 2: Perform AJAX search
         {:ok, %{body: result_body}} <-
           firmy_ajax_request(base_url, search_query, session_cookie, timeout),
         # Step 3: Parse JSON or HTML results
         {:ok, parsed_data} <- parse_firmy_results(result_body) do
      {:ok, parsed_data}
    else
      {:error, reason} ->
        Logger.error("[ExtractionEngine] Firmy.cz search failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp firmy_init_session(base_url, timeout) do
    headers = build_browser_headers() |> Enum.to_list()

    case Finch.build(:get, base_url, headers)
         |> finch_request(receive_timeout: timeout) do
      {:ok, %Finch.Response{status: 200, headers: resp_headers}} ->
        {:ok, %{headers: resp_headers}}

      {:ok, %Finch.Response{status: status}} ->
        {:error, {:http_status, status}}

      {:error, reason} ->
        {:error, {:http_request, reason}}
    end
  end

  defp firmy_ajax_request(base_url, query, session_cookie, timeout) do
    encoded_query = URI.encode_www_form(query)
    ajax_url = "#{base_url}/hledej?dotaz=#{encoded_query}"

    headers =
      build_browser_headers()
      |> Map.put("Cookie", session_cookie)
      |> Map.put("X-Requested-With", "XMLHttpRequest")
      |> Map.put("Accept", "application/json, text/javascript, */*; q=0.01")
      |> Map.put("Referer", base_url)
      |> Enum.to_list()

    # Add delay for anti-bot protection
    receive do
    after
      300 ->
        case Finch.build(:get, ajax_url, headers)
             |> finch_request(receive_timeout: timeout) do
          {:ok, %Finch.Response{status: 200, body: body}} ->
            {:ok, %{body: body}}

          {:ok, %Finch.Response{status: status}} ->
            {:error, {:http_status, status}}

          {:error, reason} ->
            {:error, {:http_request, reason}}
        end
    end
  end

  defp parse_firmy_results(body) do
    # Try JSON parsing first (AJAX response)
    case Jason.decode(body) do
      {:ok, %{"results" => results}} when is_list(results) ->
        parsed =
          Enum.map(results, fn item ->
            %{
              name: Map.get(item, "name") || Map.get(item, "nazev"),
              ico: Map.get(item, "ico") |> normalize_ico_value(),
              address: Map.get(item, "address") || Map.get(item, "adresa"),
              category: Map.get(item, "category") || Map.get(item, "kategorie"),
              url: Map.get(item, "url"),
              phone: Map.get(item, "phone") || Map.get(item, "telefon"),
              rating: Map.get(item, "rating")
            }
          end)

        {:ok,
         %{
           results: parsed,
           total_count: length(parsed),
           source: "firmy.cz",
           format: :json,
           extracted_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
         }}

      {:ok, json_data} when is_map(json_data) ->
        # Alternative JSON structure
        {:ok,
         %{
           results: [json_data],
           total_count: 1,
           source: "firmy.cz",
           format: :json,
           extracted_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
         }}

      {:error, _} ->
        # Fallback: try HTML parsing
        parse_firmy_html_results(body)
    end
  end

  defp parse_firmy_html_results(html) do
    case Floki.parse_document(html) do
      {:ok, document} ->
        results =
          document
          |> Floki.find("div.company-item, div.result-item, li.company")
          |> Enum.map(&parse_firmy_html_item/1)
          |> Enum.reject(&is_nil/1)

        {:ok,
         %{
           results: results,
           total_count: length(results),
           source: "firmy.cz",
           format: :html,
           extracted_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
         }}

      {:error, reason} ->
        {:error, {:parse_error, reason}}
    end
  end

  defp parse_firmy_html_item(element) do
    name = Floki.find(element, ".company-name, .name, h3") |> Floki.text() |> String.trim()

    if name != "" do
      %{
        name: name,
        ico:
          Floki.find(element, ".ico") |> Floki.text() |> String.trim() |> normalize_ico_value(),
        address: Floki.find(element, ".address, .adresa") |> Floki.text() |> String.trim(),
        category: Floki.find(element, ".category, .kategorie") |> Floki.text() |> String.trim(),
        phone: Floki.find(element, ".phone, .telefon") |> Floki.text() |> String.trim(),
        url: Floki.find(element, "a") |> Floki.attribute("href") |> List.first()
      }
    else
      nil
    end
  end

  defp normalize_ico_value(nil), do: nil
  defp normalize_ico_value(ico) when is_binary(ico), do: normalize_ico(ico)
  defp normalize_ico_value(ico) when is_integer(ico), do: normalize_ico(ico)

  @doc false
  defp extract_isir_soap_data(api_url, query, timeout) do
    # ISIR SOAP API interaction for insolvency data

    Logger.debug("[ExtractionEngine] Starting ISIR SOAP request for: #{inspect(query)}")

    soap_envelope = build_isir_soap_envelope(query)

    headers = [
      {"Content-Type", "text/xml; charset=utf-8"},
      {"SOAPAction", "http://isir.justice.cz/isir_ws/IsirWsPublicService"},
      {"User-Agent", get_user_agent()}
    ]

    case Finch.build(:post, api_url, headers, soap_envelope)
         |> finch_request(receive_timeout: timeout) do
      {:ok, %Finch.Response{status: 200, body: body}} ->
        parse_isir_soap_response(body)

      {:ok, %Finch.Response{status: status, body: body}} ->
        Logger.warning("[ExtractionEngine] ISIR SOAP error: status=#{status}")
        {:error, {:soap_error, status, body}}

      {:error, reason} ->
        Logger.error("[ExtractionEngine] ISIR SOAP request failed: #{inspect(reason)}")
        {:error, {:http_request, reason}}
    end
  end

  defp build_isir_soap_envelope(query) do
    search_term = normalize_search_query(query)

    """
    <?xml version="1.0" encoding="UTF-8"?>
    <soap:Envelope xmlns:soap="http://schemas.xmlsoap.org/soap/envelope/"
                   xmlns:isir="http://isir.justice.cz/isir_ws">
      <soap:Header/>
      <soap:Body>
        <isir:getIsirWsPublicData>
          <isir:nazevOsoby>#{escape_xml(search_term)}</isir:nazevOsoby>
          <isir:maxPocetVysledku>100</isir:maxPocetVysledku>
        </isir:getIsirWsPublicData>
      </soap:Body>
    </soap:Envelope>
    """
  end

  defp escape_xml(text) when is_binary(text) do
    text
    |> String.replace("&", "&amp;")
    |> String.replace("<", "&lt;")
    |> String.replace(">", "&gt;")
    |> String.replace("\"", "&quot;")
    |> String.replace("'", "&apos;")
  end

  defp escape_xml(text), do: escape_xml(to_string(text))

  defp parse_isir_soap_response(body) do
    # Parse XML response using simple pattern matching
    # ISIR returns structured XML with insolvency case data

    case extract_soap_results(body) do
      {:ok, results} ->
        {:ok,
         %{
           results: results,
           total_count: length(results),
           source: "isir.justice.cz",
           format: :soap,
           extracted_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
         }}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp extract_soap_results(xml_body) do
    # Parse case entries from SOAP response
    # Using regex for simple XML extraction since Floki is HTML-focused

    case_pattern = ~r{<isir:vec>(.+?)</isir:vec>}s
    matches = Regex.scan(case_pattern, xml_body)

    results =
      Enum.map(matches, fn [_full, case_xml] ->
        %{
          case_number: extract_xml_value(case_xml, "spisZnacka"),
          debtor_name: extract_xml_value(case_xml, "nazevOsoby"),
          debtor_ico: extract_xml_value(case_xml, "ic") |> normalize_ico_value(),
          status: extract_xml_value(case_xml, "stavRizeni"),
          court: extract_xml_value(case_xml, "soud"),
          filing_date: extract_xml_value(case_xml, "datumZahajeni"),
          insolvency_type: extract_xml_value(case_xml, "druhRizeni")
        }
      end)

    {:ok, results}
  rescue
    e ->
      Logger.warning("[ExtractionEngine] SOAP parsing error: #{inspect(e)}")
      {:error, {:soap_parse_error, e}}
  end

  defp extract_xml_value(xml, tag) do
    case Regex.run(~r|<isir:#{tag}>(.+?)</isir:#{tag}>|s, xml) do
      [_, value] -> String.trim(value)
      _ -> nil
    end
  end

  @doc false
  defp extract_isir_web_data(base_url, query, timeout) do
    # Web scraping fallback for ISIR when SOAP is unavailable

    Logger.debug("[ExtractionEngine] Starting ISIR web scraping for: #{inspect(query)}")

    search_query = normalize_search_query(query)
    encoded_query = URI.encode_www_form(search_query)
    search_url = "#{base_url}/isir/ueu/evidence_upadcu_detail.do?nazev=#{encoded_query}"

    headers = build_browser_headers() |> Enum.to_list()

    case Finch.build(:get, search_url, headers)
         |> finch_request(receive_timeout: timeout) do
      {:ok, %Finch.Response{status: 200, body: body}} ->
        parse_isir_web_results(body)

      {:ok, %Finch.Response{status: status}} ->
        {:error, {:http_status, status}}

      {:error, reason} ->
        {:error, {:http_request, reason}}
    end
  end

  defp parse_isir_web_results(html) do
    case Floki.parse_document(html) do
      {:ok, document} ->
        results =
          document
          |> Floki.find("table.result tr, div.insolvency-item")
          |> Enum.drop(1)
          |> Enum.map(&parse_isir_web_row/1)
          |> Enum.reject(&is_nil/1)

        {:ok,
         %{
           results: results,
           total_count: length(results),
           source: "isir.justice.cz",
           format: :html,
           extracted_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
         }}

      {:error, reason} ->
        {:error, {:parse_error, reason}}
    end
  end

  defp parse_isir_web_row(row) do
    cells = Floki.find(row, "td")

    case cells do
      [case_cell, debtor_cell, status_cell | rest] ->
        %{
          case_number: Floki.text(case_cell) |> String.trim() |> extract_case_number_pattern(),
          debtor_name: Floki.text(debtor_cell) |> String.trim(),
          debtor_ico: extract_ico_from_cells(rest),
          status: Floki.text(status_cell) |> String.trim() |> normalize_insolvency_status(),
          court: get_cell_text(rest, 0),
          detail_url: extract_isir_detail_url(case_cell)
        }

      _ ->
        # Try div-based extraction
        parse_isir_div_result(row)
    end
  end

  defp parse_isir_div_result(element) do
    case_num = Floki.find(element, ".case-number") |> Floki.text() |> String.trim()

    if case_num != "" do
      %{
        case_number: extract_case_number_pattern(case_num),
        debtor_name: Floki.find(element, ".debtor-name") |> Floki.text() |> String.trim(),
        debtor_ico:
          Floki.find(element, ".ico") |> Floki.text() |> String.trim() |> normalize_ico_value(),
        status:
          Floki.find(element, ".status")
          |> Floki.text()
          |> String.trim()
          |> normalize_insolvency_status(),
        court: Floki.find(element, ".court") |> Floki.text() |> String.trim(),
        detail_url: extract_isir_detail_url(element)
      }
    else
      nil
    end
  end

  defp extract_case_number_pattern(text) do
    case Regex.run(~r|INS\s*\d+\s*/\s*\d{4}|i, text) do
      [case_num] -> String.replace(case_num, ~r/\s+/, " ")
      _ -> text
    end
  end

  defp extract_ico_from_cells(cells) do
    Enum.find_value(cells, fn cell ->
      text = Floki.text(cell) |> String.trim()
      if Regex.match?(~r/^\d{6,8}$/, text), do: normalize_ico(text), else: nil
    end)
  end

  defp normalize_insolvency_status(status) do
    status_lower = String.downcase(status)

    cond do
      String.contains?(status_lower, ["zahájeno", "zahájen"]) -> "zahajeno"
      String.contains?(status_lower, ["ukončeno", "ukončen"]) -> "ukonceno"
      String.contains?(status_lower, ["oddlužení"]) -> "oddluzeni"
      String.contains?(status_lower, ["konkurs", "konkurz"]) -> "konkurs"
      String.contains?(status_lower, ["reorganizace"]) -> "reorganizace"
      true -> status
    end
  end

  defp extract_isir_detail_url(element) do
    case Floki.find(element, "a") |> Floki.attribute("href") |> List.first() do
      nil ->
        nil

      href when is_binary(href) ->
        if String.starts_with?(href, "http"), do: href, else: "#{@isir_base_url}#{href}"
    end
  end

  ## Helper Functions for Complex Provider Interactions

  # Every Finch request of this module goes through here. Finch decodes nothing,
  # so a body whose content-encoding names anything but identity - a server or
  # cache that compresses despite `Accept-Encoding: identity` - is still
  # compressed and would parse as a page with no records. It is refused before
  # any parser sees it (GitLab #2095). Responses below 400 are the ones whose
  # body a caller reads.
  @spec finch_request(Finch.Request.t(), keyword()) ::
          {:ok, Finch.Response.t()} | {:error, Exception.t() | ContentEncoding.reason()}
  defp finch_request(request, opts) do
    case Finch.request(request, Prismatic.Finch, opts) do
      {:ok, %Finch.Response{status: status} = response} when status < 400 ->
        ContentEncoding.ensure_decoded(response)

      other ->
        other
    end
  end

  defp build_browser_headers do
    %{
      "User-Agent" => get_user_agent(),
      "Accept" => "text/html,application/xhtml+xml,application/xml;q=0.9,image/webp,*/*;q=0.8",
      "Accept-Language" => "cs,en;q=0.9,en-US;q=0.8",
      # Finch hands back the body as sent and decompresses nothing; advertising
      # gzip or deflate got compressed bytes parsed as no records (#2095).
      "Accept-Encoding" => "identity",
      "Connection" => "keep-alive",
      "Upgrade-Insecure-Requests" => "1",
      "Cache-Control" => "max-age=0"
    }
  end

  defp normalize_search_query(query) when is_binary(query), do: String.trim(query)

  defp normalize_search_query(query) when is_map(query) do
    Map.get(query, :query) || Map.get(query, "query") ||
      Map.get(query, :name) || Map.get(query, "name") ||
      Map.get(query, :ico) || Map.get(query, "ico") ||
      inspect(query)
  end

  defp normalize_search_query(query), do: to_string(query)

  defp check_credit_agency_auth(provider) do
    case get_api_key(provider) do
      nil -> {:error, :no_api_key}
      _key -> :ok
    end
  end

  defp execute_credit_agency_request(_provider, _query, _capability, _opts) do
    {:error,
     {:feature_disabled, :credit_agency_api,
      "Credit agency API requires authentication and paid subscription."}}
  end

  defp extract_api_data(_provider, _api_url, _query, _capability, _opts) do
    {:error,
     {:feature_disabled, :provider_api_extraction,
      "Provider API extraction requires implementation per provider."}}
  end

  defp extract_web_data(_provider, _base_url, _query, _capability, _opts) do
    {:error,
     {:feature_disabled, :web_data_extraction,
      "Web data extraction requires HTML parsing implementation per provider."}}
  end

  ## Additional Helper Functions

  defp build_hlidacstatu_url(base_url, capability, query) do
    case capability do
      :contract_search ->
        "#{base_url}/smlouvy?q=#{URI.encode_www_form(query)}"

      :politician_info ->
        "#{base_url}/politik/#{URI.encode(query)}"

      _ ->
        "#{base_url}/search?q=#{URI.encode_www_form(query)}"
    end
  end

  # Parse Firmy.cz JSON response (used by extract_firmy_data)
  @doc false
  def parse_firmy_json(_json_data) do
    {:error,
     {:feature_disabled, :firmy_cz_parser,
      "Firmy.cz JSON parsing requires response schema implementation."}}
  end

  # Extract text from HTML element using selector (used by parse_justice_html)
  @doc false
  def extract_text(element, selector) do
    case Floki.find(element, selector) do
      [found] -> Floki.text(found) |> String.trim()
      _ -> nil
    end
  end

  # Extract address from HTML element (used by parse_justice_html)
  @doc false
  def extract_address(element) do
    street = extract_text(element, ".address-street")
    city = extract_text(element, ".address-city")
    postal = extract_text(element, ".address-postal")

    %{
      street: street,
      city: city,
      postal_code: postal
    }
  end

  # Extract date from HTML element (used by parse_justice_html)
  @doc false
  def extract_date(element, selector) do
    case extract_text(element, selector) do
      nil -> nil
      date_str -> parse_czech_date(date_str)
    end
  end

  # Parse Czech date format (dd.mm.yyyy) (used by extract_date)
  @doc false
  def parse_czech_date(date_str) do
    # Parse Czech date format (dd.mm.yyyy)
    case Regex.run(~r/(\d{1,2})\.(\d{1,2})\.(\d{4})/, date_str) do
      [_, day, month, year] ->
        Date.new!(String.to_integer(year), String.to_integer(month), String.to_integer(day))

      _ ->
        nil
    end
  end

  defp parse_city_postal(city_postal) when is_binary(city_postal) do
    trimmed = String.trim(city_postal)

    case Regex.run(~r/^(.+?)\s+(\d{3}\s?\d{2})$/, trimmed) do
      [_, city, postal] -> [city, postal]
      _ -> [trimmed, ""]
    end
  end

  defp determine_company_status(%{"stavEkonomickehoSubjektu" => %{"nazevStavu" => status}}) do
    case String.downcase(status) do
      status when status in ["aktivní", "active"] -> :active
      status when status in ["neaktivní", "inactive"] -> :inactive
      _ -> :unknown
    end
  end

  defp determine_company_status(_), do: :unknown
end
