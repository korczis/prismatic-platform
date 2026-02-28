defmodule PrismaticPerimeterWeb.HealthController do
  @moduledoc """
  Health check endpoint for Perimeter.
  Returns JSON responses only, never HTML.
  Per V5 mission: 200 when DB up, 503 when DB down.
  """

  use PrismaticPerimeterWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias PerimeterStandalone.Repo
  alias PrismaticPerimeterWeb.Schemas.Common
  require Logger

  tags ["Health"]

  operation :index,
    summary: "Health check",
    description: "Check service health and database connectivity",
    responses: [
      ok: {"Service healthy", "application/json", Common.HealthResponse},
      service_unavailable: {"Service degraded", "application/json", Common.ErrorResponse}
    ]

  def index(conn, _params) do
    # V5 requirement: Check database connectivity
    database_status = check_database()

    case database_status do
      :ok ->
        # HTTP 200 - Database is reachable
        conn
        |> put_status(:ok)
        |> json(%{
          status: "healthy",
          service: "prismatic_perimeter",
          database: "connected",
          timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
        })

      {:error, reason} ->
        # HTTP 503 - Database unavailable
        Logger.warning("[HealthController] Database check failed: #{inspect(reason)}")

        conn
        |> put_status(:service_unavailable)
        |> json(%{
          status: "degraded",
          service: "prismatic_perimeter",
          database: "unavailable",
          error: "database_connection_failed",
          timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
        })
    end
  end

  # Private function to check database connectivity
  defp check_database do
    try do
      # Simple query to test database connection
      Repo.query("SELECT 1", [])
      :ok
    rescue
      exception ->
        {:error, Exception.message(exception)}
    catch
      :exit, reason ->
        {:error, reason}
    end
  end
end
