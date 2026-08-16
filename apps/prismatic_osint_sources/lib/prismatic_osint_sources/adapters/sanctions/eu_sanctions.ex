defmodule PrismaticOsintSources.Adapters.Sanctions.EUSanctions do
  @moduledoc """
  EU Consolidated Sanctions List adapter.

  Provides access to the European Union's consolidated list of persons, groups,
  and entities subject to EU financial sanctions, as maintained by the European
  Commission's Foreign Policy Instruments Service (FPI).

  ## Features

  - Real-time EU sanctions list queries
  - Fuzzy name matching with configurable thresholds
  - Support for individual and entity screening
  - Address and identification correlation
  - Sanctions regime identification
  - Compliance with EU Regulation 2019/796

  ## API Coverage

  The EU Consolidated List includes:
  - Financial sanctions (asset freezes)
  - Travel bans
  - Arms embargoes
  - Sectoral restrictions

  ## Sanctions Regimes

  - CRIMEA - Crimea/Sevastopol annexation
  - RUSSIA - Russia destabilization measures
  - SYRIA - Syrian regime sanctions
  - IRAN - Iran nuclear program
  - DPRK - Democratic People's Republic of Korea
  - TERRORISM - Counter-terrorism measures
  - And 40+ additional regimes

  ## Usage

      # Screen an individual
      {:ok, result} = EUSanctions.screen_individual("Ivan Petrov",
        nationality: "RU",
        dob: ~D[1965-03-20]
      )

      # Screen a company
      {:ok, result} = EUSanctions.screen_entity("Gazprom Export",
        country: "RU"
      )

      # Get full sanctions list
      {:ok, list} = EUSanctions.get_full_list()

  ## CER Law 266/2025 Sb. Compliance

  This adapter supports mandatory sanctions screening requirements under
  Czech critical infrastructure protection legislation.
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "sanctions-eu",
    name: "EU Sanctions List",
    description: "European Union consolidated sanctions list for compliance screening",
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
    tags: ["sanctions", "eu", "compliance", "screening", "aml"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Source

  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintSources.Sanctions.NameMatch

  require Logger

  @source_name "eu_consolidated_sanctions"

  # EU Consolidated Sanctions List URL
  @sanctions_xml_url "https://webgate.ec.europa.eu/fsd/fsf/public/files/xmlFullSanctionsList_1_1/content"

  # API configuration
  @timeout 45_000
  # Max retries for API calls (for future retry logic)
  @max_retries 3
  @cache_ttl :timer.hours(6)

  # Suppress unused warning - used for retry configuration
  _ = @max_retries

  # Matching thresholds
  # Confidence is derived from NameMatch.classify/1 now, so the adapter no
  # longer carries its own high/medium bars: two sets of thresholds for the
  # same question is how they drift apart.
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
          eu_reference: String.t(),
          name: String.t(),
          type: :individual | :entity,
          regime: String.t(),
          similarity_score: float(),
          match_verdict: NameMatch.verdict(),
          aliases: [String.t()],
          addresses: [map()],
          identifications: [map()],
          birth_info: map() | nil,
          citizenship: [String.t()],
          listing_date: Date.t() | nil,
          legal_basis: String.t() | nil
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
              id: match.eu_reference,
              title: match.name,
              source: @source_name,
              url: "https://webgate.ec.europa.eu/fsd/fsf",
              snippet: "#{match.type} - #{match.regime}",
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
    # Check if EU sanctions endpoint is reachable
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
      Logger.warning("EU Sanctions health_check failed: #{Exception.message(e)}")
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
  Screens an individual against the EU sanctions list.

  ## Parameters

  - `name` - Full name to screen
  - `opts` - Options:
    - `:nationality` - ISO country code
    - `:dob` - Date of birth
    - `:passport` - Passport number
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
      # Filter to individuals only
      individuals = Enum.filter(sanctions_list, &(&1.type == :individual))

      # Find matches
      matches =
        individuals
        |> find_name_matches(name, threshold)
        |> maybe_boost_citizenship(nationality)
        |> maybe_boost_birth_date(dob)
        |> Enum.sort_by(& &1.similarity_score, :desc)

      build_screening_result(matches)
    end
  end

  @doc """
  Screens an entity (company/organization) against the EU sanctions list.

  ## Parameters

  - `name` - Entity name to screen
  - `opts` - Options:
    - `:country` - Country of registration
    - `:address` - Business address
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
    address = Keyword.get(opts, :address)

    with {:ok, sanctions_list} <- get_cached_sanctions_list() do
      # Filter to entities only
      entities = Enum.filter(sanctions_list, &(&1.type == :entity))

      # Find matches
      matches =
        entities
        |> find_name_matches(name, threshold)
        |> maybe_boost_country(country)
        |> maybe_boost_address(address)
        |> Enum.sort_by(& &1.similarity_score, :desc)

      build_screening_result(matches)
    end
  end

  @doc """
  Gets the full EU sanctions list (cached).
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
  Gets a specific sanctions entry by EU reference.
  """
  @spec get_sanctions_entry(String.t()) :: {:ok, sanctions_match()} | {:error, term()}
  def get_sanctions_entry(eu_reference) do
    with {:ok, sanctions_list} <- get_cached_sanctions_list() do
      case Enum.find(sanctions_list, &(&1.eu_reference == eu_reference)) do
        nil -> {:error, :not_found}
        entry -> {:ok, entry}
      end
    end
  end

  @doc """
  Refreshes the cached sanctions list from EU.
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
    cache_key = "eu_sanctions_list"

    case :persistent_term.get({:eu_sanctions_cache, cache_key}, nil) do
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
      Logger.warning("EU Sanctions cache lookup failed: #{Exception.message(e)}")
      fetch_sanctions_list()
  end

  # WHY THIS ADAPTER NEEDS A TOKEN (documented 2026-08-01)
  #
  # The EC Financial Sanctions Files endpoint is not anonymously readable.
  # Measured 2026-08-01: a plain GET returns HTTP 403; a GET carrying an
  # invalid `?token=` returns HTTP 500. The download is gated behind a token
  # issued by the Commission, which this deployment does not have configured.
  #
  # This is a MISSING CREDENTIAL, not a broken or moved endpoint, and the two
  # must not be conflated - the distinction is what tells an operator whether
  # to file a bug or request access. It is surfaced as :missing_credentials so
  # a caller can tell "not screened" apart from "screened clean".
  #
  # Configure `EU_SANCTIONS_TOKEN` to enable it.

  defp fetch_sanctions_list do
    case System.get_env("EU_SANCTIONS_TOKEN") do
      nil ->
        {:error,
         {:missing_credentials,
          "EU sankční seznam vyžaduje token Evropské komise: anonymní GET vrací " <>
            "2026-08-01 HTTP 403, s neplatným tokenem HTTP 500. Nejde o rozbitý " <>
            "ani přestěhovaný endpoint, ale o chybějící přístupový údaj — nastav " <>
            "EU_SANCTIONS_TOKEN. Do té doby adaptér nehlásí „bez shody“, protože " <>
            "neproběhlé prověření není čisté prověření."}}

      token ->
        do_fetch_sanctions_list(token)
    end
  end

  defp do_fetch_sanctions_list(token) do
    Logger.info("EU Sanctions: Fetching sanctions list from EC...")

    with_circuit_breaker(
      fn ->
        case Req.get(@sanctions_xml_url,
               params: [token: token],
               receive_timeout: @timeout
             ) do
          {:ok, %{status: 200, body: body}} when is_binary(body) ->
            case parse_sanctions_xml(body) do
              {:ok, entries} ->
                # Cache the result
                expires_at = DateTime.add(DateTime.utc_now(), div(@cache_ttl, 1000), :second)

                :persistent_term.put(
                  {:eu_sanctions_cache, "eu_sanctions_list"},
                  {entries, expires_at}
                )

                Logger.info("EU Sanctions: Cached #{length(entries)} entries")
                {:ok, entries}

              error ->
                error
            end

          {:ok, %{status: status}} ->
            Logger.error("EU Sanctions: HTTP error #{status}")
            {:error, {:http_error, status}}

          {:error, reason} ->
            Logger.error("EU Sanctions: Request failed: #{inspect(reason)}")
            {:error, reason}
        end
      end,
      fallback: fn -> {:error, :circuit_open} end
    )
  rescue
    e in [RuntimeError, ArgumentError] ->
      Logger.warning("EU Sanctions fetch failed: #{Exception.message(e)}")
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
        Logger.error("EU Sanctions: parsed 0 entries from #{byte_size(xml_body)} bytes")
        {:error, {:parse_failed, :no_entries}}

      entries ->
        {:ok, entries}
    end
  rescue
    e in [RuntimeError, ArgumentError, MatchError, FunctionClauseError] ->
      Logger.error("EU Sanctions XML parsing failed: #{Exception.message(e)}")
      {:error, {:parse_failed, Exception.message(e)}}
  end

  defp extract_sanctions_entries(xml_body) do
    # EU format uses <ENTITY> and <PERSON> elements
    entity_pattern = ~r{<ENTITY[^>]*>(.*?)</ENTITY>}is
    person_pattern = ~r{<PERSON[^>]*>(.*?)</PERSON>}is

    entities =
      Regex.scan(entity_pattern, xml_body, capture: :all_but_first)
      |> Enum.map(fn [entry_xml] -> parse_entity_entry(entry_xml, :entity) end)
      |> Enum.reject(&is_nil/1)

    persons =
      Regex.scan(person_pattern, xml_body, capture: :all_but_first)
      |> Enum.map(fn [entry_xml] -> parse_entity_entry(entry_xml, :individual) end)
      |> Enum.reject(&is_nil/1)

    entities ++ persons
  end

  defp parse_entity_entry(entry_xml, type) do
    eu_ref = extract_xml_attr(entry_xml, "EU_REF")
    whole_name = extract_xml_content(entry_xml, "WHOLE_NAME")
    name = extract_xml_content(entry_xml, "NAME") || whole_name

    if is_nil(name) or name == "" do
      nil
    else
      %{
        eu_reference: eu_ref || generate_id(name),
        name: name,
        type: type,
        regime: extract_xml_content(entry_xml, "REGULATION") || "EU Sanctions",
        similarity_score: 0.0,
        match_verdict: :no_match,
        aliases: extract_aliases(entry_xml),
        addresses: extract_addresses(entry_xml),
        identifications: extract_identifications(entry_xml),
        birth_info: extract_birth_info(entry_xml),
        citizenship: extract_citizenship(entry_xml),
        listing_date: extract_listing_date(entry_xml),
        legal_basis: extract_xml_content(entry_xml, "LEGAL_BASIS"),
        # Must be NameMatch.normalize/1, the same normalizer find_name_matches/3
        # applies to the query. Normalizing the two sides differently silently
        # lowers every score.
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

  defp extract_xml_attr(xml, attr) do
    pattern = ~r/#{attr}="([^"]*)"/i

    case Regex.run(pattern, xml, capture: :all_but_first) do
      [value] -> String.trim(value)
      _ -> nil
    end
  end

  defp extract_aliases(entry_xml) do
    alias_pattern = ~r{<ALIAS[^>]*>(.*?)</ALIAS>}is

    Regex.scan(alias_pattern, entry_xml, capture: :all_but_first)
    |> Enum.flat_map(fn [alias_xml] ->
      name =
        extract_xml_content(alias_xml, "ALIAS_NAME") ||
          extract_xml_content(alias_xml, "WHOLE_NAME")

      if name && name != "", do: [name], else: []
    end)
  end

  defp extract_addresses(entry_xml) do
    address_pattern = ~r{<ADDRESS[^>]*>(.*?)</ADDRESS>}is

    Regex.scan(address_pattern, entry_xml, capture: :all_but_first)
    |> Enum.map(fn [addr_xml] ->
      %{
        street: extract_xml_content(addr_xml, "STREET"),
        city: extract_xml_content(addr_xml, "CITY"),
        country: extract_xml_content(addr_xml, "COUNTRY"),
        postal_code: extract_xml_content(addr_xml, "ZIP_CODE")
      }
    end)
  end

  defp extract_identifications(entry_xml) do
    id_pattern = ~r{<IDENTIFICATION[^>]*>(.*?)</IDENTIFICATION>}is

    Regex.scan(id_pattern, entry_xml, capture: :all_but_first)
    |> Enum.map(fn [id_xml] ->
      %{
        type: extract_xml_content(id_xml, "TYPE"),
        number: extract_xml_content(id_xml, "NUMBER"),
        country: extract_xml_content(id_xml, "COUNTRY")
      }
    end)
  end

  defp extract_birth_info(entry_xml) do
    birth_date = extract_xml_content(entry_xml, "BIRTHDATE")
    birth_place = extract_xml_content(entry_xml, "BIRTHPLACE")
    birth_country = extract_xml_content(entry_xml, "BIRTHCOUNTRY")

    if birth_date || birth_place || birth_country do
      %{
        date: parse_date(birth_date),
        place: birth_place,
        country: birth_country
      }
    else
      nil
    end
  end

  defp extract_citizenship(entry_xml) do
    citizenship_pattern = ~r{<CITIZENSHIP[^>]*>([^<]*)</CITIZENSHIP>}i

    Regex.scan(citizenship_pattern, entry_xml, capture: :all_but_first)
    |> Enum.map(fn [c] -> String.trim(c) end)
    |> Enum.reject(&(&1 == ""))
  end

  defp extract_listing_date(entry_xml) do
    date_str =
      extract_xml_content(entry_xml, "PUBLICATION_DATE") ||
        extract_xml_content(entry_xml, "DESIGNATION_DATE")

    parse_date(date_str)
  end

  defp parse_date(nil), do: nil

  defp parse_date(date_str) when is_binary(date_str) do
    case Date.from_iso8601(date_str) do
      {:ok, date} ->
        date

      _ ->
        # Try DD/MM/YYYY format
        case Regex.run(~r|(\d{2})/(\d{2})/(\d{4})|, date_str) do
          [_, d, m, y] ->
            case Date.new(String.to_integer(y), String.to_integer(m), String.to_integer(d)) do
              {:ok, date} -> date
              _ -> nil
            end

          _ ->
            nil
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

  # Migrated to PrismaticOsintSources.Sanctions.NameMatch, so EU cannot drift
  # from OFAC and UN — each adapter previously carried its own copy of this
  # matcher, and the same false-positive defect with it. Migrating brings EU
  # two protections it did not have:
  #
  #   * `compatible?/2` — a query carrying a legal-form suffix ("GMR GAS s.r.o.")
  #     no longer matches sanctioned natural persons.
  #   * `classify/1` — the 0.90 bar arrives as `:match_verdict`, not as a cutoff.
  #     Raising the collection floor to 0.90 instead would drop partial names
  #     that 0.70 catches ("Ivan Sidorov" against a fuller record), trading false
  #     positives for silent misses — the worse failure in screening. The floor
  #     stays at 0.70 and nothing vanishes; the grade carries the judgement.
  #
  # `:match_verdict` is the caller's contract:
  #   :match  — at or above 0.90, auto-reportable
  #   :review — 0.82..0.90, a person must judge it; transliteration variants
  #             live here and must never be reported as a match, nor dropped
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

  defp maybe_boost_citizenship(matches, nil), do: matches

  defp maybe_boost_citizenship(matches, nationality) do
    Enum.map(matches, fn match ->
      has_citizenship =
        Enum.any?(match.citizenship, fn c ->
          String.downcase(c) == String.downcase(nationality)
        end)

      if has_citizenship do
        match |> Map.update!(:similarity_score, &min(&1 + 0.05, 1.0)) |> reclassify()
      else
        match
      end
    end)
  end

  defp maybe_boost_birth_date(matches, nil), do: matches

  defp maybe_boost_birth_date(matches, dob) do
    Enum.map(matches, fn match ->
      birth_match =
        match.birth_info != nil and
          match.birth_info.date == dob

      if birth_match do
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

  defp maybe_boost_address(matches, nil), do: matches

  defp maybe_boost_address(matches, address) do
    normalized_addr = normalize_name(address)

    Enum.map(matches, fn match ->
      has_address =
        Enum.any?(match.addresses, fn addr ->
          addr_str = "#{addr.street} #{addr.city}" |> normalize_name()
          safe_jaro_distance(normalized_addr, addr_str) > 0.7
        end)

      if has_address do
        match |> Map.update!(:similarity_score, &min(&1 + 0.10, 1.0)) |> reclassify()
      else
        match
      end
    end)
  end

  # ============================================================================
  # Private - Utility Functions
  # ============================================================================

  # #1993 is closed: this adapter is migrated to NameMatch.score/2 and grades
  # through NameMatch.classify/1 the same way OFAC/UN do, so the "GMR GAS"
  # false-positive class those adapters were fixed for no longer reaches EU
  # screening either.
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
       source: "EU Consolidated Sanctions List"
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
