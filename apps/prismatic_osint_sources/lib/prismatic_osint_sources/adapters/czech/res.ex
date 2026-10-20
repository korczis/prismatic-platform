defmodule PrismaticOsintSources.Adapters.Czech.Res do
  @moduledoc """
  RES (Registr ekonomických subjektů) adapter - Czech Statistical Office.

  Official registry of economic subjects maintained by ČSÚ (Czech Statistical Office).
  Contains comprehensive data about companies, entrepreneurs, and organizations.

  ## Features

  - Search by IČO or company name
  - Business activities (NACE codes)
  - Legal forms
  - Company addresses
  - IČO validation algorithm
  - ETS caching with 6-hour TTL

  ## API Documentation

  - Base URL: https://apl.czso.cz/res/api/v1
  - Website: https://apl.czso.cz/res/
  - No authentication required

  ## Rate Limiting

  - Conservative: 2 requests/second, 60/minute

  ## Examples

      # Search by IČO
      {:ok, results} = Res.search("21893641")

      # Search by name
      {:ok, results} = Res.search("Navigara AI", limit: 20)

      # Get details
      {:ok, entity} = Res.get_details("21893641")

      # Validate IČO
      true = Res.valid_ico?("21893641")

  ## Absorbed From

  Originally from `garden/sig` - Sig.OSINT.Providers.RES
  **GARDEN Absorption - December 2025**
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "czech-res",
    name: "Czech RES Registry",
    description: "Czech register of economic subjects with business entity lookups",
    category: :czech,
    api_style: :search,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "Company Name or IČO",
        placeholder: "Company name or 12345678",
        required: true
      },
      %{name: :limit, type: :text, label: "Result Limit", placeholder: "20", required: false}
    ],
    requires_auth: false,
    auth_env_var: nil,
    tags: ["czech", "economic-subjects", "business", "res", "registry"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Source
  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  require Logger

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.Infrastructure.RateLimiter
  alias PrismaticOsintSources.Adapters.Czech.Ares
  alias PrismaticOsintSources.Adapters.Czech.AresCommon
  alias PrismaticOsintSources.Adapters.Czech.AresRes

  @source_name "czech_res"
  @cache_table :res_cache
  @cache_ttl 21_600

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

  # `String.trim/1` raises on a non-binary, and every path below now reaches a
  # real service guarded on a binary. A Source returns a tuple; it does not
  # raise at its callers.
  def search(query, _opts) when not is_binary(query), do: {:error, :invalid_query}

  def search(query, opts) do
    query = String.trim(query)

    if query == "" do
      {:error, :empty_query}
    else
      limit = Keyword.get(opts, :limit, 100)

      with :ok <- RateLimiter.check_rate_limit(@source_name) do
        if valid_ico?(query) do
          search_by_ico(query)
        else
          search_by_name(query, limit)
        end
      end
    end
  end

  @impl Source
  @spec get_details(String.t(), keyword()) ::
          {:ok, Source.details()} | {:error, Source.error_reason()}
  def get_details(source_id, opts \\ []) do
    ico = String.trim(source_id)

    unless valid_ico?(ico) do
      {:error, :invalid_ico}
    else
      include_activities = Keyword.get(opts, :include_activities, true)

      case get_from_cache(ico) do
        {:ok, cached_data} ->
          Logger.debug("RES cache hit for IČO: #{ico}")
          {:ok, cached_data}

        :miss ->
          with :ok <- RateLimiter.check_rate_limit(@source_name) do
            fetch_and_cache_entity(ico, include_activities)
          end
      end
    end
  end

  @impl Source
  @spec health_check() :: :ok | {:error, Source.error_reason()}
  def health_check do
    # Probes the register this adapter actually reads. The previous check hit
    # apl.czso.cz, which answers 404 for every path this adapter used, so it
    # could only ever report the adapter as unwell.
    #
    # 00025593 is ČSÚ's own IČO. `:not_found` counts as healthy too: it means
    # the register answered.
    case guarded(fn -> AresRes.fetch("00025593") end) do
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
        %Source.RateLimitStatus{
          limit: 60,
          remaining: 60,
          reset_at: DateTime.utc_now() |> DateTime.truncate(:second),
          current_usage: 0.0
        }
    end
  end

  ## Public API

  @doc """
  Validates Czech IČO using the official checksum algorithm.

  ## Examples

      iex> Res.valid_ico?("21893641")
      true

      iex> Res.valid_ico?("12345678")
      false
  """
  @spec valid_ico?(String.t()) :: boolean()
  def valid_ico?(ico) when is_binary(ico) do
    if String.match?(ico, ~r/^\d{8}$/) do
      # IČO validation: weighted sum mod 11
      sum =
        ico
        |> String.graphemes()
        |> Enum.take(7)
        |> Enum.with_index()
        |> Enum.reduce(0, fn {digit, index}, acc ->
          weight = 8 - index
          acc + String.to_integer(digit) * weight
        end)

      remainder = rem(sum, 11)

      control_digit =
        case remainder do
          0 -> 1
          1 -> 0
          _ -> 11 - remainder
        end

      last_digit = String.at(ico, 7) |> String.to_integer()
      control_digit == last_digit
    else
      false
    end
  end

  def valid_ico?(_), do: false

  @doc """
  NACE activity codes recorded for a subject.

  Returns the codes as published; they are not mapped to labels here, since the
  ČSÚ codebook that defines them is not in this repository.
  """
  @spec get_activities(String.t()) :: {:ok, [String.t()]} | {:error, term()}
  def get_activities(ico) when is_binary(ico) do
    # Charged to this adapter's own bucket as well, like `search/2` and
    # `get_details/2`. The shared `czech_ares` bucket protects the upstream
    # host; this one accounts for what this adapter spends.
    with :ok <- RateLimiter.check_rate_limit(@source_name) do
      fetch_activities(ico)
    end
  end

  def get_activities(_ico), do: {:error, :invalid_ico}

  defp fetch_activities(ico) do
    case guarded(fn -> AresRes.fetch(ico) end) do
      {:ok, extract} -> {:ok, extract.activities}
      {:error, reason} -> {:error, reason}
    end
  end

  ## Private Functions

  defp search_by_ico(ico) do
    case guarded(fn -> AresRes.fetch(ico) end) do
      {:ok, extract} -> {:ok, [format_as_search_result(extract)]}
      {:error, :not_found} -> {:ok, []}
      {:error, reason} -> {:error, reason}
    end
  end

  # RES is keyed by IČO: the sub-register accepts a lookup or a batch of IČOs
  # and has no name index. Names resolve through the ARES identity search, which
  # is the same upstream service and does index them.
  #
  # ARES answers one page of at most `limit` subjects. When it matched more, each result
  # carries `matches_total` and `truncated: true` in its metadata, so the page is not read
  # as every match (GitLab #2122). The page crosses the circuit breaker as an `{:ok, _}`
  # value: the breaker would wrap the bare `{:partial, _, _}` tuple as `{:ok, tuple}`.
  defp search_by_name(name, limit) do
    case guarded_external(fn -> name |> Ares.search_by_name(limit: limit) |> as_page() end) do
      {:ok, {:ares_page, entities, total}} ->
        {:ok, Enum.map(entities, &(&1 |> identity_as_search_result() |> mark_truncated(total)))}

      {:ok, entities} ->
        {:ok, Enum.map(entities, &identity_as_search_result/1)}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp as_page({:partial, entities, total}), do: {:ok, {:ares_page, entities, total}}
  defp as_page(result), do: result

  defp mark_truncated(result, total) do
    Map.update!(result, :metadata, &Map.merge(&1, %{matches_total: total, truncated: true}))
  end

  # Every register read runs under this module's circuit breaker. Business
  # outcomes are carried through it as successes and unwrapped after: a subject
  # absent from RES is an answer, and counting it as a failure would let healthy
  # lookups open a breaker shared with every other call this module makes.
  @business_outcomes [
    :not_found,
    :no_records,
    :invalid_ico,
    :rate_limited,
    :too_many_results,
    :empty_query
  ]

  # For calls into AresRes, which reaches the register through
  # `AresCommon.fetch/3` and therefore takes its own token. Charging one here as
  # well would spend two tokens from the shared bucket per lookup while
  # accounting for one — the very thing the shared bucket exists to prevent.
  defp guarded(fun) do
    fn -> fun.() |> wrap_business_outcome() end
    |> with_circuit_breaker(fallback: fn -> {:error, :service_unavailable} end)
    |> unwrap_business_outcome()
  end

  # For calls into `Ares.search_by_name/2`, which carries no throttle of its own
  # — that lives in `Ares.search/2`'s wrapper, which this path does not use — so
  # the request would otherwise reach the ARES host uncounted.
  defp guarded_external(fun) do
    guarded(fn ->
      case AresCommon.check_rate_limit() do
        :ok -> fun.()
        {:error, :rate_limited} -> {:error, :rate_limited}
      end
    end)
  end

  defp wrap_business_outcome({:error, reason}) when reason in @business_outcomes do
    {:ok, {:no_register_record, reason}}
  end

  defp wrap_business_outcome(result), do: result

  defp unwrap_business_outcome({:ok, {:no_register_record, reason}}), do: {:error, reason}
  defp unwrap_business_outcome(result), do: result

  defp format_detailed_entity(extract) do
    %{
      ico: extract.ico,
      name: extract.name,
      legal_form: extract.legal_form,
      address: extract.seat_address,
      municipality: extract.municipality,
      region: extract.region,
      registration_date: extract.registered_at,
      updated_at: extract.updated_at,
      nace_main: extract.predominant_activity,
      nace_main_2008: extract.predominant_activity_nace2008,
      institutional_sector: extract.institutional_sector,
      size_category: extract.size_band,
      territorial_unit: extract.territorial_unit,
      district_nuts_lau: extract.district_nuts_lau,
      source_url: extract.source_url,
      fetched_at: extract.retrieved_at
    }
  end

  defp format_as_search_result(extract) do
    %{
      source: :czech_res,
      source_id: extract.ico,
      title: extract.name || "Unknown",
      url: extract.source_url,
      data: format_detailed_entity(extract),
      confidence: 0.95,
      timestamp: extract.retrieved_at,
      metadata: %{
        region: extract.region || "Czech Republic",
        source_type: :official_registry
      }
    }
  end

  @doc """
  Maps an ARES identity-search entity onto this adapter's search-result shape.

  Public so the mapping can be exercised without network access; callers should
  use `search/2`. Results of a name search come from the ARES identity
  document, which answers who a subject is rather than how it is classified, so
  they are marked `resolved_via: :ares_identity_index` — a caller must not
  mistake one for a statistical record.
  """
  @spec identity_as_search_result(map()) :: map()
  def identity_as_search_result(entity) do
    ico = Map.get(entity, :ico)

    %{
      source: :czech_res,
      source_id: ico,
      title: Map.get(entity, :name) || "Unknown",
      url: AresCommon.detail_url(ico),
      data: entity,
      confidence: 0.9,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{
        region: "Czech Republic",
        source_type: :official_registry,
        resolved_via: :ares_identity_index
      }
    }
  end

  ## Caching

  defp get_from_cache(ico) do
    ensure_cache_table()

    case :ets.lookup(@cache_table, ico) do
      [{^ico, data, cached_at}] ->
        if cache_valid?(cached_at), do: {:ok, data}, else: :miss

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

  defp fetch_and_cache_entity(ico, include_activities) do
    case guarded(fn -> AresRes.fetch(ico) end) do
      {:ok, extract} ->
        formatted = format_detailed_entity(extract)

        formatted =
          if include_activities,
            do: Map.put(formatted, :activities, extract.activities),
            else: formatted

        put_in_cache(ico, formatted)
        {:ok, formatted}

      {:error, reason} ->
        {:error, reason}
    end
  end
end
