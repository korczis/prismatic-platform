defmodule PrismaticPerimeterWeb.Router do
  @moduledoc """
  Router for Prismatic Perimeter standalone web server.

  Provides Swagger UI and API endpoints for External Attack Surface Management.
  """

  use Phoenix.Router
  import Plug.Conn
  import Phoenix.Controller

  pipeline :api do
    plug :accepts, ["json"]
    plug OpenApiSpex.Plug.PutApiSpec, module: PrismaticPerimeterWeb.ApiSpec
  end

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
  end

  # CANONICAL Phase 1 Endpoints

  # Swagger UI documentation
  scope "/api/perimeter" do
    pipe_through :browser

    get "/docs", PrismaticPerimeterWeb.DocsController, :index
  end

  # CANONICAL PHASE 1 ENDPOINTS (MVP Specification)
  scope "/" do
    pipe_through :api

    # CANONICAL OpenAPI spec at /api/openapi (Phase 1 DoD)
    get "/api/openapi", PrismaticPerimeterWeb.OpenAPIController, :spec
  end

  scope "/" do
    pipe_through :browser

    # CANONICAL Swagger UI at /swaggerui/ (Phase 1 DoD)
    get "/swaggerui", OpenApiSpex.Plug.SwaggerUI, path: "/api/openapi"
  end

  # EASM API v1 Endpoints
  scope "/api/v1", PrismaticPerimeterWeb do
    pipe_through :api

    # CANONICAL Health endpoint (Phase 1 DoD)
    get "/health", HealthController, :index

    # Security Ratings
    post "/security-ratings", SecurityRatingController, :create
    get "/security-ratings/:domain", SecurityRatingController, :show

    # Asset Discovery (Canonical endpoints)
    post "/asset-discovery", DiscoveryController, :create
    get "/asset-discovery/:discovery_id", DiscoveryController, :show

    # Discovery API (Alias routes - kept for compatibility)
    post "/discovery", DiscoveryController, :create
    get "/discovery/:discovery_id", DiscoveryController, :show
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
