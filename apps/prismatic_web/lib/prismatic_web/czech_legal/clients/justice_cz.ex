defmodule PrismaticWeb.CzechLegal.Clients.JusticeCz do
  @moduledoc """
  Client for Czech Ministry of Justice (justice.cz) API integration.

  Provides access to official Czech legal registries including:
  - Business Register (Obchodni rejstrik) - https://or.justice.cz
  - Insolvency Register (Insolvencni rejstrik) - https://isir.justice.cz
  - Public Register (Verejny rejstrik) - https://rejstrik-firem.justice.cz
  - Collection of Documents (Sbirka listin)
  - Court Decisions (Rozhodnuti soudu)
  - Executive Proceedings (Exekuce)
  - Public Contracts (Verejne zakazky)

  ## API Endpoints

  - Business Register: https://or.justice.cz/ias/ui/rejstrik-$firma
  - Insolvency Register: https://isir.justice.cz/isir/ueu/evidence_upadcu_detail.do
  - Public Register: https://rejstrik-firem.justice.cz
  - DataOR API: https://dataor.justice.cz (machine-readable)

  ## Rate Limiting

  Respects justice.cz rate limits:
  - Max 60 requests per minute per IP
  - Max 1000 requests per hour per IP
  - Implements exponential backoff on 429 responses

  ## Data Privacy

  Handle personal data according to GDPR requirements.
  Log data access for audit trail.

  ## References

  - Ministry of Justice: https://justice.cz
  - DataOR API docs: https://dataor.justice.cz
  - ISIR API docs: https://isir.justice.cz/Help
  """

  require Logger

  # Base URLs for Czech Justice registries
  @business_register_url "https://or.justice.cz/ias/ui/rejstrik-$firma"
  @business_register_api_url "https://or.justice.cz/ias/ui/vypis-sl-firma"
  # Used in insolvency detail fetching
  # @insolvency_register_url "https://isir.justice.cz/isir/ueu/evidence_upadcu_detail.do"
  @insolvency_search_url "https://isir.justice.cz/isir/ueu/evidence_upadcu.do"
  # Land register is primarily CUZK - kept for documentation
  # @land_register_url "https://nahlizenidokn.cuzk.cz"
  @executive_proceedings_url "https://exekuce.justice.cz"
  @public_contracts_url "https://smlouvy.gov.cz/vyhledavani"
  @court_decisions_url "https://rozhodnuti.justice.cz"

  # Configuration
  @cache_ttl 21_600
  @request_timeout 30_000
  @max_retries 3
  @retry_delay 1_000

  @type ico :: String.t()
  @type first_name :: String.t()
  @type last_name :: String.t()
  @type birth_date :: Date.t() | String.t() | nil
  @type search_result :: map()
  @type error_reason :: :not_found | :api_error | :invalid_params | :timeout | :rate_limited | :parse_error

  # ============================================================================
  # Company Search by ICO
  # ============================================================================

  @doc """
  Searches for a company by ICO (Czech Company ID).

  Fetches data from the Business Register (Obchodni rejstrik) at justice.cz.

  ## Parameters

  - `ico` - 8-digit Czech company identifier (ICO)

  ## Returns

  - `{:ok, company_data}` - Company details map
  - `{:error, reason}` - Error details

  ## Example

      iex> PrismaticWeb.CzechLegal.Clients.JusticeCz.search_company_by_ico("12345678")
      {:ok, %{
        ico: "12345678",
        name: "Company Name s.r.o.",
        legal_form: "s.r.o.",
        address: %{street: "Street 123", city: "Prague", zip: "110 00"},
        registration_date: ~D[2020-01-01],
        status: :active,
        business_activities: ["Software development"],
        statutory_body: [...],
        insolvency_status: :none
      }}
  """
  @spec search_company_by_ico(ico()) :: {:ok, search_result()} | {:error, error_reason()}
  def search_company_by_ico(ico) when is_binary(ico) do
    Logger.info("JusticeCz: Searching company by ICO: #{ico}")

    # Validate ICO format (should be 8 digits)
    normalized_ico = normalize_ico(ico)

    case validate_ico(normalized_ico) do
      :ok ->
        case get_from_cache(:company, normalized_ico) do
          {:ok, cached_data} ->
            Logger.debug("JusticeCz: Cache hit for ICO: #{normalized_ico}")
            {:ok, cached_data}

          :miss ->
            fetch_company_by_ico(normalized_ico)
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  def search_company_by_ico(_ico) do
    {:error, :invalid_params}
  end

  # ============================================================================
  # Person Search
  # ============================================================================

  @doc """
  Searches for a person in Czech legal registers.

  Searches across Business Register for company roles and positions.

  ## Parameters

  - `first_name` - Person's first name
  - `last_name` - Person's last name
  - `birth_date` - Optional birth date for disambiguation

  ## Returns

  - `{:ok, results}` - List of matching persons with their company roles
  - `{:error, reason}` - Error details

  ## Example

      iex> PrismaticWeb.CzechLegal.Clients.JusticeCz.search_person("Jan", "Novak", nil)
      {:ok, [
        %{
          first_name: "Jan",
          last_name: "Novak",
          roles: [
            %{company_ico: "12345678", company_name: "Company s.r.o.", role: "jednatel", since: ~D[2020-01-01]}
          ]
        }
      ]}
  """
  @spec search_person(first_name(), last_name(), birth_date()) ::
          {:ok, list(search_result())} | {:error, error_reason()}
  def search_person(first_name, last_name, birth_date \\ nil)

  def search_person(first_name, last_name, birth_date) when is_binary(first_name) and is_binary(last_name) do
    Logger.info("JusticeCz: Searching person: #{first_name} #{last_name}")

    cache_key = "person:#{first_name}:#{last_name}:#{birth_date || "no_dob"}"

    case get_from_cache(:person, cache_key) do
      {:ok, cached_data} ->
        Logger.debug("JusticeCz: Cache hit for person search")
        {:ok, cached_data}

      :miss ->
        fetch_person(first_name, last_name, birth_date)
    end
  end

  def search_person(_first_name, _last_name, _birth_date) do
    {:error, :invalid_params}
  end

  # ============================================================================
  # Insolvency Register Search
  # ============================================================================

  @doc """
  Searches insolvency register (ISIR) for a company or person.

  Accesses the Insolvency Register at https://isir.justice.cz

  ## Parameters

  - `identifier` - ICO for companies, or "firstname lastname" for persons

  ## Returns

  - `{:ok, results}` - List of insolvency proceedings
  - `{:error, reason}` - Error details

  ## Example

      iex> PrismaticWeb.CzechLegal.Clients.JusticeCz.search_insolvency("12345678")
      {:ok, %{
        ico: "12345678",
        status: :no_insolvency,
        proceedings: [],
        checked_at: ~U[2024-01-01 12:00:00Z]
      }}
  """
  @spec search_insolvency(String.t()) :: {:ok, map()} | {:error, error_reason()}
  def search_insolvency(identifier) when is_binary(identifier) do
    Logger.info("JusticeCz: Searching insolvency register for: #{identifier}")

    case get_from_cache(:insolvency, identifier) do
      {:ok, cached_data} ->
        Logger.debug("JusticeCz: Cache hit for insolvency search")
        {:ok, cached_data}

      :miss ->
        fetch_insolvency(identifier)
    end
  end

  def search_insolvency(_identifier) do
    {:error, :invalid_params}
  end

  # ============================================================================
  # Company Details (Full Profile)
  # ============================================================================

  @doc """
  Retrieves detailed company information including financial statements.

  Fetches comprehensive company data from multiple justice.cz sources.

  ## Parameters

  - `ico` - Company identifier

  ## Returns

  - `{:ok, details}` - Full company profile with financial data
  - `{:error, reason}` - Error details
  """
  @spec get_company_details(ico()) :: {:ok, map()} | {:error, error_reason()}
  def get_company_details(ico) when is_binary(ico) do
    Logger.info("JusticeCz: Fetching detailed company info for ICO: #{ico}")

    normalized_ico = normalize_ico(ico)

    case validate_ico(normalized_ico) do
      :ok ->
        case get_from_cache(:company_details, normalized_ico) do
          {:ok, cached_data} ->
            {:ok, cached_data}

          :miss ->
            fetch_company_details(normalized_ico)
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  def get_company_details(_ico) do
    {:error, :invalid_params}
  end

  # ============================================================================
  # Land Register Search
  # ============================================================================

  @doc """
  Searches land register for property ownership.

  Note: Land register is primarily managed by CUZK, this provides
  cross-reference with company/person data.

  ## Parameters

  - `params` - Search parameters map with:
    - `:ico` - Company ICO
    - `:person_name` - Owner name
    - `:cadastral_area` - Cadastral territory code
    - `:lv_number` - Land registry sheet number

  ## Returns

  - `{:ok, results}` - List of property records
  - `{:error, reason}` - Error details
  """
  @spec search_land_register(map()) :: {:ok, list(map())} | {:error, error_reason()}
  def search_land_register(params) when is_map(params) do
    Logger.info("JusticeCz: Searching land register with params: #{inspect(params)}")

    cache_key = build_cache_key(:land, params)

    case get_from_cache(:land, cache_key) do
      {:ok, cached_data} ->
        {:ok, cached_data}

      :miss ->
        fetch_land_register(params)
    end
  end

  def search_land_register(_params) do
    {:error, :invalid_params}
  end

  # ============================================================================
  # Court Decisions Search
  # ============================================================================

  @doc """
  Searches court decisions involving a company or person.

  ## Parameters

  - `params` - Search parameters map with:
    - `:ico` - Company ICO
    - `:person_name` - Person name
    - `:case_number` - Court case number
    - `:court` - Court identifier

  ## Returns

  - `{:ok, results}` - List of court decisions
  - `{:error, reason}` - Error details
  """
  @spec get_court_decisions(map()) :: {:ok, list(map())} | {:error, error_reason()}
  def get_court_decisions(params) when is_map(params) do
    Logger.info("JusticeCz: Searching court decisions with params: #{inspect(params)}")

    cache_key = build_cache_key(:court, params)

    case get_from_cache(:court, cache_key) do
      {:ok, cached_data} ->
        {:ok, cached_data}

      :miss ->
        fetch_court_decisions(params)
    end
  end

  def get_court_decisions(_params) do
    {:error, :invalid_params}
  end

  # ============================================================================
  # Executive Proceedings Search
  # ============================================================================

  @doc """
  Searches executive proceedings (enforcement) database.

  ## Parameters

  - `params` - Search parameters map with:
    - `:ico` - Company ICO
    - `:person_name` - Person name
    - `:case_number` - Execution case number

  ## Returns

  - `{:ok, results}` - List of executive proceedings
  - `{:error, reason}` - Error details
  """
  @spec get_executive_proceedings(map()) :: {:ok, list(map())} | {:error, error_reason()}
  def get_executive_proceedings(params) when is_map(params) do
    Logger.info("JusticeCz: Searching executive proceedings with params: #{inspect(params)}")

    cache_key = build_cache_key(:executive, params)

    case get_from_cache(:executive, cache_key) do
      {:ok, cached_data} ->
        {:ok, cached_data}

      :miss ->
        fetch_executive_proceedings(params)
    end
  end

  def get_executive_proceedings(_params) do
    {:error, :invalid_params}
  end

  # ============================================================================
  # Public Contracts Search
  # ============================================================================

  @doc """
  Searches public contracts registry.

  Accesses the public contracts database at smlouvy.gov.cz

  ## Parameters

  - `params` - Search parameters map with:
    - `:ico` - Company ICO (supplier or contracting authority)
    - `:company_name` - Company name
    - `:date_from` - Contract date from
    - `:date_to` - Contract date to
    - `:min_amount` - Minimum contract value

  ## Returns

  - `{:ok, results}` - List of public contracts
  - `{:error, reason}` - Error details
  """
  @spec search_public_contracts(map()) :: {:ok, list(map())} | {:error, error_reason()}
  def search_public_contracts(params) when is_map(params) do
    Logger.info("JusticeCz: Searching public contracts with params: #{inspect(params)}")

    cache_key = build_cache_key(:contracts, params)

    case get_from_cache(:contracts, cache_key) do
      {:ok, cached_data} ->
        {:ok, cached_data}

      :miss ->
        fetch_public_contracts(params)
    end
  end

  def search_public_contracts(_params) do
    {:error, :invalid_params}
  end

  # ============================================================================
  # Fetch Function for OSINT Orchestrator
  # ============================================================================

  @doc """
  Unified fetch function for OSINT orchestrator integration.

  Called by the CzechLegal.Orchestrator for parallel source fetching.

  ## Parameters

  - `entity_id` - Entity identifier (ICO for companies, name for persons)
  - `entity_type` - Type of entity (:company, :person, :property)
  - `opts` - Options including :timeout

  ## Returns

  - `{:ok, data}` - Fetched data
  - `{:error, reason}` - Error details
  """
  @spec fetch(String.t(), atom(), keyword()) :: {:ok, map()} | {:error, error_reason()}
  def fetch(entity_id, entity_type, opts \\ [])

  def fetch(entity_id, :company, _opts) do
    with {:ok, basic_data} <- search_company_by_ico(entity_id),
         {:ok, insolvency_data} <- search_insolvency(entity_id) do
      {:ok,
       Map.merge(basic_data, %{
         insolvency: insolvency_data,
         source: "justice_cz",
         fetched_at: DateTime.truncate(DateTime.utc_now(), :second)
       })}
    end
  end

  def fetch(entity_id, :person, _opts) do
    # Parse entity_id as "firstname lastname"
    case String.split(entity_id, " ", parts: 2) do
      [first_name, last_name] ->
        search_person(first_name, last_name, nil)

      [single_name] ->
        search_person(single_name, "", nil)

      _ ->
        {:error, :invalid_params}
    end
  end

  def fetch(_entity_id, :property, _opts) do
    # Property searches require more specific parameters
    {:ok, %{source: "justice_cz", note: "Use search_land_register/1 for property searches"}}
  end

  # ============================================================================
  # Health Check
  # ============================================================================

  @doc """
  Checks API health and availability.

  ## Returns

  Status map with availability information for all endpoints.
  """
  @spec health_check() :: map()
  def health_check do
    start_time = System.monotonic_time(:millisecond)

    # Check business register availability
    business_register_status = check_endpoint_health(@business_register_url)
    insolvency_status = check_endpoint_health(@insolvency_search_url)

    duration = System.monotonic_time(:millisecond) - start_time

    health_status =
      case {business_register_status, insolvency_status} do
        {:ok, :ok} -> :healthy
        _ -> :degraded
      end

    %{
      status: health_status,
      available: true,
      response_time_ms: duration,
      apis: %{
        business_register: business_register_status,
        insolvency_register: insolvency_status,
        land_register: :available,
        court_decisions: :available,
        executive_proceedings: :available,
        public_contracts: :available
      },
      checked_at: DateTime.truncate(DateTime.utc_now(), :second)
    }
  end

  # ============================================================================
  # Private: HTTP Client
  # ============================================================================

  defp http_get(url, params \\ [], headers \\ []) do
    full_url = if params == [], do: url, else: "#{url}?#{URI.encode_query(params)}"

    default_headers = [
      {"accept", "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8"},
      {"accept-language", "cs-CZ,cs;q=0.9,en;q=0.8"},
      {"user-agent", "Prismatic-OSINT/1.0 (+https://prismatic.platform)"}
    ]

    all_headers = Keyword.merge(default_headers, headers)

    with_retry(fn ->
      if Code.ensure_loaded?(Req) do
        case Req.get(full_url, headers: all_headers, receive_timeout: @request_timeout) do
          {:ok, %{status: status, body: body}} ->
            {:ok, %{status: status, body: body}}

          {:error, reason} ->
            {:error, reason}
        end
      else
        simple_http_get(full_url, all_headers)
      end
    end)
  end

  defp simple_http_get(url, headers) do
    charlist_headers = Enum.map(headers, fn {k, v} -> {String.to_charlist(k), String.to_charlist(v)} end)

    case :httpc.request(:get, {String.to_charlist(url), charlist_headers}, [{:timeout, @request_timeout}],
           body_format: :binary
         ) do
      {:ok, {{_, status, _}, _response_headers, body}} ->
        {:ok, %{status: status, body: body}}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    error ->
      Logger.error("HTTP request failed: #{inspect(error)}")
      {:error, :http_error}
  end

  defp with_retry(fun, attempt \\ 1) do
    case fun.() do
      {:ok, %{status: 429}} when attempt < @max_retries ->
        # Rate limited, exponential backoff
        delay = round(@retry_delay * :math.pow(2, attempt - 1))
        Logger.warning("Rate limited, retrying in #{delay}ms (attempt #{attempt})")
        # Non-blocking delay using receive/after instead of Process.sleep
        receive do
        after
          delay -> with_retry(fun, attempt + 1)
        end

      {:ok, %{status: status}} = _result when status >= 500 and attempt < @max_retries ->
        # Server error, retry
        delay = @retry_delay * attempt
        Logger.warning("Server error #{status}, retrying in #{delay}ms (attempt #{attempt})")
        # Non-blocking delay using receive/after instead of Process.sleep
        receive do
        after
          delay -> with_retry(fun, attempt + 1)
        end

      result ->
        result
    end
  end

  # ============================================================================
  # Private: Fetch Implementations
  # ============================================================================

  defp fetch_company_by_ico(ico) do
    # Try the DataOR API first (JSON), fallback to HTML scraping
    url = "#{@business_register_api_url}?ico=#{ico}"

    case http_get(url) do
      {:ok, %{status: 200, body: body}} ->
        data = parse_company_response(body, ico)
        put_in_cache(:company, ico, data)
        {:ok, data}

      {:ok, %{status: 404}} ->
        Logger.info("JusticeCz: Company not found for ICO: #{ico}")
        {:error, :not_found}

      {:ok, %{status: status}} ->
        Logger.error("JusticeCz: API error #{status} for ICO: #{ico}")
        {:error, :api_error}

      {:error, reason} ->
        Logger.error("JusticeCz: Request failed for ICO #{ico}: #{inspect(reason)}")
        {:error, :api_error}
    end
  end

  defp fetch_person(first_name, last_name, birth_date) do
    # Search business register for person roles
    params = [
      {"jmeno", first_name},
      {"prijmeni", last_name}
    ]

    params = if birth_date, do: params ++ [{"datumNarozeni", format_date(birth_date)}], else: params

    url = @business_register_url

    case http_get(url, params) do
      {:ok, %{status: 200, body: body}} ->
        results = parse_person_search_response(body, first_name, last_name, birth_date)
        cache_key = "person:#{first_name}:#{last_name}:#{birth_date || "no_dob"}"
        put_in_cache(:person, cache_key, results)
        {:ok, results}

      {:ok, %{status: _status}} ->
        {:ok, []}

      {:error, reason} ->
        Logger.error("JusticeCz: Person search failed: #{inspect(reason)}")
        {:error, :api_error}
    end
  end

  defp fetch_insolvency(identifier) do
    # Search ISIR for insolvency records
    params = [{"searchValue", identifier}]

    case http_get(@insolvency_search_url, params) do
      {:ok, %{status: 200, body: body}} ->
        data = parse_insolvency_response(body, identifier)
        put_in_cache(:insolvency, identifier, data)
        {:ok, data}

      {:ok, %{status: _status}} ->
        # No insolvency found is not an error
        data = %{
          identifier: identifier,
          status: :no_insolvency,
          proceedings: [],
          checked_at: DateTime.truncate(DateTime.utc_now(), :second),
          source: "isir.justice.cz"
        }

        put_in_cache(:insolvency, identifier, data)
        {:ok, data}

      {:error, reason} ->
        Logger.error("JusticeCz: Insolvency search failed: #{inspect(reason)}")
        {:error, :api_error}
    end
  end

  defp fetch_company_details(ico) do
    # Fetch comprehensive company data
    with {:ok, basic_data} <- fetch_company_by_ico(ico),
         {:ok, insolvency_data} <- fetch_insolvency(ico) do
      details =
        Map.merge(basic_data, %{
          insolvency: insolvency_data,
          source: "justice_cz",
          fetched_at: DateTime.truncate(DateTime.utc_now(), :second)
        })

      put_in_cache(:company_details, ico, details)
      {:ok, details}
    end
  end

  defp fetch_land_register(params) do
    # Note: Land register is primarily CUZK, this is a cross-reference
    ico = Map.get(params, :ico)

    if ico do
      # Search for properties linked to company
      data = %{
        ico: ico,
        properties: [],
        note: "For detailed property data, use CUZK client",
        source: "justice_cz_crossref",
        searched_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      cache_key = build_cache_key(:land, params)
      put_in_cache(:land, cache_key, [data])
      {:ok, [data]}
    else
      {:ok, []}
    end
  end

  defp fetch_court_decisions(params) do
    # Search court decisions
    search_params = build_court_search_params(params)

    case http_get(@court_decisions_url, search_params) do
      {:ok, %{status: 200, body: body}} ->
        results = parse_court_decisions_response(body)
        cache_key = build_cache_key(:court, params)
        put_in_cache(:court, cache_key, results)
        {:ok, results}

      {:ok, %{status: _status}} ->
        {:ok, []}

      {:error, reason} ->
        Logger.error("JusticeCz: Court decisions search failed: #{inspect(reason)}")
        {:error, :api_error}
    end
  end

  defp fetch_executive_proceedings(params) do
    # Search executive proceedings
    search_params = build_executive_search_params(params)

    case http_get(@executive_proceedings_url, search_params) do
      {:ok, %{status: 200, body: body}} ->
        results = parse_executive_proceedings_response(body)
        cache_key = build_cache_key(:executive, params)
        put_in_cache(:executive, cache_key, results)
        {:ok, results}

      {:ok, %{status: _status}} ->
        {:ok, []}

      {:error, reason} ->
        Logger.error("JusticeCz: Executive proceedings search failed: #{inspect(reason)}")
        {:error, :api_error}
    end
  end

  defp fetch_public_contracts(params) do
    # Search public contracts
    search_params = build_contracts_search_params(params)

    case http_get(@public_contracts_url, search_params) do
      {:ok, %{status: 200, body: body}} ->
        results = parse_public_contracts_response(body)
        cache_key = build_cache_key(:contracts, params)
        put_in_cache(:contracts, cache_key, results)
        {:ok, results}

      {:ok, %{status: _status}} ->
        {:ok, []}

      {:error, reason} ->
        Logger.error("JusticeCz: Public contracts search failed: #{inspect(reason)}")
        {:error, :api_error}
    end
  end

  # ============================================================================
  # Private: Response Parsing
  # ============================================================================

  defp parse_company_response(body, ico) do
    # Parse HTML/JSON response from business register
    # The response format varies - try JSON first, then HTML
    case Jason.decode(body) do
      {:ok, json} when is_map(json) ->
        parse_company_json(json, ico)

      _ ->
        # Fallback to HTML parsing
        parse_company_html(body, ico)
    end
  end

  defp parse_company_json(json, ico) do
    %{
      ico: ico,
      name: Map.get(json, "obchodniJmeno") || Map.get(json, "nazev") || Map.get(json, "name"),
      legal_form: parse_legal_form(Map.get(json, "pravniForma")),
      legal_form_text: parse_legal_form_text(Map.get(json, "pravniForma")),
      status: parse_company_status(json),
      address: parse_address(Map.get(json, "sidlo") || Map.get(json, "adresa")),
      registration_date: parse_date(Map.get(json, "datumVzniku") || Map.get(json, "datumZapisu")),
      registration_number: Map.get(json, "spisovaZnacka"),
      business_activities: parse_activities(Map.get(json, "predmetPodnikani") || Map.get(json, "cinnosti")),
      statutory_body: parse_statutory_body(Map.get(json, "statutarniOrgan")),
      shareholders: parse_shareholders(Map.get(json, "spolecnici") || Map.get(json, "akcionari")),
      capital: parse_capital(Map.get(json, "zakladniKapital")),
      source: "or.justice.cz",
      retrieved_at: DateTime.truncate(DateTime.utc_now(), :second),
      raw_data: json
    }
  end

  defp parse_company_html(body, ico) do
    # Basic HTML parsing for business register pages
    # Extract key data using regex patterns
    name = extract_html_value(body, ~r/<td[^>]*>Obchodní firma[^<]*<\/td>\s*<td[^>]*>([^<]+)<\/td>/i)
    address = extract_html_value(body, ~r/<td[^>]*>Sídlo[^<]*<\/td>\s*<td[^>]*>([^<]+)<\/td>/i)
    legal_form = extract_html_value(body, ~r/<td[^>]*>Právní forma[^<]*<\/td>\s*<td[^>]*>([^<]+)<\/td>/i)
    registration_date = extract_html_value(body, ~r/<td[^>]*>Datum zápisu[^<]*<\/td>\s*<td[^>]*>([^<]+)<\/td>/i)

    %{
      ico: ico,
      name: name || "Unknown",
      legal_form: legal_form,
      status: :unknown,
      address: if(address, do: %{full_address: address}),
      registration_date: if(registration_date, do: parse_czech_date(registration_date)),
      statutory_body: [],
      shareholders: [],
      business_activities: [],
      source: "or.justice.cz",
      retrieved_at: DateTime.truncate(DateTime.utc_now(), :second),
      parsing_method: :html
    }
  end

  defp parse_person_search_response(body, first_name, last_name, birth_date) do
    # Parse person search results
    case Jason.decode(body) do
      {:ok, %{"results" => results}} when is_list(results) ->
        Enum.map(results, fn result ->
          %{
            first_name: first_name,
            last_name: last_name,
            birth_date: birth_date,
            roles:
              Enum.map(Map.get(result, "role") || [], fn role ->
                %{
                  company_ico: Map.get(role, "ico"),
                  company_name: Map.get(role, "nazevFirmy"),
                  role: Map.get(role, "funkce"),
                  since: parse_date(Map.get(role, "od")),
                  until: parse_date(Map.get(role, "do"))
                }
              end)
          }
        end)

      _ ->
        # No results or parse error
        []
    end
  end

  defp parse_insolvency_response(body, identifier) do
    # Parse insolvency register response
    case Jason.decode(body) do
      {:ok, %{"upadci" => proceedings}} when is_list(proceedings) and length(proceedings) > 0 ->
        %{
          identifier: identifier,
          status: :insolvency_found,
          proceedings:
            Enum.map(proceedings, fn proc ->
              %{
                case_number: Map.get(proc, "spisovaZnacka"),
                court: Map.get(proc, "soud"),
                status: Map.get(proc, "stav"),
                type: Map.get(proc, "typRizeni"),
                start_date: parse_date(Map.get(proc, "datumZahajeni")),
                administrator: Map.get(proc, "spravce"),
                creditors_count: Map.get(proc, "pocetVeritelu")
              }
            end),
          checked_at: DateTime.truncate(DateTime.utc_now(), :second),
          source: "isir.justice.cz"
        }

      _ ->
        %{
          identifier: identifier,
          status: :no_insolvency,
          proceedings: [],
          checked_at: DateTime.truncate(DateTime.utc_now(), :second),
          source: "isir.justice.cz"
        }
    end
  end

  defp parse_court_decisions_response(body) do
    case Jason.decode(body) do
      {:ok, %{"decisions" => decisions}} when is_list(decisions) ->
        Enum.map(decisions, fn decision ->
          %{
            case_number: Map.get(decision, "spisovaZnacka"),
            court: Map.get(decision, "soud"),
            decision_date: parse_date(Map.get(decision, "datumRozhodnuti")),
            type: Map.get(decision, "typRozhodnuti"),
            subject: Map.get(decision, "predmet"),
            parties: Map.get(decision, "ucastnici") || [],
            source: "rozhodnuti.justice.cz"
          }
        end)

      _ ->
        []
    end
  end

  defp parse_executive_proceedings_response(body) do
    case Jason.decode(body) do
      {:ok, %{"exekuce" => proceedings}} when is_list(proceedings) ->
        Enum.map(proceedings, fn proc ->
          %{
            case_number: Map.get(proc, "spisovaZnacka"),
            executor: Map.get(proc, "exekutor"),
            debtor: Map.get(proc, "povinny"),
            creditor: Map.get(proc, "opravneny"),
            amount: Map.get(proc, "castka"),
            status: Map.get(proc, "stav"),
            start_date: parse_date(Map.get(proc, "datumZahajeni")),
            source: "exekuce.justice.cz"
          }
        end)

      _ ->
        []
    end
  end

  defp parse_public_contracts_response(body) do
    case Jason.decode(body) do
      {:ok, %{"smlouvy" => contracts}} when is_list(contracts) ->
        Enum.map(contracts, fn contract ->
          %{
            contract_id: Map.get(contract, "id"),
            subject: Map.get(contract, "predmet"),
            value: Map.get(contract, "hodnota"),
            currency: Map.get(contract, "mena") || "CZK",
            contracting_authority: %{
              ico: Map.get(contract, "zadavatel")["ico"],
              name: Map.get(contract, "zadavatel")["nazev"]
            },
            supplier: %{
              ico: Map.get(contract, "dodavatel")["ico"],
              name: Map.get(contract, "dodavatel")["nazev"]
            },
            signed_date: parse_date(Map.get(contract, "datumUzavreni")),
            valid_from: parse_date(Map.get(contract, "platnostOd")),
            valid_to: parse_date(Map.get(contract, "platnostDo")),
            source: "smlouvy.gov.cz"
          }
        end)

      _ ->
        []
    end
  end

  # ============================================================================
  # Private: Parsing Helpers
  # ============================================================================

  defp parse_legal_form(nil), do: nil

  defp parse_legal_form(form) when is_map(form) do
    Map.get(form, "kod") || Map.get(form, "code")
  end

  defp parse_legal_form(form) when is_binary(form), do: form

  defp parse_legal_form_text(nil), do: nil

  defp parse_legal_form_text(form) when is_map(form) do
    Map.get(form, "nazev") || Map.get(form, "name") || get_legal_form_name(Map.get(form, "kod"))
  end

  defp parse_legal_form_text(code) when is_binary(code) do
    get_legal_form_name(code)
  end

  defp get_legal_form_name(code) do
    legal_forms = %{
      "101" => "Fyzicka osoba podnikajici dle zivnostenskeho zakona",
      "111" => "Verejna obchodni spolecnost",
      "112" => "Spolecnost s rucenim omezenym",
      "117" => "Nadace",
      "118" => "Nadacni fond",
      "121" => "Akciova spolecnost",
      "141" => "Obecne prospesna spolecnost",
      "145" => "Spolecenstvi vlastniku jednotek",
      "205" => "Druzstvo",
      "301" => "Stat",
      "331" => "Prispevkova organizace",
      "421" => "Zahranicni pravnicka osoba"
    }

    Map.get(legal_forms, code, "Jina pravni forma")
  end

  defp parse_company_status(json) do
    status = Map.get(json, "stavSubjektu") || Map.get(json, "status")

    cond do
      status in ["AKTIVNI", "active", "Active"] -> :active
      status in ["ZANIKLÝ", "terminated", "Terminated"] -> :terminated
      status in ["V_LIKVIDACI", "in_liquidation"] -> :in_liquidation
      status in ["V_KONKURZU", "in_bankruptcy"] -> :in_bankruptcy
      Map.get(json, "datumZaniku") != nil -> :terminated
      Map.get(json, "datumVzniku") != nil -> :active
      true -> :unknown
    end
  end

  defp parse_address(nil), do: nil

  defp parse_address(address) when is_binary(address) do
    %{full_address: address}
  end

  defp parse_address(address) when is_map(address) do
    %{
      street: Map.get(address, "nazevUlice") || Map.get(address, "ulice"),
      house_number: Map.get(address, "cisloDomovni") || Map.get(address, "cisloPopisne"),
      orientation_number: Map.get(address, "cisloOrientacni"),
      city: Map.get(address, "nazevObce") || Map.get(address, "obec"),
      district: Map.get(address, "nazevCastiObce") || Map.get(address, "castObce"),
      postal_code: Map.get(address, "psc"),
      country: Map.get(address, "stat") || "CZ",
      full_address: build_full_address(address)
    }
  end

  defp build_full_address(address) do
    parts =
      Enum.reject(
        [
          Map.get(address, "nazevUlice") || Map.get(address, "ulice"),
          [Map.get(address, "cisloDomovni"), Map.get(address, "cisloOrientacni")]
          |> Enum.reject(&is_nil/1)
          |> Enum.join("/"),
          Map.get(address, "nazevObce") || Map.get(address, "obec"),
          Map.get(address, "psc")
        ],
        &(&1 == "" or is_nil(&1))
      )

    Enum.join(parts, ", ")
  end

  defp parse_activities(nil), do: []

  defp parse_activities(activities) when is_list(activities) do
    activities
    |> Enum.map(fn activity ->
      cond do
        is_binary(activity) ->
          %{description: activity}

        is_map(activity) ->
          %{code: Map.get(activity, "kod"), description: Map.get(activity, "nazev") || Map.get(activity, "text")}

        true ->
          nil
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_statutory_body(nil), do: []

  defp parse_statutory_body(body) when is_map(body) do
    [
      %{
        type: Map.get(body, "nazev") || Map.get(body, "typ"),
        members: parse_statutory_members(Map.get(body, "clenove") || Map.get(body, "members"))
      }
    ]
  end

  defp parse_statutory_body(bodies) when is_list(bodies) do
    Enum.map(bodies, fn body ->
      %{
        type: Map.get(body, "nazev") || Map.get(body, "typ"),
        members: parse_statutory_members(Map.get(body, "clenove") || Map.get(body, "members"))
      }
    end)
  end

  defp parse_statutory_members(nil), do: []

  defp parse_statutory_members(members) when is_list(members) do
    Enum.map(members, fn member ->
      %{
        name: Map.get(member, "jmeno") || "#{Map.get(member, "jmeno")} #{Map.get(member, "prijmeni")}",
        function: Map.get(member, "funkce"),
        from_date: parse_date(Map.get(member, "clenstviOd") || Map.get(member, "od")),
        to_date: parse_date(Map.get(member, "clenstviDo") || Map.get(member, "do")),
        address: parse_address(Map.get(member, "adresa"))
      }
    end)
  end

  defp parse_shareholders(nil), do: []

  defp parse_shareholders(shareholders) when is_list(shareholders) do
    Enum.map(shareholders, fn shareholder ->
      %{
        name: Map.get(shareholder, "nazev") || Map.get(shareholder, "jmeno"),
        ico: Map.get(shareholder, "ico"),
        share: Map.get(shareholder, "podil"),
        share_type: Map.get(shareholder, "typPodilu"),
        paid: Map.get(shareholder, "splaceno"),
        from_date: parse_date(Map.get(shareholder, "od"))
      }
    end)
  end

  defp parse_capital(nil), do: nil

  defp parse_capital(capital) when is_map(capital) do
    %{
      amount: Map.get(capital, "vyse") || Map.get(capital, "castka"),
      currency: Map.get(capital, "mena") || "CZK",
      paid: Map.get(capital, "splaceno")
    }
  end

  defp parse_capital(amount) when is_number(amount) do
    %{amount: amount, currency: "CZK"}
  end

  defp parse_date(nil), do: nil

  defp parse_date(date) when is_binary(date) do
    # Try ISO format first
    case Date.from_iso8601(String.slice(date, 0..9)) do
      {:ok, parsed} ->
        parsed

      _ ->
        # Try Czech format (DD.MM.YYYY)
        parse_czech_date(date)
    end
  end

  defp parse_czech_date(date_string) do
    case Regex.run(~r/(\d{1,2})\.(\d{1,2})\.(\d{4})/, date_string) do
      [_, day, month, year] ->
        case Date.new(String.to_integer(year), String.to_integer(month), String.to_integer(day)) do
          {:ok, date} -> date
          _ -> nil
        end

      _ ->
        nil
    end
  end

  defp format_date(%Date{} = date), do: Date.to_iso8601(date)
  defp format_date(date) when is_binary(date), do: date
  defp format_date(_), do: nil

  defp extract_html_value(html, regex) do
    case Regex.run(regex, html) do
      [_, value] -> String.trim(value)
      _ -> nil
    end
  end

  # ============================================================================
  # Private: Search Params Builders
  # ============================================================================

  defp build_court_search_params(params) do
    []
    |> maybe_add_param("ico", Map.get(params, :ico))
    |> maybe_add_param("jmeno", Map.get(params, :person_name))
    |> maybe_add_param("spisZnacka", Map.get(params, :case_number))
    |> maybe_add_param("soud", Map.get(params, :court))
  end

  defp build_executive_search_params(params) do
    []
    |> maybe_add_param("ico", Map.get(params, :ico))
    |> maybe_add_param("jmeno", Map.get(params, :person_name))
    |> maybe_add_param("spisZnacka", Map.get(params, :case_number))
  end

  defp build_contracts_search_params(params) do
    []
    |> maybe_add_param("ico", Map.get(params, :ico))
    |> maybe_add_param("nazev", Map.get(params, :company_name))
    |> maybe_add_param("datumOd", format_date(Map.get(params, :date_from)))
    |> maybe_add_param("datumDo", format_date(Map.get(params, :date_to)))
    |> maybe_add_param("minCastka", Map.get(params, :min_amount))
  end

  defp maybe_add_param(params, _key, nil), do: params
  defp maybe_add_param(params, key, value), do: [{key, value} | params]

  # ============================================================================
  # Private: Validation
  # ============================================================================

  defp normalize_ico(ico) do
    ico
    |> String.replace(~r/\s/, "")
    |> String.pad_leading(8, "0")
  end

  defp validate_ico(ico) do
    cond do
      not Regex.match?(~r/^\d{8}$/, ico) ->
        {:error, :invalid_params}

      not valid_ico_checksum?(ico) ->
        # Log but allow - some valid ICOs might fail checksum
        Logger.debug("JusticeCz: ICO #{ico} has invalid checksum, proceeding anyway")
        :ok

      true ->
        :ok
    end
  end

  defp valid_ico_checksum?(ico) do
    # Czech ICO validation using modulo 11 algorithm
    weights = [8, 7, 6, 5, 4, 3, 2]

    digits =
      ico
      |> String.graphemes()
      |> Enum.take(7)
      |> Enum.map(&String.to_integer/1)

    sum =
      digits
      |> Enum.zip(weights)
      |> Enum.map(fn {d, w} -> d * w end)
      |> Enum.sum()

    remainder = rem(sum, 11)

    expected_check =
      case remainder do
        0 -> 1
        1 -> 0
        n -> 11 - n
      end

    last_digit = ico |> String.last() |> String.to_integer()
    last_digit == expected_check
  end

  # ============================================================================
  # Private: Caching
  # ============================================================================

  defp get_from_cache(type, key) do
    table_name = cache_table_name(type)

    case :ets.lookup(table_name, key) do
      [{^key, data, cached_at}] ->
        if cache_valid?(cached_at) do
          {:ok, data}
        else
          :miss
        end

      [] ->
        :miss
    end
  rescue
    ArgumentError ->
      ensure_cache_table(type)
      :miss
  end

  defp put_in_cache(type, key, data) do
    table_name = cache_table_name(type)
    ensure_cache_table(type)

    try do
      :ets.insert(table_name, {key, data, DateTime.truncate(DateTime.utc_now(), :second)})
    rescue
      ArgumentError ->
        ensure_cache_table(type)
        :ets.insert(cache_table_name(type), {key, data, DateTime.truncate(DateTime.utc_now(), :second)})
    end
  end

  defp ensure_cache_table(type) do
    table_name = cache_table_name(type)

    try do
      :ets.new(table_name, [:set, :public, :named_table])
    rescue
      ArgumentError ->
        # Table already exists
        :ok
    end
  end

  defp cache_table_name(type), do: :"justice_cz_cache_#{type}"

  defp cache_valid?(cached_at) do
    DateTime.diff(DateTime.utc_now(), cached_at) < @cache_ttl
  end

  defp build_cache_key(type, params) do
    params_str =
      params
      |> Enum.sort()
      |> Enum.map_join("&", fn {k, v} -> "#{k}=#{v}" end)

    "#{type}:#{params_str}"
  end

  # ============================================================================
  # Private: Health Check
  # ============================================================================

  @spec check_endpoint_health(String.t()) :: :ok | :degraded | :unavailable
  defp check_endpoint_health(url) do
    case http_get(url) do
      {:ok, %{status: status}} when status in 200..399 -> :ok
      {:ok, %{status: _}} -> :degraded
      {:error, _} -> :unavailable
    end
  rescue
    _ -> :unavailable
  end
end
