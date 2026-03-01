defmodule PrismaticOsintSources.Adapters.Czech.Isvs do
  @moduledoc """
  ISVS (Informační Systém Veřejné Správy) adapter - Czech Public Administration.

  Information system of public administration containing data about government entities,
  public organizations, services, projects, and subsidies.

  ## Features

  - Government entity search
  - Public organization lookup
  - Services and projects
  - Subsidies and financial transfers
  - Administrative decisions
  - ETS caching

  ## API Documentation

  - Base URL: https://www.isvs.cz/api/v1
  - Website: https://www.isvs.cz/
  - No authentication required

  ## Data Types

  - Government ministries and agencies
  - Regional and municipal authorities
  - Public services information
  - Government projects
  - Subsidies recipients

  ## Examples

      # Search government entities
      {:ok, results} = Isvs.search("Ministerstvo financí")

      # Get entity details
      {:ok, entity} = Isvs.get_details("00006947")

      # Filter by entity type
      {:ok, results} = Isvs.search("Praha", entity_type: :municipality)

  ## Absorbed From

  Originally from `garden/sig` - Sig.OSINT.Providers.ISVS
  **GARDEN Absorption - December 2025**
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "czech-isvs",
    name: "Czech Vehicle Registration (ISVS)",
    description: "Czech information system of public administration with vehicle and entity data",
    category: :czech,
    api_style: :search,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "Registration or IČO",
        placeholder: "Vehicle plate or entity ID",
        required: true
      },
      %{name: :limit, type: :text, label: "Result Limit", placeholder: "20", required: false}
    ],
    requires_auth: false,
    auth_env_var: nil,
    tags: ["czech", "vehicles", "isvs", "registration", "public-admin"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Source

  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  require Logger

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  @base_url "https://www.isvs.cz/api/v1"
  @source_name "czech_isvs"
  @cache_table :isvs_cache
  @cache_ttl 21_600
  @timeout 15_000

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
    query = String.trim(query)

    if query == "" do
      {:error, :empty_query}
    else
      limit = Keyword.get(opts, :limit, 50)
      entity_type = Keyword.get(opts, :entity_type, :all)

      with :ok <- RateLimiter.check_rate_limit(@source_name) do
        do_search(query, limit, entity_type)
      end
    end
  end

  @impl Source
  @spec get_details(String.t(), keyword()) ::
          {:ok, Source.details()} | {:error, Source.error_reason()}
  def get_details(source_id, opts \\ []) do
    entity_id = String.trim(source_id)

    case get_from_cache(entity_id) do
      {:ok, cached_data} ->
        {:ok, cached_data}

      :miss ->
        include_services = Keyword.get(opts, :include_services, true)

        with :ok <- RateLimiter.check_rate_limit(@source_name) do
          fetch_and_cache_entity(entity_id, include_services)
        end
    end
  end

  @impl Source
  @spec health_check() :: :ok | {:error, Source.error_reason()}
  def health_check do
    # Test with Ministry of Finance IČO
    case make_request("/entities/00006947") do
      {:ok, _} -> :ok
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
  Get services provided by an entity.
  """
  @spec get_services(String.t()) :: {:ok, [map()]} | {:error, term()}
  def get_services(entity_id) do
    with :ok <- RateLimiter.check_rate_limit(@source_name) do
      case make_request("/entities/#{entity_id}/services") do
        {:ok, %{"services" => services}} when is_list(services) ->
          {:ok, Enum.map(services, &format_service/1)}

        {:ok, _} ->
          {:ok, []}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  @doc """
  Get projects associated with an entity.
  """
  @spec get_projects(String.t()) :: {:ok, [map()]} | {:error, term()}
  def get_projects(entity_id) do
    with :ok <- RateLimiter.check_rate_limit(@source_name) do
      case make_request("/entities/#{entity_id}/projects") do
        {:ok, %{"projects" => projects}} when is_list(projects) ->
          {:ok, Enum.map(projects, &format_project/1)}

        {:ok, _} ->
          {:ok, []}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  ## Private Functions

  defp do_search(query, limit, entity_type) do
    params =
      [{"q", query}, {"limit", to_string(limit)}]
      |> add_entity_type_filter(entity_type)

    query_string = URI.encode_query(params)

    case make_request("/search/entities?#{query_string}") do
      {:ok, %{"entities" => entities}} when is_list(entities) ->
        results = Enum.map(entities, &format_as_search_result/1)
        {:ok, results}

      {:ok, _} ->
        {:ok, []}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp add_entity_type_filter(params, :all), do: params

  defp add_entity_type_filter(params, type) when is_atom(type) do
    type_str =
      case type do
        :government -> "government"
        :ministry -> "ministry"
        :municipality -> "municipality"
        :region -> "region"
        :public_org -> "public_organization"
        _ -> nil
      end

    if type_str, do: [{"type", type_str} | params], else: params
  end

  defp make_request(endpoint) do
    url = @base_url <> endpoint

    options = [
      url: url,
      headers: [
        {"Accept", "application/json"},
        {"User-Agent", "Prismatic OSINT Platform/1.0"}
      ],
      receive_timeout: @timeout,
      retry: :transient,
      retry_log_level: :debug,
      max_retries: 3
    ]

    with_circuit_breaker(
      fn ->
        case Req.get(options) do
          {:ok, %{status: 200, body: body}} when is_map(body) ->
            {:ok, body}

          {:ok, %{status: 200, body: body}} when is_binary(body) ->
            case Jason.decode(body) do
              {:ok, decoded} -> {:ok, decoded}
              {:error, _} -> {:error, :invalid_json}
            end

          {:ok, %{status: 404}} ->
            {:error, :not_found}

          {:ok, %{status: status, body: body}} ->
            Logger.error("ISVS API error: status=#{status}")
            {:error, {:api_error, status, inspect(body)}}

          {:error, reason} ->
            Logger.error("ISVS request failed: #{inspect(reason)}")
            {:error, {:request_failed, reason}}
        end
      end,
      fallback: fn -> {:error, :circuit_open} end
    )
  end

  defp format_as_search_result(entity) do
    id = entity["ico"] || entity["id"]

    %{
      source: :czech_isvs,
      source_id: id,
      title: entity["nazev"] || entity["name"] || "Unknown",
      url: "https://www.isvs.cz/detail/#{id}",
      data: %{
        ico: entity["ico"],
        name: entity["nazev"] || entity["name"],
        entity_type: entity["typSubjektu"] || entity["type"],
        parent_org: entity["nadrizenyOrgan"],
        address: extract_address(entity),
        region: entity["kraj"],
        services_count: entity["pocetSluzeb"]
      },
      confidence: 0.95,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{
        region: "Czech Republic",
        source_type: :public_administration
      }
    }
  end

  defp format_detailed_entity(entity, entity_id) do
    %{
      ico: entity["ico"] || entity_id,
      name: entity["nazev"] || entity["name"],
      entity_type: entity["typSubjektu"] || entity["type"],
      parent_organization: entity["nadrizenyOrgan"],
      address: extract_address(entity),
      region: entity["kraj"],
      description: entity["popis"],
      website: entity["web"],
      data_boxes: entity["datoveSchranky"] || [],
      contact: extract_contact(entity),
      competencies: entity["kompetence"] || [],
      source_url: "https://www.isvs.cz/detail/#{entity_id}",
      fetched_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp extract_address(entity) do
    addr = entity["adresa"] || entity["sidlo"]

    if addr do
      %{
        street: addr["ulice"],
        city: addr["obec"],
        postal_code: addr["psc"]
      }
    else
      nil
    end
  end

  defp extract_contact(entity) do
    %{
      email: entity["email"],
      phone: entity["telefon"],
      fax: entity["fax"]
    }
  end

  defp format_service(service) do
    %{
      id: service["id"],
      name: service["nazev"],
      description: service["popis"],
      category: service["kategorie"],
      url: service["url"]
    }
  end

  defp format_project(project) do
    %{
      id: project["id"],
      name: project["nazev"],
      description: project["popis"],
      start_date: project["datumZahajeni"],
      end_date: project["datumUkonceni"],
      budget: project["rozpocet"],
      status: project["stav"]
    }
  end

  ## Caching

  defp get_from_cache(entity_id) do
    ensure_cache_table()

    case :ets.lookup(@cache_table, entity_id) do
      [{^entity_id, data, cached_at}] ->
        if cache_valid?(cached_at), do: {:ok, data}, else: :miss

      [] ->
        :miss
    end
  end

  defp put_in_cache(entity_id, data) do
    ensure_cache_table()

    :ets.insert(
      @cache_table,
      {entity_id, data, DateTime.utc_now() |> DateTime.truncate(:second)}
    )

    :ok
  end

  defp cache_valid?(cached_at) do
    DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), cached_at) < @cache_ttl
  end

  defp fetch_and_cache_entity(entity_id, include_services) do
    case make_request("/entities/#{entity_id}") do
      {:ok, entity} when is_map(entity) ->
        formatted = format_detailed_entity(entity, entity_id)

        formatted =
          if include_services do
            case get_services(entity_id) do
              {:ok, services} -> Map.put(formatted, :services, services)
              _ -> Map.put(formatted, :services, [])
            end
          else
            formatted
          end

        put_in_cache(entity_id, formatted)
        {:ok, formatted}

      {:error, reason} ->
        {:error, reason}
    end
  end
end
