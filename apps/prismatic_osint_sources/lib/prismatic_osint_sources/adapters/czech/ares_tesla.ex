defmodule PrismaticOsintSources.Adapters.Czech.AresTesla do
  @moduledoc """
  Czech ARES Business Registry adapter with Tesla HTTP client and self-registration.

  **ARCHER SUPREME UPGRADE**: Tesla + Horde + Oban + register_tool integration

  Official Czech government business registry API providing comprehensive company data
  with enterprise-grade HTTP client, distributed execution, and automatic REST API exposure.

  ## Features

  - **Tesla HTTP Client**: Connection pooling, retry logic, telemetry
  - **Self-Registration**: Automatic UI + API exposure via register_tool
  - **Horde Registry**: Distributed process registry
  - **Oban Jobs**: Background execution with persistence
  - **Circuit Breaker**: Fault tolerance with exponential backoff
  - **Rate Limiting**: Conservative 60 req/min with burst handling
  - **Full Test Coverage**: Unit + integration + property-based tests

  ## API Documentation

  - Base URL: https://ares.gov.cz/ekonomicke-subjekty-v-be/rest/
  - Documentation: https://ares.gov.cz/dokumentace-rest-api

  ## ARES v3 requests (GitLab #2122)

  - Search: `POST /ekonomicke-subjekty/vyhledat` with a JSON `EkonomickeSubjektyKomplexFiltr`
    body: `{"ico": [ico]}` for an eight-digit IČO, `{"obchodniJmeno": name}` otherwise.
  - Detail: `GET /ekonomicke-subjekty/{ico}`, which answers the base record itself.

  Until #2122 the search sent `GET /ekonomicke-subjekty-vyhledavani?dotaz=...`, a path ARES
  does not have, the detail expected the record wrapped in `ekonomickeSubjekty`, and both
  read a `nazev` key the v3 record never carries (its name is `obchodniJmeno`). The adapter
  could not return a single company.

  A record is mapped from what the base record carries (captured records in
  `test/support/fixtures/ares/`): `pravniForma` is a three-digit code (named from
  `PrismaticOsintSources.Adapters.Czech.Ares.legal_form_names/0`), the registered office is
  `sidlo`, the registration date `datumVzniku`. The base record has no subject state, so
  `:state` is `nil`.

  A search page holding fewer subjects than its `pocetCelkem` is cut off: each result says
  so in its metadata (`matches_total`, `truncated: true`), and `execute_tool/2` reports
  `total_count` as the number ARES stated.
  """

  # Self-registration for UI + API exposure
  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "czech-ares-tesla",
    name: "Czech ARES Business Registry (Tesla)",
    description:
      "Official Czech government business registry with Tesla HTTP client and distributed execution",
    category: :czech,
    api_style: :search,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "Company Name or ICO",
        placeholder: "Navigara or 21893641",
        required: true
      },
      %{
        name: :limit,
        type: :text,
        label: "Result Limit",
        placeholder: "10",
        required: false
      }
    ],
    requires_auth: false,
    auth_env_var: nil,
    tags: ["czech", "business", "registry", "ares", "tesla", "distributed"]
  })

  # Tesla HTTP client with optimized middleware
  use PrismaticOsintSources.HTTPClient,
    base_url: "https://ares.gov.cz/ekonomicke-subjekty-v-be/rest",
    timeout: 30_000,
    retries: 3

  # Source behaviour for backward compatibility
  @behaviour PrismaticOsintCore.Behaviours.Source

  # Circuit breaker for fault tolerance
  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin,
    failure_threshold: 5,
    recovery_timeout: 30_000,
    success_threshold: 3

  require Logger

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.Infrastructure.RateLimiter
  alias PrismaticOsintSources.Adapters.Czech.Ares

  @source_name "czech_ares_tesla"
  @cache_table :ares_tesla_cache
  # 6 hours
  @cache_ttl 21_600

  ## Tool Behaviour Implementation (for register_tool)

  @impl PrismaticOsintCore.Tool
  @spec execute_tool(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def execute_tool(query, opts) do
    limit = Keyword.get(opts, :limit, 10) |> parse_integer(10)

    # Like search/2: a refused query is answered first, and the request goes through the
    # circuit breaker, so an ARES outage is not retried on every tool call.
    with :ok <- check_query(query) do
      with_circuit_breaker(
        fn ->
          with :ok <- RateLimiter.check_rate_limit(@source_name),
               {:ok, companies, total} <- search_page(query, limit) do
            {:ok, tool_result(query, limit, companies, total)}
          end
        end,
        fallback: fn -> {:error, :service_unavailable} end
      )
    end
  end

  @doc false
  # The tool answer for one search page; `total` is ARES's `pocetCelkem` (GitLab #2122).
  # Public for offline tests.
  @spec tool_result(String.t(), pos_integer(), [map()], non_neg_integer()) :: map()
  def tool_result(query, limit, companies, total) do
    %{
      query: query,
      limit: limit,
      results: format_results(companies, total),
      # How many subjects ARES matched, not how many were returned.
      total_count: total,
      truncated: total > length(companies),
      source: @source_name,
      cached: false,
      execution_time_ms: 0,
      api_version: "v3"
    }
  end

  ## Source Behaviour Implementation (backward compatibility)

  @impl Source
  @spec search(Source.query(), Source.options()) ::
          {:ok, [Source.search_result()]} | {:error, Source.error_reason()}
  def search(query, opts \\ []) do
    limit = Keyword.get(opts, :limit, 100)

    # A query refused without a request is not a failure of ARES: it is answered before the
    # circuit breaker, so repeated bad input cannot open it for valid searches.
    with :ok <- check_query(query) do
      with_circuit_breaker(
        fn ->
          with :ok <- RateLimiter.check_rate_limit(@source_name),
               {:ok, companies, total} <- search_page(query, limit) do
            {:ok, format_results(companies, total)}
          end
        end,
        fallback: fn -> {:error, :service_unavailable} end
      )
    end
  end

  @impl Source
  @spec get_details(Source.source_id(), Source.options()) ::
          {:ok, Source.details()} | {:error, Source.error_reason()}
  def get_details(source_id, _opts \\ []) do
    with_circuit_breaker(
      fn ->
        with :ok <- RateLimiter.check_rate_limit(@source_name),
             {:ok, company_data} <- get_by_ico(source_id) do
          {:ok, company_data}
        end
      end,
      fallback: fn -> {:error, :service_unavailable} end
    )
  end

  @impl Source
  @spec health_check() :: :ok | {:error, Source.error_reason()}
  def health_check do
    case http_get("/ciselniky") do
      {:ok, %Tesla.Env{status: 200}} -> :ok
      {:ok, %Tesla.Env{status: status}} -> {:error, {:http_error, status}}
      {:error, reason} -> {:error, reason}
    end
  end

  @impl Source
  @spec rate_limit_info() :: Source.RateLimitStatus.t()
  def rate_limit_info do
    status = RateLimiter.get_status(@source_name)

    %Source.RateLimitStatus{
      limit: 60,
      remaining: trunc(status.current_tokens),
      reset_at: DateTime.add(DateTime.utc_now(), 60),
      current_usage: (60 - status.current_tokens) / 60
    }
  end

  ## Request and response mapping (public for offline tests, GitLab #2122)

  @doc false
  # The `EkonomickeSubjektyKomplexFiltr` body of a search: an eight-digit IČO filters `ico`,
  # anything else `obchodniJmeno` (ARES's only free-text filter).
  @spec search_body(String.t(), pos_integer()) :: map()
  def search_body(query, limit) do
    query = String.trim(query)

    filter =
      if Regex.match?(~r/\A\d{8}\z/, query),
        do: %{"ico" => [query]},
        else: %{"obchodniJmeno" => query}

    Map.merge(filter, %{"start" => 0, "pocet" => limit |> max(1) |> min(1000)})
  end

  @doc false
  # Maps a `POST /ekonomicke-subjekty/vyhledat` answer to `{:ok, companies, total}`, where
  # `total` is ARES's `pocetCelkem`. A body that is not a search answer, or one that does not
  # say how many subjects matched, is an error, never an empty result.
  @spec parse_search_response(term()) ::
          {:ok, [map()], non_neg_integer()} | {:error, :invalid_response}
  def parse_search_response(%{"pocetCelkem" => 0}), do: {:ok, [], 0}

  def parse_search_response(%{"ekonomickeSubjekty" => subjects, "pocetCelkem" => total})
      when is_list(subjects) and is_integer(total) and total > 0 do
    companies = Enum.map(subjects, &parse_company_data/1)

    if Enum.any?(companies, &is_nil/1),
      do: {:error, :invalid_response},
      else: {:ok, companies, total}
  end

  def parse_search_response(_body), do: {:error, :invalid_response}

  @doc false
  # Maps the answer of `GET /ekonomicke-subjekty/{ico}`, which is the base record itself. A
  # record of another subject is not this company.
  @spec parse_detail_response(term(), String.t()) :: {:ok, map()} | {:error, :invalid_response}
  def parse_detail_response(%{"ico" => ico} = record, ico) do
    case parse_company_data(record) do
      nil -> {:error, :invalid_response}
      company -> {:ok, company}
    end
  end

  def parse_detail_response(_body, _ico), do: {:error, :invalid_response}

  ## Private Functions - Tesla HTTP Implementation

  # An empty name would be answered 400 VSTUP_PRAZDNY; it is refused without a request.
  defp check_query(query) when is_binary(query) do
    if String.trim(query) == "", do: {:error, :empty_query}, else: :ok
  end

  defp check_query(_query), do: {:error, :invalid_query}

  defp search_page(query, limit) do
    with :ok <- check_query(query), do: cached_search(query, limit)
  end

  defp cached_search(query, limit) do
    cache_key = {:search, query, limit}

    case get_cached(cache_key) do
      {:ok, {companies, total}} ->
        Logger.debug("ARES Tesla cache hit: #{query}")
        {:ok, companies, total}

      :miss ->
        Logger.debug("ARES Tesla cache miss: #{query}")
        perform_search_request(query, limit, cache_key)
    end
  end

  defp perform_search_request(query, limit, cache_key) do
    case http_post("/ekonomicke-subjekty/vyhledat", search_body(query, limit)) do
      {:ok, response} ->
        with {:ok, json_body} <- extract_json(response),
             {:ok, companies, total} <- parse_search_response(json_body) do
          put_cache(cache_key, {companies, total})
          {:ok, companies, total}
        end

      {:error, reason} ->
        Logger.error("ARES Tesla search failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp get_by_ico(ico) do
    cache_key = {:detail, ico}

    case get_cached(cache_key) do
      {:ok, cached_result} ->
        {:ok, cached_result}

      :miss ->
        perform_detail_request(ico, cache_key)
    end
  end

  defp perform_detail_request(ico, cache_key) do
    case http_get("/ekonomicke-subjekty/#{ico}") do
      {:ok, response} ->
        with {:ok, json_body} <- extract_json(response),
             {:ok, company} <- parse_detail_response(json_body, ico) do
          put_cache(cache_key, company)
          {:ok, company}
        end

      {:error, reason} ->
        Logger.error("ARES Tesla detail failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  ## Private Functions - Response Parsing

  defp parse_company_data(%{"ico" => ico, "obchodniJmeno" => name} = data)
       when is_binary(ico) and is_binary(name) do
    legal_form = data["pravniForma"]

    %{
      ico: ico,
      name: name,
      legal_form: legal_form,
      legal_form_name: legal_form && Map.get(Ares.legal_form_names(), legal_form),
      # The base record carries no subject state (`stavSubjektu` is a VR field).
      state: nil,
      address: parse_address(data["sidlo"]),
      registration_date: parse_date(data["datumVzniku"]),
      termination_date: parse_date(data["datumZaniku"]),
      source: @source_name,
      source_id: ico,
      confidence: 0.95
    }
  end

  defp parse_company_data(_), do: nil

  defp parse_address(%{} = address) do
    %{
      full_address: address["textovaAdresa"],
      street: address["nazevUlice"],
      city: address["nazevObce"],
      postal_code: address["psc"] && to_string(address["psc"]),
      country: address["kodStatu"]
    }
  end

  defp parse_address(_), do: nil

  defp parse_date(date_string) when is_binary(date_string) do
    case Date.from_iso8601(date_string) do
      {:ok, date} -> date
      _ -> nil
    end
  end

  defp parse_date(_), do: nil

  # A page holding fewer subjects than ARES matched says so on every result.
  @doc false
  # Source results for one search page: each carries `matches_total` and `truncated: true`
  # when ARES matched more subjects than the page holds (GitLab #2122). Public for tests.
  @spec format_results([map()], non_neg_integer()) :: [map()]
  def format_results(companies, total) do
    marks =
      if total > length(companies), do: %{matches_total: total, truncated: true}, else: %{}

    Enum.map(companies, &format_as_search_result(&1, marks))
  end

  defp format_as_search_result(%{ico: ico, name: name} = company, marks) do
    %{
      source: :czech_ares,
      source_id: ico,
      title: name,
      url: "https://ares.gov.cz/ekonomicke-subjekty-v-be/rest/ekonomicke-subjekty/#{ico}",
      data: Map.take(company, [:legal_form, :legal_form_name, :state, :address]),
      confidence: Map.get(company, :confidence, 0.95),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata:
        Map.merge(%{snippet: "Czech company #{ico}: #{name}", source_name: @source_name}, marks)
    }
  end

  ## Private Functions - Caching (ETS)

  defp ensure_cache_table do
    case :ets.whereis(@cache_table) do
      :undefined ->
        :ets.new(@cache_table, [:set, :public, :named_table, read_concurrency: true])
        :ok

      _ref ->
        :ok
    end
  end

  defp get_cached(key) do
    ensure_cache_table()

    case :ets.lookup(@cache_table, key) do
      [{^key, value, expires_at}] ->
        if DateTime.compare(DateTime.utc_now(), expires_at) == :lt do
          {:ok, value}
        else
          :ets.delete(@cache_table, key)
          :miss
        end

      [] ->
        :miss
    end
  end

  defp put_cache(key, value) do
    ensure_cache_table()
    expires_at = DateTime.add(DateTime.utc_now(), @cache_ttl)
    :ets.insert(@cache_table, {key, value, expires_at})
    :ok
  end

  ## Private Functions - Utilities

  defp parse_integer(value, default) when is_binary(value) do
    case Integer.parse(value) do
      {int, _} -> int
      :error -> default
    end
  end

  defp parse_integer(value, _default) when is_integer(value), do: value
  defp parse_integer(_value, default), do: default
end
