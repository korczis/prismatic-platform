defmodule PerimeterStandalone.Application do
  @moduledoc """
  Full-featured OTP Application for Prismatic Perimeter Standalone.

  **REAL FUNCTIONALITY MODE**

  Starts:
  - Ecto Repository (PostgreSQL)
  - Phoenix Endpoint (port 4001)
  - Real business logic services
  - Health checks with database connectivity
  - Complete API functionality

  This replaces the ApplicationStandalone for Phase 2-5 implementation.
  """

  use Application
  require Logger

  @impl true
  def start(_type, _args) do
    Logger.info("[PerimeterStandalone] Starting FULL FUNCTIONALITY mode...")

    children = [
      # Database Repository - REQUIRED for all business logic
      PerimeterStandalone.Repo,

      # Phoenix Endpoint for API
      PrismaticPerimeterWeb.Endpoint
    ]

    opts = [
      strategy: :one_for_one,
      name: PerimeterStandalone.Supervisor
    ]

    case Supervisor.start_link(children, opts) do
      {:ok, pid} ->
        Logger.info("""
        [PerimeterStandalone] Full functionality server started!

        📖 Swagger UI: http://localhost:4001/swaggerui/
        🏥 Health Check: http://localhost:4001/api/v1/health
        📄 OpenAPI Spec: http://localhost:4001/api/openapi
        🔍 Discovery API: http://localhost:4001/api/v1/asset-discovery
        ⭐ Security Ratings: http://localhost:4001/api/v1/security-ratings

        Mode: FULL FUNCTIONALITY (real database + business logic)
        """)
        {:ok, pid}

      {:error, reason} = error ->
        Logger.error("[PerimeterStandalone] Failed to start: #{inspect(reason)}")
        error
    end
  end

  @impl true
  def stop(_state) do
    Logger.info("[PerimeterStandalone] Stopping full functionality server...")
    :ok
  end
end