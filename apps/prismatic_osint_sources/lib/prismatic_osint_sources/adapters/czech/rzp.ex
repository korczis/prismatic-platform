defmodule PrismaticOsintSources.Adapters.Czech.Rzp do
  @moduledoc """
  RŽP (Registr živnostenského podnikání) - Czech Trade Registry adapter.

  Official Czech government trade license registry providing comprehensive information
  about trade licenses, business activities, and responsible persons.

  ## Features

  - Trade license search by IČO (Company ID)
  - Business name search (partial matches supported)
  - Person name search (responsible persons, authorized representatives)
  - Detailed trade license information
  - Business activity scope and restrictions
  - Historical changes tracking
  - ETS caching with configurable TTL (default: 12 hours)
  - Rate limiting integration with `PrismaticOsintCore.Infrastructure.RateLimiter`
  - Comprehensive error handling
  - Telemetry integration for monitoring

  ## API Documentation

  - Base URL: https://www.rzp.cz/
  - Public Registry: https://www.rzp.cz/cgi-bin/aps_cacheWEB.sh
  - Documentation: https://www.rzp.cz/napoveda.html
  - Note: RŽP provides HTML interface, parsing required

  ## Rate Limiting

  - No official rate limit documented
  - Implemented: Conservative 40 requests/minute (8 burst, 2/sec refill)
  - Cache TTL: 12 hours (trade license data changes occasionally)

  ## Examples

      # Search by IČO
      {:ok, results} = Rzp.search("24138819", type: :ico)

      # Search by business name
      {:ok, results} = Rzp.search("Navigara", type: :name)

      # Search by person name
      {:ok, results} = Rzp.search("Novák Jan", type: :person)

      # Get trade license details
      {:ok, details} = Rzp.get_details("24138819")

      # Health check
      :ok = Rzp.health_check()

      # Rate limit status
      %RateLimitStatus{...} = Rzp.rate_limit_info()

  ## Integration with Source Behaviour

  This adapter implements the `PrismaticOsintCore.Behaviours.Source` behaviour,
  providing standardized OSINT source interface for seamless integration with
  the investigation framework.

  **Phase 2A - ALPHA SQUAD**
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "czech-rzp",
    name: "Czech Trade Licensing (RŽP)",
    description: "Czech trade licensing register with business permit and trade license lookups",
    category: :czech,
    api_style: :search,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "Business Name or IČO",
        placeholder: "Company name or 12345678",
        required: true
      },
      %{name: :limit, type: :text, label: "Result Limit", placeholder: "20", required: false}
    ],
    requires_auth: false,
    auth_env_var: nil,
    tags: ["czech", "trade-licensing", "rzp", "permits", "business"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Source
  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  require Logger

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.Infrastructure.RateLimiter
  alias PrismaticOsintSources.Adapters.Czech.Ares
  alias PrismaticOsintSources.Adapters.Czech.AresCommon
  alias PrismaticOsintSources.Adapters.Czech.AresRzp

  @source_name "czech_rzp"
  @health_check_ico "26185610"
  @cache_table :rzp_cache
  @cache_ttl 43_200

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
  def search(query, opts \\ [])

  # Every search path now reaches a real service, and the ones it reaches are
  # guarded on a binary. Returning an error tuple rather than letting a
  # FunctionClauseError escape keeps the behaviour's contract: a Source returns
  # {:ok, _} or {:error, _}, it does not raise at its callers.
  def search(query, _opts) when not is_binary(query), do: {:error, :invalid_query}

  def search(query, opts) do
    search_type = Keyword.get(opts, :type) || detect_search_type(query)
    limit = Keyword.get(opts, :limit, 100)

    with :ok <- RateLimiter.check_rate_limit(@source_name) do
      case perform_search(query, search_type, opts) do
        {:ok, results} ->
          {:ok, results |> Enum.take(limit) |> Enum.map(&format_as_search_result/1)}

        # A name or person search ARES cut off: each result says how many ARES matched
        # (GitLab #2122), so the page is not read as every match.
        {:partial, results, total} ->
          {:ok,
           results
           |> Enum.take(limit)
           |> Enum.map(&(&1 |> format_as_search_result() |> mark_truncated(total)))}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  @impl Source
  @spec get_details(String.t(), keyword()) ::
          {:ok, Source.details()} | {:error, Source.error_reason()}
  def get_details(source_id, _opts \\ []) do
    # source_id is IČO
    with :ok <- RateLimiter.check_rate_limit(@source_name),
         {:ok, license_data} <- get_by_ico(source_id) do
      {:ok, license_data}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @impl Source
  @spec health_check() :: :ok | {:error, Source.error_reason()}
  def health_check do
    # Probes the source this adapter actually reads. Checking rzp.cz, as this
    # did, reported on a host no longer in the path: it would have said healthy
    # while ARES was down, and unhealthy while ARES was fine.
    #
    # 26185610 is a long-lived subject with trade licences. `:not_found` also
    # counts as healthy — it means the register answered.
    case guarded_fetch(@health_check_ico, []) do
      {:ok, _extract} -> :ok
      {:error, :not_found} -> :ok
      {:error, reason} -> {:error, reason}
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
          limit: 8,
          remaining: 8,
          reset_at: DateTime.utc_now() |> DateTime.truncate(:second),
          current_usage: 0.0
        }
    end
  end

  ## Public API (RŽP-specific functionality)

  @doc """
  Search for trade licenses by IČO (company identification number).

  ## Examples

      iex> Rzp.search_by_ico("24138819")
      {:ok, [%{ico: "24138819", name: "Company s.r.o.", licenses: [...]}]}
  """
  @spec search_by_ico(String.t()) :: {:ok, [map()]} | {:error, Source.error_reason()}
  def search_by_ico(ico) when is_binary(ico) do
    Logger.info("Searching RŽP by IČO: #{ico}")
    perform_search(ico, :ico, [])
  end

  @doc """
  Search for trade licenses by business name.

  ## Examples

      iex> Rzp.search_by_name("Navigara")
      {:ok, [%{ico: "...", name: "Navigara AI s.r.o.", ...}]}

  The name resolves through the ARES name search: when ARES matched more subjects than it
  returned, the answer is `{:partial, page, total}` (GitLab #2122).
  """
  @spec search_by_name(String.t(), keyword()) ::
          {:ok, [map()]} | {:partial, [map()], pos_integer()} | {:error, Source.error_reason()}
  def search_by_name(name, opts \\ []) when is_binary(name) do
    Logger.info("Searching RŽP by name: #{name}")
    perform_search(name, :name, opts)
  end

  @doc """
  Search for trade licenses by person name (responsible person, authorized representative).

  ## Examples

      iex> Rzp.search_by_person("Novák Jan")
      {:ok, [%{person_name: "Novák Jan", businesses: [...]}]}

  Like `search_by_name/2`, `{:partial, page, total}` when ARES matched more subjects than
  it returned.
  """
  @spec search_by_person(String.t(), keyword()) ::
          {:ok, [map()]} | {:partial, [map()], pos_integer()} | {:error, Source.error_reason()}
  def search_by_person(name, opts \\ []) when is_binary(name) do
    Logger.info("Searching RŽP by person: #{name}")
    perform_search(name, :person, opts)
  end

  @doc """
  Get detailed trade license information by IČO.

  ## Examples

      iex> Rzp.get_by_ico("24138819")
      {:ok, %{ico: "24138819", licenses: [...], responsible_persons: [...]}}
  """
  @spec get_by_ico(String.t()) :: {:ok, map()} | {:error, Source.error_reason()}
  def get_by_ico(ico) when is_binary(ico) do
    Logger.info("Fetching RŽP details for IČO: #{ico}")

    case get_from_cache(ico) do
      {:ok, cached_data} ->
        Logger.debug("RŽP cache hit for IČO: #{ico}")
        {:ok, cached_data}

      :miss ->
        fetch_and_cache_by_ico(ico)
    end
  end

  ## Private Functions - Search Operations

  # An eight-digit query is an IČO — nothing else in this register looks like
  # one, and treating it as a trading name searches for a company literally
  # named "26185610" and returns nothing. An explicit `:type` still wins.
  defp detect_search_type(query) when is_binary(query) do
    if Regex.match?(~r/^\d{8}$/, String.trim(query)), do: :ico, else: :name
  end

  defp detect_search_type(_), do: :name

  defp perform_search(query, search_type, opts) do
    case search_type do
      :ico ->
        search_ico(query, opts)

      :name ->
        search_name(query, opts)

      :person ->
        search_person(query, opts)

      _ ->
        {:error, :invalid_search_type}
    end
  end

  defp search_ico(ico, opts) do
    Logger.info("RŽP IČO search: #{ico}")

    case guarded_fetch(ico, opts) do
      {:ok, extract} -> {:ok, [to_entity(extract)]}
      {:error, :not_found} -> {:ok, []}
      {:error, reason} -> {:error, reason}
    end
  end

  # All register reads go through the module's circuit breaker. The mixin was
  # declared but unreachable once the old rzp.cz HTTP client was removed, so
  # every call was paying the full request timeout during an outage instead of
  # failing fast.
  #
  # Business outcomes are carried through the breaker as successes and unwrapped
  # after, for the same reason they are in `Czech.Ares`: the breaker records any
  # {:error, _} as a failure, and a subject that simply holds no trade licence is
  # an ordinary answer. Counting those would let a handful of healthy lookups
  # open a breaker shared with every other call this module makes.
  @business_outcomes [
    :not_found,
    :no_records,
    :invalid_ico,
    :rate_limited,
    :too_many_results,
    :empty_query
  ]

  defp guarded_fetch(ico, opts) do
    fn -> AresRzp.fetch(ico, opts) |> wrap_business_outcome() end
    |> with_circuit_breaker(fallback: fn -> {:error, :service_unavailable} end)
    |> unwrap_business_outcome()
  end

  defp wrap_business_outcome({:error, reason}) when reason in @business_outcomes do
    {:ok, {:no_register_record, reason}}
  end

  defp wrap_business_outcome(result), do: result

  defp unwrap_business_outcome({:ok, {:no_register_record, reason}}), do: {:error, reason}
  defp unwrap_business_outcome(result), do: result

  # The trade register has no name index of its own: its documents are keyed by
  # IČO. Names resolve through the ARES identity search, which is the same
  # upstream service and does index them. A caller wanting licence detail for a
  # match then asks for it per subject via `get_details/2`, rather than this
  # function silently issuing one extra request per result.
  defp search_name(name, opts) do
    Logger.info("RŽP name search via ARES identity index: #{name}")
    guarded_name_search(name, opts)
  end

  # A sole trader's registered trading name *is* their personal name, so this is
  # the same lookup. ARES has no separate person-name field — a request naming
  # `jmeno` is answered with VSTUP_PRAZDNY, meaning the field is not indexed.
  defp search_person(person_name, opts) do
    Logger.info("RŽP person search via ARES trading-name index: #{person_name}")
    guarded_name_search(person_name, opts)
  end

  # `Ares.search_by_name/2` carries no throttle and no breaker of its own — both
  # live in `Ares.search/2`'s wrapper, which this path does not go through. Left
  # bare, the name and person surface would charge the ARES host without
  # accounting for it against the shared bucket, and would block for the full
  # request timeout during an outage rather than failing fast. That is the same
  # defect this module fixed on the IČO path, so it is fixed the same way.
  #
  # ARES answers one page of at most `:limit` subjects; `{:partial, page, total}` says it
  # matched more (GitLab #2122). The page crosses the breaker as an `{:ok, _}` value, since
  # the breaker would wrap the bare tuple as `{:ok, tuple}`, and comes out unchanged.
  defp guarded_name_search(name, opts) do
    fn ->
      case AresCommon.check_rate_limit() do
        :ok -> name |> Ares.search_by_name(opts) |> into_breaker() |> wrap_business_outcome()
        {:error, :rate_limited} -> {:ok, {:no_register_record, :rate_limited}}
      end
    end
    |> with_circuit_breaker(fallback: fn -> {:error, :service_unavailable} end)
    |> unwrap_business_outcome()
    |> out_of_breaker()
  end

  defp into_breaker({:partial, entities, total}), do: {:ok, {:ares_page, entities, total}}
  defp into_breaker(result), do: result

  defp out_of_breaker({:ok, {:ares_page, entities, total}}), do: {:partial, entities, total}
  defp out_of_breaker(result), do: result

  # Flattens an AresRzp extract into the shape this adapter's callers and its
  # `format_as_search_result/1` already expect.
  defp to_entity(extract) do
    %{
      ico: extract.ico,
      name: extract.name,
      legal_form: extract.legal_form,
      subject_type: extract.subject_type,
      trade_office: extract.trade_office,
      registered_at: extract.registered_at,
      updated_at: extract.updated_at,
      trade_licenses: extract.licences,
      trade_licenses_count: extract.licence_counts.total,
      licence_counts: extract.licence_counts,
      premises_counts: extract.premises_counts,
      responsible_persons: extract.engaged_persons,
      status: licence_status(extract.licence_counts),
      source_url: extract.source_url,
      retrieved_at: extract.retrieved_at
    }
  end

  # Derived from the register's own counts. `:unknown` where the register said
  # nothing, so an absent count is never read as "no active licences".
  defp licence_status(%{active: active}) when is_integer(active) and active > 0, do: :active
  defp licence_status(%{active: 0}), do: :inactive
  defp licence_status(_), do: :unknown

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
    case guarded_fetch(ico, []) do
      {:ok, extract} ->
        entity = to_entity(extract)
        put_in_cache(ico, entity)
        {:ok, entity}

      {:error, reason} ->
        {:error, reason}
    end
  end

  ## Private Functions - Formatting

  defp mark_truncated(result, total) do
    Map.update!(result, :metadata, &Map.merge(&1, %{matches_total: total, truncated: true}))
  end

  defp format_as_search_result(entity) do
    ico = Map.get(entity, :ico)
    trade_licenses = Map.get(entity, :trade_licenses, [])
    trade_licenses_count = Map.get(entity, :trade_licenses_count) || length(trade_licenses)

    %{
      source: :czech_rzp,
      source_id: ico || "UNKNOWN",
      title: build_title(entity),
      url: build_url(entity),
      data: entity,
      confidence: calculate_confidence(entity),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{
        ico: ico,
        trade_licenses_count: trade_licenses_count,
        status: Map.get(entity, :status, :unknown)
      }
    }
  end

  defp build_title(entity) do
    name = Map.get(entity, :name)
    ico = Map.get(entity, :ico)
    person_name = Map.get(entity, :person_name)

    cond do
      name && ico ->
        "#{name} (IČO: #{ico})"

      person_name ->
        "Person: #{person_name}"

      name ->
        name

      ico ->
        "IČO: #{ico}"

      true ->
        "RŽP Record"
    end
  end

  # The citable source is the ARES detail page the extract carries. The
  # rzp.cz search URL this used to return requires a session token, by the
  # adapter's own account, so it was not a link anyone could follow to check
  # the claim.
  defp build_url(entity) do
    case Map.get(entity, :source_url) do
      url when is_binary(url) -> url
      _ -> AresCommon.detail_url(Map.get(entity, :ico))
    end
  end

  defp calculate_confidence(entity) do
    # Calculate confidence based on data completeness
    fields = [
      Map.get(entity, :ico),
      Map.get(entity, :name),
      Map.get(entity, :trade_licenses) || Map.get(entity, :trade_licenses_count),
      Map.get(entity, :responsible_person) || Map.get(entity, :responsible_persons) ||
        Map.get(entity, :person_name),
      Map.get(entity, :status)
    ]

    present_count = Enum.count(fields, &(&1 != nil))

    # Base confidence: 0.60 + 0.08 per field = max 1.0
    base = 0.60
    per_field = 0.08

    min(base + present_count * per_field, 1.0)
  end
end
