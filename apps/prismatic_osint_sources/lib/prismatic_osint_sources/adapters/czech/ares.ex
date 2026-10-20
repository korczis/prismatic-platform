defmodule PrismaticOsintSources.Adapters.Czech.Ares do
  @moduledoc """
  Unified ARES (Administrativní registr ekonomických subjektů) adapter.

  Official Czech government business registry API providing comprehensive company data.

  ## Features

  - **Universal Circuit Breaker**: Automatic fault tolerance with Redis-backed state
  - Complete ARES API coverage (search by name, IČO, person, VAT)
  - ETS caching with configurable TTL (default: 6 hours)
  - Rate limiting integration with `PrismaticOsintCore.Infrastructure.RateLimiter`
  - Comprehensive error handling with exponential backoff
  - Telemetry integration for monitoring
  - Response parsing with detailed company information
  - Health check implementation
  - Proper @spec and @doc documentation

  ## API Documentation

  - Base URL: https://ares.gov.cz/ekonomicke-subjekty-v-be/rest/
  - Documentation: https://ares.gov.cz/dokumentace-rest-api

  ## Circuit Breaker Configuration

  - Failure Threshold: 5 failures → circuit opens
  - Recovery Timeout: 30 seconds before retry
  - Success Threshold: 3 successes → circuit closes
  - Redis-Backed: Distributed state coordination

  ## Rate Limiting

  - No official rate limit documented
  - Implemented: Conservative 60 requests/minute (10 burst, 2/sec refill)
  - Cache TTL: 6 hours

  ## Examples

      # Search by company name (circuit breaker protected)
      {:ok, results} = Ares.search("Navigara AI", limit: 10)

      # Get company by IČO (circuit breaker protected)
      {:ok, company} = Ares.get_by_ico("21893641")

      # ARES has no person-name search: answered without a request
      {:error, :not_publicly_searchable} = Ares.search_by_person("Jan Novák")

      # Get VAT information
      {:ok, vat_info} = Ares.get_vat_info("CZ21893641")

      # Health check
      :ok = Ares.health_check()

      # Rate limit status
      %RateLimitStatus{...} = Ares.rate_limit_info()

      # Circuit breaker status
      {:ok, :closed} = Ares.circuit_breaker_status()

      # Circuit breaker statistics
      {:ok, stats} = Ares.circuit_breaker_stats()

  ## What the ARES v3 base record carries (GitLab #2104)

  Mapped from captured records (`test/support/fixtures/ares/`, see its README) and the
  mapping of `Prismatic.Registries.AresClient` (GitLab #2094, package C). A key the record
  does not carry is `nil` ("not known from ARES"), never `false` or `[]`:

    * `:legal_form` — `pravniForma` is a three-digit code string, mapped to
      `%{code: code, name: name}`; `name` comes from `legal_form_names/0` and is `nil` for
      any other code.
    * `:vat_payer` — `true` if `seznamRegistraci.stavZdrojeDph` (VAT payers) or
      `stavZdrojeSkDph` (VAT groups) is `AKTIVNI`, `false` if both say the subject is not (or
      no longer) registered, `nil` otherwise. A VAT group member has no own `dic`; the group
      DIČ is `:vat_group_dic`.
    * `:termination_date` — `datumZaniku`.
    * `:business_activities` — the CZ-NACE codes in `czNace`, without names
      (`name: nil, main: nil`); `nil` when the record has no `czNace`.
    * `get_vat_info/1` — answered from the base record of the DIČ's IČO; registration
      dates and the unreliable-payer flag are not in ARES (MFČR ADIS) and are `nil`.

  Before #2104 these were read from keys the record never carries (`platceDph`,
  `datumZanikuCinnosti`, `ekonomickeAktivity`/`cinnosti`, `pravniForma` as a map), so every
  company was a non-payer with no activities, and most legal forms were
  "Unknown legal form".

  ## Search pages and person search (GitLab #2122)

  `search_by_name/2` reads one page of at most `:limit` subjects; ARES states in
  `pocetCelkem` how many matched. More matches than the page holds are
  `{:partial, page, total}`, never `{:ok, page}`. `search/2` keeps its Source contract
  (`{:ok, results}` bounded by the caller's `:limit`) and puts `matches_total` and
  `truncated: true` into each result's `metadata`. Captured example:
  `test/support/fixtures/ares/vyhledat_skoda_121_pocet2.json` (`pocetCelkem` 12, two
  subjects returned).

  `search_by_person/2` is `{:error, :not_publicly_searchable}` without a request. ARES v3
  has no filter for an engaged person's name: `EkonomickeSubjektyKomplexFiltr` takes `ico`,
  `obchodniJmeno`, `sidlo`, `pravniForma`, `financniUrad`, `pravniFormaRos` and `czNace`
  (`v3/api-docs`, checked 2026-10-20), and `AngazovanaOsobaFiltr` is referenced by no
  search. The `jmeno` key this function used to send is ignored, so every request was
  answered `400 CHYBA_VSTUPU / VSTUP_PRAZDNY` (captured:
  `test/support/fixtures/ares/vyhledat_jmeno_400.json`).

  ## Integration with Source Behaviour

  This adapter implements the `PrismaticOsintCore.Behaviours.Source` behaviour,
  providing standardized OSINT source interface for seamless integration with
  the investigation framework.

  **Phase 2A - ALPHA SQUAD + ARCHER SUPREME CIRCUIT BREAKER UPGRADE**
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "czech-ares",
    name: "Czech ARES Business Registry",
    description:
      "Official Czech government business registry with company data, IČO lookup, and VAT info",
    category: :czech,
    api_style: :search,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "Company Name or IČO",
        placeholder: "Navigara or 21893641",
        required: true
      },
      %{name: :limit, type: :text, label: "Result Limit", placeholder: "50", required: false}
    ],
    requires_auth: false,
    auth_env_var: nil,
    tags: ["czech", "business", "registry", "ares", "ico", "company"]
  })

  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin,
    failure_threshold: 5,
    recovery_timeout: 30_000,
    success_threshold: 3

  @behaviour PrismaticOsintCore.Behaviours.Source

  require Logger

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.Infrastructure.RateLimiter
  alias PrismaticOsintSources.Adapters.Czech.AresCommon
  alias PrismaticOsintSources.Adapters.Czech.AresVr

  @base_url "https://ares.gov.cz/ekonomicke-subjekty-v-be/rest"
  @source_name "czech_ares"
  @cache_table :ares_cache
  @cache_ttl 21_600

  # Current names (validity open-ended) from the ARES PravniForma code list, zdroj `res`,
  # captured 2026-10-18 (test/support/fixtures/ares/ciselnik_pravni_forma_res.json). The same
  # list as `Prismatic.Registries.AresClient`, which this app cannot depend on.
  @legal_form_names %{
    "101" => "Fyzická osoba podnikající dle živnostenského zákona",
    "107" => "Zemědělský podnikatel - fyzická osoba",
    "111" => "Veřejná obchodní společnost",
    "112" => "Společnost s ručením omezeným",
    "113" => "Společnost komanditní",
    "117" => "Nadace",
    "118" => "Nadační fond",
    "121" => "Akciová společnost",
    "141" => "Obecně prospěšná společnost",
    "145" => "Společenství vlastníků jednotek",
    "205" => "Družstvo",
    "301" => "Státní podnik",
    "325" => "Organizační složka státu",
    "331" => "Příspěvková organizace",
    "421" => "Odštěpný závod zahraniční právnické osoby",
    "706" => "Spolek",
    "711" => "Politická strana, politické hnutí",
    "801" => "Obec nebo městská část hlavního města Prahy",
    "932" => "Evropská společnost"
  }

  # Values of the StavZdroje code list (zdroj `com`) that answer "is the subject currently
  # registered in this source". BUDOUCI, POZASTAVENY and LOGICKY_SMAZANY answer neither.
  @registered_states ["AKTIVNI"]
  @not_registered_states ["NEEXISTUJICI", "HISTORICKY", "ZANIKLY"]

  # ETS cache management

  @doc false
  @spec ensure_cache_table() :: :ok
  def ensure_cache_table do
    case :ets.whereis(@cache_table) do
      :undefined ->
        :ets.new(@cache_table, [:set, :public, :named_table, read_concurrency: true])
        :ok

      _ref ->
        :ok
    end
  end

  ## Source Behaviour Implementation

  @impl Source
  @spec search(String.t(), keyword()) ::
          {:ok, [Source.search_result()]} | {:error, Source.error_reason()}
  def search(query, opts \\ []) do
    limit = Keyword.get(opts, :limit, 100)

    with_circuit_breaker(
      fn ->
        with :ok <- RateLimiter.check_rate_limit(@source_name) do
          case search_by_name(query, limit: limit) do
            {:ok, results} ->
              {:ok, results |> Enum.take(limit) |> Enum.map(&format_as_search_result/1)}

            # The caller's `:limit` bounds the answer; how many ARES matched stays on each
            # result, so the page is not read as every match (GitLab #2122).
            {:partial, results, total} ->
              {:ok,
               results
               |> Enum.take(limit)
               |> Enum.map(&(&1 |> format_as_search_result() |> mark_truncated(total)))}

            {:error, reason} ->
              {:error, reason}
          end
        end
      end,
      fallback: fn -> {:error, :service_unavailable} end
    )
  end

  @impl Source
  @spec get_details(String.t(), keyword()) ::
          {:ok, Source.details()} | {:error, Source.error_reason()}
  def get_details(source_id, opts \\ []) do
    # source_id is IČO
    with_circuit_breaker(
      fn ->
        with :ok <- RateLimiter.check_rate_limit(@source_name),
             {:ok, company_data} <- get_by_ico(source_id) do
          {:ok, enrich_with_registry(company_data, source_id, opts)}
        else
          {:error, reason} -> {:error, reason}
        end
      end,
      fallback: fn -> {:error, :service_unavailable} end
    )
  end

  @impl Source
  @spec health_check() :: :ok | {:error, Source.error_reason()}
  def health_check do
    # Check circuit breaker health first
    case circuit_breaker_status() do
      {:ok, :open} ->
        {:error, :circuit_open}

      {:ok, :half_open} ->
        {:error, :circuit_testing}

      {:ok, :closed} ->
        # Circuit healthy - test actual API
        with_circuit_breaker(fn ->
          case make_request("/ekonomicke-subjekty/vyhledat", %{"pocet" => 1}) do
            {:ok, _} -> :ok
            {:error, reason} -> {:error, reason}
          end
        end)

      _ ->
        {:error, :circuit_unavailable}
    end
  end

  @impl Source
  @spec rate_limit_info() :: Source.RateLimitStatus.t()
  def rate_limit_info do
    case RateLimiter.get_status(@source_name) do
      %{max_tokens: max_tokens, current_tokens: current_tokens} ->
        %Source.RateLimitStatus{
          limit: max_tokens,
          remaining: trunc(current_tokens),
          reset_at: DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), 60, :second),
          current_usage: (max_tokens - current_tokens) / max_tokens
        }

      _ ->
        # Default values if not initialized
        %Source.RateLimitStatus{
          limit: 10,
          remaining: 10,
          reset_at: DateTime.utc_now() |> DateTime.truncate(:second),
          current_usage: 0.0
        }
    end
  end

  ## Public API (ARES-specific functionality)

  @doc """
  Search for business entity by name.

  ## Examples

      iex> Ares.search_by_name("Padeliky Brno")
      {:ok, [%{ico: "12345678", name: "Padeliky Brno s.r.o.", ...}]}

      iex> Ares.search_by_name("Nonexistent Company")
      {:ok, []}
  """
  @spec search_by_name(String.t(), keyword()) ::
          {:ok, [map()]} | {:partial, [map()], pos_integer()} | {:error, Source.error_reason()}
  def search_by_name(name, opts \\ []) when is_binary(name) do
    Logger.info("Searching ARES for business name: #{name}")

    limit = Keyword.get(opts, :limit, 100)

    body = %{
      "obchodniJmeno" => name,
      "start" => 0,
      "pocet" => limit
    }

    "/ekonomicke-subjekty/vyhledat"
    |> make_post_request(body)
    |> search_result()
  end

  @doc false
  # Classifies an answer of `POST /ekonomicke-subjekty/vyhledat` (GitLab #2104). Only
  # `pocetCelkem: 0` is "nothing matched"; a body that is not a search result is an error,
  # never `{:ok, []}`. A page holding fewer subjects than `pocetCelkem` is
  # `{:partial, page, total}`, and a list without `pocetCelkem` cannot say whether it is
  # complete, so it is an error (GitLab #2122). Public for offline tests.
  @spec search_result({:ok, term()} | {:error, term()}) ::
          {:ok, [map()]} | {:partial, [map()], pos_integer()} | {:error, term()}
  def search_result(response) do
    case response do
      {:ok, %{"pocetCelkem" => 0}} ->
        {:ok, []}

      # An empty page under a positive total contradicts itself: an error, not "0 of N".
      {:ok, %{"ekonomickeSubjekty" => [_ | _] = subjects, "pocetCelkem" => total}}
      when is_integer(total) and total > 0 ->
        subjects |> Enum.map(&format_business_entity/1) |> search_page(total)

      {:ok, other} ->
        {:error, {:unexpected_response, bounded(other)}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Get detailed business information by IČO (identification number).

  ## Examples

      iex> Ares.get_by_ico("12345678")
      {:ok, %{ico: "12345678", name: "Company s.r.o.", address: %{...}, ...}}
  """
  @spec get_by_ico(String.t()) :: {:ok, map()} | {:error, Source.error_reason()}
  def get_by_ico(ico) when is_binary(ico) do
    Logger.info("Fetching ARES details for IČO: #{ico}")

    case get_from_cache(ico) do
      {:ok, cached_data} ->
        Logger.debug("ARES cache hit for IČO: #{ico}")
        {:ok, cached_data}

      :miss ->
        fetch_and_cache_by_ico(ico)
    end
  end

  @doc """
  Search for businesses by a person's name (statutory representatives).

  ARES v3 offers no such search, so this answers `{:error, :not_publicly_searchable}`
  without a request; see "Search pages and person search" in the moduledoc. A caller must
  report the source as not checked, never as "no affiliations". Statutory bodies of a
  known IČO are read by `get_registry_relations/2`.
  """
  @spec search_by_person(String.t(), keyword()) :: {:error, :not_publicly_searchable}
  def search_by_person(name, _opts \\ []) when is_binary(name) do
    {:error, :not_publicly_searchable}
  end

  @doc """
  Fetches registry relations — statutory bodies, supervisory boards and
  shareholders — for an IČO, with their temporal validity.

  This is the explicit path for callers that want registry relations. It is
  deliberately separate from `get_details/2`, which bulk pipelines drive
  generically and which should not pay for a second request nobody asked for.

  Personal data is minimised at parse time; see
  `PrismaticOsintSources.Adapters.Czech.AresVr`.

  ## Examples

      {:ok, extract} = Ares.get_registry_relations("26185610")
      current_officers = AresVr.current_members(extract)
  """
  @spec get_registry_relations(String.t(), keyword()) ::
          {:ok, AresVr.extract()} | {:error, AresVr.error_reason() | :service_unavailable}
  def get_registry_relations(ico, opts \\ []) when is_binary(ico) do
    fn -> AresVr.fetch(ico, opts) |> wrap_business_outcome() end
    |> with_circuit_breaker(fallback: fn -> {:error, :service_unavailable} end)
    |> unwrap_business_outcome()
  end

  # Answers, not infrastructure failures.
  #
  # The breaker is shared across this module — one instance keyed by module
  # name, failure_threshold 5 — and
  # `PrismaticOsintCore.Infrastructure.CircuitBreaker.handle_call_result/3`
  # records *every* `{:error, _}` as a failure. A subject simply having no
  # commercial-register record is the ordinary answer for a sole trader, and
  # `:rate_limited` is this process's own throttle rather than anything ARES
  # did. Letting either reach the breaker means a short run of perfectly
  # healthy lookups opens the circuit and fails unrelated `search/2` and
  # `get_details/2` calls for the whole recovery window.
  @business_outcomes [:not_found, :no_records, :invalid_ico, :rate_limited]

  defp wrap_business_outcome({:error, reason}) when reason in @business_outcomes do
    {:ok, {:no_registry_record, reason}}
  end

  defp wrap_business_outcome(result), do: result

  defp unwrap_business_outcome({:ok, {:no_registry_record, reason}}), do: {:error, reason}
  defp unwrap_business_outcome(result), do: result

  @doc """
  Get VAT information by DIČ (tax identification number).

  ARES v3 has no DIČ filter (`/ekonomicke-subjekty/vyhledat` is a POST search without one).
  A legal entity's DIČ is `CZ` followed by its IČO, so such a DIČ is answered from the base
  record of that IČO; any other DIČ (a natural person's, a VAT group's `CZ699…`) is
  `{:error, {:unsupported_dic, dic}}` without a request. See `format_vat_record/2` for what
  the record can and cannot answer.
  """
  @spec get_vat_info(String.t()) :: {:ok, map()} | {:error, Source.error_reason()}
  def get_vat_info(dic) when is_binary(dic) do
    Logger.info("Fetching VAT info for DIČ: #{dic}")

    case Regex.run(~r/\ACZ(\d{8})\z/, dic, capture: :all_but_first) do
      [ico] ->
        case make_request("/ekonomicke-subjekty/#{ico}") do
          {:ok, %{"ico" => ^ico} = record} -> {:ok, format_vat_record(record, dic)}
          {:ok, other} -> {:error, {:unexpected_response, bounded(other)}}
          {:error, reason} -> {:error, reason}
        end

      nil ->
        {:error, {:unsupported_dic, dic}}
    end
  end

  # An unexpected body can be a whole HTML error page: errors carry only its start.
  defp bounded(body) when is_binary(body), do: String.slice(body, 0, 500)
  defp bounded(body), do: body

  ## Private Functions - HTTP Requests

  defp make_request(endpoint, params \\ %{}) do
    url = @base_url <> endpoint

    options = [
      url: url,
      params: params,
      headers: [
        {"Accept", "application/json"},
        {"User-Agent", "Prismatic OSINT Platform/1.0"}
      ],
      receive_timeout: 30_000,
      retry: false
    ]

    case options |> with_test_options() |> Req.get() do
      {:ok, %{status: 200, body: body}} when is_map(body) ->
        {:ok, body}

      {:ok, %{status: 200, body: body}} when is_binary(body) ->
        case Jason.decode(body) do
          {:ok, decoded} -> {:ok, decoded}
          {:error, _} -> {:error, :invalid_json}
        end

      {:ok, %{status: 404, body: body}} ->
        {:error, AresCommon.classify_404(body)}

      {:ok, %{status: 400, body: body}} ->
        # ARES rejects a query matching more than the 1000 results it will
        # return, which a common surname reaches routinely, and a request naming
        # a field it does not index. Both are answers a caller can act on;
        # reporting them as a generic API error sends an operator to look for an
        # outage that is not happening, and lets a healthy answer count as a
        # failure wherever the result is fed to a circuit breaker.
        {:error, AresCommon.classify_400(body)}

      {:ok, %{status: status, body: body}} ->
        Logger.debug("ARES API error: status=#{status}, body=#{inspect(body)}")
        {:error, {:api_error, status, inspect(body)}}

      {:error, %{reason: reason}} ->
        Logger.debug("ARES request failed: #{inspect(reason)}")
        {:error, {:request_failed, reason}}

      {:error, reason} ->
        Logger.debug("ARES unexpected error: #{inspect(reason)}")
        {:error, {:unexpected_error, reason}}
    end
  end

  defp make_post_request(endpoint, body) do
    url = @base_url <> endpoint

    options = [
      url: url,
      json: body,
      headers: [
        {"Accept", "application/json"},
        {"Content-Type", "application/json"},
        {"User-Agent", "Prismatic OSINT Platform/1.0"}
      ],
      receive_timeout: 30_000,
      retry: false
    ]

    case options |> with_test_options() |> Req.post() do
      {:ok, %{status: 200, body: body}} when is_map(body) ->
        {:ok, body}

      {:ok, %{status: 200, body: body}} when is_binary(body) ->
        case Jason.decode(body) do
          {:ok, decoded} -> {:ok, decoded}
          {:error, _} -> {:error, :invalid_json}
        end

      {:ok, %{status: 404, body: body}} ->
        {:error, AresCommon.classify_404(body)}

      {:ok, %{status: 400, body: body}} ->
        # ARES rejects a query matching more than the 1000 results it will
        # return, which a common surname reaches routinely, and a request naming
        # a field it does not index. Both are answers a caller can act on;
        # reporting them as a generic API error sends an operator to look for an
        # outage that is not happening, and lets a healthy answer count as a
        # failure wherever the result is fed to a circuit breaker.
        {:error, AresCommon.classify_400(body)}

      {:ok, %{status: status, body: body}} ->
        Logger.debug("ARES API error: status=#{status}, body=#{inspect(body)}")
        {:error, {:api_error, status, inspect(body)}}

      {:error, %{reason: reason}} ->
        Logger.debug("ARES POST request failed: #{inspect(reason)}")
        {:error, {:request_failed, reason}}

      {:error, reason} ->
        Logger.debug("ARES unexpected error: #{inspect(reason)}")
        {:error, {:unexpected_error, reason}}
    end
  end

  # Extra `Req` options from the application environment, merged over the request's own. Only
  # the offline tests set them (an `:adapter` that answers with a captured body, GitLab #2122);
  # unset everywhere else, so production requests are unchanged.
  defp with_test_options(options) do
    Keyword.merge(options, Application.get_env(:prismatic_osint_sources, :ares_req_options, []))
  end

  ## Private Functions - Caching

  defp get_from_cache(ico) do
    ensure_cache_table()

    case :ets.lookup(@cache_table, ico) do
      [{^ico, data, cached_at}] ->
        if cache_valid?(cached_at) do
          {:ok, data}
        else
          :miss
        end

      [] ->
        :miss
    end
  end

  defp put_in_cache(ico, data) do
    ensure_cache_table()
    :ets.insert(@cache_table, {ico, data, DateTime.utc_now() |> DateTime.truncate(:second)})
    :ok
  end

  defp cache_valid?(cached_at) do
    DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), cached_at) < @cache_ttl
  end

  defp fetch_and_cache_by_ico(ico) do
    case make_request("/ekonomicke-subjekty/#{ico}") do
      {:ok, data} ->
        formatted = format_detailed_entity(data)
        put_in_cache(ico, formatted)
        {:ok, formatted}

      {:error, reason} ->
        {:error, reason}
    end
  end

  ## Private Functions - Formatting

  # `pocetCelkem` of the search the result came from, when ARES matched more subjects
  # than it returned.
  defp mark_truncated(result, total) do
    Map.update!(result, :metadata, &Map.merge(&1, %{matches_total: total, truncated: true}))
  end

  defp search_page(entities, total) when total > length(entities),
    do: {:partial, entities, total}

  defp search_page(entities, _total), do: {:ok, entities}

  defp format_as_search_result(entity) do
    %{
      source: :czech_ares,
      source_id: entity.ico,
      title: entity.name || "Unknown Company",
      url: "https://ares.gov.cz/ekonomicke-subjekty-v-be/detail/#{entity.ico}",
      data: entity,
      confidence: calculate_confidence(entity),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{
        status: entity.status,
        legal_form: entity.legal_form,
        has_vat: entity.vat_payer
      }
    }
  end

  defp calculate_confidence(entity) do
    # Calculate confidence based on data completeness
    fields = [
      entity.name,
      entity.ico,
      entity.address,
      entity.legal_form,
      entity.registration_date
    ]

    present_count = Enum.count(fields, &(&1 != nil))

    # Base confidence: 0.60 + 0.08 per field = max 1.0
    base = 0.60
    per_field = 0.08

    min(base + present_count * per_field, 1.0)
  end

  defp format_business_entity(entity) do
    %{
      ico: get_in(entity, ["ico"]),
      name: get_in(entity, ["obchodniJmeno"]) || get_in(entity, ["nazev"]),
      legal_form: format_legal_form(entity),
      address: format_address(entity),
      status: extract_entity_status(entity),
      registration_date: parse_date(get_in(entity, ["datumVzniku"])),
      termination_date: parse_date(get_in(entity, ["datumZaniku"])),
      business_activities: format_business_activities(entity),
      dic: get_in(entity, ["dic"]),
      vat_group_dic: get_in(entity, ["dicSkDph"]),
      vat_payer: vat_payer(entity)
    }
  end

  # Extract entity status from ARES API response
  # The new ARES API stores status in seznamRegistraci with source-specific fields
  # Priority: ROS (public register) > RES (business register) > VR (commercial register)
  # Fallback: If no termination date is set, company is considered active
  defp extract_entity_status(entity) do
    # Try legacy field first (backward compatibility)
    case get_in(entity, ["stavSubjektu"]) do
      status when is_binary(status) and status != "" ->
        status

      _ ->
        # Extract from seznamRegistraci (new ARES API format)
        registrations = get_in(entity, ["seznamRegistraci"]) || %{}

        # Check primary sources in priority order
        primary_status =
          registrations["stavZdrojeRos"] ||
            registrations["stavZdrojeRes"] ||
            registrations["stavZdrojeVr"]

        cond do
          is_binary(primary_status) and primary_status != "" ->
            primary_status

          # If no termination date, consider as active
          is_nil(get_in(entity, ["datumZaniku"])) ->
            "AKTIVNI"

          # Has termination date - inactive
          true ->
            "NEAKTIVNI"
        end
    end
  end

  # The plain `/ekonomicke-subjekty/{ico}` response carries identity data only.
  # It has no `statutarniOrgany`, `opravneneOsoby`, `zakladniKapital`,
  # `registraceRES`, `provozovny` or `insolvencniRizeni` — verified against the
  # live endpoint. Formatters that read those keys returned an empty result for
  # every company in the register, which reads as "this company has no officers"
  # rather than "this endpoint does not answer that question".
  #
  # The registry keys are therefore *absent* rather than present-and-nil.
  # Absence is the signal for "not established here": `Map.get(m, key, [])` and
  # `Map.fetch/2` keep working for downstream callers, while `m[:key]` still
  # reads as nil. Emitting explicit nils instead would defeat every
  # `Map.get(company_info, :statutory_representatives, [])` default in the tree
  # — the default only fires on a missing key — and crash callers that map over
  # the result. `PrismaticCer.Vetting.analyze_beneficial_owners_legacy/1` is one
  # such caller, reached via `get_by_ico/1`, which never enriches.
  #
  # `get_details/2` adds the registry keys from `AresVr`. The authority for
  # insolvency is ISIR and for business premises RŽP; ARES answers for neither,
  # so this adapter asserts nothing about them.
  defp format_detailed_entity(entity) do
    format_business_entity(entity)
  end

  @doc false
  # Maps one ARES v3 base record the way `get_by_ico/1` does, without the request or the
  # cache. Public so the mapping can be checked against captured records offline
  # (GitLab #2104).
  @spec format_record(map()) :: map()
  def format_record(record) when is_map(record), do: format_detailed_entity(record)

  # Second lookup against the VR endpoint, which is the only ARES surface
  # carrying registry relations. Opt-in, not default.
  #
  # `get_details/2` is invoked generically — `PrismaticHydra.Pipeline.Processor`
  # calls `adapter_module.get_details(id, opts)` for whatever adapter it is
  # driving, under a Broadway timeout and a shared Czech-category request
  # budget. Enriching by default would silently double both the latency and the
  # rate-limit tokens of every such call for consumers that never asked for
  # registry relations. Callers that do want them say so, and
  # `get_registry_relations/2` gives them a first-class way to ask.
  #
  # On failure the fields are omitted and the reason is recorded. They are never
  # set to `[]`, because an empty list would be indistinguishable from a company
  # that genuinely has no registered officers.
  defp enrich_with_registry(company_data, ico, opts) do
    if Keyword.get(opts, :include_registry, false) do
      apply_registry_result(company_data, AresVr.fetch(ico, opts))
    else
      company_data
    end
  end

  @doc """
  Folds the outcome of a VR lookup into an ARES identity map.

  Split from the fetch itself so both branches — success and failure — are
  reachable without network access. Callers should use `get_details/2`.
  """
  @spec apply_registry_result(map(), {:ok, AresVr.extract()} | {:error, term()}) :: map()
  def apply_registry_result(company_data, {:ok, extract}) do
    apply_registry_extract(company_data, extract)
  end

  def apply_registry_result(company_data, {:error, reason}) do
    Logger.debug("ARES VR enrichment failed: #{inspect(reason)}")
    Map.put(company_data, :registry_lookup_error, reason)
  end

  @doc """
  Merges a VR extract into an ARES identity map.

  Public with `@doc false` semantics in mind: it is the glue that shapes what
  `get_details/2` actually returns, and keeping it reachable lets it be tested
  without network access. Callers should use `get_details/2` or
  `get_registry_relations/2` instead.

  `share_capital` is the amount **in force**, as a bare `Decimal`, because that
  is the only shape `PrismaticCer.Vetting.analyze_financial_health/1` reads —
  its guard is `%{amount: amount} when is_number(amount)`, so both a list and a
  `%{amount: %Decimal{}}` map fall through to a silent zero. The full history
  stays available under `share_capital_history`.
  """
  @doc since: "0.1.0"
  @spec apply_registry_extract(map(), AresVr.extract()) :: map()
  def apply_registry_extract(company_data, extract) do
    {statutory, other} = Enum.split_with(extract.bodies, &(&1.body_type == "STATUTARNI_ORGAN"))

    Map.merge(company_data, %{
      statutory_representatives: Enum.flat_map(statutory, & &1.members),
      other_bodies: other,
      shareholders: extract.shareholders,
      share_capital: current_share_capital(extract.share_capital),
      share_capital_history: extract.share_capital,
      court_registration: extract.file_mark,
      registry_status: extract.status,
      registry_source: extract.source_url,
      registry_retrieved_at: extract.retrieved_at
    })
  end

  # The entry still in force, or the most recently recorded one if every entry
  # has been struck, so a dissolved company still reports its last known capital
  # rather than nothing.
  defp current_share_capital([]), do: nil

  defp current_share_capital(entries) when is_list(entries) do
    in_force = Enum.filter(entries, &is_nil(&1.valid_to))
    candidates = if in_force == [], do: entries, else: in_force

    candidates
    |> Enum.max_by(&date_sort_key(&1.valid_from), fn -> nil end)
    |> case do
      nil -> nil
      entry -> entry.amount
    end
  end

  defp current_share_capital(_), do: nil

  defp date_sort_key(%Date{} = date), do: Date.to_iso8601(date)
  defp date_sort_key(_), do: ""

  # `pravniForma` is a three-digit code string; the record carries no name. A code outside
  # `legal_form_names/0` gets `name: nil`, never an invented "Unknown legal form".
  defp format_legal_form(entity) do
    case get_in(entity, ["pravniForma"]) do
      code when is_binary(code) and code != "" ->
        %{code: code, name: Map.get(@legal_form_names, code)}

      _ ->
        nil
    end
  end

  @doc """
  The legal-form names this adapter attaches to a `pravniForma` code.

  Each entry is the current name of that code in the ARES PravniForma code list (zdroj
  `res`, captured 2026-10-18); a test checks every entry against the captured list. A code
  outside this map gets `name: nil`.
  """
  @spec legal_form_names() :: %{String.t() => String.t()}
  def legal_form_names, do: @legal_form_names

  defp format_address(entity) do
    address_data = get_in(entity, ["sidlo"]) || get_in(entity, ["adresaSidla"])

    case address_data do
      %{} = addr ->
        %{
          street: get_in(addr, ["nazevUlice"]),
          house_number: get_in(addr, ["cisloDomovni"]),
          orientation_number: get_in(addr, ["cisloOrientacni"]),
          city: get_in(addr, ["nazevObce"]),
          postal_code: get_in(addr, ["psc"]),
          district: get_in(addr, ["nazevOkresu"]),
          region: get_in(addr, ["nazevKraje"]),
          country: get_in(addr, ["kodStatu"]) || "CZ",
          full_address: build_full_address(addr)
        }

      _ ->
        nil
    end
  end

  defp build_full_address(addr) do
    parts = [
      get_in(addr, ["nazevUlice"]),
      format_house_number(get_in(addr, ["cisloDomovni"]), get_in(addr, ["cisloOrientacni"])),
      get_in(addr, ["nazevObce"]),
      get_in(addr, ["psc"])
    ]

    parts
    |> Enum.reject(&(is_nil(&1) or &1 == ""))
    |> Enum.join(", ")
  end

  defp format_house_number(nil, nil), do: nil
  defp format_house_number(house, nil), do: "#{house}"
  defp format_house_number(nil, orientation), do: "#{orientation}"

  defp format_house_number(house, orientation),
    do: "#{house}/#{orientation}"

  # `czNace` lists the CZ-NACE codes of the subject without names and without a main-activity
  # flag. A record without the key gives `nil`, not `[]` ("no activities").
  defp format_business_activities(%{"czNace" => codes}) when is_list(codes) do
    for code <- codes, is_binary(code), do: %{code: code, name: nil, main: nil}
  end

  defp format_business_activities(_entity), do: nil

  # A VAT group member (Komerční banka: `stavZdrojeDph` NEEXISTUJICI, `stavZdrojeSkDph`
  # AKTIVNI) is a VAT payer, so both registers are consulted: true if either is AKTIVNI,
  # false only if both say the subject is not (or no longer) registered, nil otherwise.
  defp vat_payer(entity) do
    vat = registration_state(entity, "stavZdrojeDph")
    vat_group = registration_state(entity, "stavZdrojeSkDph")

    cond do
      true in [vat, vat_group] -> true
      vat == false and vat_group == false -> false
      true -> nil
    end
  end

  defp registration_state(%{"seznamRegistraci" => %{} = registrations}, key) do
    case Map.get(registrations, key) do
      status when status in @registered_states -> true
      status when status in @not_registered_states -> false
      _other -> nil
    end
  end

  defp registration_state(_entity, _key), do: nil

  @doc false
  # The VAT answer for `requested_dic` from the base record of its IČO (GitLab #2104). The
  # record has no `platceDph`, no registration or cancellation dates and no unreliable-payer
  # flag (that is the MFČR ADIS service), so those are `nil`, never `false`. A subject whose
  # own DIČ is not registered (a VAT group member) is a payer only under the group DIČ.
  # Public so it can be checked against captured records offline.
  @spec format_vat_record(map(), String.t()) :: map()
  def format_vat_record(record, requested_dic) when is_map(record) do
    vat_payer =
      cond do
        record["dic"] == requested_dic -> vat_payer(record)
        record["dicSkDph"] == requested_dic -> registration_state(record, "stavZdrojeSkDph")
        is_binary(record["dic"]) or is_binary(record["dicSkDph"]) -> false
        true -> nil
      end

    %{
      ico: get_in(record, ["ico"]),
      dic: get_in(record, ["dic"]),
      vat_group_dic: get_in(record, ["dicSkDph"]),
      vat_payer: vat_payer,
      vat_registration_date: nil,
      vat_cancellation_date: nil,
      unreliable_payer: nil
    }
  end

  defp parse_date(nil), do: nil

  defp parse_date(date_string) when is_binary(date_string) do
    # ARES dates are in ISO 8601 format: "2020-01-15" or "2020-01-15T00:00:00Z"
    case Date.from_iso8601(String.slice(date_string, 0..9)) do
      {:ok, date} -> date
      {:error, _} -> nil
    end
  end

  defp parse_date(_), do: nil
end
