defmodule PrismaticApi.Controllers.StatsController do
  @moduledoc """
  Controller for API discovery statistics and diagnostics.

  Provides insights into the auto-discovery engine, module filtering,
  and endpoint registry for monitoring and debugging purposes.

  ## Endpoints

  - `GET /api/v1/stats` - Discovery engine statistics
  - `GET /api/v1/stats/apps` - App namespace listing with counts
  - `GET /api/v1/stats/health` - Discovery system health summary
  - `GET /api/v1/stats/search?q=pattern` - Search endpoints by pattern
  - `GET /api/v1/stats/inspect/:module` - Inspect a specific module
  - `GET /api/v1/stats/endpoint/:app/:action` - Endpoint details
  """

  use Phoenix.Controller, formats: [:json]

  alias PrismaticApi.Discovery.Inspector

  @doc """
  GET /api/v1/stats

  Returns comprehensive statistics about the API discovery engine,
  including endpoint counts, module filtering stats, and categorizations.
  """
  @spec index(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def index(conn, _params) do
    stats = Inspector.stats()

    json(conn, %{
      ok: true,
      data: stats
    })
  end

  @doc """
  GET /api/v1/stats/apps

  Lists all discovered app namespaces with endpoint counts and metadata.
  """
  @spec apps(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def apps(conn, _params) do
    apps_data = Inspector.list_apps()

    json(conn, %{
      ok: true,
      data: apps_data,
      count: length(apps_data)
    })
  end

  @doc """
  GET /api/v1/stats/health

  Returns a health summary of the discovery system, including
  registry status, anomaly detection, and top modules.
  """
  @spec health(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def health(conn, _params) do
    summary = Inspector.health_summary()

    status_code =
      case summary.status do
        :healthy -> 200
        :degraded -> 200
        _ -> 503
      end

    conn
    |> put_status(status_code)
    |> json(%{
      ok: summary.status == :healthy,
      data: summary
    })
  end

  @doc """
  GET /api/v1/stats/search?q=pattern

  Searches endpoints by matching pattern against app name, action name,
  function name, or documentation. Case-insensitive.
  """
  @spec search(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def search(conn, %{"q" => query}) when is_binary(query) and byte_size(query) > 0 do
    results = Inspector.search_endpoints(query)

    json(conn, %{
      ok: true,
      data: results,
      count: length(results),
      query: query
    })
  end

  def search(conn, _params) do
    conn
    |> put_status(400)
    |> json(%{
      ok: false,
      error: "Missing or empty 'q' query parameter",
      code: "MISSING_QUERY"
    })
  end

  @doc """
  GET /api/v1/stats/endpoint/:app/:action

  Returns detailed information about a specific endpoint, including
  parameter specs, return type, documentation, and spec AST.
  """
  @spec endpoint(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def endpoint(conn, %{"app" => app, "action" => action}) do
    case Inspector.endpoint_details(app, action) do
      {:ok, details} ->
        json(conn, %{
          ok: true,
          data: details
        })

      {:error, :not_found} ->
        conn
        |> put_status(404)
        |> json(%{
          ok: false,
          error: "Endpoint not found: #{app}/#{action}",
          code: "ENDPOINT_NOT_FOUND"
        })
    end
  end
end
