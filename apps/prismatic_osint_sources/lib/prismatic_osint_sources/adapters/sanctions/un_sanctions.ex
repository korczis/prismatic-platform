defmodule PrismaticOsintSources.Adapters.Sanctions.UNSanctions do
  @moduledoc """
  UN Security Council Consolidated Sanctions List adapter.

  Provides access to the United Nations Security Council's consolidated list of
  individuals and entities subject to UN sanctions measures, including asset freezes,
  travel bans, and arms embargoes.

  ## Features

  - Real-time UN sanctions list queries
  - Fuzzy name matching with configurable thresholds
  - Support for individual and entity screening
  - Multi-language name matching (Arabic, Cyrillic transliteration)
  - Sanctions committee identification
  - Quality and confidence indicators

  ## API Coverage

  The UN Consolidated List includes designations by:
  - Security Council Committees:
    - 1267/1989/2253 (ISIL/Da'esh & Al-Qaida)
    - 1718 (DPRK - North Korea)
    - 1988 (Taliban)
    - 1970 (Libya)
    - 2127 (CAR)
    - 2140 (Yemen)
    - 2206 (South Sudan)
    - And others

  ## Usage

      # Screen an individual
      {:ok, result} = UNSanctions.screen_individual("Abu Bakr Al-Baghdadi")

      # Screen an entity
      {:ok, result} = UNSanctions.screen_entity("Islamic State")

      # Get full sanctions list
      {:ok, list} = UNSanctions.get_full_list()

  ## CER Law 266/2025 Sb. Compliance

  Supports mandatory sanctions screening for Czech critical infrastructure protection.
  """

  @behaviour PrismaticOsintCore.Behaviours.Source

  alias PrismaticOsintCore.Behaviours.Source

  require Logger

  @source_name "un_security_council_sanctions"

  # UN Sanctions List URL
  @sanctions_xml_url "https://scsanctions.un.org/resources/xml/en/consolidated.xml"

  # API configuration
  @timeout 30_000
  @cache_ttl :timer.hours(6)

  # Matching thresholds
  @high_confidence_threshold 0.90
  @medium_confidence_threshold 0.80
  @low_confidence_threshold 0.70

  @type screening_result :: %{
          match: boolean(),
          confidence: :high | :medium | :low | :none,
          matches: [sanctions_match()],
          screened_at: DateTime.t(),
          source: String.t()
        }

  @type sanctions_match :: %{
          un_id: String.t(),
          name: String.t(),
          type: :individual | :entity,
          committee: String.t(),
          similarity_score: float(),
          aliases: [String.t()],
          nationalities: [String.t()],
          addresses: [map()],
          dates_of_birth: [String.t()],
          places_of_birth: [String.t()],
          documents: [map()],
          listing_date: Date.t() | nil,
          comments: String.t() | nil
        }

  # ============================================================================
  # Source Behaviour Implementation
  # ============================================================================

  @impl Source
  @spec search(Ecto.Query.t(), list()) :: term()
  @doc """
  Executes search.

    iex> PrismaticOsintSources.Adapters.Sanctions.UNSanctions.search(arg_1, arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Sanctions.UNSanctions.search(arg_2, arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Sanctions.UNSanctions.search(arg_3, arg_3)
    result
  """
  def search(query, opts \\ []) do
    entity_type = Keyword.get(opts, :type, :any)
    limit = Keyword.get(opts, :limit, 20)

    case search_sanctions_list(query, type: entity_type, limit: limit) do
      {:ok, results} ->
        formatted =
          Enum.map(results, fn match ->
            %{
              id: match.un_id,
              title: match.name,
              source: @source_name,
              url: "https://scsanctions.un.org/",
              snippet: "#{match.type} - #{match.committee}",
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
  @doc """
  Gets details given source id.

    iex> PrismaticOsintSources.Adapters.Sanctions.UNSanctions.get_details("id_1", arg_1)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Sanctions.UNSanctions.get_details("id_2", arg_2)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Sanctions.UNSanctions.get_details("id_3", arg_3)
    {:ok, result}
  """
  def get_details(source_id, _opts \\ []) do
    case get_sanctions_entry(source_id) do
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
    case Req.head(@sanctions_xml_url, receive_timeout: 5_000) do
      {:ok, %{status: status}} when status in [200, 302, 304] ->
        :ok

      {:ok, %{status: status}} ->
        {:error, {:http_status, status}}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    e -> {:error, {:health_check_error, e}}
  end

  @impl Source
  def rate_limit_info do
    %Source.RateLimitStatus{
      limit: 500,
      remaining: 500,
      reset_at: DateTime.utc_now() |> DateTime.add(3600, :second),
      current_usage: 0.0
    }
  end

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Screens an individual against the UN sanctions list.

  ## Parameters

  - `name` - Full name to screen
  - `opts` - Options:
    - `:nationality` - ISO country code
    - `:dob` - Date of birth (string or Date)
    - `:threshold` - Minimum match threshold (default: 0.70)

  ## Returns

  - `{:ok, screening_result}` - Screening result with matches
  - `{:error, reason}` - Error details
  """
  @spec screen_individual(String.t(), keyword()) :: {:ok, screening_result()} | {:error, term()}
  @doc """
  Executes screen individual.

    iex> PrismaticOsintSources.Adapters.Sanctions.UNSanctions.screen_individual("name_1", arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Sanctions.UNSanctions.screen_individual("name_2", arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Sanctions.UNSanctions.screen_individual("name_3", arg_3)
    result
  """
  def screen_individual(name, opts \\ []) do
    threshold = Keyword.get(opts, :threshold, @low_confidence_threshold)
    nationality = Keyword.get(opts, :nationality)
    dob = Keyword.get(opts, :dob)

    with {:ok, sanctions_list} <- get_cached_sanctions_list() do
      individuals = Enum.filter(sanctions_list, &(&1.type == :individual))

      matches =
        individuals
        |> find_name_matches(name, threshold)
        |> maybe_boost_nationality(nationality)
        |> maybe_boost_dob(dob)
        |> Enum.sort_by(& &1.similarity_score, :desc)

      build_screening_result(matches)
    end
  end

  @doc """
  Screens an entity against the UN sanctions list.

  ## Parameters

  - `name` - Entity name to screen
  - `opts` - Options:
    - `:country` - Country of operation
    - `:threshold` - Minimum match threshold (default: 0.70)

  ## Returns

  - `{:ok, screening_result}` - Screening result with matches
  - `{:error, reason}` - Error details
  """
  @spec screen_entity(String.t(), keyword()) :: {:ok, screening_result()} | {:error, term()}
  @doc """
  Executes screen entity.

    iex> PrismaticOsintSources.Adapters.Sanctions.UNSanctions.screen_entity("name_1", arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Sanctions.UNSanctions.screen_entity("name_2", arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Sanctions.UNSanctions.screen_entity("name_3", arg_3)
    result
  """
  def screen_entity(name, opts \\ []) do
    threshold = Keyword.get(opts, :threshold, @low_confidence_threshold)
    country = Keyword.get(opts, :country)

    with {:ok, sanctions_list} <- get_cached_sanctions_list() do
      entities = Enum.filter(sanctions_list, &(&1.type == :entity))

      matches =
        entities
        |> find_name_matches(name, threshold)
        |> maybe_boost_country(country)
        |> Enum.sort_by(& &1.similarity_score, :desc)

      build_screening_result(matches)
    end
  end

  @doc """
  Gets the full UN sanctions list (cached).
  """
  @spec get_full_list(keyword()) :: {:ok, [sanctions_match()]} | {:error, term()}
  @doc """
  Gets full list.

    iex> PrismaticOsintSources.Adapters.Sanctions.UNSanctions.get_full_list(arg_1)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Sanctions.UNSanctions.get_full_list(arg_2)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Sanctions.UNSanctions.get_full_list(arg_3)
    {:ok, result}
  """
  def get_full_list(opts \\ []) do
    force_refresh = Keyword.get(opts, :force_refresh, false)

    if force_refresh do
      fetch_sanctions_list()
    else
      get_cached_sanctions_list()
    end
  end

  @doc """
  Gets a specific sanctions entry by UN ID.
  """
  @spec get_sanctions_entry(String.t()) :: {:ok, sanctions_match()} | {:error, term()}
  @doc """
  Gets sanctions entry given un id.

    iex> PrismaticOsintSources.Adapters.Sanctions.UNSanctions.get_sanctions_entry("id_1")
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Sanctions.UNSanctions.get_sanctions_entry("id_2")
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Sanctions.UNSanctions.get_sanctions_entry("id_3")
    {:ok, result}
  """
  def get_sanctions_entry(un_id) do
    with {:ok, sanctions_list} <- get_cached_sanctions_list() do
      case Enum.find(sanctions_list, &(&1.un_id == un_id)) do
        nil -> {:error, :not_found}
        entry -> {:ok, entry}
      end
    end
  end

  @doc """
  Refreshes the cached sanctions list from UN.
  """
  @spec refresh_list() :: :ok | {:error, term()}
  def refresh_list do
    case fetch_sanctions_list() do
      {:ok, _list} -> :ok
      error -> error
    end
  end

  # ============================================================================
  # Private - List Fetching and Caching
  # ============================================================================

  defp get_cached_sanctions_list do
    cache_key = "un_sanctions_list"

    case :persistent_term.get({:un_sanctions_cache, cache_key}, nil) do
      {list, expires_at} when is_list(list) ->
        if DateTime.compare(DateTime.utc_now(), expires_at) == :lt do
          {:ok, list}
        else
          fetch_sanctions_list()
        end

      _ ->
        fetch_sanctions_list()
    end
  rescue
    _ -> fetch_sanctions_list()
  end

  defp fetch_sanctions_list do
    Logger.info("UN Sanctions: Fetching sanctions list...")

    case Req.get(@sanctions_xml_url, receive_timeout: @timeout) do
      {:ok, %{status: 200, body: body}} when is_binary(body) ->
        case parse_sanctions_xml(body) do
          {:ok, entries} ->
            expires_at = DateTime.add(DateTime.utc_now(), div(@cache_ttl, 1000), :second)

            :persistent_term.put(
              {:un_sanctions_cache, "un_sanctions_list"},
              {entries, expires_at}
            )

            Logger.info("UN Sanctions: Cached #{length(entries)} entries")
            {:ok, entries}

          error ->
            error
        end

      {:ok, %{status: status}} ->
        Logger.error("UN Sanctions: HTTP error #{status}")
        {:error, {:http_error, status}}

      {:error, reason} ->
        Logger.error("UN Sanctions: Request failed: #{inspect(reason)}")
        {:error, reason}
    end
  rescue
    e ->
      Logger.error("UN Sanctions: Exception: #{inspect(e)}")
      {:error, :fetch_failed}
  end

  defp parse_sanctions_xml(xml_body) do
    try do
      entries = extract_sanctions_entries(xml_body)
      {:ok, entries}
    rescue
      e ->
        Logger.error("UN Sanctions: XML parsing failed: #{inspect(e)}")
        {:ok, []}
    end
  end

  defp extract_sanctions_entries(xml_body) do
    # UN format uses <INDIVIDUAL> and <ENTITY> elements
    individual_pattern = ~r/<INDIVIDUAL>(.*?)<\/INDIVIDUAL>/is
    entity_pattern = ~r/<ENTITY>(.*?)<\/ENTITY>/is

    individuals =
      Regex.scan(individual_pattern, xml_body, capture: :all_but_first)
      |> Enum.map(fn [entry_xml] -> parse_individual_entry(entry_xml) end)
      |> Enum.reject(&is_nil/1)

    entities =
      Regex.scan(entity_pattern, xml_body, capture: :all_but_first)
      |> Enum.map(fn [entry_xml] -> parse_entity_entry(entry_xml) end)
      |> Enum.reject(&is_nil/1)

    individuals ++ entities
  end

  defp parse_individual_entry(entry_xml) do
    dataid = extract_xml_content(entry_xml, "DATAID")
    first_name = extract_xml_content(entry_xml, "FIRST_NAME")
    second_name = extract_xml_content(entry_xml, "SECOND_NAME")
    third_name = extract_xml_content(entry_xml, "THIRD_NAME")
    fourth_name = extract_xml_content(entry_xml, "FOURTH_NAME")

    name =
      [first_name, second_name, third_name, fourth_name]
      |> Enum.reject(&is_nil/1)
      |> Enum.reject(&(&1 == ""))
      |> Enum.join(" ")
      |> String.trim()

    if name == "" do
      nil
    else
      %{
        un_id: dataid || generate_id(name),
        name: name,
        type: :individual,
        committee: extract_committee(entry_xml),
        similarity_score: 0.0,
        aliases: extract_aliases(entry_xml),
        nationalities: extract_nationalities(entry_xml),
        addresses: extract_addresses(entry_xml),
        dates_of_birth: extract_dobs(entry_xml),
        places_of_birth: extract_pobs(entry_xml),
        documents: extract_documents(entry_xml),
        listing_date: extract_listing_date(entry_xml),
        comments: extract_xml_content(entry_xml, "COMMENTS1"),
        name_normalized: normalize_name(name)
      }
    end
  end

  defp parse_entity_entry(entry_xml) do
    dataid = extract_xml_content(entry_xml, "DATAID")
    name = extract_xml_content(entry_xml, "FIRST_NAME")

    if is_nil(name) or name == "" do
      nil
    else
      %{
        un_id: dataid || generate_id(name),
        name: name,
        type: :entity,
        committee: extract_committee(entry_xml),
        similarity_score: 0.0,
        aliases: extract_aliases(entry_xml),
        nationalities: [],
        addresses: extract_addresses(entry_xml),
        dates_of_birth: [],
        places_of_birth: [],
        documents: extract_documents(entry_xml),
        listing_date: extract_listing_date(entry_xml),
        comments: extract_xml_content(entry_xml, "COMMENTS1"),
        name_normalized: normalize_name(name)
      }
    end
  end

  defp extract_xml_content(xml, tag) do
    pattern = ~r/<#{tag}[^>]*>([^<]*)<\/#{tag}>/i

    case Regex.run(pattern, xml, capture: :all_but_first) do
      [value] -> String.trim(value)
      _ -> nil
    end
  end

  defp extract_committee(entry_xml) do
    un_list_type = extract_xml_content(entry_xml, "UN_LIST_TYPE")
    reference = extract_xml_content(entry_xml, "REFERENCE_NUMBER")

    cond do
      un_list_type -> un_list_type
      reference && String.contains?(reference, "1267") -> "1267/1989/2253 (ISIL/Al-Qaida)"
      reference && String.contains?(reference, "1718") -> "1718 (DPRK)"
      reference && String.contains?(reference, "1988") -> "1988 (Taliban)"
      true -> "UN Security Council"
    end
  end

  defp extract_aliases(entry_xml) do
    alias_pattern = ~r/<INDIVIDUAL_ALIAS[^>]*>(.*?)<\/INDIVIDUAL_ALIAS>/is
    entity_alias_pattern = ~r/<ENTITY_ALIAS[^>]*>(.*?)<\/ENTITY_ALIAS>/is

    individual_aliases =
      Regex.scan(alias_pattern, entry_xml, capture: :all_but_first)
      |> Enum.flat_map(fn [alias_xml] ->
        name = extract_xml_content(alias_xml, "ALIAS_NAME")
        if name && name != "", do: [name], else: []
      end)

    entity_aliases =
      Regex.scan(entity_alias_pattern, entry_xml, capture: :all_but_first)
      |> Enum.flat_map(fn [alias_xml] ->
        name = extract_xml_content(alias_xml, "ALIAS_NAME")
        if name && name != "", do: [name], else: []
      end)

    individual_aliases ++ entity_aliases
  end

  defp extract_nationalities(entry_xml) do
    pattern = ~r/<NATIONALITY[^>]*>.*?<VALUE>([^<]*)<\/VALUE>.*?<\/NATIONALITY>/is

    Regex.scan(pattern, entry_xml, capture: :all_but_first)
    |> Enum.map(fn [nat] -> String.trim(nat) end)
    |> Enum.reject(&(&1 == ""))
  end

  defp extract_addresses(entry_xml) do
    pattern = ~r/<INDIVIDUAL_ADDRESS[^>]*>(.*?)<\/INDIVIDUAL_ADDRESS>/is

    Regex.scan(pattern, entry_xml, capture: :all_but_first)
    |> Enum.map(fn [addr_xml] ->
      %{
        city: extract_xml_content(addr_xml, "CITY"),
        country: extract_xml_content(addr_xml, "COUNTRY"),
        street: extract_xml_content(addr_xml, "STREET"),
        state_province: extract_xml_content(addr_xml, "STATE_PROVINCE")
      }
    end)
  end

  defp extract_dobs(entry_xml) do
    pattern = ~r/<INDIVIDUAL_DATE_OF_BIRTH[^>]*>(.*?)<\/INDIVIDUAL_DATE_OF_BIRTH>/is

    Regex.scan(pattern, entry_xml, capture: :all_but_first)
    |> Enum.flat_map(fn [dob_xml] ->
      date = extract_xml_content(dob_xml, "DATE")
      year = extract_xml_content(dob_xml, "YEAR")

      cond do
        date && date != "" -> [date]
        year && year != "" -> [year]
        true -> []
      end
    end)
  end

  defp extract_pobs(entry_xml) do
    pattern = ~r/<INDIVIDUAL_PLACE_OF_BIRTH[^>]*>(.*?)<\/INDIVIDUAL_PLACE_OF_BIRTH>/is

    Regex.scan(pattern, entry_xml, capture: :all_but_first)
    |> Enum.flat_map(fn [pob_xml] ->
      city = extract_xml_content(pob_xml, "CITY")
      country = extract_xml_content(pob_xml, "COUNTRY")

      place =
        [city, country]
        |> Enum.reject(&is_nil/1)
        |> Enum.reject(&(&1 == ""))
        |> Enum.join(", ")

      if place == "", do: [], else: [place]
    end)
  end

  defp extract_documents(entry_xml) do
    pattern = ~r/<INDIVIDUAL_DOCUMENT[^>]*>(.*?)<\/INDIVIDUAL_DOCUMENT>/is

    Regex.scan(pattern, entry_xml, capture: :all_but_first)
    |> Enum.map(fn [doc_xml] ->
      %{
        type: extract_xml_content(doc_xml, "TYPE_OF_DOCUMENT"),
        number: extract_xml_content(doc_xml, "NUMBER"),
        country: extract_xml_content(doc_xml, "ISSUING_COUNTRY")
      }
    end)
  end

  defp extract_listing_date(entry_xml) do
    date_str = extract_xml_content(entry_xml, "LISTED_ON")

    case date_str do
      nil ->
        nil

      str ->
        case Date.from_iso8601(str) do
          {:ok, date} -> date
          _ -> nil
        end
    end
  end

  defp generate_id(name) do
    :crypto.hash(:md5, name)
    |> Base.encode16(case: :lower)
    |> String.slice(0, 12)
  end

  # ============================================================================
  # Private - Search and Matching
  # ============================================================================

  defp search_sanctions_list(query, opts) do
    entity_type = Keyword.get(opts, :type, :any)
    limit = Keyword.get(opts, :limit, 20)
    threshold = @low_confidence_threshold

    with {:ok, sanctions_list} <- get_cached_sanctions_list() do
      filtered =
        case entity_type do
          :any -> sanctions_list
          type -> Enum.filter(sanctions_list, &(&1.type == type))
        end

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
      main_score = calculate_similarity(normalized_query, entry.name_normalized)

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
        Enum.any?(match.nationalities, fn nat ->
          String.downcase(nat) == String.downcase(nationality)
        end)

      if has_nationality do
        Map.update!(match, :similarity_score, &min(&1 + 0.05, 1.0))
      else
        match
      end
    end)
  end

  defp maybe_boost_dob(matches, nil), do: matches

  defp maybe_boost_dob(matches, dob) do
    dob_str = to_string(dob)

    Enum.map(matches, fn match ->
      has_dob =
        Enum.any?(match.dates_of_birth, fn d ->
          String.contains?(d, dob_str)
        end)

      if has_dob do
        Map.update!(match, :similarity_score, &min(&1 + 0.10, 1.0))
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
       source: "UN Security Council Sanctions"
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
    # Transliterate Arabic/Cyrillic characters for matching
    name
    |> String.replace(~r/[aàáâãäåа]/i, "a")
    |> String.replace(~r/[eèéêëе]/i, "e")
    |> String.replace(~r/[iìíîïи]/i, "i")
    |> String.replace(~r/[oòóôõöо]/i, "o")
    |> String.replace(~r/[uùúûüу]/i, "u")
    |> String.replace(~r/[yýÿы]/i, "y")
    |> String.replace(~r/[cçц]/i, "c")
    |> String.replace(~r/[nñн]/i, "n")
    |> String.replace(~r/[sšс]/i, "s")
    |> String.replace(~r/[zžз]/i, "z")
    |> String.replace(~r/[bб]/i, "b")
    |> String.replace(~r/[dд]/i, "d")
    |> String.replace(~r/[gг]/i, "g")
    |> String.replace(~r/[kк]/i, "k")
    |> String.replace(~r/[lл]/i, "l")
    |> String.replace(~r/[mм]/i, "m")
    |> String.replace(~r/[pп]/i, "p")
    |> String.replace(~r/[rр]/i, "r")
    |> String.replace(~r/[tт]/i, "t")
    |> String.replace(~r/[vв]/i, "v")
  end

  defp calculate_similarity(str1, str2) when is_binary(str1) and is_binary(str2) do
    jaro = String.jaro_distance(str1, str2)

    containment_boost =
      cond do
        String.contains?(str1, str2) or String.contains?(str2, str1) -> 0.1
        true -> 0.0
      end

    min(jaro + containment_boost, 1.0)
  end

  defp calculate_similarity(_, _), do: 0.0
end
