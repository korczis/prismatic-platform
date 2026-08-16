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

  alias PrismaticOsintSources.Sanctions.NameMatch

  @source_name "ofac_sdn"

  # OFAC SDN List URLs
  # OFAC retired the `treasury.gov/ofac/downloads/*` paths: they now answer 302
  # to the sanctions list service below, which itself answers 302 to a
  # per-request signed S3 URL valid for one hour. Following two redirects to
  # pull 28 MB never finished inside the old 30s budget, which is why this
  # adapter measured as a timeout rather than as a moved endpoint.
  #
  # Verified 2026-08-01: 28,779,134 bytes, 19,181 <sdnEntry> records,
  # Publish_Date 07/30/2026, ~12s on a warm connection.
  #
  # The signed URL must never be cached - only the parsed entries are.
  @sdn_xml_url "https://sanctionslistservice.ofac.treas.gov/api/PublicationPreview/exports/SDN.XML"
  # Alternative formats for future implementations
  @sdn_csv_url "https://www.treasury.gov/ofac/downloads/sdn.csv"
  @consolidated_url "https://www.treasury.gov/ofac/downloads/consolidated/consolidated.xml"

  # API configuration
  @timeout 30_000
  # Full SDN list is ~28 MB behind two redirects; measured ~12s warm.
  @list_download_timeout 180_000
  # Max retries for API calls (for future retry logic)
  @max_retries 3
  @cache_ttl :timer.hours(6)

  # Suppress unused warnings - these are alternative formats for future use
  _ = {@sdn_csv_url, @consolidated_url, @max_retries, @timeout}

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
          match_verdict: NameMatch.verdict(),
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
    - `:threshold` - Minimum match threshold (default: 0.70 — the NameMatch
      bar is deliberately not adopted yet, see find_name_matches/3)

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
    - `:threshold` - Minimum match threshold (default: 0.70 — the NameMatch
      bar is deliberately not adopted yet, see find_name_matches/3)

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

          # @timeout stays the budget for ordinary calls; the full-list pull is
          # a 28 MB transfer and gets its own, larger one.
          case Req.get(@sdn_xml_url,
                 receive_timeout: @list_download_timeout,
                 redirect: true,
                 max_redirects: 3
               ) do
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
      # The circuit breaker's own call timeout defaults to 5s and takes
      # precedence over Req's receive_timeout, so without this the 28 MB pull
      # could never complete no matter how generous the HTTP budget was.
      timeout: @list_download_timeout,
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

  # A failed parse must NOT degrade to an empty list.
  #
  # This module answers "is this party sanctioned?". An empty list is a
  # meaningful answer here - it means "no match, screening clean" - so
  # returning {:ok, []} when the parser blew up manufactures a clean bill of
  # health out of a bug, and it gets cached for six hours on top of that.
  # Failure to screen and screening clean are different outcomes and callers
  # have to be able to tell them apart.
  #
  # A zero-entry parse of a syntactically fine document is treated the same
  # way: the real list has ~19k records, so zero means the format moved, not
  # that OFAC sanctions nobody.
  defp parse_sdn_xml(xml_body) do
    case extract_sdn_entries(xml_body) do
      [] ->
        Logger.error("OFAC SDN: parsed 0 entries from #{byte_size(xml_body)} bytes")
        {:error, {:parse_failed, :no_entries}}

      entries ->
        {:ok, entries}
    end
  rescue
    e in [RuntimeError, ArgumentError, MatchError, FunctionClauseError] ->
      Logger.error("OFAC SDN XML parsing failed: #{Exception.message(e)}")
      {:error, {:parse_failed, Exception.message(e)}}
  end

  defp extract_sdn_entries(xml_body) do
    # Extract SDN entries using regex (simplified parser)
    # Production should use proper XML parsing like SweetXml

    sdn_pattern = ~r{<sdnEntry>(.*?)</sdnEntry>}is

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
        match_verdict: :no_match,
        aliases: extract_aliases(entry_xml),
        addresses: extract_addresses(entry_xml),
        id_numbers: extract_id_numbers(entry_xml),
        remarks: remarks,
        listing_date: nil,
        name_normalized: NameMatch.normalize(name)
      }
    end
  end

  defp extract_xml_field(xml, field_name) do
    pattern = ~r|<#{field_name}>([^<]*)</#{field_name}>|i

    case Regex.run(pattern, xml, capture: :all_but_first) do
      [value] -> String.trim(value)
      _ -> nil
    end
  end

  defp extract_aliases(entry_xml) do
    alias_pattern = ~r{<aka>(.*?)</aka>}is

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
    address_pattern = ~r{<address>(.*?)</address>}is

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
    id_pattern = ~r{<id>(.*?)</id>}is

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

  defp maybe_boost_nationality(matches, nil), do: matches

  defp maybe_boost_nationality(matches, nationality) do
    Enum.map(matches, fn match ->
      has_nationality =
        Enum.any?(match.addresses, fn addr ->
          String.downcase(addr.country || "") == String.downcase(nationality)
        end)

      if has_nationality do
        match
        |> Map.update!(:similarity_score, &min(&1 + 0.05, 1.0))
        |> reclassify()
      else
        match
      end
    end)
  end

  # Any boost that moves :similarity_score must move :match_verdict with it,
  # otherwise a boosted entry keeps the grade it earned before the boost and the
  # 0.90 bar silently stops applying to exactly the entries corroborated by a
  # second signal.
  defp reclassify(%{similarity_score: score} = match),
    do: Map.put(match, :match_verdict, NameMatch.classify(score))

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
        match |> Map.update!(:similarity_score, &min(&1 + 0.15, 1.0)) |> reclassify()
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

  defp maybe_boost_address(matches, nil), do: matches

  defp maybe_boost_address(matches, address) do
    normalized_addr = NameMatch.normalize(address)

    Enum.map(matches, fn match ->
      has_address =
        Enum.any?(match.addresses, fn addr ->
          addr_str = "#{addr.address} #{addr.city}" |> NameMatch.normalize()
          safe_jaro_distance(normalized_addr, addr_str) > 0.7
        end)

      if has_address do
        match |> Map.update!(:similarity_score, &min(&1 + 0.10, 1.0)) |> reclassify()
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
        match |> Map.update!(:similarity_score, &min(&1 + 0.15, 1.0)) |> reclassify()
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
       source: "OFAC SDN List"
     }}
  end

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
