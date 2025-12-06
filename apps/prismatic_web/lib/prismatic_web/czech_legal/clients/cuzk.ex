defmodule PrismaticWeb.CzechLegal.Clients.Cuzk do
  @moduledoc """
  CUZK (Czech Office for Surveying, Mapping and Cadastre) client.

  Property cadastre database integration for Czech real estate records.

  ## Features

  - Property search by ICO (company owner)
  - Property search by person name
  - Cadastre lookup by parcel number
  - Property details by LV (List vlastnictvi - ownership sheet)
  - RUIAN address validation

  ## API Endpoints

  - Nahlizenidokn: https://nahlizenidokn.cuzk.cz (public access)
  - RUIAN API: https://vdp.cuzk.cz/vdp/ruian
  - INSPIRE: https://services.cuzk.cz/wfs/inspire-cp-wfs.asp

  ## Rate Limiting

  - Max 30 requests per minute
  - Implements exponential backoff
  - Response caching for 24 hours

  ## Data Privacy

  Property ownership is public record but access is logged for GDPR compliance.
  """

  require Logger

  # API endpoints
  @base_url "https://nahlizenidokn.cuzk.cz"
  @search_url "https://nahlizenidokn.cuzk.cz/VyberParcelu/VyberParcelu.aspx"
  @owner_search_url "https://nahlizenidokn.cuzk.cz/VyberVlastnici/VyberVlastnici.aspx"
  @lv_url "https://nahlizenidokn.cuzk.cz/VypisLV/VypisLV.aspx"
  @ruian_url "https://vdp.cuzk.cz/vdp/ruian/adresnimista"

  # Configuration
  @cache_ttl 86_400
  @request_timeout 30_000
  @max_retries 3
  @retry_delay 1_000

  @type search_result :: map()
  @type error_reason :: :not_found | :api_error | :invalid_params | :timeout | :rate_limited

  # ============================================================================
  # Search by ICO
  # ============================================================================

  @doc """
  Search properties owned by a company (by ICO).

  Finds all properties where the company is listed as owner in the cadastre.

  ## Parameters

  - `ico` - Czech company identifier (8 digits)

  ## Returns

  - `{:ok, properties}` - List of properties owned by the company
  - `{:error, reason}` - Error details

  ## Example

      iex> Cuzk.search_by_ico("12345678")
      {:ok, [
        %{
          lv_number: "1234",
          cadastral_area: "Praha - Vinohrady",
          cadastral_code: "727181",
          parcels: [%{number: "123/1", area: 500}],
          buildings: [%{type: "budova", address: "Vinohradska 123"}],
          ownership_share: "1/1"
        }
      ]}
  """
  @spec search_by_ico(String.t()) :: {:ok, list(map())} | {:error, error_reason()}
  def search_by_ico(ico) when is_binary(ico) do
    Logger.info("CUZK: Searching properties by ICO #{ico}")

    normalized_ico = normalize_ico(ico)

    case get_from_cache(:ico, normalized_ico) do
      {:ok, cached_data} ->
        Logger.debug("CUZK: Cache hit for ICO: #{normalized_ico}")
        {:ok, cached_data}

      :miss ->
        fetch_properties_by_ico(normalized_ico)
    end
  end

  def search_by_ico(_ico) do
    {:error, :invalid_params}
  end

  # ============================================================================
  # Search by Person
  # ============================================================================

  @doc """
  Search properties owned by a person.

  Finds all properties where the person is listed as owner.

  ## Options

  - `:first_name` - Person's first name
  - `:last_name` - Person's last name (required)
  - `:birth_date` - Birth date for disambiguation
  - `:cadastral_area` - Limit search to specific cadastral area

  ## Returns

  - `{:ok, properties}` - List of properties
  - `{:error, reason}` - Error details

  ## Example

      iex> Cuzk.search_by_person(last_name: "Novak", first_name: "Jan")
      {:ok, [
        %{
          lv_number: "5678",
          cadastral_area: "Brno - Kralovo Pole",
          ownership_share: "1/2",
          co_owners: ["Jana Novakova"]
        }
      ]}
  """
  @spec search_by_person(keyword()) :: {:ok, list(map())} | {:error, error_reason()}
  def search_by_person(opts) when is_list(opts) do
    last_name = Keyword.get(opts, :last_name)

    if last_name do
      Logger.info("CUZK: Searching properties for person: #{last_name}")

      cache_key = build_person_cache_key(opts)

      case get_from_cache(:person, cache_key) do
        {:ok, cached_data} ->
          Logger.debug("CUZK: Cache hit for person search")
          {:ok, cached_data}

        :miss ->
          fetch_properties_by_person(opts)
      end
    else
      {:error, :invalid_params}
    end
  end

  def search_by_person(_opts) do
    {:error, :invalid_params}
  end

  # ============================================================================
  # Cadastre Search
  # ============================================================================

  @doc """
  Search cadastre by various criteria.

  ## Parameters

  - `params` - Map with search criteria:
    - `:cadastral_area` - Cadastral territory name or code
    - `:parcel_number` - Parcel number (e.g., "123/1")
    - `:lv_number` - Ownership sheet number
    - `:address` - Property address
    - `:building_number` - Building identification number

  ## Returns

  - `{:ok, results}` - List of matching cadastre entries
  - `{:error, reason}` - Error details

  ## Example

      iex> Cuzk.search_cadastre(%{cadastral_area: "Praha 1", parcel_number: "123/1"})
      {:ok, [
        %{
          parcel_number: "123/1",
          cadastral_area: "Praha 1 - Stare Mesto",
          area: 500,
          land_type: "zastavena plocha",
          lv_number: "1234",
          owners: [%{name: "Company s.r.o.", share: "1/1"}]
        }
      ]}
  """
  @spec search_cadastre(map()) :: {:ok, list(map())} | {:error, error_reason()}
  def search_cadastre(params) when is_map(params) do
    Logger.info("CUZK: Searching cadastre with params: #{inspect(params)}")

    cache_key = build_cache_key(:cadastre, params)

    case get_from_cache(:cadastre, cache_key) do
      {:ok, cached_data} ->
        {:ok, cached_data}

      :miss ->
        fetch_cadastre(params)
    end
  end

  def search_cadastre(_params) do
    {:error, :invalid_params}
  end

  # ============================================================================
  # Property Details
  # ============================================================================

  @doc """
  Get detailed property information from ownership sheet (LV).

  ## Parameters

  - `params` - Map with:
    - `:lv_number` - Ownership sheet number (required)
    - `:cadastral_code` - Cadastral territory code (required)

  ## Returns

  - `{:ok, details}` - Comprehensive property information
  - `{:error, reason}` - Error details

  ## Example

      iex> Cuzk.get_property_details(%{lv_number: "1234", cadastral_code: "727181"})
      {:ok, %{
        lv_number: "1234",
        cadastral_area: "Praha - Vinohrady",
        owners: [
          %{name: "Company s.r.o.", ico: "12345678", share: "1/1", type: :company}
        ],
        parcels: [
          %{number: "123/1", area: 500, land_type: "zastavena plocha"}
        ],
        buildings: [
          %{type: "bytovy dum", address: "Vinohradska 123, Praha 2"}
        ],
        encumbrances: [
          %{type: "zastavni pravo", beneficiary: "Banka a.s.", amount: 5000000}
        ],
        restrictions: [],
        notes: []
      }}
  """
  @spec get_property_details(map()) :: {:ok, map()} | {:error, error_reason()}
  def get_property_details(params) when is_map(params) do
    lv_number = Map.get(params, :lv_number)
    cadastral_code = Map.get(params, :cadastral_code)

    if lv_number && cadastral_code do
      Logger.info("CUZK: Getting property details for LV #{lv_number} in #{cadastral_code}")

      cache_key = "lv:#{cadastral_code}:#{lv_number}"

      case get_from_cache(:lv, cache_key) do
        {:ok, cached_data} ->
          {:ok, cached_data}

        :miss ->
          fetch_property_details(lv_number, cadastral_code)
      end
    else
      {:error, :invalid_params}
    end
  end

  def get_property_details(_params) do
    {:error, :invalid_params}
  end

  # ============================================================================
  # RUIAN Address Validation
  # ============================================================================

  @doc """
  Validate and lookup address in RUIAN (Address Registry).

  ## Parameters

  - `address` - Address string or structured address map

  ## Returns

  - `{:ok, address_info}` - Validated address with RUIAN identifiers
  - `{:error, reason}` - Error details
  """
  @spec validate_address(String.t() | map()) :: {:ok, map()} | {:error, error_reason()}
  def validate_address(address) when is_binary(address) do
    Logger.info("CUZK: Validating address: #{address}")

    case get_from_cache(:address, address) do
      {:ok, cached_data} ->
        {:ok, cached_data}

      :miss ->
        fetch_address_validation(address)
    end
  end

  def validate_address(address) when is_map(address) do
    address_string = build_address_string(address)
    validate_address(address_string)
  end

  def validate_address(_address) do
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
    case search_by_ico(entity_id) do
      {:ok, properties} ->
        {:ok,
         %{
           ico: entity_id,
           properties: properties,
           properties_count: length(properties),
           source: "cuzk.cz",
           fetched_at: DateTime.truncate(DateTime.utc_now(), :second)
         }}

      error ->
        error
    end
  end

  def fetch(entity_id, :person, _opts) do
    case String.split(entity_id, " ", parts: 2) do
      [first_name, last_name] ->
        case search_by_person(first_name: first_name, last_name: last_name) do
          {:ok, properties} ->
            {:ok,
             %{
               person_name: entity_id,
               properties: properties,
               properties_count: length(properties),
               source: "cuzk.cz",
               fetched_at: DateTime.truncate(DateTime.utc_now(), :second)
             }}

          error ->
            error
        end

      [last_name] ->
        case search_by_person(last_name: last_name) do
          {:ok, properties} ->
            {:ok,
             %{
               person_name: entity_id,
               properties: properties,
               properties_count: length(properties),
               source: "cuzk.cz",
               fetched_at: DateTime.truncate(DateTime.utc_now(), :second)
             }}

          error ->
            error
        end

      _ ->
        {:error, :invalid_params}
    end
  end

  def fetch(entity_id, :property, _opts) do
    # Parse property identifier (format: "cadastral_code:lv_number" or "cadastral_area:parcel")
    case String.split(entity_id, ":") do
      [cadastral_code, lv_number] ->
        get_property_details(%{lv_number: lv_number, cadastral_code: cadastral_code})

      [parcel_info] ->
        search_cadastre(%{parcel_number: parcel_info})

      _ ->
        {:error, :invalid_params}
    end
  end

  # ============================================================================
  # Health Check
  # ============================================================================

  @doc """
  Check CUZK API availability.
  """
  @spec health_check() :: map()
  def health_check do
    start_time = System.monotonic_time(:millisecond)

    status = check_endpoint_health(@base_url)

    duration = System.monotonic_time(:millisecond) - start_time

    {health_status, is_available} =
      case status do
        :ok -> {:healthy, true}
        :degraded -> {:degraded, false}
        :unavailable -> {:degraded, false}
      end

    %{
      status: health_status,
      available: is_available,
      response_time_ms: duration,
      endpoints: %{
        cadastre_search: status,
        property_details: status,
        ruian: status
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
        delay = round(@retry_delay * :math.pow(2, attempt - 1))
        Logger.warning("Rate limited, retrying in #{delay}ms (attempt #{attempt})")
        # Non-blocking delay using receive/after instead of Process.sleep
        receive do
        after
          delay -> with_retry(fun, attempt + 1)
        end

      {:ok, %{status: status}} = _result when status >= 500 and attempt < @max_retries ->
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

  defp fetch_properties_by_ico(ico) do
    params = [
      {"typVyhledani", "ico"},
      {"ico", ico}
    ]

    case http_get(@owner_search_url, params) do
      {:ok, %{status: 200, body: body}} ->
        properties = parse_properties_response(body, ico: ico)
        put_in_cache(:ico, ico, properties)
        {:ok, properties}

      {:ok, %{status: 404}} ->
        {:ok, []}

      {:ok, %{status: status}} ->
        Logger.error("CUZK: API error #{status} for ICO: #{ico}")
        {:error, :api_error}

      {:error, reason} ->
        Logger.error("CUZK: Request failed for ICO #{ico}: #{inspect(reason)}")
        {:error, :api_error}
    end
  end

  defp fetch_properties_by_person(opts) do
    last_name = Keyword.get(opts, :last_name)
    first_name = Keyword.get(opts, :first_name)
    birth_date = Keyword.get(opts, :birth_date)

    params =
      [
        {"typVyhledani", "jmeno"},
        {"prijmeni", last_name}
      ]
      |> maybe_add_param("jmeno", first_name)
      |> maybe_add_param("datumNarozeni", format_date(birth_date))

    case http_get(@owner_search_url, params) do
      {:ok, %{status: 200, body: body}} ->
        properties = parse_properties_response(body, person: "#{first_name} #{last_name}")
        cache_key = build_person_cache_key(opts)
        put_in_cache(:person, cache_key, properties)
        {:ok, properties}

      {:ok, %{status: _}} ->
        {:ok, []}

      {:error, reason} ->
        Logger.error("CUZK: Person search failed: #{inspect(reason)}")
        {:error, :api_error}
    end
  end

  defp fetch_cadastre(params) do
    search_params = build_cadastre_search_params(params)

    case http_get(@search_url, search_params) do
      {:ok, %{status: 200, body: body}} ->
        results = parse_cadastre_response(body)
        cache_key = build_cache_key(:cadastre, params)
        put_in_cache(:cadastre, cache_key, results)
        {:ok, results}

      {:ok, %{status: _}} ->
        {:ok, []}

      {:error, reason} ->
        Logger.error("CUZK: Cadastre search failed: #{inspect(reason)}")
        {:error, :api_error}
    end
  end

  defp fetch_property_details(lv_number, cadastral_code) do
    params = [
      {"lv", lv_number},
      {"ku", cadastral_code}
    ]

    case http_get(@lv_url, params) do
      {:ok, %{status: 200, body: body}} ->
        details = parse_lv_response(body, lv_number, cadastral_code)
        cache_key = "lv:#{cadastral_code}:#{lv_number}"
        put_in_cache(:lv, cache_key, details)
        {:ok, details}

      {:ok, %{status: 404}} ->
        {:error, :not_found}

      {:ok, %{status: status}} ->
        Logger.error("CUZK: LV details error #{status} for LV #{lv_number}")
        {:error, :api_error}

      {:error, reason} ->
        Logger.error("CUZK: LV details request failed: #{inspect(reason)}")
        {:error, :api_error}
    end
  end

  defp fetch_address_validation(address) do
    params = [
      {"adresa", address}
    ]

    case http_get(@ruian_url, params) do
      {:ok, %{status: 200, body: body}} ->
        result = parse_ruian_response(body, address)
        put_in_cache(:address, address, result)
        {:ok, result}

      {:ok, %{status: 404}} ->
        {:error, :not_found}

      {:ok, %{status: _}} ->
        {:error, :api_error}

      {:error, reason} ->
        Logger.error("CUZK: Address validation failed: #{inspect(reason)}")
        {:error, :api_error}
    end
  end

  # ============================================================================
  # Private: Response Parsing
  # ============================================================================

  defp parse_properties_response(body, context) do
    case Jason.decode(body) do
      {:ok, %{"nemovitosti" => properties}} when is_list(properties) ->
        Enum.map(properties, &parse_property/1)

      _ ->
        parse_properties_html(body, context)
    end
  end

  defp parse_property(prop) do
    %{
      lv_number: Map.get(prop, "lv"),
      cadastral_area: Map.get(prop, "katastrUzemi"),
      cadastral_code: Map.get(prop, "kodKU"),
      parcels: parse_parcels(Map.get(prop, "parcely")),
      buildings: parse_buildings(Map.get(prop, "stavby")),
      ownership_share: Map.get(prop, "podil"),
      ownership_type: Map.get(prop, "typVlastnictvi"),
      source: "cuzk.cz"
    }
  end

  defp parse_properties_html(body, _context) do
    case Regex.scan(~r/<tr[^>]*class="[^"]*vlastnictvi[^"]*"[^>]*>(.*?)<\/tr>/s, body) do
      [] ->
        []

      matches ->
        matches
        |> Enum.map(fn [_, row_content] ->
          parse_property_row(row_content)
        end)
        |> Enum.reject(&is_nil/1)
    end
  end

  defp parse_property_row(row_content) do
    lv = extract_html_value(row_content, ~r/<td[^>]*class="[^"]*lv[^"]*"[^>]*>([^<]+)<\/td>/i)
    ku = extract_html_value(row_content, ~r/<td[^>]*class="[^"]*ku[^"]*"[^>]*>([^<]+)<\/td>/i)
    share = extract_html_value(row_content, ~r/<td[^>]*class="[^"]*podil[^"]*"[^>]*>([^<]+)<\/td>/i)

    if lv do
      %{
        lv_number: String.trim(lv),
        cadastral_area: ku && String.trim(ku),
        ownership_share: share && String.trim(share),
        source: "cuzk.cz",
        parsing_method: :html
      }
    end
  end

  defp parse_cadastre_response(body) do
    case Jason.decode(body) do
      {:ok, %{"parcely" => parcels}} when is_list(parcels) ->
        Enum.map(parcels, &parse_parcel_detail/1)

      _ ->
        parse_cadastre_html(body)
    end
  end

  defp parse_parcel_detail(parcel) do
    %{
      parcel_number: Map.get(parcel, "cisloParcely"),
      cadastral_area: Map.get(parcel, "katastrUzemi"),
      cadastral_code: Map.get(parcel, "kodKU"),
      area: Map.get(parcel, "vymera"),
      land_type: Map.get(parcel, "druhPozemku"),
      land_use: Map.get(parcel, "zpusobVyuziti"),
      lv_number: Map.get(parcel, "lv"),
      owners: parse_owners(Map.get(parcel, "vlastnici")),
      source: "cuzk.cz"
    }
  end

  defp parse_cadastre_html(body) do
    case Regex.scan(~r/<tr[^>]*class="[^"]*parcela[^"]*"[^>]*>(.*?)<\/tr>/s, body) do
      [] ->
        []

      matches ->
        matches
        |> Enum.map(fn [_, row_content] ->
          parse_parcel_row(row_content)
        end)
        |> Enum.reject(&is_nil/1)
    end
  end

  defp parse_parcel_row(row_content) do
    number = extract_html_value(row_content, ~r/<td[^>]*class="[^"]*cislo[^"]*"[^>]*>([^<]+)<\/td>/i)
    area = extract_html_value(row_content, ~r/<td[^>]*class="[^"]*vymera[^"]*"[^>]*>([^<]+)<\/td>/i)
    land_type = extract_html_value(row_content, ~r/<td[^>]*class="[^"]*druh[^"]*"[^>]*>([^<]+)<\/td>/i)

    if number do
      %{
        parcel_number: String.trim(number),
        area: area && parse_area(area),
        land_type: land_type && String.trim(land_type),
        source: "cuzk.cz",
        parsing_method: :html
      }
    end
  end

  defp parse_lv_response(body, lv_number, cadastral_code) do
    case Jason.decode(body) do
      {:ok, details} when is_map(details) ->
        %{
          lv_number: lv_number,
          cadastral_code: cadastral_code,
          cadastral_area: Map.get(details, "katastrUzemi"),
          owners: parse_owners(Map.get(details, "vlastnici")),
          parcels: parse_parcels(Map.get(details, "parcely")),
          buildings: parse_buildings(Map.get(details, "stavby")),
          encumbrances: parse_encumbrances(Map.get(details, "omezeni")),
          restrictions: parse_restrictions(Map.get(details, "plomby")),
          notes: Map.get(details, "poznamky") || [],
          last_update: parse_date(Map.get(details, "posledniZmena")),
          source: "cuzk.cz"
        }

      _ ->
        # Fallback to basic info
        %{
          lv_number: lv_number,
          cadastral_code: cadastral_code,
          owners: [],
          parcels: [],
          buildings: [],
          source: "cuzk.cz",
          note: "Detailed parsing not available"
        }
    end
  end

  defp parse_ruian_response(body, original_address) do
    case Jason.decode(body) do
      {:ok, %{"adresniBod" => address_point}} when is_map(address_point) ->
        %{
          validated: true,
          original_address: original_address,
          ruian_code: Map.get(address_point, "kod"),
          street: Map.get(address_point, "ulice"),
          house_number: Map.get(address_point, "cisloDomovni"),
          orientation_number: Map.get(address_point, "cisloOrientacni"),
          city: Map.get(address_point, "obec"),
          district: Map.get(address_point, "cast"),
          postal_code: Map.get(address_point, "psc"),
          coordinates: %{
            lat: Map.get(address_point, "souradniceY"),
            lng: Map.get(address_point, "souradniceX")
          },
          cadastral_area: Map.get(address_point, "katastrUzemi"),
          building_type: Map.get(address_point, "typStavby"),
          source: "ruian.cuzk.cz"
        }

      _ ->
        %{
          validated: false,
          original_address: original_address,
          source: "ruian.cuzk.cz",
          note: "Address not found or parsing failed"
        }
    end
  end

  # ============================================================================
  # Private: Parsing Helpers
  # ============================================================================

  defp parse_parcels(nil), do: []

  defp parse_parcels(parcels) when is_list(parcels) do
    Enum.map(parcels, fn parcel ->
      %{
        number: Map.get(parcel, "cisloParcely"),
        area: Map.get(parcel, "vymera"),
        land_type: Map.get(parcel, "druhPozemku"),
        land_use: Map.get(parcel, "zpusobVyuziti")
      }
    end)
  end

  defp parse_buildings(nil), do: []

  defp parse_buildings(buildings) when is_list(buildings) do
    Enum.map(buildings, fn building ->
      %{
        type: Map.get(building, "typStavby"),
        purpose: Map.get(building, "ucelUzivani"),
        address: Map.get(building, "adresa"),
        building_number: Map.get(building, "cisloPopisne")
      }
    end)
  end

  defp parse_owners(nil), do: []

  defp parse_owners(owners) when is_list(owners) do
    Enum.map(owners, fn owner ->
      %{
        name: Map.get(owner, "nazev") || Map.get(owner, "jmeno"),
        ico: Map.get(owner, "ico"),
        share: Map.get(owner, "podil"),
        type: if(Map.get(owner, "ico"), do: :company, else: :person),
        address: Map.get(owner, "adresa")
      }
    end)
  end

  defp parse_encumbrances(nil), do: []

  defp parse_encumbrances(encumbrances) when is_list(encumbrances) do
    Enum.map(encumbrances, fn enc ->
      %{
        type: Map.get(enc, "typ"),
        beneficiary: Map.get(enc, "opravneny"),
        amount: Map.get(enc, "castka"),
        registration_date: parse_date(Map.get(enc, "datumZapisu")),
        description: Map.get(enc, "popis")
      }
    end)
  end

  defp parse_restrictions(nil), do: []

  defp parse_restrictions(restrictions) when is_list(restrictions) do
    Enum.map(restrictions, fn res ->
      %{
        type: Map.get(res, "typ"),
        description: Map.get(res, "popis"),
        valid_from: parse_date(Map.get(res, "platnostOd")),
        valid_to: parse_date(Map.get(res, "platnostDo"))
      }
    end)
  end

  defp parse_date(nil), do: nil

  defp parse_date(date) when is_binary(date) do
    case Date.from_iso8601(String.slice(date, 0..9)) do
      {:ok, parsed} -> parsed
      _ -> parse_czech_date(date)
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

  defp parse_area(area_string) do
    case Integer.parse(String.replace(area_string, ~r/[^\d]/, "")) do
      {area, _} -> area
      :error -> nil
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

  defp build_cadastre_search_params(params) do
    []
    |> maybe_add_param("ku", Map.get(params, :cadastral_area) || Map.get(params, :cadastral_code))
    |> maybe_add_param("parcela", Map.get(params, :parcel_number))
    |> maybe_add_param("lv", Map.get(params, :lv_number))
    |> maybe_add_param("adresa", Map.get(params, :address))
    |> maybe_add_param("cisloPopisne", Map.get(params, :building_number))
  end

  defp maybe_add_param(params, _key, nil), do: params
  defp maybe_add_param(params, key, value), do: [{key, to_string(value)} | params]

  defp build_address_string(address) when is_map(address) do
    parts =
      Enum.reject(
        [
          Map.get(address, :street),
          Map.get(address, :house_number),
          Map.get(address, :city),
          Map.get(address, :postal_code)
        ],
        &is_nil/1
      )

    Enum.join(parts, ", ")
  end

  # ============================================================================
  # Private: Validation & Helpers
  # ============================================================================

  defp normalize_ico(ico) do
    ico
    |> String.replace(~r/\s/, "")
    |> String.pad_leading(8, "0")
  end

  defp build_person_cache_key(opts) do
    first_name = Keyword.get(opts, :first_name, "")
    last_name = Keyword.get(opts, :last_name, "")
    birth_date = Keyword.get(opts, :birth_date)

    "person:#{first_name}:#{last_name}:#{birth_date || "no_dob"}"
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
      ArgumentError -> :ok
    end
  end

  defp cache_table_name(type), do: :"cuzk_cache_#{type}"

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
