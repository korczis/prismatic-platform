defmodule PrismaticOsintSources.Adapters.Global.OpenSanctions do
  @moduledoc """
  OpenSanctions API adapter.

  Provides access to the OpenSanctions database of sanctioned entities and
  Politically Exposed Persons (PEPs) with focus on Czech Republic.

  ## API Endpoints

  - `https://api.opensanctions.org/search/default` - Entity search
  - `https://api.opensanctions.org/entities/{id}` - Entity details
  - `https://api.opensanctions.org/match/default` - Fuzzy entity matching

  ## Authentication

  API key via `OPENSANCTIONS_API_KEY` env var or application config.
  Free tier: 500 requests/day. No key needed for basic search.

  ## Configuration

      config :prismatic_osint_sources, :opensanctions,
        api_key: System.get_env("OPENSANCTIONS_API_KEY"),
        base_url: "https://api.opensanctions.org",
        timeout: 30_000

  ## Output Format

      %{
        name: "Viktor Kozeny",
        type: :person,
        opensanctions_id: "Q...",
        datasets: ["eu_fsf", "us_ofac_sdn"],
        countries: ["cz"],
        schema: "Person",
        properties: %{...},
        sanctions_lists: ["EU Financial Sanctions"],
        pep_positions: [],
        source_url: "https://www.opensanctions.org/entities/...",
        source: :opensanctions,
        group: :sanctions
      }

  ## Rate Limits

  - Free: 500 requests/day (no API key required for basic search)
  - Authenticated: Higher limits based on subscription

  ## Usage

      # Search Czech sanctioned entities
      {:ok, entities} = OpenSanctions.search_cz_entities(limit: 100)

      # Search Czech PEPs
      {:ok, peps} = OpenSanctions.search_cz_peps(limit: 500)

      # Screen entity against sanctions
      {:ok, result} = OpenSanctions.screen_entity("Viktor Kozeny")

      # Advanced entity matching
      {:ok, matches} = OpenSanctions.match_entity(%{
        "schema" => "Person",
        "properties" => %{"name" => ["Viktor Kozeny"]}
      })

      # Source behaviour - generic search
      {:ok, results} = OpenSanctions.search("Viktor Kozeny")

      # Source behaviour - entity details
      {:ok, details} = OpenSanctions.get_details("Q123456")

  ## AIAD Compliance

  - NMND Doctrine: Complete implementation, no stubs
  - Quality: Zero warnings, comprehensive error handling
  - Testing: Full test coverage required
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "global-opensanctions",
    name: "OpenSanctions",
    category: :global,
    description: "Open-source sanctions and PEP data aggregator",
    api_style: :provider,
    input_fields: [
      %{name: :query, type: :text, label: "Entity Name", placeholder: "John Doe", required: true}
    ],
    requires_auth: false,
    auth_env_var: nil,
    tags: ["global", "sanctions", "pep", "compliance", "opensanctions"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Source

  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  alias PrismaticOsintCore.Behaviours.Source

  require Logger

  @base_url "https://api.opensanctions.org"
  @default_timeout 30_000
  @source_name "opensanctions"
  @default_cz_entity_limit 500
  @default_cz_pep_limit 2000
  @default_screen_limit 5
  @daily_request_limit 500

  # ============================================================================
  # Source Behaviour Implementation
  # ============================================================================

  @impl Source
  @spec search(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def search(query, opts \\ []) do
    start_time = System.monotonic_time()
    limit = Keyword.get(opts, :limit, 20)
    schema = Keyword.get(opts, :schema)

    params =
      %{"q" => query, "limit" => limit}
      |> maybe_put_param("schema", schema)

    result =
      case api_request("/search/default", params) do
        {:ok, %{"results" => results}} when is_list(results) ->
          entities = Enum.map(results, &normalize_result(&1, :sanctions))
          {:ok, entities}

        {:ok, %{"results" => _}} ->
          {:ok, []}

        {:ok, _} ->
          {:ok, []}

        {:error, reason} ->
          {:error, reason}
      end

    emit_source_telemetry(:search, result, start_time)
    result
  end

  @impl Source
  @spec get_details(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def get_details(entity_id, _opts \\ []) do
    start_time = System.monotonic_time()

    result =
      case api_request("/entities/#{URI.encode(entity_id)}", %{}) do
        {:ok, %{"id" => _} = data} ->
          entity = normalize_result(data, :sanctions)

          {:ok,
           %{
             id: entity_id,
             source: @source_name,
             data: entity,
             retrieved_at: DateTime.utc_now() |> DateTime.truncate(:second)
           }}

        {:ok, _} ->
          {:error, :not_found}

        {:error, reason} ->
          {:error, reason}
      end

    emit_source_telemetry(:get_details, result, start_time)
    result
  end

  @impl Source
  @spec health_check() :: :ok | {:error, term()}
  def health_check do
    url = build_url("/search/default")

    case Req.get(url, params: %{"q" => "test", "limit" => 1}, receive_timeout: 5_000) do
      {:ok, %{status: status}} when status in [200, 301, 302] ->
        :ok

      {:ok, %{status: status}} ->
        {:error, {:http_status, status}}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    e in [RuntimeError, ArgumentError, MatchError, FunctionClauseError] ->
      Logger.warning("health_check: #{Exception.message(e)}")
      {:error, {:health_check_error, e}}
  end

  @impl Source
  @spec rate_limit_info() :: Source.RateLimitStatus.t()
  def rate_limit_info do
    %Source.RateLimitStatus{
      limit: @daily_request_limit,
      remaining: @daily_request_limit,
      reset_at:
        DateTime.utc_now()
        |> DateTime.add(86_400, :second)
        |> Map.put(:hour, 0)
        |> Map.put(:minute, 0)
        |> Map.put(:second, 0)
        |> DateTime.truncate(:second),
      current_usage: 0.0
    }
  end

  # ============================================================================
  # Czech-Focused Public API
  # ============================================================================

  @doc """
  Searches for all Czech-related entities (sanctioned + PEPs).

  Queries the OpenSanctions search endpoint filtering by `countries=cz`.

  ## Options

  - `:limit` - Maximum number of results (default: #{@default_cz_entity_limit})
  - `:schema` - Filter by entity schema (e.g., "Person", "Company", "LegalEntity")

  ## Returns

  - `{:ok, [entity]}` - List of normalized entity maps
  - `{:error, reason}` - Error details

  ## Examples

      {:ok, entities} = OpenSanctions.search_cz_entities()
      {:ok, companies} = OpenSanctions.search_cz_entities(schema: "Company")
      {:ok, limited} = OpenSanctions.search_cz_entities(limit: 50)
  """
  @spec search_cz_entities(keyword()) :: {:ok, [map()]} | {:error, term()}
  def search_cz_entities(opts \\ []) do
    start_time = System.monotonic_time()
    limit = Keyword.get(opts, :limit, @default_cz_entity_limit)
    schema = Keyword.get(opts, :schema)

    params =
      %{"countries" => "cz", "limit" => limit}
      |> maybe_put_param("schema", schema)

    result =
      case api_request("/search/default", params) do
        {:ok, %{"results" => results}} when is_list(results) ->
          entities = Enum.map(results, &normalize_result(&1, :sanctions))
          {:ok, entities}

        {:ok, _} ->
          {:ok, []}

        {:error, reason} ->
          {:error, reason}
      end

    emit_source_telemetry(:search_cz_entities, result, start_time)
    result
  end

  @doc """
  Searches specifically for Czech Politically Exposed Persons (PEPs).

  Queries the OpenSanctions search endpoint with `countries=cz`,
  `schema=Person`, and `datasets=everypolitician` to focus on
  current and former politicians.

  ## Options

  - `:limit` - Maximum number of results (default: #{@default_cz_pep_limit})

  ## Returns

  - `{:ok, [entity]}` - List of normalized PEP entity maps with `group: :pep`
  - `{:error, reason}` - Error details

  ## Examples

      {:ok, peps} = OpenSanctions.search_cz_peps()
      {:ok, limited_peps} = OpenSanctions.search_cz_peps(limit: 100)
  """
  @spec search_cz_peps(keyword()) :: {:ok, [map()]} | {:error, term()}
  def search_cz_peps(opts \\ []) do
    start_time = System.monotonic_time()
    limit = Keyword.get(opts, :limit, @default_cz_pep_limit)

    params = %{
      "countries" => "cz",
      "schema" => "Person",
      "datasets" => "everypolitician",
      "limit" => limit
    }

    result =
      case api_request("/search/default", params) do
        {:ok, %{"results" => results}} when is_list(results) ->
          peps = Enum.map(results, &normalize_result(&1, :pep))
          {:ok, peps}

        {:ok, _} ->
          {:ok, []}

        {:error, reason} ->
          {:error, reason}
      end

    emit_source_telemetry(:search_cz_peps, result, start_time)
    result
  end

  @doc """
  Screens a specific entity name against sanctions lists.

  Performs a name-based search against the OpenSanctions database and returns
  the top matches with confidence scores derived from the API's scoring.

  ## Parameters

  - `name` - Entity name to screen (person or company)
  - `opts` - Options:
    - `:limit` - Maximum number of matches (default: #{@default_screen_limit})
    - `:schema` - Filter by entity schema (e.g., "Person", "Company")

  ## Returns

  - `{:ok, screening_result}` - Screening result map containing:
    - `:query` - The original query name
    - `:matches` - List of matched entities with scores
    - `:match_count` - Number of matches found
    - `:screened_at` - Timestamp of screening
    - `:highest_score` - Highest match score (0.0-1.0)
    - `:is_match` - Boolean indicating if any strong match found (score >= 0.7)
  - `{:error, reason}` - Error details

  ## Examples

      {:ok, result} = OpenSanctions.screen_entity("Viktor Kozeny")
      result.is_match
      #=> true

      {:ok, result} = OpenSanctions.screen_entity("John Smith", limit: 10)
  """
  @spec screen_entity(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def screen_entity(name, opts \\ []) do
    start_time = System.monotonic_time()
    limit = Keyword.get(opts, :limit, @default_screen_limit)
    schema = Keyword.get(opts, :schema)

    params =
      %{"q" => name, "limit" => limit}
      |> maybe_put_param("schema", schema)

    result =
      case api_request("/search/default", params) do
        {:ok, %{"results" => results}} when is_list(results) ->
          matches =
            results
            |> Enum.map(fn r ->
              entity = normalize_result(r, :sanctions)
              score = extract_score(r)
              Map.put(entity, :match_score, score)
            end)

          highest_score =
            case matches do
              [] -> 0.0
              ms -> ms |> Enum.map(& &1.match_score) |> Enum.max()
            end

          screening_result = %{
            query: name,
            matches: matches,
            match_count: length(matches),
            screened_at: DateTime.utc_now() |> DateTime.truncate(:second),
            highest_score: highest_score,
            is_match: highest_score >= 0.7
          }

          {:ok, screening_result}

        {:ok, _} ->
          {:ok,
           %{
             query: name,
             matches: [],
             match_count: 0,
             screened_at: DateTime.utc_now() |> DateTime.truncate(:second),
             highest_score: 0.0,
             is_match: false
           }}

        {:error, reason} ->
          {:error, reason}
      end

    emit_source_telemetry(:screen_entity, result, start_time)
    result
  end

  @doc """
  Advanced entity matching using the match endpoint.

  Submits structured entity data for fuzzy matching against the OpenSanctions
  database. This endpoint provides more accurate results than simple name search
  by leveraging additional entity properties (dates, nationalities, identifiers).

  ## Parameters

  - `entity_data` - Map with entity properties in FollowTheMoney format:
    - `"schema"` - Entity schema (e.g., "Person", "Company")
    - `"properties"` - Map of property arrays:
      - `"name"` - List of name variants
      - `"birthDate"` - List of birth dates (optional)
      - `"nationality"` - List of nationality codes (optional)
      - `"idNumber"` - List of ID numbers (optional)
      - `"address"` - List of addresses (optional)
  - `opts` - Options:
    - `:limit` - Maximum number of matches (default: #{@default_screen_limit})

  ## Returns

  - `{:ok, [entity]}` - List of matched entities with match scores
  - `{:error, reason}` - Error details

  ## Examples

      entity = %{
        "schema" => "Person",
        "properties" => %{
          "name" => ["Viktor Kozeny"],
          "birthDate" => ["1964"],
          "nationality" => ["cz"]
        }
      }
      {:ok, matches} = OpenSanctions.match_entity(entity)

      company = %{
        "schema" => "Company",
        "properties" => %{
          "name" => ["Oasis Management"],
          "jurisdiction" => ["bm"]
        }
      }
      {:ok, matches} = OpenSanctions.match_entity(company)
  """
  @spec match_entity(map(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def match_entity(entity_data, opts \\ []) do
    start_time = System.monotonic_time()
    limit = Keyword.get(opts, :limit, @default_screen_limit)

    body =
      entity_data
      |> Map.put("limit", limit)

    result =
      case api_post("/match/default", body) do
        {:ok, %{"responses" => responses}} when is_map(responses) ->
          matches =
            responses
            |> Map.values()
            |> List.flatten()
            |> Enum.flat_map(fn
              %{"results" => results} when is_list(results) ->
                Enum.map(results, fn r ->
                  entity = normalize_result(r, :sanctions)
                  score = extract_score(r)
                  Map.put(entity, :match_score, score)
                end)

              _ ->
                []
            end)

          {:ok, matches}

        {:ok, %{"results" => results}} when is_list(results) ->
          matches =
            Enum.map(results, fn r ->
              entity = normalize_result(r, :sanctions)
              score = extract_score(r)
              Map.put(entity, :match_score, score)
            end)

          {:ok, matches}

        {:ok, _} ->
          {:ok, []}

        {:error, reason} ->
          {:error, reason}
      end

    emit_source_telemetry(:match_entity, result, start_time)
    result
  end

  # ============================================================================
  # Private - API Communication
  # ============================================================================

  @spec get_api_key() :: String.t() | nil
  defp get_api_key do
    System.get_env("OPENSANCTIONS_API_KEY") || get_config(:api_key)
  end

  @spec api_request(String.t(), map()) :: {:ok, map()} | {:error, term()}
  defp api_request(path, params) do
    with_circuit_breaker(
      fn ->
        url = build_url(path)
        headers = build_headers()
        timeout = get_timeout()

        case Req.get(url, headers: headers, params: params, receive_timeout: timeout) do
          {:ok, %{status: 200, body: body}} when is_map(body) ->
            {:ok, body}

          {:ok, %{status: 200, body: body}} when is_binary(body) ->
            case Jason.decode(body) do
              {:ok, decoded} -> {:ok, decoded}
              {:error, _} -> {:error, :invalid_json}
            end

          {:ok, %{status: 401}} ->
            {:error, :invalid_credentials}

          {:ok, %{status: 403}} ->
            {:error, :forbidden}

          {:ok, %{status: 404}} ->
            {:error, :not_found}

          {:ok, %{status: 429}} ->
            Logger.warning("[OpenSanctions] Rate limited - daily quota may be exceeded")
            {:error, :rate_limited}

          {:ok, %{status: status, body: body}} ->
            Logger.warning("[OpenSanctions] API error: HTTP #{status}")
            {:error, {:api_error, status, inspect(body)}}

          {:error, %Req.TransportError{reason: :timeout}} ->
            {:error, :timeout}

          {:error, reason} ->
            {:error, {:request_failed, reason}}
        end
      end,
      fallback: fn -> {:error, :circuit_open} end
    )
  end

  @spec api_post(String.t(), map()) :: {:ok, map()} | {:error, term()}
  defp api_post(path, body) do
    with_circuit_breaker(
      fn ->
        url = build_url(path)
        headers = build_headers() ++ [{"Content-Type", "application/json"}]
        timeout = get_timeout()

        case Req.post(url, headers: headers, json: body, receive_timeout: timeout) do
          {:ok, %{status: 200, body: resp_body}} when is_map(resp_body) ->
            {:ok, resp_body}

          {:ok, %{status: 200, body: resp_body}} when is_binary(resp_body) ->
            case Jason.decode(resp_body) do
              {:ok, decoded} -> {:ok, decoded}
              {:error, _} -> {:error, :invalid_json}
            end

          {:ok, %{status: 401}} ->
            {:error, :invalid_credentials}

          {:ok, %{status: 403}} ->
            {:error, :forbidden}

          {:ok, %{status: 404}} ->
            {:error, :not_found}

          {:ok, %{status: 429}} ->
            Logger.warning("[OpenSanctions] Rate limited - daily quota may be exceeded")
            {:error, :rate_limited}

          {:ok, %{status: status, body: resp_body}} ->
            Logger.warning("[OpenSanctions] POST API error: HTTP #{status}")
            {:error, {:api_error, status, inspect(resp_body)}}

          {:error, %Req.TransportError{reason: :timeout}} ->
            {:error, :timeout}

          {:error, reason} ->
            {:error, {:request_failed, reason}}
        end
      end,
      fallback: fn -> {:error, :circuit_open} end
    )
  end

  # ============================================================================
  # Private - Response Normalization
  # ============================================================================

  @spec normalize_result(map(), :sanctions | :pep) :: map()
  defp normalize_result(result, group) do
    properties = Map.get(result, "properties", %{})
    datasets = parse_datasets(result)
    schema = Map.get(result, "schema", "Thing")
    entity_id = Map.get(result, "id", "")

    %{
      name: extract_primary_name(properties, result),
      type: schema_to_type(schema),
      opensanctions_id: entity_id,
      datasets: datasets,
      countries: extract_list(properties, "country"),
      schema: schema,
      properties: properties,
      sanctions_lists: extract_sanctions_lists(datasets),
      pep_positions: extract_pep_positions(properties),
      source_url: build_entity_url(entity_id),
      source: :opensanctions,
      group: group
    }
  end

  @spec extract_primary_name(map(), map()) :: String.t()
  defp extract_primary_name(properties, result) do
    case Map.get(properties, "name") do
      [name | _] when is_binary(name) -> name
      _ -> Map.get(result, "caption", "Unknown")
    end
  end

  @spec schema_to_type(String.t()) :: :person | :company
  defp schema_to_type("Person"), do: :person
  defp schema_to_type("LegalEntity"), do: :company
  defp schema_to_type("Company"), do: :company
  defp schema_to_type("Organization"), do: :company
  defp schema_to_type(_), do: :person

  @spec parse_datasets(map()) :: [String.t()]
  defp parse_datasets(result) do
    case Map.get(result, "datasets") do
      datasets when is_list(datasets) ->
        Enum.map(datasets, fn
          d when is_binary(d) -> d
          %{"name" => name} when is_binary(name) -> name
          _ -> nil
        end)
        |> Enum.reject(&is_nil/1)

      _ ->
        []
    end
  end

  @spec extract_sanctions_lists([String.t()]) :: [String.t()]
  defp extract_sanctions_lists(datasets) do
    sanctions_dataset_prefixes = [
      "eu_fsf",
      "us_ofac",
      "un_sc",
      "gb_hmt",
      "ch_seco",
      "ua_nsdc",
      "au_dfat",
      "ca_dfatd",
      "jp_mof",
      "cz_national"
    ]

    Enum.filter(datasets, fn dataset ->
      Enum.any?(sanctions_dataset_prefixes, &String.starts_with?(dataset, &1))
    end)
  end

  @spec extract_pep_positions(map()) :: [String.t()]
  defp extract_pep_positions(properties) do
    positions = Map.get(properties, "position", [])

    case positions do
      list when is_list(list) ->
        Enum.filter(list, &is_binary/1)

      _ ->
        []
    end
  end

  @spec extract_list(map(), String.t()) :: [String.t()]
  defp extract_list(properties, key) do
    case Map.get(properties, key) do
      list when is_list(list) -> Enum.filter(list, &is_binary/1)
      value when is_binary(value) -> [value]
      _ -> []
    end
  end

  @spec extract_score(map()) :: float()
  defp extract_score(result) do
    case Map.get(result, "score") do
      score when is_float(score) -> min(score, 1.0)
      score when is_integer(score) -> min(score / 100.0, 1.0)
      _ -> 0.0
    end
  end

  # ============================================================================
  # Private - URL and Header Building
  # ============================================================================

  @spec build_url(String.t()) :: String.t()
  defp build_url(path) do
    base = get_config(:base_url) || @base_url
    "#{base}#{path}"
  end

  @spec build_headers() :: [{String.t(), String.t()}]
  defp build_headers do
    base_headers = [
      {"Accept", "application/json"},
      {"User-Agent", "Prismatic-OSINT/1.0"}
    ]

    case get_api_key() do
      nil -> base_headers
      "" -> base_headers
      key -> [{"Authorization", "ApiKey #{key}"} | base_headers]
    end
  end

  @spec build_entity_url(String.t()) :: String.t()
  defp build_entity_url(""), do: "https://www.opensanctions.org"

  defp build_entity_url(entity_id) do
    "https://www.opensanctions.org/entities/#{entity_id}/"
  end

  # ============================================================================
  # Private - Configuration and Utilities
  # ============================================================================

  @spec get_config(atom()) :: term()
  defp get_config(key) do
    Application.get_env(:prismatic_osint_sources, :opensanctions, [])
    |> Keyword.get(key)
  end

  @spec get_timeout() :: pos_integer()
  defp get_timeout do
    get_config(:timeout) || @default_timeout
  end

  @spec maybe_put_param(map(), String.t(), term()) :: map()
  defp maybe_put_param(params, _key, nil), do: params
  defp maybe_put_param(params, key, value), do: Map.put(params, key, value)

  @spec emit_source_telemetry(atom(), {:ok, term()} | {:error, term()}, integer()) :: :ok
  defp emit_source_telemetry(operation, result, start_time) do
    duration = System.monotonic_time() - start_time

    {status, metadata} =
      case result do
        {:ok, data} when is_list(data) ->
          {:success, %{result_count: length(data)}}

        {:ok, %{matches: matches}} when is_list(matches) ->
          {:success, %{result_count: length(matches)}}

        {:ok, _} ->
          {:success, %{}}

        {:error, reason} ->
          {:error, %{error_reason: inspect(reason)}}
      end

    :telemetry.execute(
      [:prismatic, :osint, :source, operation],
      %{duration: duration},
      Map.merge(metadata, %{source: :opensanctions, result: status})
    )

    :ok
  end
end
