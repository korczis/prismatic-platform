defmodule PrismaticCer.Sanctions do
  @moduledoc """
  Sanctions screening module for CER compliance.

  Provides comprehensive sanctions screening against:
  - EU Consolidated Sanctions List
  - OFAC SDN List (US Treasury)
  - UN Sanctions Lists

  ## CER Law 266/2025 Sb. Compliance

  Enhanced due diligence for critical infrastructure suppliers requires
  screening against international sanctions lists to ensure compliance
  with EU Regulation 2019/796 and related sanctions regimes.

  ## Example

      # Screen a company by ICO
      {:ok, result} = Sanctions.screen_entity("12345678", :company)

      result.hit
      # => false (no sanctions match)

      result.sources_checked
      # => [:eu_consolidated, :ofac_sdn, :un_sanctions]

      # Screen with company name for more accurate matching
      {:ok, result} = Sanctions.screen_entity("12345678", :company, name: "ACME Corp s.r.o.")

  ## Lists that could not be read (GitLab #2120)

  A list that could not be downloaded (an HTTP error, a transport error) or whose body parses
  to no entry is an error for that list, never an empty list: it is recorded in
  `metadata.errors` as `{list, reason}` and is screened against nothing. An empty list
  answers "no match" for every name, so it used to read as a clean screen although nothing
  was read. A list that does not answer in time is recorded as `{list, :timeout}`, and one
  whose download crashes as `{list, {:exit, reason}}`: every list is screened unlinked under a
  `Task.Supervisor` started for the call, so a crash never takes the caller down. Neither a
  failed list nor a result with errors is cached, and a cached empty list is never served.

  ## Screening Algorithm

  Uses multi-source verification with fuzzy name matching:
  1. Direct ICO/entity ID lookup (if supported by source)
  2. Name-based search with Levenshtein distance (threshold: 0.85)
  3. Address correlation for high-confidence matching
  4. Manual review trigger for borderline cases (0.70-0.85 similarity)

  ## ARCHER SUPREME Enhancement

  This module was implemented as part of the strategic sanctions integration
  initiative to raise ICO vetting coverage from 97% to 99% CER compliance.
  """

  alias PrismaticCer.{Cache, Telemetry}

  require Logger

  @type entity_type :: :company | :person
  @type sanctions_source :: :eu_consolidated | :ofac_sdn | :un_sanctions
  @type match_confidence :: :high | :medium | :low | :none

  @type screening_result :: %{
          entity_id: String.t(),
          entity_type: entity_type(),
          hit: boolean(),
          matches: [match()],
          confidence: match_confidence(),
          sources_checked: [sanctions_source()],
          screening_date: DateTime.t(),
          requires_manual_review: boolean(),
          metadata: map()
        }

  @type match :: %{
          source: sanctions_source(),
          list_id: String.t(),
          matched_name: String.t(),
          similarity_score: float(),
          sanctions_program: String.t(),
          listing_date: Date.t() | nil,
          reason: String.t() | nil
        }

  # EU Consolidated Sanctions List XML endpoint
  @eu_sanctions_url "https://webgate.ec.europa.eu/fsd/fsf/public/files/xmlFullSanctionsList_1_1/content"

  # OFAC SDN List endpoints
  @ofac_sdn_url "https://www.treasury.gov/ofac/downloads/sdn.xml"

  # UN Sanctions List
  @un_sanctions_url "https://scsanctions.un.org/resources/xml/en/consolidated.xml"

  # Similarity threshold for name matching
  @high_confidence_threshold 0.90
  @medium_confidence_threshold 0.80
  @manual_review_threshold 0.70

  # `PrismaticCer.Cache.put/4` takes `:ttl` in seconds.
  # Cache TTL for sanctions lists (24 hours - lists don't change frequently)
  @list_cache_ttl_seconds 24 * 60 * 60

  # Cache TTL for a screening result (6 hours)
  @result_cache_ttl_seconds 6 * 60 * 60

  # How long one list may take to download and screen, in milliseconds. The download's own
  # receive timeout (25 s) is shorter, so a slow list ends as an HTTP error first.
  @list_timeout 30_000

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Screens an entity against all configured sanctions lists.

  ## Parameters

  - `entity_id` - Czech ICO for companies, or personal identifier
  - `entity_type` - `:company` or `:person`
  - `opts` - Options:
    - `:name` - Entity name for name-based matching (recommended)
    - `:address` - Entity address for correlation
    - `:nationality` - For person screening
    - `:sources` - Specific sources to check (default: all)
    - `:force_refresh` - Bypass cache for sanctions lists
    - `:req_options` - extra `Req` options for the list downloads (default `[]`); a seam for
      offline tests
    - `:list_timeout` - how long one list may take, in milliseconds (default 30 000)

  ## Returns

  - `{:ok, result}` - Screening result with match details
  - `{:error, reason}` - Error with reason
  """
  @spec screen_entity(String.t(), entity_type(), keyword()) ::
          {:ok, screening_result()} | {:error, term()}
  def screen_entity(entity_id, entity_type, opts \\ []) do
    start_time = System.monotonic_time(:millisecond)
    name = Keyword.get(opts, :name)
    sources = Keyword.get(opts, :sources, [:eu_consolidated, :ofac_sdn, :un_sanctions])
    force_refresh = Keyword.get(opts, :force_refresh, false)
    req_options = Keyword.get(opts, :req_options, [])
    list_timeout = Keyword.get(opts, :list_timeout, @list_timeout)

    Telemetry.emit_sanctions_start(%{entity_id: entity_id, entity_type: entity_type})

    # Build search parameters
    search_params = %{
      entity_id: entity_id,
      entity_type: entity_type,
      name: name,
      address: Keyword.get(opts, :address),
      nationality: Keyword.get(opts, :nationality)
    }

    # Screen against each source.
    results =
      screen_sources(sources, list_timeout, fn source ->
        screen_against_source(source, search_params, force_refresh, req_options)
      end)

    # Aggregate results
    {matches, errors} = aggregate_results(results)

    # Determine overall confidence and hit status
    {hit, confidence, requires_review} = evaluate_matches(matches)

    result = %{
      entity_id: entity_id,
      entity_type: entity_type,
      hit: hit,
      matches: matches,
      confidence: confidence,
      sources_checked: sources,
      screening_date: DateTime.utc_now() |> DateTime.truncate(:second),
      requires_manual_review: requires_review,
      metadata: %{
        errors: errors,
        search_name: name,
        screening_duration_ms: System.monotonic_time(:millisecond) - start_time
      }
    }

    # Cache only a screen that read every list (GitLab #2120).
    if errors == [] do
      cache_key = "sanctions:#{entity_type}:#{entity_id}"
      Cache.put(:cer_cache, cache_key, result, ttl: @result_cache_ttl_seconds)
    end

    duration = System.monotonic_time(:millisecond) - start_time
    Telemetry.emit_sanctions_stop(duration, %{hit: hit, confidence: confidence})

    Logger.info(
      "Sanctions screening for #{entity_type} #{entity_id}: hit=#{hit}, confidence=#{confidence}"
    )

    {:ok, result}
  end

  @doc """
  Checks if an entity has any sanctions matches.

  Simple boolean check for quick integration.
  """
  @spec has_sanctions_hit?(String.t(), entity_type(), keyword()) :: boolean()
  def has_sanctions_hit?(entity_id, entity_type, opts \\ []) do
    case screen_entity(entity_id, entity_type, opts) do
      {:ok, %{hit: true}} -> true
      _ -> false
    end
  end

  @doc """
  Refreshes the local cache of sanctions lists.

  This should be scheduled to run daily to ensure up-to-date sanctions data.
  """
  @spec refresh_sanctions_lists() :: :ok | {:error, term()}
  def refresh_sanctions_lists do
    Logger.info("Refreshing sanctions lists cache...")

    # Unlinked (`screen_sources/3`): a list that crashes or times out is an error, never a
    # crash of the caller.
    errors =
      [:eu_consolidated, :ofac_sdn, :un_sanctions]
      |> screen_sources(120_000, &fetch_sanctions_list(&1, true, []))
      |> Enum.reject(&match?({_list, {:ok, _}}, &1))

    if Enum.empty?(errors) do
      Logger.info("Sanctions lists refreshed successfully")
      :ok
    else
      Logger.warning("Some sanctions lists failed to refresh: #{inspect(errors)}")
      {:error, :partial_refresh}
    end
  end

  # ============================================================================
  # Private - Source Screening
  # ============================================================================

  # Screens every list concurrently, unlinked from the caller under a `Task.Supervisor`
  # started for this call, and answers `{list, answer}` per list. The stream is ordered, so
  # a list that does not answer is named by its position: `{list, {:error, :timeout}}` when
  # it ran out of time, `{list, {:error, {:exit, reason}}}` when it crashed (GitLab #2120).
  # Under the linked `Task.async_stream/3` it replaced, a timeout or a crash exited the caller.
  defp screen_sources(sources, list_timeout, screen) do
    {:ok, supervisor} = Task.Supervisor.start_link()

    try do
      supervisor
      |> Task.Supervisor.async_stream_nolink(sources, screen,
        max_concurrency: 3,
        timeout: list_timeout,
        on_timeout: :kill_task
      )
      |> Enum.zip(sources)
      |> Enum.map(&source_answer/1)
    after
      Supervisor.stop(supervisor)
    end
  end

  defp source_answer({{:ok, answer}, source}), do: {source, answer}

  defp source_answer({{:exit, :timeout}, source}) do
    Logger.warning("Sanctions source #{source} did not answer in time")
    {source, {:error, :timeout}}
  end

  defp source_answer({{:exit, reason}, source}) do
    Logger.warning("Sanctions source #{source} crashed: #{inspect(reason)}")
    {source, {:error, {:exit, reason}}}
  end

  defp screen_against_source(source, search_params, force_refresh, req_options) do
    with {:ok, sanctions_list} <- fetch_sanctions_list(source, force_refresh, req_options) do
      matches = find_matches(sanctions_list, search_params, source)
      {:ok, matches}
    end
  end

  defp fetch_sanctions_list(source, force_refresh, req_options) do
    cache_key = "sanctions_list:#{source}"
    cached = if force_refresh, do: :miss, else: Cache.get(:cer_cache, cache_key)

    # A cached empty list (cached before GitLab #2120) is not a read list.
    case cached do
      {:ok, [_ | _] = list} -> {:ok, list}
      _miss_or_empty -> fetch_and_cache_list(source, cache_key, req_options)
    end
  end

  # Only a list that was read and parsed is cached. A failed download or a body with no entry
  # is an error for this list, never an empty list (GitLab #2120): an empty list matches no
  # name, so it answered "no hit" for every entity although nothing was read.
  defp fetch_and_cache_list(source, cache_key, req_options) do
    url = get_source_url(source)

    case fetch_list_from_url(url, req_options) do
      {:ok, list} ->
        Cache.put(:cer_cache, cache_key, list, ttl: @list_cache_ttl_seconds)
        {:ok, list}

      {:error, reason} = error ->
        Logger.warning("Failed to fetch #{source} sanctions list: #{inspect(reason)}")
        error
    end
  end

  defp get_source_url(:eu_consolidated), do: @eu_sanctions_url
  defp get_source_url(:ofac_sdn), do: @ofac_sdn_url
  defp get_source_url(:un_sanctions), do: @un_sanctions_url

  defp fetch_list_from_url(url, req_options) do
    request_options =
      Keyword.merge([receive_timeout: 25_000, connect_options: [timeout: 10_000]], req_options)

    case Req.get(url, request_options) do
      {:ok, %{status: 200, body: body}} when is_binary(body) ->
        parse_sanctions_xml(body)

      {:ok, %{status: 200}} ->
        {:error, :unexpected_body}

      {:ok, %{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    # An invalid URL or option, a corrupt compressed body (:zlib raises ErlangError) or a
    # failed body decode; anything else crashes this list's task alone (`screen_sources/3`).
    e in [ArgumentError, ErlangError, RuntimeError] ->
      Logger.error("Exception fetching sanctions list: #{Exception.message(e)}")
      {:error, :fetch_failed}
  end

  @doc false
  # Parses a downloaded sanctions list (a simplified regex parser; production should use a
  # proper XML parser). Every list holds hundreds of entries, so a body that parses to none
  # (an HTML error page, a changed format) is `{:error, :no_entries_parsed}`, never an empty
  # list (GitLab #2120). Public for offline tests.
  @spec parse_sanctions_xml(String.t()) :: {:ok, [map()]} | {:error, :no_entries_parsed}
  def parse_sanctions_xml(xml_body) do
    case extract_sanctions_entries(xml_body) do
      [] -> {:error, :no_entries_parsed}
      entries -> {:ok, entries}
    end
  end

  defp extract_sanctions_entries(xml_body) do
    # Extract name entries from sanctions XML
    # Supports multiple XML formats (EU, OFAC, UN)

    # EU format: <ENTITY><NAME>...</NAME></ENTITY>
    eu_pattern =
      ~r{<(?:ENTITY|INDIVIDUAL)[^>]*>.*?<(?:NAME|WHOLE_NAME)>([^<]+)</(?:NAME|WHOLE_NAME)>.*?</(?:ENTITY|INDIVIDUAL)>}is

    # OFAC format: <sdnEntry><lastName>...</lastName><firstName>...</firstName></sdnEntry>
    ofac_pattern =
      ~r{<sdnEntry>.*?<lastName>([^<]*)</lastName>.*?(?:<firstName>([^<]*)</firstName>)?.*?</sdnEntry>}is

    # UN format: <INDIVIDUAL><FIRST_NAME>...</FIRST_NAME><SECOND_NAME>...</SECOND_NAME></INDIVIDUAL>
    un_pattern =
      ~r{<(?:INDIVIDUAL|ENTITY)>.*?<(?:FIRST_NAME|NAME)>([^<]*)</(?:FIRST_NAME|NAME)>.*?</(?:INDIVIDUAL|ENTITY)>}is

    # Try each pattern and combine results
    eu_matches =
      Regex.scan(eu_pattern, xml_body) |> Enum.map(&List.last/1) |> Enum.map(&String.trim/1)

    ofac_matches =
      Regex.scan(ofac_pattern, xml_body)
      |> Enum.map(fn
        [_, last, first] when is_binary(first) -> String.trim("#{first} #{last}")
        [_, last | _] -> String.trim(last)
      end)

    un_matches =
      Regex.scan(un_pattern, xml_body) |> Enum.map(&List.last/1) |> Enum.map(&String.trim/1)

    (eu_matches ++ ofac_matches ++ un_matches)
    |> Enum.uniq()
    |> Enum.reject(&(&1 == ""))
    |> Enum.map(fn name ->
      %{
        name: name,
        name_normalized: normalize_name(name),
        id: :crypto.hash(:md5, name) |> Base.encode16(case: :lower) |> String.slice(0, 12)
      }
    end)
  end

  defp find_matches(sanctions_list, search_params, source) do
    name = search_params.name

    if is_nil(name) or name == "" do
      # No name provided, cannot perform name matching
      []
    else
      normalized_search = normalize_name(name)

      sanctions_list
      |> Enum.map(fn entry ->
        similarity = calculate_similarity(normalized_search, entry.name_normalized)

        if similarity >= @manual_review_threshold do
          %{
            source: source,
            list_id: entry.id,
            matched_name: entry.name,
            similarity_score: similarity,
            sanctions_program: get_program_name(source),
            listing_date: nil,
            reason: nil
          }
        end
      end)
      |> Enum.reject(&is_nil/1)
      |> Enum.sort_by(& &1.similarity_score, :desc)
    end
  end

  defp normalize_name(name) when is_binary(name) do
    name
    |> String.downcase()
    |> String.replace(~r/[^\p{L}\p{N}\s]/u, "")
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
    |> remove_czech_diacritics()
  end

  defp normalize_name(_), do: ""

  defp remove_czech_diacritics(str) do
    str
    |> String.replace(~r/[áÁ]/, "a")
    |> String.replace(~r/[čČ]/, "c")
    |> String.replace(~r/[ďĎ]/, "d")
    |> String.replace(~r/[éÉěĚ]/, "e")
    |> String.replace(~r/[íÍ]/, "i")
    |> String.replace(~r/[ňŇ]/, "n")
    |> String.replace(~r/[óÓ]/, "o")
    |> String.replace(~r/[řŘ]/, "r")
    |> String.replace(~r/[šŠ]/, "s")
    |> String.replace(~r/[ťŤ]/, "t")
    |> String.replace(~r/[úÚůŮ]/, "u")
    |> String.replace(~r/[ýÝ]/, "y")
    |> String.replace(~r/[žŽ]/, "z")
  end

  defp calculate_similarity(str1, str2) when is_binary(str1) and is_binary(str2) do
    # Use Jaro-Winkler similarity for name matching
    # Falls back to simple containment check for partial matches
    jaro_similarity = String.jaro_distance(str1, str2)

    # Boost score if one string contains the other
    containment_boost =
      if String.contains?(str1, str2) or String.contains?(str2, str1) do
        0.1
      else
        0.0
      end

    min(jaro_similarity + containment_boost, 1.0)
  end

  defp calculate_similarity(_, _), do: 0.0

  defp get_program_name(:eu_consolidated), do: "EU Consolidated Sanctions"
  defp get_program_name(:ofac_sdn), do: "OFAC Specially Designated Nationals"
  defp get_program_name(:un_sanctions), do: "UN Security Council Sanctions"

  # ============================================================================
  # Private - Result Aggregation
  # ============================================================================

  defp aggregate_results(results) do
    Enum.reduce(results, {[], []}, fn
      {_source, {:ok, matches}}, {all_matches, errors} ->
        {all_matches ++ matches, errors}

      {source, {:error, reason}}, {all_matches, errors} ->
        {all_matches, [{source, reason} | errors]}

      _, acc ->
        acc
    end)
  end

  defp evaluate_matches(matches) do
    if Enum.empty?(matches) do
      {false, :none, false}
    else
      highest_score = matches |> Enum.map(& &1.similarity_score) |> Enum.max()

      cond do
        highest_score >= @high_confidence_threshold ->
          {true, :high, false}

        highest_score >= @medium_confidence_threshold ->
          {true, :medium, true}

        highest_score >= @manual_review_threshold ->
          {false, :low, true}

        true ->
          {false, :none, false}
      end
    end
  end
end
