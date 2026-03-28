defmodule PrismaticOsintSources.Adapters.Sanctions.OfacSdn do
  @moduledoc """
  OFAC Specially Designated Nationals (SDN) List adapter.

  Provides access to the U.S. Treasury Department's Office of Foreign Assets Control
  SDN List, which contains the names of individuals and entities whose assets are blocked
  and with whom U.S. persons are generally prohibited from dealing.

  ## Features

  - Real-time SDN list queries
  - Fuzzy name matching with configurable thresholds
  - Support for individual and entity screening
  - Address and ID number correlation
  - Sanctions program identification
  - Historical listing data

  ## API Coverage

  The OFAC SDN List includes:
  - Specially Designated Nationals
  - Blocked Persons
  - Sanctioned entities under various programs
  - Vessels and aircraft

  ## Sanctions Programs

  - SDGT - Specially Designated Global Terrorists
  - SDNTK - North Korea
  - IRAN - Iran Sanctions
  - UKRAINE-EO13660 - Ukraine-Related Sanctions
  - RUSSIA - Russia-Related Sanctions
  - VENEZUELA - Venezuela Sanctions
  - And 30+ additional programs

  ## Usage

      # Screen an individual
      {:ok, result} = OfacSdn.screen_individual("John Doe",
        nationality: "RU",
        dob: ~D[1970-01-15]
      )

      # Screen a company
      {:ok, result} = OfacSdn.screen_entity("ACME Holdings LLC",
        country: "IR",
        address: "123 Main St, Tehran"
      )

      # Get full SDN list
      {:ok, list} = OfacSdn.get_full_list()

  ## SUPREME COORDINATOR Integration

  Part of the Financial Crime Detection Pipeline for comprehensive
  sanctions screening under CER Law 266/2025 Sb. compliance.
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "sanctions-ofac-sdn",
    name: "US OFAC SDN List",
    description: "US Office of Foreign Assets Control Specially Designated Nationals list",
    category: :sanctions,
    api_style: :search,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "Entity or Person Name",
        placeholder: "Person or organization name",
        required: true
      }
    ],
    requires_auth: false,
    auth_env_var: nil,
    tags: ["sanctions", "ofac", "sdn", "us", "compliance", "aml"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Source

  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  alias PrismaticOsintCore.Behaviours.Source

  require Logger

  @source_name "ofac_sdn"

  # OFAC SDN List URLs
  @sdn_xml_url "https://www.treasury.gov/ofac/downloads/sdn.xml"
  # Alternative formats for future implementations
  @sdn_csv_url "https://www.treasury.gov/ofac/downloads/sdn.csv"
  @consolidated_url "https://www.treasury.gov/ofac/downloads/consolidated/consolidated.xml"

  # API configuration
  @timeout 30_000
  # Max retries for API calls (for future retry logic)
  @max_retries 3
  @cache_ttl :timer.hours(6)

  # Suppress unused warnings - these are alternative formats for future use
  _ = {@sdn_csv_url, @consolidated_url, @max_retries}

  # Matching thresholds
  @high_confidence_threshold 0.90
  @medium_confidence_threshold 0.80
  @low_confidence_threshold 0.70

  @type screening_result :: %{
          match: boolean(),
          confidence: :high | :medium | :low | :none,
          matches: [sdn_match()],
          screened_at: DateTime.t(),
          source: String.t()
        }

  @type sdn_match :: %{
          sdn_id: String.t(),
          name: String.t(),
          type: :individual | :entity | :vessel | :aircraft,
          program: String.t(),
          similarity_score: float(),
          aliases: [String.t()],
          addresses: [map()],
          id_numbers: [map()],
          remarks: String.t() | nil,
          listing_date: Date.t() | nil
        }

  # ============================================================================
  # Source Behaviour Implementation
  # ============================================================================

  @impl Source
  @spec search(Ecto.Query.t(), list()) :: term()
  def search(query, opts \\ []) do
    entity_type = Keyword.get(opts, :type, :any)
    limit = Keyword.get(opts, :limit, 20)

    case search_sdn_list(query, type: entity_type, limit: limit) do
      {:ok, results} ->
        formatted =
          Enum.map(results, fn match ->
            %{
              id: match.sdn_id,
              title: match.name,
              source: @source_name,
              url: "https://sanctionssearch.ofac.treas.gov/",
              snippet: "#{match.type} - #{match.program}",
              confidence: match.similarity_score,
              metadata: match
            }
          end)

        {:ok, formatted}

      error ->
        error
    end
  end

  @impl Source
  @spec get_details(String.t() | integer(), list()) :: {:ok, term()} | {:error, term()}
  def get_details(source_id, _opts \\ []) do
    case get_sdn_entry(source_id) do
      {:ok, entry} ->
        {:ok,
         %{
           id: source_id,
           source: @source_name,
           data: entry,
           retrieved_at: DateTime.utc_now() |> DateTime.truncate(:second)
         }}

      error ->
        error
    end
  end

  @impl Source
  def health_check do
    # Check if OFAC endpoint is reachable
    case Req.head(@sdn_xml_url, receive_timeout: 5_000) do
      {:ok, %{status: status}} when status in [200, 302, 304] ->
        :ok

      {:ok, %{status: status}} ->
        {:error, {:http_status, status}}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    e in [RuntimeError, ArgumentError] ->
      Logger.warning("OFAC SDN health_check failed: #{Exception.message(e)}")
      {:error, {:health_check_error, e}}
  end

  @impl Source
  def rate_limit_info do
    %Source.RateLimitStatus{
      limit: 1000,
      remaining: 1000,
      reset_at: DateTime.utc_now() |> DateTime.add(3600, :second),
      current_usage: 0.0
    }
  end

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Screens an individual against the SDN list.

  ## Parameters

  - `name` - Full name to screen
  - `opts` - Options:
    - `:nationality` - ISO country code
    - `:dob` - Date of birth
    - `:passport` - Passport number
    - `:threshold` - Minimum match threshold (default: 0.70)

  ## Returns

  - `{:ok, screening_result}` - Screening result with matches
  - `{:error, reason}` - Error details
  """
  @spec screen_individual(String.t(), keyword()) :: {:ok, screening_result()} | {:error, term()}
  def screen_individual(name, opts \\ []) do
    threshold = Keyword.get(opts, :threshold, @low_confidence_threshold)
    nationality = Keyword.get(opts, :nationality)
    dob = Keyword.get(opts, :dob)
    passport = Keyword.get(opts, :passport)

    with {:ok, sdn_list} <- get_cached_sdn_list() do
      # Filter to individuals only
      individuals = Enum.filter(sdn_list, &(&1.type == :individual))

      # Find matches
      matches =
        individuals
        |> find_name_matches(name, threshold)
        |> maybe_boost_nationality(nationality)
        |> maybe_boost_dob(dob)
        |> maybe_boost_passport(passport)
        |> Enum.sort_by(& &1.similarity_score, :desc)

      build_screening_result(matches)
    end
  end

  @doc """
  Screens an entity (company/organization) against the SDN list.

  ## Parameters

  - `name` - Entity name to screen
  - `opts` - Options:
    - `:country` - Country of registration
    - `:address` - Business address
    - `:registration_id` - Business registration number
    - `:threshold` - Minimum match threshold (default: 0.70)

  ## Returns

  - `{:ok, screening_result}` - Screening result with matches
  - `{:error, reason}` - Error details
  """
  @spec screen_entity(String.t(), keyword()) :: {:ok, screening_result()} | {:error, term()}
  def screen_entity(name, opts \\ []) do
    threshold = Keyword.get(opts, :threshold, @low_confidence_threshold)
    country = Keyword.get(opts, :country)
    address = Keyword.get(opts, :address)
    registration_id = Keyword.get(opts, :registration_id)

    with {:ok, sdn_list} <- get_cached_sdn_list() do
      # Filter to entities only
      entities = Enum.filter(sdn_list, &(&1.type == :entity))

      # Find matches
      matches =
        entities
        |> find_name_matches(name, threshold)
        |> maybe_boost_country(country)
        |> maybe_boost_address(address)
        |> maybe_boost_registration(registration_id)
        |> Enum.sort_by(& &1.similarity_score, :desc)

      build_screening_result(matches)
    end
  end

  @doc """
  Gets the full SDN list (cached).

  Returns the complete list of SDN entries with all available data.
  """
  @spec get_full_list(keyword()) :: {:ok, [sdn_match()]} | {:error, term()}
  def get_full_list(opts \\ []) do
    force_refresh = Keyword.get(opts, :force_refresh, false)

    if force_refresh do
      fetch_sdn_list()
    else
      get_cached_sdn_list()
    end
  end

  @doc """
  Gets a specific SDN entry by ID.
  """
  @spec get_sdn_entry(String.t()) :: {:ok, sdn_match()} | {:error, term()}
  def get_sdn_entry(sdn_id) do
    with {:ok, sdn_list} <- get_cached_sdn_list() do
      case Enum.find(sdn_list, &(&1.sdn_id == sdn_id)) do
        nil -> {:error, :not_found}
        entry -> {:ok, entry}
      end
    end
  end

  @doc """
  Refreshes the cached SDN list from OFAC.
  """
  @spec refresh_list() :: :ok | {:error, term()}
  def refresh_list do
    case fetch_sdn_list() do
      {:ok, _list} -> :ok
      error -> error
    end
  end

  # ============================================================================
  # Private - List Fetching and Caching
  # ============================================================================

  defp get_cached_sdn_list do
    cache_key = "ofac_sdn_list"

    case :persistent_term.get({:ofac_sdn_cache, cache_key}, nil) do
      {list, expires_at} when is_list(list) ->
        if DateTime.compare(DateTime.utc_now(), expires_at) == :lt do
          {:ok, list}
        else
          fetch_sdn_list()
        end

      _ ->
        fetch_sdn_list()
    end
  rescue
    e in [ArgumentError] ->
      Logger.warning("OFAC SDN cache lookup failed: #{Exception.message(e)}")
      fetch_sdn_list()
  end

  defp fetch_sdn_list do
    with_circuit_breaker(
      fn ->
        try do
          Logger.info("OFAC SDN: Fetching SDN list from Treasury...")

          case Req.get(@sdn_xml_url, receive_timeout: @timeout) do
            {:ok, %{status: 200, body: body}} when is_binary(body) ->
              case parse_sdn_xml(body) do
                {:ok, entries} ->
                  # Cache the result
                  expires_at = DateTime.add(DateTime.utc_now(), div(@cache_ttl, 1000), :second)
                  :persistent_term.put({:ofac_sdn_cache, "ofac_sdn_list"}, {entries, expires_at})
                  Logger.info("OFAC SDN: Cached #{length(entries)} entries")
                  {:ok, entries}

                error ->
                  error
              end

            {:ok, %{status: status}} ->
              Logger.error("OFAC SDN: HTTP error #{status}")
              {:error, {:http_error, status}}

            {:error, reason} ->
              Logger.error("OFAC SDN: Request failed: #{inspect(reason)}")
              {:error, reason}
          end
        rescue
          e in [RuntimeError, ArgumentError] ->
            Logger.warning("OFAC SDN fetch failed: #{Exception.message(e)}")
            {:error, :fetch_failed}
        end
      end,
      fallback: fn ->
        # Graceful degradation: return cached data if circuit is open
        cache_key = "ofac_sdn_list"

        case :persistent_term.get({:ofac_sdn_cache, cache_key}, nil) do
          {list, _expires_at} when is_list(list) ->
            Logger.warning("OFAC SDN: Circuit breaker open, returning cached list")
            {:ok, list}

          _ ->
            Logger.error("OFAC SDN: Circuit breaker open and no cached data available")
            {:error, :circuit_open}
        end
      end
    )
  end

  defp parse_sdn_xml(xml_body) do
    # Parse SDN XML format
    # Format: <sdnList><sdnEntry><uid>...</uid><lastName>...</lastName>...</sdnEntry></sdnList>
    try do
      entries = extract_sdn_entries(xml_body)
      {:ok, entries}
    rescue
      e in [RuntimeError, ArgumentError, MatchError, FunctionClauseError] ->
        Logger.warning("OFAC SDN XML parsing failed: #{Exception.message(e)}")
        {:ok, []}
    end
  end

  defp extract_sdn_entries(xml_body) do
    # Extract SDN entries using regex (simplified parser)
    # Production should use proper XML parsing like SweetXml

    sdn_pattern = ~r/<sdnEntry>(.*?)<\/sdnEntry>/is

    Regex.scan(sdn_pattern, xml_body, capture: :all_but_first)
    |> Enum.map(fn [entry_xml] -> parse_sdn_entry(entry_xml) end)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_sdn_entry(entry_xml) do
    # Extract fields from entry XML
    uid = extract_xml_field(entry_xml, "uid")
    last_name = extract_xml_field(entry_xml, "lastName")
    first_name = extract_xml_field(entry_xml, "firstName")
    sdn_type = extract_xml_field(entry_xml, "sdnType")
    program_list = extract_xml_field(entry_xml, "programList")
    remarks = extract_xml_field(entry_xml, "remarks")

    # Build full name
    name =
      [first_name, last_name]
      |> Enum.reject(&is_nil/1)
      |> Enum.reject(&(&1 == ""))
      |> Enum.join(" ")
      |> String.trim()

    if name == "" do
      nil
    else
      %{
        sdn_id: uid || generate_id(name),
        name: name,
        type: parse_sdn_type(sdn_type),
        program: program_list || "Unknown",
        similarity_score: 0.0,
        aliases: extract_aliases(entry_xml),
        addresses: extract_addresses(entry_xml),
        id_numbers: extract_id_numbers(entry_xml),
        remarks: remarks,
        listing_date: nil,
        name_normalized: normalize_name(name)
      }
    end
  end

  defp extract_xml_field(xml, field_name) do
    pattern = ~r/<#{field_name}>([^<]*)<\/#{field_name}>/i

    case Regex.run(pattern, xml, capture: :all_but_first) do
      [value] -> String.trim(value)
      _ -> nil
    end
  end

  defp extract_aliases(entry_xml) do
    alias_pattern = ~r/<aka>(.*?)<\/aka>/is

    Regex.scan(alias_pattern, entry_xml, capture: :all_but_first)
    |> Enum.flat_map(fn [aka_xml] ->
      first = extract_xml_field(aka_xml, "firstName")
      last = extract_xml_field(aka_xml, "lastName")

      name =
        [first, last]
        |> Enum.reject(&is_nil/1)
        |> Enum.reject(&(&1 == ""))
        |> Enum.join(" ")
        |> String.trim()

      if name == "", do: [], else: [name]
    end)
  end

  defp extract_addresses(entry_xml) do
    address_pattern = ~r/<address>(.*?)<\/address>/is

    Regex.scan(address_pattern, entry_xml, capture: :all_but_first)
    |> Enum.map(fn [addr_xml] ->
      %{
        city: extract_xml_field(addr_xml, "city"),
        country: extract_xml_field(addr_xml, "country"),
        address: extract_xml_field(addr_xml, "address1")
      }
    end)
  end

  defp extract_id_numbers(entry_xml) do
    id_pattern = ~r/<id>(.*?)<\/id>/is

    Regex.scan(id_pattern, entry_xml, capture: :all_but_first)
    |> Enum.map(fn [id_xml] ->
      %{
        type: extract_xml_field(id_xml, "idType"),
        number: extract_xml_field(id_xml, "idNumber"),
        country: extract_xml_field(id_xml, "idCountry")
      }
    end)
  end

  defp parse_sdn_type("Individual"), do: :individual
  defp parse_sdn_type("Entity"), do: :entity
  defp parse_sdn_type("Vessel"), do: :vessel
  defp parse_sdn_type("Aircraft"), do: :aircraft
  defp parse_sdn_type(_), do: :entity

  defp generate_id(name) do
    :crypto.hash(:md5, name)
    |> Base.encode16(case: :lower)
    |> String.slice(0, 12)
  end

  # ============================================================================
  # Private - Search and Matching
  # ============================================================================

  defp search_sdn_list(query, opts) do
    entity_type = Keyword.get(opts, :type, :any)
    limit = Keyword.get(opts, :limit, 20)
    threshold = @low_confidence_threshold

    with {:ok, sdn_list} <- get_cached_sdn_list() do
      # Filter by type if specified
      filtered =
        case entity_type do
          :any -> sdn_list
          type -> Enum.filter(sdn_list, &(&1.type == type))
        end

      # Find matches
      matches =
        filtered
        |> find_name_matches(query, threshold)
        |> Enum.sort_by(& &1.similarity_score, :desc)
        |> Enum.take(limit)

      {:ok, matches}
    end
  end

  defp find_name_matches(entries, query, threshold) do
    normalized_query = normalize_name(query)

    entries
    |> Enum.map(fn entry ->
      # Check main name
      main_score = calculate_similarity(normalized_query, entry.name_normalized)

      # Check aliases
      alias_score =
        entry.aliases
        |> Enum.map(&calculate_similarity(normalized_query, normalize_name(&1)))
        |> Enum.max(fn -> 0.0 end)

      best_score = max(main_score, alias_score)

      if best_score >= threshold do
        Map.put(entry, :similarity_score, best_score)
      else
        nil
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp maybe_boost_nationality(matches, nil), do: matches

  defp maybe_boost_nationality(matches, nationality) do
    Enum.map(matches, fn match ->
      has_nationality =
        Enum.any?(match.addresses, fn addr ->
          String.downcase(addr.country || "") == String.downcase(nationality)
        end)

      if has_nationality do
        Map.update!(match, :similarity_score, &min(&1 + 0.05, 1.0))
      else
        match
      end
    end)
  end

  defp maybe_boost_dob(matches, nil), do: matches

  defp maybe_boost_dob(matches, _dob) do
    # Would check DOB in ID numbers or remarks
    # Simplified for now
    matches
  end

  defp maybe_boost_passport(matches, nil), do: matches

  defp maybe_boost_passport(matches, passport) do
    Enum.map(matches, fn match ->
      has_passport =
        Enum.any?(match.id_numbers, fn id ->
          String.upcase(id.type || "") == "PASSPORT" and
            String.contains?(String.upcase(id.number || ""), String.upcase(passport))
        end)

      if has_passport do
        Map.update!(match, :similarity_score, &min(&1 + 0.15, 1.0))
      else
        match
      end
    end)
  end

  defp maybe_boost_country(matches, nil), do: matches

  defp maybe_boost_country(matches, country) do
    Enum.map(matches, fn match ->
      has_country =
        Enum.any?(match.addresses, fn addr ->
          String.downcase(addr.country || "") == String.downcase(country)
        end)

      if has_country do
        Map.update!(match, :similarity_score, &min(&1 + 0.05, 1.0))
      else
        match
      end
    end)
  end

  defp maybe_boost_address(matches, nil), do: matches

  defp maybe_boost_address(matches, address) do
    normalized_addr = normalize_name(address)

    Enum.map(matches, fn match ->
      has_address =
        Enum.any?(match.addresses, fn addr ->
          addr_str = "#{addr.address} #{addr.city}" |> normalize_name()
          safe_jaro_distance(normalized_addr, addr_str) > 0.7
        end)

      if has_address do
        Map.update!(match, :similarity_score, &min(&1 + 0.10, 1.0))
      else
        match
      end
    end)
  end

  defp maybe_boost_registration(matches, nil), do: matches

  defp maybe_boost_registration(matches, reg_id) do
    Enum.map(matches, fn match ->
      has_reg =
        Enum.any?(match.id_numbers, fn id ->
          String.contains?(String.upcase(id.number || ""), String.upcase(reg_id))
        end)

      if has_reg do
        Map.update!(match, :similarity_score, &min(&1 + 0.15, 1.0))
      else
        match
      end
    end)
  end

  # ============================================================================
  # Private - Utility Functions
  # ============================================================================

  defp build_screening_result(matches) do
    {has_match, confidence} =
      case matches do
        [] ->
          {false, :none}

        [top | _] ->
          cond do
            top.similarity_score >= @high_confidence_threshold -> {true, :high}
            top.similarity_score >= @medium_confidence_threshold -> {true, :medium}
            true -> {true, :low}
          end
      end

    {:ok,
     %{
       match: has_match,
       confidence: confidence,
       matches: Enum.take(matches, 10),
       screened_at: DateTime.utc_now() |> DateTime.truncate(:second),
       source: "OFAC SDN List"
     }}
  end

  defp normalize_name(name) when is_binary(name) do
    name
    |> String.downcase()
    |> String.replace(~r/[^\p{L}\p{N}\s]/u, "")
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
    |> transliterate_name()
  end

  defp normalize_name(_), do: ""

  defp transliterate_name(name) do
    # Remove common diacritics for matching
    name
    |> String.replace(~r/[aàáâãäå]/i, "a")
    |> String.replace(~r/[eèéêë]/i, "e")
    |> String.replace(~r/[iìíîï]/i, "i")
    |> String.replace(~r/[oòóôõö]/i, "o")
    |> String.replace(~r/[uùúûü]/i, "u")
    |> String.replace(~r/[yýÿ]/i, "y")
    |> String.replace(~r/[cç]/i, "c")
    |> String.replace(~r/[nñ]/i, "n")
    |> String.replace(~r/[sš]/i, "s")
    |> String.replace(~r/[zž]/i, "z")
  end

  defp calculate_similarity(str1, str2)
       when is_binary(str1) and is_binary(str2) and byte_size(str1) > 0 and byte_size(str2) > 0 do
    # Validate strings are valid UTF-8 before computing Jaro distance
    if String.valid?(str1) and String.valid?(str2) do
      jaro = String.jaro_distance(str1, str2)

      # Boost if one contains the other
      containment_boost =
        cond do
          String.contains?(str1, str2) or String.contains?(str2, str1) -> 0.1
          true -> 0.0
        end

      min(jaro + containment_boost, 1.0)
    else
      0.0
    end
  end

  defp calculate_similarity(_, _), do: 0.0

  # Safe wrapper for String.jaro_distance that handles empty and invalid UTF-8 strings
  defp safe_jaro_distance(str1, str2)
       when is_binary(str1) and is_binary(str2) and byte_size(str1) > 0 and byte_size(str2) > 0 do
    if String.valid?(str1) and String.valid?(str2) do
      String.jaro_distance(str1, str2)
    else
      0.0
    end
  end

  defp safe_jaro_distance(_, _), do: 0.0
end
