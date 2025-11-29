defmodule PrismaticWeb.API.CzechLegalCacheController do
  @moduledoc """
  REST API controller for Czech Legal cached entities.

  Provides endpoints for:
  - CRUD operations on cached entities
  - Search and filtering
  - Cache statistics
  - Cache management (eviction, promotion)
  """
  use PrismaticWeb, :controller

  alias PrismaticWeb.Contexts.CzechLegalCache

  action_fallback PrismaticWeb.API.FallbackController

  @doc """
  Lists cached entities with optional filtering.

  Query parameters:
  - priority: Filter by priority (hot, warm, cold)
  - entity_type: Filter by entity type
  - min_quality: Minimum data completeness (0.0-1.0)
  - limit: Maximum results (default: 100)
  - offset: Pagination offset (default: 0)
  - order_by: Sort field (default: inserted_at)
  - order: Sort direction (asc/desc, default: desc)
  """
  @spec index(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def index(conn, params) do
    opts = build_list_options(params)
    entities = CzechLegalCache.list_cached_entities(opts)
    total = CzechLegalCache.count_cached_entities(opts)

    json(conn, %{
      data: entities,
      meta: %{
        total: total,
        limit: Map.get(opts, :limit),
        offset: Map.get(opts, :offset)
      }
    })
  end

  @doc """
  Gets a specific cached entity by ID.
  """
  @spec show(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def show(conn, %{"id" => id}) do
    case CzechLegalCache.get_cached_entity(id) do
      nil ->
        {:error, :not_found}

      entity ->
        json(conn, %{data: entity})
    end
  end

  @doc """
  Gets a cached entity by cache_key.
  """
  @spec show_by_key(term(), term()) :: term()
  def show_by_key(conn, %{"cache_key" => cache_key}) do
    track_access = Map.get(conn.params, "track_access", "true") == "true"

    case CzechLegalCache.get_by_cache_key(cache_key, track_access) do
      nil ->
        {:error, :not_found}

      entity ->
        json(conn, %{data: entity})
    end
  end

  @doc """
  Creates a new cached entity.
  """
  @spec create(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def create(conn, %{"cached_entity" => entity_params}) do
    case CzechLegalCache.create_cached_entity(entity_params) do
      {:ok, entity} ->
        conn
        |> put_status(:created)
        |> put_resp_header("location", ~p"/api/czech-legal-cache/#{entity.id}")
        |> json(%{data: entity})

      {:error, changeset} ->
        {:error, changeset}
    end
  end

  @doc """
  Upserts a cached entity (create or update based on cache_key).
  """
  @spec upsert(term(), term()) :: term()
  def upsert(conn, %{"cached_entity" => entity_params}) do
    case CzechLegalCache.upsert_cached_entity(entity_params) do
      {:ok, entity} ->
        json(conn, %{data: entity})

      {:error, changeset} ->
        {:error, changeset}
    end
  end

  @doc """
  Updates an existing cached entity.
  """
  @spec update(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def update(conn, %{"id" => id, "cached_entity" => entity_params}) do
    case CzechLegalCache.get_cached_entity(id) do
      nil ->
        {:error, :not_found}

      entity ->
        case CzechLegalCache.update_cached_entity(entity, entity_params) do
          {:ok, updated_entity} ->
            json(conn, %{data: updated_entity})

          {:error, changeset} ->
            {:error, changeset}
        end
    end
  end

  @doc """
  Deletes a cached entity.
  """
  @spec delete(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def delete(conn, %{"id" => id}) do
    case CzechLegalCache.get_cached_entity(id) do
      nil ->
        {:error, :not_found}

      entity ->
        case CzechLegalCache.delete_cached_entity(entity) do
          {:ok, _entity} ->
            send_resp(conn, :no_content, "")

          {:error, changeset} ->
            {:error, changeset}
        end
    end
  end

  @doc """
  Searches cached entities using full-text search.

  Query parameters:
  - q: Search query (required)
  - limit: Maximum results (default: 100)
  - offset: Pagination offset (default: 0)
  """
  @spec search(term(), term()) :: term()
  def search(conn, %{"q" => query} = params) do
    opts = [
      limit: parse_int(params["limit"], 100),
      offset: parse_int(params["offset"], 0)
    ]

    results = CzechLegalCache.search(query, opts)

    json(conn, %{
      data: results,
      meta: %{
        query: query,
        count: length(results)
      }
    })
  end

  @spec search(term(), term()) :: term()
  def search(conn, _params) do
    conn
    |> put_status(:bad_request)
    |> json(%{error: "Query parameter 'q' is required"})
  end

  @doc """
  Gets cache statistics.
  """
  @spec statistics(term(), term()) :: term()
  def statistics(conn, _params) do
    stats = CzechLegalCache.get_statistics()
    json(conn, %{data: stats})
  end

  @doc """
  Gets top accessed entities.

  Query parameters:
  - limit: Number of results (default: 10)
  """
  @spec top_accessed(term(), term()) :: term()
  def top_accessed(conn, params) do
    limit = parse_int(params["limit"], 10)
    entities = CzechLegalCache.get_top_accessed(limit)

    json(conn, %{
      data: entities,
      meta: %{limit: limit}
    })
  end

  @doc """
  Gets recently accessed entities.

  Query parameters:
  - limit: Number of results (default: 10)
  """
  @spec recently_accessed(term(), term()) :: term()
  def recently_accessed(conn, params) do
    limit = parse_int(params["limit"], 10)
    entities = CzechLegalCache.get_recently_accessed(limit)

    json(conn, %{
      data: entities,
      meta: %{limit: limit}
    })
  end

  @doc """
  Evicts expired cache entries.
  """
  @spec evict_expired(term(), term()) :: term()
  def evict_expired(conn, _params) do
    {count, _} = CzechLegalCache.evict_expired()

    json(conn, %{
      data: %{
        evicted_count: count,
        message: "Successfully evicted #{count} expired entries"
      }
    })
  end

  @doc """
  Evicts stale cache entries.

  Query parameters:
  - days: Inactivity threshold in days (default: 30)
  - priority: Priority level to evict (default: cold)
  - limit: Maximum entries to evict (default: 1000)
  """
  @spec evict_stale(term(), term()) :: term()
  def evict_stale(conn, params) do
    opts = [
      days: parse_int(params["days"], 30),
      priority: params["priority"] || "cold",
      limit: parse_int(params["limit"], 1000)
    ]

    {count, _} = CzechLegalCache.evict_stale(opts)

    json(conn, %{
      data: %{
        evicted_count: count,
        options: %{
          days: Map.get(opts, :days),
          priority: Map.get(opts, :priority),
          limit: Map.get(opts, :limit)
        },
        message: "Successfully evicted #{count} stale entries"
      }
    })
  end

  @doc """
  Auto-promotes frequently accessed entries to higher priority.
  """
  @spec auto_promote(term(), term()) :: term()
  def auto_promote(conn, _params) do
    count = CzechLegalCache.auto_promote_hot_entries()

    json(conn, %{
      data: %{
        promoted_count: count,
        message: "Successfully promoted #{count} entries"
      }
    })
  end

  @doc """
  Promotes a specific entity's priority.

  Body parameters:
  - priority: New priority level (hot, warm, cold)
  """
  @spec promote(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def promote(conn, %{"id" => id, "priority" => new_priority}) do
    case CzechLegalCache.get_cached_entity(id) do
      nil ->
        {:error, :not_found}

      entity ->
        case CzechLegalCache.promote_priority(entity, new_priority) do
          {:ok, updated_entity} ->
            json(conn, %{data: updated_entity})

          {:error, changeset} ->
            {:error, changeset}
        end
    end
  end

  @spec promote(term(), term()) :: term()
  def promote(conn, _params) do
    conn
    |> put_status(:bad_request)
    |> json(%{error: "Priority parameter is required"})
  end

  @doc """
  Refreshes cached entity data.

  Body parameters:
  - data: New data object
  - data_completeness: Quality score (optional)
  - source_count: Number of sources (optional)
  - verification_score: Verification score (optional)
  - expires_at: Expiration timestamp (optional)
  """
  @spec refresh(term(), term()) :: term()
  def refresh(conn, %{"id" => id} = params) do
    case CzechLegalCache.get_cached_entity(id) do
      nil ->
        {:error, :not_found}

      entity ->
        refresh_data = params["data"]

        if refresh_data do
          opts = build_refresh_options(params)

          case CzechLegalCache.refresh_cache(entity, refresh_data, opts) do
            {:ok, updated_entity} ->
              json(conn, %{data: updated_entity})

            {:error, changeset} ->
              {:error, changeset}
          end
        else
          conn
          |> put_status(:bad_request)
          |> json(%{error: "Data parameter is required"})
        end
    end
  end

  # Private helper functions

  defp build_list_options(params) do
    Enum.reject(
      [
        priority: params["priority"],
        entity_type: params["entity_type"],
        min_quality: parse_float(params["min_quality"]),
        limit: parse_int(params["limit"], 100),
        offset: parse_int(params["offset"], 0),
        order_by: parse_atom(params["order_by"], :inserted_at),
        order: parse_atom(params["order"], :desc)
      ],
      fn {_k, v} -> is_nil(v) end
    )
  end

  defp build_refresh_options(params) do
    Enum.reject(
      [
        data_completeness: parse_float(params["data_completeness"]),
        source_count: parse_int(params["source_count"], nil),
        verification_score: parse_float(params["verification_score"]),
        expires_at: parse_datetime(params["expires_at"])
      ],
      fn {_k, v} -> is_nil(v) end
    )
  end

  defp parse_int(nil, default), do: default
  defp parse_int(value, _default) when is_integer(value), do: value

  defp parse_int(value, default) when is_binary(value) do
    case Integer.parse(value) do
      {int, _} -> int
      :error -> default
    end
  end

  defp parse_float(nil), do: nil
  defp parse_float(value) when is_float(value), do: value

  defp parse_float(value) when is_binary(value) do
    case Float.parse(value) do
      {float, _} -> float
      :error -> nil
    end
  end

  defp parse_atom(nil, default), do: default

  defp parse_atom(value, _default) when is_atom(value), do: value

  defp parse_atom(value, default) when is_binary(value) do
    String.to_existing_atom(value)
  rescue
    ArgumentError -> default
  end

  defp parse_datetime(nil), do: nil

  defp parse_datetime(value) when is_binary(value) do
    case DateTime.from_iso8601(value) do
      {:ok, datetime, _} -> datetime
      {:error, _} -> nil
    end
  end
end
