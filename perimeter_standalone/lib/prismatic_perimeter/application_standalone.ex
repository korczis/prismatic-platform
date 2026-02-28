defmodule PrismaticPerimeterWeb.ApplicationStandalone do
  @moduledoc """
  Minimal standalone OTP Application for Prismatic Perimeter Web.

  **SWAGGER UI ONLY MODE**

  Starts ONLY:
  - Phoenix Endpoint (port 4001)
  - Swagger UI documentation
  - Health check endpoint
  - OpenAPI spec

  NO business logic, NO database, NO external services.
  Perfect for API documentation and testing.

  ## Usage

      # In config/dev.exs, set:
      config :prismatic_perimeter_web,
        standalone_mode: true

      # Start server:
      cd apps/prismatic_perimeter_web
      iex -S mix phx.server
  """

  use Application
  require Logger

  @impl true
  def start(_type, _args) do
    Logger.info("[PrismaticPerimeter] Starting STANDALONE mode (Swagger UI only)...")

    children = [
      # Phoenix Endpoint - ONLY requirement for Swagger UI
      PrismaticPerimeterWeb.Endpoint
    ]

    opts = [
      strategy: :one_for_one,
      name: PrismaticPerimeterWeb.StandaloneSupervisor
    ]

    case Supervisor.start_link(children, opts) do
      {:ok, pid} ->
        Logger.info("""
        [PrismaticPerimeter] Standalone server started successfully!

        📖 Swagger UI: http://localhost:4001/api/perimeter/swagger
        🏥 Health Check: http://localhost:4001/health
        📄 OpenAPI Spec: http://localhost:4001/api/perimeter/openapi.json

        Mode: SWAGGER UI ONLY (no business logic)
        """)
        {:ok, pid}

      {:error, reason} = error ->
        Logger.error("[PrismaticPerimeter] Failed to start: #{inspect(reason)}")
        error
    end
  end

  @impl true
  def stop(_state) do
    Logger.info("[PrismaticPerimeter] Stopping standalone server...")
    :ok
  end
end
