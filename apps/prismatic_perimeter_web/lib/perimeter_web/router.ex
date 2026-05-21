defmodule PrismaticPerimeterWeb.Router do
  @moduledoc """
  Phase-aware router for Prismatic Perimeter standalone web server.

  Routes are conditionally registered based on enabled phases:
  - Phase 1: Health check only
  - Phase 2: Asset discovery (network-only)
  - Phase 3: Security ratings (compute-only)
  - Phase 4: Query interface
  - Phase 5: Full database-backed functionality
  """

  use Phoenix.Router
  import Plug.Conn
  import Phoenix.Controller
  alias PrismaticPerimeterWeb.PhaseGuard

  # SECURITY (P0): The `:api_public` pipeline serves intentionally
  # unauthenticated endpoints — health probes, OpenAPI spec, Swagger UI JSON.
  # The `:api` pipeline is the new default for the rest of the API and
  # REQUIRES authentication in production. See
  # `PrismaticPerimeterWeb.Plugs.ApiAuth` for credential modes.
  pipeline :api_public do
    plug :accepts, ["json"]
    plug OpenApiSpex.Plug.PutApiSpec, module: PrismaticPerimeterWeb.ApiSpec
  end

  pipeline :api do
    plug :accepts, ["json"]
    plug OpenApiSpex.Plug.PutApiSpec, module: PrismaticPerimeterWeb.ApiSpec
    plug PrismaticPerimeterWeb.Plugs.ApiAuth
  end

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
  end

  # PHASE 1: Health check endpoint (ALWAYS ENABLED, intentionally public)
  scope "/", PrismaticPerimeterWeb do
    pipe_through :api_public

    get "/health", HealthController, :index
  end

  # Swagger UI documentation (Always enabled for API exploration)
  scope "/api/perimeter" do
    pipe_through :browser

    get "/docs", PrismaticPerimeterWeb.DocsController, :index
  end

  # OpenAPI Spec and Swagger UI (Always enabled, intentionally public — spec
  # describes the API surface but does not expose data).
  scope "/api/perimeter" do
    pipe_through :api_public

    # OpenAPI spec endpoint
    get "/openapi.json", PrismaticPerimeterWeb.OpenAPIController, :spec
    get "/openapi", PrismaticPerimeterWeb.Plugs.RenderOpenAPISpec, []
  end

  scope "/" do
    pipe_through :browser

    get "/api/perimeter/swagger", OpenApiSpex.Plug.SwaggerUI, path: "/api/perimeter/openapi"
    # Alias to handle legacy/incorrect documentation references
    get "/api/perimeter/swaggerui", OpenApiSpex.Plug.SwaggerUI, path: "/api/perimeter/openapi"
  end

  # Phase-conditional API v1 Endpoints — AUTHENTICATED via `:api` pipeline.
  if PhaseGuard.phase_enabled?(2) or PhaseGuard.phase_enabled?(3) or
     PhaseGuard.phase_enabled?(4) or PhaseGuard.phase_enabled?(5) do
    scope "/api/v1", PrismaticPerimeterWeb do
      pipe_through :api

      # PHASE 2: Asset Discovery (network-only, no database)
      if PhaseGuard.phase_enabled?(2) do
        # Asset Discovery (Canonical endpoints)
        post "/asset-discovery", DiscoveryController, :create
        get "/asset-discovery/:discovery_id", DiscoveryController, :show

        # Discovery API (Alias routes - kept for compatibility)
        post "/discovery", DiscoveryController, :create
        get "/discovery/:discovery_id", DiscoveryController, :show
      end

      # PHASE 3: Security Ratings (compute-only, memory-based)
      if PhaseGuard.phase_enabled?(3) do
        post "/security-ratings", SecurityRatingController, :create
        get "/security-ratings/:domain", SecurityRatingController, :show
      end

      # PHASE 4: Query Interface (memory-based)
      if PhaseGuard.phase_enabled?(4) do
        get "/discoveries", DiscoveryController, :index

        # Compliance Assessment
        post "/compliance", ComplianceController, :create
        get "/compliance/:assessment_id", ComplianceController, :show

        # Risk Scoring
        post "/risk-score", RiskScoringController, :create

        # Vulnerabilities
        get "/vulnerabilities", VulnerabilityController, :index
        get "/vulnerabilities/:id", VulnerabilityController, :show
      end
    end
  end
end
