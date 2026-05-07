defmodule AppIdeWeb.AIADController do
  @moduledoc """
  JSON API controller for AIAD resource access.

  Provides RESTful endpoints for querying the AIAD registry,
  searching resources, checking quality DNA status, and
  triggering rescans.

  ## Endpoints

  - `GET /ide/api/aiad/stats` - Registry statistics
  - `GET /ide/api/aiad/resources` - List all resources with filters
  - `GET /ide/api/aiad/resources/:type` - List by type
  - `GET /ide/api/aiad/resources/:type/:id` - Get specific resource
  - `GET /ide/api/aiad/search?q=query` - Full-text search
  - `POST /ide/api/aiad/rescan` - Trigger registry rescan
  - `GET /ide/api/aiad/quality` - Quality DNA status
  - `GET /ide/api/aiad/sessions` - Recent session contexts
  """

  use AppIdeWeb, :controller

  alias AppIde.AIAD.{QualityDNA, Registry, SessionContext}

  @doc """
  Returns registry statistics.
  """
  @spec stats(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def stats(conn, _params) do
    stats = Registry.stats()

    json(conn, %{
      total: stats.total,
      by_type: stringify_keys(stats.by_type),
      last_scan: format_datetime(stats.last_scan),
      scan_duration_ms: stats.scan_duration_ms
    })
  end

  @doc """
  Lists all resources with optional type filter.
  """
  @spec list_resources(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def list_resources(conn, params) do
    opts =
      []
      |> maybe_add_opt(:type, params["type"])
      |> maybe_add_opt(:category, params["category"])
      |> maybe_add_opt(:limit, parse_int(params["limit"]))
      |> maybe_add_opt(:offset, parse_int(params["offset"]))

    resources = Registry.list_all(opts)
    json(conn, %{resources: Enum.map(resources, &serialize_resource/1), count: length(resources)})
  end

  @doc """
  Lists resources of a specific type.
  """
  @spec list_by_type(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def list_by_type(conn, %{"type" => type_str}) do
    case safe_to_atom(type_str) do
      nil ->
        conn
        |> put_status(:bad_request)
        |> json(%{error: "Invalid resource type: #{type_str}"})

      type ->
        resources = Registry.list(type)

        json(conn, %{
          type: type_str,
          resources: Enum.map(resources, &serialize_resource/1),
          count: length(resources)
        })
    end
  end

  @doc """
  Shows a specific resource by type and id.
  """
  @spec show_resource(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def show_resource(conn, %{"type" => type_str, "id" => id}) do
    case safe_to_atom(type_str) do
      nil ->
        conn
        |> put_status(:bad_request)
        |> json(%{error: "Invalid resource type: #{type_str}"})

      type ->
        case Registry.get(type, id) do
          {:ok, resource} ->
            json(conn, %{resource: serialize_resource(resource)})

          {:error, :not_found} ->
            conn
            |> put_status(:not_found)
            |> json(%{error: "Resource not found: #{type_str}/#{id}"})
        end
    end
  end

  @doc """
  Searches across all resources.
  """
  @spec search(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def search(conn, %{"q" => query}) when byte_size(query) >= 1 do
    limit = parse_int(conn.params["limit"]) || 50
    results = Registry.search(query, limit: limit)

    json(conn, %{
      query: query,
      results: Enum.map(results, &serialize_resource/1),
      count: length(results)
    })
  end

  def search(conn, _params) do
    conn
    |> put_status(:bad_request)
    |> json(%{error: "Query parameter 'q' is required (minimum 1 character)"})
  end

  @doc """
  Triggers a full rescan of AIAD resources.
  """
  @spec rescan(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def rescan(conn, _params) do
    Registry.rescan()
    json(conn, %{status: "rescan_triggered"})
  end

  @doc """
  Returns the current quality DNA state.
  """
  @spec quality(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def quality(conn, _params) do
    quality_state =
      try do
        QualityDNA.current_state()
      rescue
        _ -> %{quality_score: 0, enforcement_level: "unknown", emergency_blocks_active: false}
      catch
        :exit, _ ->
          %{quality_score: 0, enforcement_level: "unknown", emergency_blocks_active: false}
      end

    json(conn, %{quality: stringify_keys(quality_state)})
  end

  @doc """
  Returns recent session contexts.
  """
  @spec sessions(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def sessions(conn, params) do
    count = parse_int(params["limit"]) || 20

    sessions =
      SessionContext.list_recent(count)
      |> Enum.map(fn session ->
        %{
          name: session.name,
          path: session.path,
          size: session.size,
          modified_at: format_datetime(session.modified_at),
          preview: String.slice(session.preview, 0, 200)
        }
      end)

    json(conn, %{sessions: sessions, count: length(sessions)})
  end

  # Private helpers

  defp serialize_resource(resource) do
    %{
      id: resource.id,
      type: Atom.to_string(resource.type),
      name: resource.name,
      path: resource.path,
      description: resource.description,
      metadata: stringify_keys(resource.metadata),
      scanned_at: format_datetime(resource.scanned_at)
    }
  end

  defp stringify_keys(map) when is_map(map) do
    Map.new(map, fn
      {k, v} when is_atom(k) -> {Atom.to_string(k), stringify_value(v)}
      {k, v} -> {k, stringify_value(v)}
    end)
  end

  defp stringify_keys(other), do: other

  defp stringify_value(%DateTime{} = dt), do: DateTime.to_iso8601(dt)
  defp stringify_value(%NaiveDateTime{} = dt), do: NaiveDateTime.to_iso8601(dt)
  defp stringify_value(v) when is_map(v), do: stringify_keys(v)

  defp stringify_value(v) when is_atom(v) and not is_nil(v) and not is_boolean(v),
    do: Atom.to_string(v)

  defp stringify_value(v), do: v

  defp format_datetime(%DateTime{} = dt), do: DateTime.to_iso8601(dt)
  defp format_datetime(%NaiveDateTime{} = dt), do: NaiveDateTime.to_iso8601(dt)
  defp format_datetime(nil), do: nil
  defp format_datetime(other), do: to_string(other)

  defp safe_to_atom(str) when is_binary(str) do
    String.to_existing_atom(str)
  rescue
    ArgumentError -> nil
  end

  defp parse_int(nil), do: nil

  defp parse_int(str) when is_binary(str) do
    case Integer.parse(str) do
      {int, ""} -> int
      _ -> nil
    end
  end

  defp maybe_add_opt(opts, _key, nil), do: opts
  defp maybe_add_opt(opts, key, value), do: Keyword.put(opts, key, value)
end
