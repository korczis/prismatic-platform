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

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "sanctions-un",
    name: "UN Sanctions List",
    description: "United Nations Security Council consolidated sanctions list",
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
    tags: ["sanctions", "un", "security-council", "compliance", "aml"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Source

  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  alias PrismaticOsintCore.Behaviours.Source

  require Logger

  alias PrismaticOsintSources.Sanctions.NameMatch

  @source_name "un_security_council_sanctions"

  # UN Sanctions List URL
  @sanctions_xml_url "https://scsanctions.un.org/resources/xml/en/consolidated.xml"

  # API configuration
  @timeout 30_000
  @cache_ttl :timer.hours(6)

  # Matching thresholds
  # Confidence is derived from NameMatch.classify/1 now, so the adapter no
  # longer carries its own high/medium bars: two sets of thresholds for the
  # same question is how they drift apart.
  # 0.70 was the old default and is what produced the false positives;
  # kept only as the label boundary for reporting, never as a cutoff.
  # Collection floor. Deliberately unchanged at 0.70: it governs what is
  # *found*, and raising it is what turns a false positive into a silent
  # miss. "Abdul Baradar" against the full listed record scores 0.7101 and
  # "Ivan Sidorov" against a fuller one 0.7652 — both vanish at any higher
  # floor. NameMatch.classify/1 decides how each hit is *reported*.
  @low_confidence_threshold 0.70

  @type screening_result :: %{
          match: boolean(),
          review_required: boolean(),
          candidates: non_neg_integer(),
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
          match_verdict: NameMatch.verdict(),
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
    e in [RuntimeError, ArgumentError] ->
      Logger.warning("UN Sanctions health_check failed: #{Exception.message(e)}")
      {:error, {:health_check_error, e}}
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
    - `:threshold` - Minimum match threshold (default: 0.70 — the
      collection floor. The 0.90 bar is applied as `:match_verdict` on each
      result, not as a cutoff, so near-misses surface instead of vanishing)

  ## Returns

  - `{:ok, screening_result}` - Screening result with matches
  - `{:error, reason}` - Error details
  """
  @spec screen_individual(String.t(), keyword()) :: {:ok, screening_result()} | {:error, term()}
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
    - `:threshold` - Minimum match threshold (default: 0.70 — the
      collection floor. The 0.90 bar is applied as `:match_verdict` on each
      result, not as a cutoff, so near-misses surface instead of vanishing)

  ## Returns

  - `{:ok, screening_result}` - Screening result with matches
  - `{:error, reason}` - Error details
  """
  @spec screen_entity(String.t(), keyword()) :: {:ok, screening_result()} | {:error, term()}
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
    e in [ArgumentError] ->
      Logger.warning("UN Sanctions cache lookup failed: #{Exception.message(e)}")
      fetch_sanctions_list()
  end

  defp fetch_sanctions_list do
    Logger.info("UN Sanctions: Fetching sanctions list...")

    with_circuit_breaker(
      fn ->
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
      end,
      fallback: fn -> {:error, :circuit_open} end
    )
  rescue
    e in [RuntimeError, ArgumentError] ->
      Logger.warning("UN Sanctions fetch failed: #{Exception.message(e)}")
      {:error, :fetch_failed}
  end

  # A failed parse must NOT degrade to an empty list.
  #
  # This module answers "is this party sanctioned?". An empty list is a
  # meaningful answer here — it means "no match, screening clean" — so
  # returning {:ok, []} when the parser blew up manufactures a clean bill of
  # health out of a bug, and it gets cached for six hours on top of that.
  # Failure to screen and screening clean are different outcomes and callers
  # have to be able to tell them apart. Same reasoning as ofac_sdn.ex; this
  # adapter was left behind when that one was fixed.
  #
  # A zero-entry parse of a syntactically fine document is treated the same
  # way: the published list is never empty, so zero means the format moved.
  defp parse_sanctions_xml(xml_body) do
    case extract_sanctions_entries(xml_body) do
      [] ->
        Logger.error("UN Sanctions: parsed 0 entries from #{byte_size(xml_body)} bytes")
        {:error, {:parse_failed, :no_entries}}

      entries ->
        {:ok, entries}
    end
  rescue
    e in [RuntimeError, ArgumentError, MatchError, FunctionClauseError] ->
      Logger.error("UN Sanctions XML parsing failed: #{Exception.message(e)}")
      {:error, {:parse_failed, Exception.message(e)}}
  end

  defp extract_sanctions_entries(xml_body) do
    # UN format uses <INDIVIDUAL> and <ENTITY> elements
    individual_pattern = ~r{<INDIVIDUAL>(.*?)</INDIVIDUAL>}is
    entity_pattern = ~r{<ENTITY>(.*?)</ENTITY>}is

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
        match_verdict: :no_match,
        aliases: extract_aliases(entry_xml),
        nationalities: extract_nationalities(entry_xml),
        addresses: extract_addresses(entry_xml),
        dates_of_birth: extract_dobs(entry_xml),
        places_of_birth: extract_pobs(entry_xml),
        documents: extract_documents(entry_xml),
        listing_date: extract_listing_date(entry_xml),
        comments: extract_xml_content(entry_xml, "COMMENTS1"),
        name_normalized: NameMatch.normalize(name)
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
        match_verdict: :no_match,
        aliases: extract_aliases(entry_xml),
        nationalities: [],
        addresses: extract_addresses(entry_xml),
        dates_of_birth: [],
        places_of_birth: [],
        documents: extract_documents(entry_xml),
        listing_date: extract_listing_date(entry_xml),
        comments: extract_xml_content(entry_xml, "COMMENTS1"),
        name_normalized: NameMatch.normalize(name)
      }
    end
  end

  defp extract_xml_content(xml, tag) do
    pattern = ~r|<#{tag}[^>]*>([^<]*)</#{tag}>|i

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
    alias_pattern = ~r{<INDIVIDUAL_ALIAS[^>]*>(.*?)</INDIVIDUAL_ALIAS>}is
    entity_alias_pattern = ~r{<ENTITY_ALIAS[^>]*>(.*?)</ENTITY_ALIAS>}is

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
    pattern = ~r{<NATIONALITY[^>]*>.*?<VALUE>([^<]*)</VALUE>.*?</NATIONALITY>}is

    Regex.scan(pattern, entry_xml, capture: :all_but_first)
    |> Enum.map(fn [nat] -> String.trim(nat) end)
    |> Enum.reject(&(&1 == ""))
  end

  defp extract_addresses(entry_xml) do
    pattern = ~r{<INDIVIDUAL_ADDRESS[^>]*>(.*?)</INDIVIDUAL_ADDRESS>}is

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
    pattern = ~r{<INDIVIDUAL_DATE_OF_BIRTH[^>]*>(.*?)</INDIVIDUAL_DATE_OF_BIRTH>}is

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
    pattern = ~r{<INDIVIDUAL_PLACE_OF_BIRTH[^>]*>(.*?)</INDIVIDUAL_PLACE_OF_BIRTH>}is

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
    pattern = ~r{<INDIVIDUAL_DOCUMENT[^>]*>(.*?)</INDIVIDUAL_DOCUMENT>}is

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

  # Scoring, normalization and the entity-type guard live in
  # PrismaticOsintSources.Sanctions.NameMatch so OFAC, UN and EU cannot drift
  # apart - each previously carried its own copy of this matcher, and the same
  # false-positive defect with it.
  # NameMatch.score/2 scores, and NameMatch.classify/1 grades every surviving
  # entry into `:match_verdict`. Both halves are needed and they are one change:
  #
  # Raising the collection floor to NameMatch.default_threshold/0 (0.90) on its
  # own kills the "GMR GAS" false positive but drops partial names that 0.70
  # catches ("Ivan Sidorov" against a fuller record) — it trades false positives
  # for silent misses, the worse failure in screening. So the floor stays at
  # 0.70 and nothing vanishes; the 0.90 bar is expressed as a verdict instead.
  #
  # Measured against this matcher: "abdul baradar" scores 0.7101 against the
  # full listed record and 0.8178 against a shorter form of it, "ivan sidorov"
  # 0.7652 against a fuller one. All three sit below NameMatch.review_threshold/0,
  # so a review band does not rescue them — only leaving the floor at 0.70 does.
  # The band (0.82 to 0.90) catches transliteration variants instead:
  # jaro("mohammed","muhammad") is 0.8333.
  #
  # `:match_verdict` is the caller's contract:
  #   :match  — at or above 0.90, auto-reportable
  #   :review — 0.82..0.90, a person must judge it; transliteration variants
  #             ("mohammed"/"muhammad") live here and must never be reported
  #             as a match, nor silently dropped
  #   :no_match — below 0.82, retained only because the 0.70 floor collected it
  defp find_name_matches(entries, query, threshold) do
    normalized_query = NameMatch.normalize(query)

    entries
    |> Enum.map(fn entry ->
      if NameMatch.compatible?(query, entry.type) do
        main_score = NameMatch.score(normalized_query, entry.name_normalized)

        alias_score =
          entry.aliases
          |> Enum.map(&NameMatch.score(normalized_query, NameMatch.normalize(&1)))
          |> Enum.max(fn -> 0.0 end)

        best_score = max(main_score, alias_score)

        if best_score >= threshold do
          # :match_verdict is set from the pre-boost score here; every
          # maybe_boost_* below that moves :similarity_score also calls
          # reclassify/1, so the grade never goes stale relative to the score
          # it was computed from.
          entry
          |> Map.put(:similarity_score, best_score)
          |> Map.put(:match_verdict, NameMatch.classify(best_score))
        end
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  # Any boost that moves :similarity_score must move :match_verdict with it,
  # otherwise a boosted entry keeps the grade it earned before the boost and the
  # 0.90 bar silently stops applying to exactly the entries corroborated by a
  # second signal.
  defp reclassify(%{similarity_score: score} = match),
    do: Map.put(match, :match_verdict, NameMatch.classify(score))

  defp maybe_boost_nationality(matches, nil), do: matches

  defp maybe_boost_nationality(matches, nationality) do
    Enum.map(matches, fn match ->
      has_nationality =
        Enum.any?(match.nationalities, fn nat ->
          String.downcase(nat) == String.downcase(nationality)
        end)

      if has_nationality do
        match |> Map.update!(:similarity_score, &min(&1 + 0.05, 1.0)) |> reclassify()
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
        match |> Map.update!(:similarity_score, &min(&1 + 0.10, 1.0)) |> reclassify()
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
        match |> Map.update!(:similarity_score, &min(&1 + 0.05, 1.0)) |> reclassify()
      else
        match
      end
    end)
  end

  # ============================================================================
  # Private - Utility Functions
  # ============================================================================

  # Screening reports three outcomes, not two, and collection is separate from
  # reporting.
  #
  # NameMatch.default_threshold/0 (0.90) is the auto-report bar: above it a hit
  # is a match without a human in the loop. Between review_threshold/0 (0.82)
  # and that bar sits the transliteration band — jaro("mohammed","muhammad") is
  # 0.8333 — which is surfaced for a person to judge. Everything collected
  # below 0.82 is still returned, marked :low, never as a match.
  #
  # Nothing is dropped that the old 0.70 bar found. That matters because the
  # partial names this change was meant to protect score below the review
  # floor, not inside it: measured, "abdul baradar" is 0.7101 against the full
  # listed record and "ivan sidorov" 0.7652 against a fuller one. Raising the
  # collection floor to 0.82 would have deleted exactly those — trading a
  # false-positive problem for a silent miss, the worse failure in screening.
  defp build_screening_result(matches) do
    # `match` is the field a caller reads first, so it must mean the strong
    # thing: at least one hit NameMatch grades :match, i.e. auto-reportable.
    # Keying it off the 0.70 collection floor - as it did - meant any loose
    # near-name came back as `match: true`, which is the false-positive class
    # this module exists to remove.
    #
    # The two weaker bands are not folded into that boolean, because doing so
    # would hide them: they get their own fields. `matches` still carries
    # everything collected above the floor, so nothing is dropped and a partial
    # name ("Ivan Sidorov" against a fuller record, ~0.75) is still visible -
    # it simply is not asserted to be a match.
    verdicts = Enum.map(matches, & &1.match_verdict)
    auto_reportable = Enum.any?(verdicts, &(&1 == :match))
    needs_review = Enum.any?(verdicts, &(&1 == :review))

    confidence =
      cond do
        auto_reportable -> :high
        needs_review -> :medium
        matches != [] -> :low
        true -> :none
      end

    {:ok,
     %{
       match: auto_reportable,
       review_required: needs_review,
       candidates: length(matches),
       confidence: confidence,
       matches: Enum.take(matches, 10),
       screened_at: DateTime.utc_now() |> DateTime.truncate(:second),
       source: "UN Security Council Sanctions"
     }}
  end
end
