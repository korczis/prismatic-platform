defmodule PrismaticOsintSources.Adapters.Czech.Podnikatel do
  @moduledoc """
  Podnikatel.cz adapter for Czech business intelligence.

  Commercial business registry and portal providing comprehensive company data,
  financial information, business ratings, and news aggregation.

  ## Features

  - Complete company search and details
  - Financial data and business ratings
  - ICO (identification number) validation algorithm
  - ETS caching with configurable TTL (default: 4 hours)
  - Rate limiting integration with `PrismaticOsintCore.Infrastructure.RateLimiter`
  - Telemetry integration for monitoring
  - Benchee-compatible benchmarking
  - Autocrawler integration ready

  ## API Documentation

  - Base URL: https://www.podnikatel.cz/api/v2
  - Website: https://www.podnikatel.cz/
  - Category: business_registry, commercial
  - Region: Czech Republic

  ## Rate Limiting

  - Implemented: 5 requests/second, 120/minute, 5000/day
  - Cache TTL: 4 hours

  ## Examples

      # Search by company name
      {:ok, results} = Podnikatel.search("Navigara AI", limit: 10)

      # Get company by IČO
      {:ok, company} = Podnikatel.get_details("21893641")

      # Search with options
      {:ok, companies} = Podnikatel.search("Praha", include_ratings: true)

      # Health check
      :ok = Podnikatel.health_check()

      # Rate limit status
      %RateLimitStatus{...} = Podnikatel.rate_limit_info()

  ## Integration with Source Behaviour

  This adapter implements the `PrismaticOsintCore.Behaviours.Source` behaviour,
  providing standardized OSINT source interface for seamless integration with
  the investigation framework.

  **Phase 1 - GARDEN Migration from SIG**
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "czech-podnikatel",
    name: "Czech Podnikatel.cz",
    description:
      "Czech entrepreneur and business database with company profiles and financial data",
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
    tags: ["czech", "business", "entrepreneur", "company-profiles", "podnikatel"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Source

  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  require Logger

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  @base_url "https://www.podnikatel.cz"
  # Reserved for future API integration
  # @api_url "https://www.podnikatel.cz/api/v2"
  @ares_api_url "https://ares.gov.cz/ekonomicke-subjekty-v-be/rest/ekonomicke-subjekty"
  @ares_search_url "https://ares.gov.cz/ekonomicke-subjekty-v-be/rest/ekonomicke-subjekty/vyhledat"
  @source_name "czech_podnikatel"
  @cache_table :podnikatel_cache
  @cache_ttl 14_400

  # Rate limit configuration
  @rate_limit_per_second 5
  @rate_limit_per_minute 120
  @rate_limit_per_day 5_000

  # Timeout configuration
  @default_timeout 15_000

  ## ETS Cache Management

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
    start_time = System.monotonic_time(:microsecond)
    limit = Keyword.get(opts, :limit, 50)
    include_ratings = Keyword.get(opts, :include_ratings, true)
    timeout = Keyword.get(opts, :timeout, @default_timeout)

    # Emit telemetry start event
    :telemetry.execute(
      [:prismatic, :osint, :podnikatel, :search, :start],
      %{system_time: System.system_time()},
      %{query: query, limit: limit}
    )

    result =
      with :ok <- safe_check_rate_limit() do
        case do_search(query, limit, include_ratings, timeout) do
          {:ok, results} ->
            {:ok, format_page(results, limit, nil)}

          # The caller's `:limit` bounds the answer; how many subjects ARES matched stays
          # on each result, so the page is not read as every match (GitLab #2122).
          {:partial, results, total} ->
            {:ok, format_page(results, limit, total)}

          {:error, reason} ->
            {:error, reason}
        end
      end

    # Emit telemetry stop event
    duration = System.monotonic_time(:microsecond) - start_time

    :telemetry.execute(
      [:prismatic, :osint, :podnikatel, :search, :stop],
      %{duration: duration},
      %{query: query, limit: limit, result: result_status(result)}
    )

    result
  end

  @impl Source
  @spec get_details(String.t(), keyword()) ::
          {:ok, Source.details()} | {:error, Source.error_reason()}
  def get_details(source_id, opts \\ []) do
    start_time = System.monotonic_time(:microsecond)
    include_ratings = Keyword.get(opts, :include_ratings, true)
    include_financial = Keyword.get(opts, :include_financial, true)
    timeout = Keyword.get(opts, :timeout, @default_timeout)

    # Emit telemetry start event
    :telemetry.execute(
      [:prismatic, :osint, :podnikatel, :get_details, :start],
      %{system_time: System.system_time()},
      %{source_id: source_id}
    )

    result =
      with :ok <- validate_ico(source_id),
           :ok <- safe_check_rate_limit(),
           {:ok, entity} <- fetch_entity(source_id, include_ratings, include_financial, timeout) do
        {:ok, entity}
      end

    # Emit telemetry stop event
    duration = System.monotonic_time(:microsecond) - start_time

    :telemetry.execute(
      [:prismatic, :osint, :podnikatel, :get_details, :stop],
      %{duration: duration},
      %{source_id: source_id, result: result_status(result)}
    )

    result
  end

  @impl Source
  @spec health_check() :: :ok | {:error, Source.error_reason()}
  def health_check do
    # Try to fetch the main page to verify connectivity
    case make_request("#{@base_url}/", %{}, @default_timeout) do
      {:ok, _} -> :ok
      {:error, reason} -> {:error, {:health_check_failed, reason}}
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
          current_usage: (max_tokens - current_tokens) / max(max_tokens, 1)
        }

      _ ->
        default_rate_limit_status()
    end
  rescue
    ArgumentError ->
      # ETS table might not exist yet (e.g., in benchmark/test context)
      default_rate_limit_status()
  end

  defp default_rate_limit_status do
    %Source.RateLimitStatus{
      limit: @rate_limit_per_minute,
      remaining: @rate_limit_per_minute,
      reset_at: DateTime.utc_now() |> DateTime.truncate(:second),
      current_usage: 0.0
    }
  end

  # Safe wrapper for rate limit check that handles missing ETS table
  defp safe_check_rate_limit do
    RateLimiter.check_rate_limit(@source_name)
  rescue
    ArgumentError ->
      # ETS table might not exist yet - allow the request
      :ok
  end

  ## Public API - Podnikatel-specific functionality

  @doc """
  Get company information by IČO (identification number).

  ## Examples

      iex> alias PrismaticOsintSources.Adapters.Czech.Podnikatel
      iex> Podnikatel.get_by_ico("invalid")
      {:error, :invalid_ico_format}
  """
  @spec get_by_ico(String.t(), keyword()) ::
          {:ok, map()} | {:error, Source.error_reason()}
  def get_by_ico(ico, opts \\ []) when is_binary(ico) do
    get_details(ico, opts)
  end

  @doc """
  Search for companies by name.

  Returns `{:ok, results}` on success or `{:error, reason}` on failure.
  """
  @spec search_by_name(String.t(), keyword()) ::
          {:ok, [map()]} | {:error, Source.error_reason()}
  def search_by_name(name, opts \\ []) when is_binary(name) do
    search(name, opts)
  end

  @doc """
  Get related documents for a company.

  Returns `{:ok, documents}` on success or `{:error, reason}` on failure.
  Requires valid IČO format and checksum.
  """
  @spec get_documents(String.t(), keyword()) ::
          {:ok, [map()]} | {:error, Source.error_reason()}
  def get_documents(ico, opts \\ []) when is_binary(ico) do
    timeout = Keyword.get(opts, :timeout, @default_timeout)
    max_results = Keyword.get(opts, :max_results, 20)

    with :ok <- validate_ico(ico),
         :ok <- safe_check_rate_limit() do
      fetch_documents(ico, max_results, timeout)
    end
  end

  @doc """
  Get business relationships for a company.

  Returns `{:ok, relationships}` on success or `{:error, reason}` on failure.
  Relationships include ownership, directors, and other business connections.
  """
  @spec get_relationships(String.t(), keyword()) ::
          {:ok, [map()]} | {:error, Source.error_reason()}
  def get_relationships(ico, opts \\ []) when is_binary(ico) do
    timeout = Keyword.get(opts, :timeout, @default_timeout)
    max_depth = Keyword.get(opts, :max_depth, 1)

    with :ok <- validate_ico(ico),
         :ok <- safe_check_rate_limit() do
      fetch_relationships(ico, max_depth, timeout)
    end
  end

  @doc """
  Validate Czech IČO (identification number) format and checksum.

  The IČO is an 8-digit number with a weighted checksum algorithm.

  ## Examples

      iex> alias PrismaticOsintSources.Adapters.Czech.Podnikatel
      iex> Podnikatel.valid_ico?("21893641")
      true

      iex> alias PrismaticOsintSources.Adapters.Czech.Podnikatel
      iex> Podnikatel.valid_ico?("12345678")
      false

      iex> alias PrismaticOsintSources.Adapters.Czech.Podnikatel
      iex> Podnikatel.valid_ico?("invalid")
      false
  """
  @spec valid_ico?(String.t()) :: boolean()
  def valid_ico?(ico) when is_binary(ico) do
    case validate_ico(ico) do
      :ok -> true
      {:error, _} -> false
    end
  end

  def valid_ico?(_), do: false

  @doc """
  Get adapter metadata for registry and discovery.
  """
  @spec metadata() :: map()
  def metadata do
    %{
      id: :podnikatel,
      name: "Podnikatel.cz",
      description: "Czech commercial business registry and portal",
      url: @base_url,
      country: "CZ",
      language: "cs",
      category: :business_registry,
      source_type: :commercial,
      data_types: [:entity, :document, :relationship],
      entity_types: [:company, :entrepreneur, :self_employed],
      reliability: 0.75,
      priority: 5,
      rate_limits: %{
        max_per_second: @rate_limit_per_second,
        max_per_minute: @rate_limit_per_minute,
        max_per_day: @rate_limit_per_day
      },
      cache_ttl: @cache_ttl,
      features: [
        :basic_info,
        :address,
        :legal_form,
        :financial_data,
        :business_ratings,
        :news_articles,
        :business_connections,
        :ico_validation
      ],
      requires_api_key: false,
      supports: %{
        bulk_search: false,
        entity_details: true,
        documents: true,
        relationships: true,
        authentication: false
      }
    }
  end

  ## Private Functions - ICO Validation

  defp validate_ico(ico) when is_binary(ico) do
    trimmed = String.trim(ico)

    cond do
      not Regex.match?(~r/^\d{8}$/, trimmed) ->
        {:error, :invalid_ico_format}

      not valid_ico_checksum?(trimmed) ->
        {:error, :invalid_ico_checksum}

      true ->
        :ok
    end
  end

  defp validate_ico(_), do: {:error, :invalid_ico_format}

  defp valid_ico_checksum?(ico) do
    # Czech ICO validation algorithm
    # Weights: 8, 7, 6, 5, 4, 3, 2 for first 7 digits
    # Control digit = (11 - (sum mod 11)) mod 10

    digits =
      ico
      |> String.graphemes()
      |> Enum.map(&String.to_integer/1)

    weights = [8, 7, 6, 5, 4, 3, 2]

    weighted_sum =
      digits
      |> Enum.take(7)
      |> Enum.zip(weights)
      |> Enum.reduce(0, fn {digit, weight}, acc -> acc + digit * weight end)

    remainder = rem(weighted_sum, 11)

    expected_control =
      case remainder do
        0 -> 1
        1 -> 0
        _ -> 11 - remainder
      end

    actual_control = Enum.at(digits, 7)
    expected_control == actual_control
  end

  ## Private Functions - Search

  defp do_search(query, max_results, include_ratings, timeout) do
    normalized = normalize_query(query)

    case normalized do
      %{ico: ico} ->
        # Direct ICO lookup
        case fetch_entity(ico, include_ratings, true, timeout) do
          {:ok, entity} -> {:ok, [entity]}
          {:error, :not_found} -> {:ok, []}
          {:error, reason} -> {:error, reason}
        end

      %{name: name} ->
        search_by_company_name(name, max_results, include_ratings, timeout)

      %{search_term: term} ->
        # Try ICO first, then name
        if valid_ico?(term) do
          case fetch_entity(term, include_ratings, true, timeout) do
            {:ok, entity} ->
              {:ok, [entity]}

            {:error, :not_found} ->
              search_by_company_name(term, max_results, include_ratings, timeout)

            {:error, reason} ->
              {:error, reason}
          end
        else
          search_by_company_name(term, max_results, include_ratings, timeout)
        end
    end
  end

  defp normalize_query(query) when is_binary(query) do
    trimmed = String.trim(query)

    cond do
      trimmed == "" ->
        %{search_term: ""}

      valid_ico?(trimmed) ->
        %{ico: trimmed}

      String.match?(trimmed, ~r/[^\d\s]/) ->
        %{name: trimmed}

      true ->
        %{search_term: trimmed}
    end
  end

  defp normalize_query(query) when is_map(query), do: query
  defp normalize_query(_), do: %{search_term: ""}

  defp search_by_company_name(name, max_results, _include_ratings, timeout) do
    # Use ARES API for searching (Podnikatel.cz search uses JavaScript rendering)
    # ARES returns ICO numbers which we can then use to fetch details from Podnikatel.cz
    case search_via_ares(name, max_results, timeout) do
      {:ok, {results, total}} when total > length(results) ->
        {:partial, results, total}

      {:ok, {results, _total}} ->
        {:ok, results}

      {:error, reason} ->
        Logger.error("Podnikatel.cz search failed via ARES: #{inspect(reason)}")
        {:error, reason}
    end
  end

  # The page size is `pocet`; ARES does not read `maxPocet`, which this search used to
  # send, so the caller's limit was ignored (GitLab #2122).
  defp search_via_ares(name, max_results, timeout) do
    body = Jason.encode!(%{obchodniJmeno: name, pocet: max_results})

    options = [
      url: @ares_search_url,
      headers: [
        {"Accept", "application/json"},
        {"Content-Type", "application/json"},
        {"User-Agent", "Prismatic OSINT Platform/1.0 (+https://prismatic.io)"}
      ],
      body: body,
      receive_timeout: timeout,
      retry: :transient,
      retry_log_level: :debug,
      max_retries: 2
    ]

    # The page and ARES's total travel as one `{:ok, _}` value: the circuit breaker
    # passes `{:ok, _}` and `{:error, _}` through and would wrap any other shape.
    with_circuit_breaker(
      fn -> options |> with_test_options() |> Req.post() |> ares_search_answer() end,
      fallback: fn -> {:error, :circuit_open} end
    )
  end

  @doc false
  # Classifies ARES's answer to the name search (GitLab #2122) as `{:ok, {page, total}}`,
  # `total` being ARES's `pocetCelkem`. Only `pocetCelkem: 0` is "nothing matched": a body
  # that is not a search result, or a list without `pocetCelkem` (which cannot say whether
  # it is complete), is an error, never `{:ok, {[], _}}`. Public for offline tests.
  @spec ares_search_answer({:ok, map()} | {:error, term()}) ::
          {:ok, {[map()], non_neg_integer()}} | {:error, term()}
  def ares_search_answer({:ok, %{status: 200, body: body}}) when is_binary(body) do
    case Jason.decode(body) do
      {:ok, decoded} -> ares_search_answer({:ok, %{status: 200, body: decoded}})
      {:error, _} -> {:error, :ares_parse_failed}
    end
  end

  def ares_search_answer({:ok, %{status: 200, body: %{"pocetCelkem" => 0}}}), do: {:ok, {[], 0}}

  # An empty page under a positive total contradicts itself and falls through to the error.
  def ares_search_answer(
        {:ok,
         %{
           status: 200,
           body: %{"ekonomickeSubjekty" => [_ | _] = subjects, "pocetCelkem" => total}
         }}
      )
      when is_integer(total) and total > 0 do
    {:ok, {Enum.map(subjects, &parse_ares_subject/1), total}}
  end

  def ares_search_answer({:ok, %{status: 200, body: other}}) do
    {:error, {:unexpected_response, other |> inspect() |> String.slice(0, 200)}}
  end

  def ares_search_answer({:ok, %{status: status}}) do
    Logger.warning("ARES search API error: status=#{status}")
    {:error, {:ares_error, status}}
  end

  def ares_search_answer({:error, reason}) do
    Logger.warning("ARES search request failed: #{inspect(reason)}")
    {:error, {:ares_request_failed, reason}}
  end

  # Extra `Req` options for the ARES search from the application environment, merged over
  # the request's own: the `:ares_req_options` seam the `Ares` adapter reads. Only the
  # offline tests set it (an `:adapter` answering with a captured body); unset elsewhere.
  defp with_test_options(options) do
    Keyword.merge(options, Application.get_env(:prismatic_osint_sources, :ares_req_options, []))
  end

  defp parse_ares_subject(subject) do
    address = Map.get(subject, "sidlo", %{})

    %{
      ico: Map.get(subject, "ico", ""),
      name: Map.get(subject, "obchodniJmeno", ""),
      legal_form: Map.get(subject, "pravniForma", ""),
      date_created: Map.get(subject, "datumVzniku"),
      date_updated: Map.get(subject, "datumAktualizace"),
      address: %{
        street: Map.get(address, "nazevUlice", ""),
        city: Map.get(address, "nazevObce", ""),
        zip: Map.get(address, "psc"),
        country: "CZ",
        full: Map.get(address, "textovaAdresa", "")
      },
      source: "ARES",
      source_url: "https://ares.gov.cz/ekonomicke-subjekty/#{Map.get(subject, "ico", "")}"
    }
  end

  ## Private Functions - Entity Fetching

  defp fetch_entity(ico, include_ratings, include_financial, timeout) do
    cache_key = "entity:#{ico}:#{include_ratings}:#{include_financial}"

    case get_from_cache(cache_key) do
      {:ok, cached} ->
        Logger.debug("Podnikatel.cz cache hit for IČO: #{ico}")
        {:ok, cached}

      :miss ->
        fetch_and_cache_entity(ico, cache_key, include_ratings, include_financial, timeout)
    end
  end

  defp fetch_and_cache_entity(ico, cache_key, include_ratings, include_financial, timeout) do
    # First, get company name from ARES to construct the Podnikatel.cz URL
    # The new URL format requires a slug: /rejstrik/{company-slug}-{ico}/
    with {:ok, company_name} <- get_company_name_from_ares(ico, timeout),
         slug <- generate_url_slug(company_name),
         url <- "#{@base_url}/rejstrik/#{slug}-#{ico}/",
         {:ok, body} <- make_request(url, %{}, timeout) do
      case parse_entity_details(body, ico, include_ratings, include_financial) do
        {:ok, entity} ->
          # Enrich with ARES data if available
          enriched_entity = Map.put(entity, :source_url, url)
          put_in_cache(cache_key, enriched_entity)
          {:ok, enriched_entity}

        {:error, reason} ->
          {:error, reason}
      end
    else
      {:error, :ares_not_found} ->
        Logger.warning("Company IČO #{ico} not found in ARES registry")
        {:error, :not_found}

      {:error, :not_found} ->
        {:error, :not_found}

      {:error, reason} ->
        Logger.error("Podnikatel.cz entity fetch failed for IČO #{ico}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  ## Private Functions - Documents

  defp fetch_documents(ico, _max_results, timeout) do
    # Documents endpoint uses the new URL structure
    with {:ok, company_name} <- get_company_name_from_ares(ico, timeout) do
      slug = generate_url_slug(company_name)
      url = "#{@base_url}/rejstrik/#{slug}-#{ico}/dokumenty/"

      case make_request(url, %{}, timeout) do
        {:ok, body} ->
          parse_documents(body, ico)

        {:error, reason} ->
          Logger.warning(
            "Podnikatel.cz documents fetch failed for IČO #{ico}: #{inspect(reason)}"
          )

          # Documents may not be available
          {:ok, []}
      end
    else
      {:error, _} ->
        Logger.warning(
          "Podnikatel.cz documents fetch failed: cannot resolve company name for IČO #{ico}"
        )

        {:ok, []}
    end
  end

  ## Private Functions - Relationships

  defp fetch_relationships(ico, _max_depth, timeout) do
    # Relationships endpoint uses the new URL structure
    with {:ok, company_name} <- get_company_name_from_ares(ico, timeout) do
      slug = generate_url_slug(company_name)
      url = "#{@base_url}/rejstrik/#{slug}-#{ico}/vazby/"

      case make_request(url, %{}, timeout) do
        {:ok, body} ->
          parse_relationships(body, ico)

        {:error, reason} ->
          Logger.warning(
            "Podnikatel.cz relationships fetch failed for IČO #{ico}: #{inspect(reason)}"
          )

          # Relationships may not be available
          {:ok, []}
      end
    else
      {:error, _} ->
        Logger.warning(
          "Podnikatel.cz relationships fetch failed: cannot resolve company name for IČO #{ico}"
        )

        {:ok, []}
    end
  end

  ## Private Functions - ARES Integration

  @doc false
  @spec get_company_name_from_ares(String.t(), non_neg_integer()) ::
          {:ok, String.t()} | {:error, :ares_not_found | term()}
  defp get_company_name_from_ares(ico, timeout) do
    url = "#{@ares_api_url}/#{ico}"

    options = [
      url: url,
      headers: [
        {"Accept", "application/json"},
        {"User-Agent", "Prismatic OSINT Platform/1.0 (+https://prismatic.io)"}
      ],
      receive_timeout: timeout,
      retry: :transient,
      retry_log_level: :debug,
      max_retries: 2
    ]

    with_circuit_breaker(
      fn ->
        case Req.get(options) do
          {:ok, %{status: 200, body: body}} when is_map(body) ->
            case Map.get(body, "obchodniJmeno") do
              nil -> {:error, :ares_not_found}
              name when is_binary(name) -> {:ok, name}
              _ -> {:error, :ares_not_found}
            end

          {:ok, %{status: 200, body: body}} when is_binary(body) ->
            # Response wasn't parsed as JSON - try to decode
            case Jason.decode(body) do
              {:ok, %{"obchodniJmeno" => name}} when is_binary(name) -> {:ok, name}
              _ -> {:error, :ares_not_found}
            end

          {:ok, %{status: 404}} ->
            {:error, :ares_not_found}

          {:ok, %{status: status}} ->
            Logger.warning("ARES API error for IČO #{ico}: status=#{status}")
            {:error, {:ares_error, status}}

          {:error, reason} ->
            Logger.warning("ARES request failed for IČO #{ico}: #{inspect(reason)}")
            {:error, {:ares_request_failed, reason}}
        end
      end,
      fallback: fn -> {:error, :circuit_open} end
    )
  end

  @doc false
  @spec generate_url_slug(String.t()) :: String.t()
  defp generate_url_slug(company_name) do
    company_name
    # Normalize unicode to ASCII (ř -> r, ě -> e, etc.)
    |> :unicode.characters_to_nfc_binary()
    |> String.downcase()
    # Replace Czech specific characters
    |> String.replace(~r/[áàâä]/, "a")
    |> String.replace(~r/[čć]/, "c")
    |> String.replace(~r/[ďđ]/, "d")
    |> String.replace(~r/[éèêë]/, "e")
    |> String.replace(~r/[ě]/, "e")
    |> String.replace(~r/[íìîï]/, "i")
    |> String.replace(~r/[ňñ]/, "n")
    |> String.replace(~r/[óòôö]/, "o")
    |> String.replace(~r/[ř]/, "r")
    |> String.replace(~r/[šś]/, "s")
    |> String.replace(~r/[ťț]/, "t")
    |> String.replace(~r/[úùûü]/, "u")
    |> String.replace(~r/[ů]/, "u")
    |> String.replace(~r/[ýÿ]/, "y")
    |> String.replace(~r/[žź]/, "z")
    # Replace non-alphanumeric with hyphens
    |> String.replace(~r/[^a-z0-9]+/, "-")
    # Remove leading/trailing hyphens
    |> String.trim("-")
    # Collapse multiple hyphens
    |> String.replace(~r/-+/, "-")
  end

  ## Private Functions - HTTP Requests

  defp make_request(url, params, timeout) do
    query_string = if Enum.empty?(params), do: "", else: "?" <> URI.encode_query(params)
    full_url = url <> query_string

    Logger.debug("Podnikatel.cz request: #{full_url}")

    options = [
      url: full_url,
      headers: [
        {"Accept", "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8"},
        {"Accept-Language", "cs,en;q=0.5"},
        {"User-Agent", "Prismatic OSINT Platform/1.0 (+https://prismatic.io)"}
      ],
      receive_timeout: timeout,
      retry: :transient,
      retry_log_level: :debug,
      max_retries: 3
    ]

    with_circuit_breaker(
      fn ->
        case Req.get(options) do
          {:ok, %{status: 200, body: body}} ->
            {:ok, body}

          {:ok, %{status: 404}} ->
            {:error, :not_found}

          {:ok, %{status: 429}} ->
            Logger.warning("Podnikatel.cz rate limit exceeded")
            {:error, :rate_limited}

          {:ok, %{status: status, body: body}} ->
            Logger.error("Podnikatel.cz API error: status=#{status}")
            {:error, {:api_error, status, inspect(body)}}

          {:error, %{reason: reason}} ->
            Logger.error("Podnikatel.cz request failed: #{inspect(reason)}")
            {:error, {:request_failed, reason}}

          {:error, reason} ->
            Logger.error("Podnikatel.cz unexpected error: #{inspect(reason)}")
            {:error, {:unexpected_error, reason}}
        end
      end,
      fallback: fn -> {:error, :circuit_open} end
    )
  end

  ## Private Functions - HTML Parsing
  # NOTE: parse_search_results and __parse_search_result_item removed - not currently used

  defp extract_ico_from_element(element) do
    # Try different selectors for ICO
    ico =
      extract_text(element, ".ico, .company-ico, td.ico") ||
        extract_attr(element, "a[href*='/firma/']", "href")

    case ico do
      nil ->
        nil

      text when is_binary(text) ->
        cond do
          # Check if it's a URL with /firma/
          String.contains?(text, "/firma/") ->
            # Extract ICO from URL like /rejstrik-firem/firma/12345678/
            case Regex.run(~r|/firma/(\d{8})|, text) do
              [_, ico_match] -> ico_match
              _ -> nil
            end

          true ->
            # Clean ICO text
            cleaned = String.replace(text, ~r/[^\d]/, "")
            if String.length(cleaned) == 8, do: cleaned, else: nil
        end

      _ ->
        nil
    end
  end

  defp parse_entity_details(html, ico, _include_ratings, _include_financial)
       when is_binary(html) do
    case Floki.parse_document(html) do
      {:ok, document} ->
        entity = %{
          ico: ico,
          name: extract_text(document, "h1.company-name, .company-title h1, h1") |> clean_text(),
          legal_form: extract_text(document, ".legal-form, .pravni-forma") |> clean_text(),
          address: parse_address(document),
          status: extract_status(document),
          registration_date: extract_date(document, ".registration-date, .datum-vzniku"),
          industry: extract_text(document, ".industry, .cinnost") |> clean_text(),
          financial_data: parse_financial_data(document),
          ratings: parse_ratings(document),
          website: extract_attr(document, "a.company-website, a[rel='external']", "href"),
          email: extract_text(document, ".email, .company-email") |> clean_text(),
          phone: extract_text(document, ".phone, .company-phone") |> clean_text(),
          source: "Podnikatel.cz",
          source_url: "#{@base_url}/rejstrik-firem/firma/#{ico}/",
          last_updated: DateTime.utc_now() |> DateTime.truncate(:second),
          confidence: 0.75
        }

        {:ok, entity}

      {:error, reason} ->
        Logger.warning("Podnikatel.cz entity parsing failed: #{inspect(reason)}")
        {:error, :parsing_failed}
    end
  rescue
    e in [ArgumentError, RuntimeError, MatchError, FunctionClauseError, KeyError] ->
      Logger.error("Podnikatel.cz entity parse error: #{Exception.message(e)}")
      {:error, :parsing_failed}
  end

  defp parse_entity_details(_, _, _, _), do: {:error, :invalid_response}

  defp parse_address(document) do
    address_text = extract_text(document, ".address, .company-address, .sidlo")

    if address_text && address_text != "" do
      %{
        formatted: String.trim(address_text),
        country: "Česká republika"
      }
    else
      nil
    end
  end

  defp extract_status(document) do
    status_text = extract_text(document, ".status, .company-status, .stav")

    cond do
      status_text && String.contains?(String.downcase(status_text), "aktivní") ->
        "active"

      status_text && String.contains?(String.downcase(status_text), "zaniklá") ->
        "terminated"

      status_text && String.contains?(String.downcase(status_text), "v likvidaci") ->
        "in_liquidation"

      true ->
        "unknown"
    end
  end

  defp parse_financial_data(document) do
    revenue = extract_number(document, ".revenue, .trzby")
    profit = extract_number(document, ".profit, .zisk")
    employees = extract_number(document, ".employees, .zamestnanci")

    if revenue || profit || employees do
      %{
        revenue: revenue,
        profit: profit,
        employees_count: employees
      }
    else
      nil
    end
  end

  defp parse_ratings(document) do
    overall = extract_number(document, ".rating-overall, .hodnoceni")
    financial_health = extract_number(document, ".rating-financial, .financni-zdravi")

    if overall || financial_health do
      %{
        overall: overall,
        financial_health: financial_health
      }
    else
      nil
    end
  end

  defp parse_documents(html, ico) when is_binary(html) do
    case Floki.parse_document(html) do
      {:ok, document} ->
        documents =
          document
          |> Floki.find(".document-item, .dokument, table.documents tr")
          |> Enum.with_index()
          |> Enum.map(fn {item, index} -> parse_document_item(item, ico, index) end)
          |> Enum.reject(&is_nil/1)

        {:ok, documents}

      {:error, _} ->
        {:ok, []}
    end
  rescue
    e in [RuntimeError, ArgumentError, MatchError, FunctionClauseError] ->
      Logger.warning("parse_documents: #{Exception.message(e)}")
      {:ok, []}
  end

  defp parse_documents(_, _), do: {:ok, []}

  defp parse_document_item(item, ico, index) do
    title = extract_text(item, ".title, .document-title, td.title")
    doc_type = extract_text(item, ".type, .document-type, td.type")
    date = extract_date_text(item, ".date, .document-date, td.date")

    if title && title != "" do
      %{
        id: "doc_#{ico}_#{index}",
        entity_id: ico,
        type: normalize_doc_type(doc_type),
        title: String.trim(title),
        date: date,
        provider: "Podnikatel.cz",
        confidence: 0.75
      }
    else
      nil
    end
  end

  defp normalize_doc_type(nil), do: "other"

  defp normalize_doc_type(type) do
    type_lower = String.downcase(type)

    cond do
      String.contains?(type_lower, "výroční") -> "annual_report"
      String.contains?(type_lower, "účetní") -> "financial_statement"
      String.contains?(type_lower, "zpráva") -> "report"
      true -> "other"
    end
  end

  defp parse_relationships(html, ico) when is_binary(html) do
    case Floki.parse_document(html) do
      {:ok, document} ->
        relationships =
          document
          |> Floki.find(".relationship-item, .vazba, table.relationships tr")
          |> Enum.with_index()
          |> Enum.map(fn {item, index} -> parse_relationship_item(item, ico, index) end)
          |> Enum.reject(&is_nil/1)

        {:ok, relationships}

      {:error, _} ->
        {:ok, []}
    end
  rescue
    e in [RuntimeError, ArgumentError, MatchError, FunctionClauseError] ->
      Logger.warning("parse_relationships: #{Exception.message(e)}")
      {:ok, []}
  end

  defp parse_relationships(_, _), do: {:ok, []}

  defp parse_relationship_item(item, ico, index) do
    target_name = extract_text(item, ".name, .target-name, td.name")
    target_ico = extract_ico_from_element(item)
    rel_type = extract_text(item, ".type, .relationship-type, td.type")

    if target_name && target_name != "" do
      %{
        id: "rel_#{ico}_#{index}",
        source: ico,
        target: target_ico,
        target_name: String.trim(target_name),
        type: normalize_relationship_type(rel_type),
        provider: "Podnikatel.cz",
        confidence: 0.7
      }
    else
      nil
    end
  end

  defp normalize_relationship_type(nil), do: "unknown"

  defp normalize_relationship_type(type) do
    type_lower = String.downcase(type)

    cond do
      String.contains?(type_lower, "vlastník") or String.contains?(type_lower, "podíl") ->
        "ownership"

      String.contains?(type_lower, "jednatel") or String.contains?(type_lower, "statutární") ->
        "management"

      String.contains?(type_lower, "dodavatel") ->
        "supplier"

      String.contains?(type_lower, "odběratel") ->
        "customer"

      true ->
        "business"
    end
  end

  ## Private Functions - Helper Functions

  defp extract_text(element, selector) do
    case Floki.find(element, selector) do
      [found | _] -> Floki.text(found)
      [] -> nil
    end
  end

  defp extract_attr(element, selector, attr) do
    case Floki.find(element, selector) do
      [found | _] -> Floki.attribute(found, attr) |> List.first()
      [] -> nil
    end
  end

  defp extract_number(element, selector) do
    case extract_text(element, selector) do
      nil ->
        nil

      text ->
        # Extract number from text like "15 000 000 Kč" or "28 zaměstnanců"
        case Regex.run(~r/[\d\s]+/, text) do
          [match] ->
            match
            |> String.replace(~r/\s/, "")
            |> Integer.parse()
            |> case do
              {num, _} -> num
              :error -> nil
            end

          _ ->
            nil
        end
    end
  end

  defp extract_date(element, selector) do
    case extract_date_text(element, selector) do
      nil -> nil
      date_string -> parse_czech_date(date_string)
    end
  end

  defp extract_date_text(element, selector) do
    extract_text(element, selector)
  end

  defp parse_czech_date(nil), do: nil

  defp parse_czech_date(date_string) when is_binary(date_string) do
    # Try different date formats
    trimmed = String.trim(date_string)

    cond do
      # ISO format: 2020-01-15
      match = Regex.run(~r/(\d{4})-(\d{2})-(\d{2})/, trimmed) ->
        [_, year, month, day] = match
        Date.new!(String.to_integer(year), String.to_integer(month), String.to_integer(day))

      # Czech format: 15.01.2020 or 15. 1. 2020
      match = Regex.run(~r/(\d{1,2})\.\s*(\d{1,2})\.\s*(\d{4})/, trimmed) ->
        [_, day, month, year] = match
        Date.new!(String.to_integer(year), String.to_integer(month), String.to_integer(day))

      true ->
        nil
    end
  rescue
    e in [RuntimeError, ArgumentError, MatchError, FunctionClauseError] ->
      Logger.warning("parse_czech_date: #{Exception.message(e)}")
      nil
  end

  defp clean_text(nil), do: nil

  defp clean_text(text) when is_binary(text) do
    text
    |> String.trim()
    |> String.replace(~r/\s+/, " ")
    |> case do
      "" -> nil
      cleaned -> cleaned
    end
  end

  ## Private Functions - Caching

  defp get_from_cache(key) do
    ensure_cache_table()

    case :ets.lookup(@cache_table, key) do
      [{^key, data, cached_at}] ->
        if cache_valid?(cached_at) do
          {:ok, data}
        else
          :miss
        end

      [] ->
        :miss
    end
  end

  defp put_in_cache(key, data) do
    ensure_cache_table()
    :ets.insert(@cache_table, {key, data, DateTime.utc_now() |> DateTime.truncate(:second)})
    :ok
  end

  defp cache_valid?(cached_at) do
    DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), cached_at) < @cache_ttl
  end

  ## Private Functions - Formatting

  defp format_page(results, limit, total) do
    results
    |> Enum.take(limit)
    |> Enum.map(&(&1 |> format_as_search_result() |> mark_truncated(total)))
  end

  # `pocetCelkem` of the ARES search a result came from, when ARES matched more subjects
  # than it returned.
  defp mark_truncated(result, nil), do: result

  defp mark_truncated(result, total) do
    Map.update!(result, :metadata, &Map.merge(&1, %{matches_total: total, truncated: true}))
  end

  defp format_as_search_result(entity) do
    %{
      source: :czech_podnikatel,
      source_id: entity.ico,
      title: entity.name || "Unknown Company",
      url: Map.get(entity, :source_url, "#{@base_url}/rejstrik-firem/firma/#{entity.ico}/"),
      data: entity,
      confidence: calculate_confidence(entity),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{
        status: Map.get(entity, :status),
        legal_form: Map.get(entity, :legal_form),
        industry: Map.get(entity, :industry)
      }
    }
  end

  defp calculate_confidence(entity) do
    # Calculate confidence based on data completeness
    fields = [
      Map.get(entity, :name),
      Map.get(entity, :ico),
      Map.get(entity, :address),
      Map.get(entity, :legal_form),
      Map.get(entity, :status)
    ]

    present_count = Enum.count(fields, &(&1 != nil))

    # Base confidence: 0.55 + 0.09 per field = max 1.0
    base = 0.55
    per_field = 0.09

    min(base + present_count * per_field, 1.0)
  end

  defp result_status({:ok, _}), do: :success
  defp result_status({:error, _}), do: :error
end
