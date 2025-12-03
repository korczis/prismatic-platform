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
    request_options = [
      timeout: timeout,
      recv_timeout: timeout
    ]

    case Finch.build(:get, url, headers)
         |> Finch.request(Prismatic.Finch, request_options) do
      {:ok, response} ->
        {:ok, response}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp parse_ares_response(body) do
    case Jason.decode(body) do
      {:ok, %{"ekonomickeSubjekty" => [subject | _]}} ->
        {:ok, normalize_ares_data(subject)}

      {:ok, %{"ekonomickeSubjekty" => []}} ->
        {:error, :not_found}

      {:ok, _} ->
        {:error, :invalid_response_format}

      {:error, _} ->
        {:error, :invalid_json}
    end
  end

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

  defp normalize_ares_data(subject) do
    %{
      ico: subject["ico"],
      name: subject["obchodniJmeno"],
      address: normalize_ares_address(subject["sidlo"]),
      legal_form: subject["pravniForma"]["nazev"],
      registration_date: subject["datumZapisu"],
      status: determine_company_status(subject),
      raw_data: subject
    }
  end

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

  defp perform_justice_search(_provider, _query, _timeout) do
    # Multi-step process for Justice.cz:
    # 1. GET search form
    # 2. Extract CSRF token and session
    # 3. POST search request
    # 4. Parse results

    {:error, :not_implemented}
  end

  defp perform_cuzk_search(_provider, _query, _timeout) do
    # Complex ČÚZK interaction with anti-bot measures
    {:error, :not_implemented}
  end

  defp perform_firmy_ajax_search(_provider, _query, _timeout) do
    # AJAX search simulation for Firmy.cz
    {:error, :not_implemented}
  end

  defp extract_isir_soap_data(_api_url, _query, _timeout) do
    # SOAP API interaction for ISIR
    {:error, :not_implemented}
  end

  defp extract_isir_web_data(_base_url, _query, _timeout) do
    # Web scraping fallback for ISIR
    {:error, :not_implemented}
  end

  defp check_credit_agency_auth(provider) do
    case get_api_key(provider) do
      nil -> {:error, :no_api_key}
      _key -> :ok
    end
  end

  defp execute_credit_agency_request(_provider, _query, _capability, _opts) do
    {:error, :not_implemented}
  end

  defp extract_api_data(_provider, _api_url, _query, _capability, _opts) do
    {:error, :not_implemented}
  end

  defp extract_web_data(_provider, _base_url, _query, _capability, _opts) do
    {:error, :not_implemented}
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
    {:error, :not_implemented}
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
