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

  # Health check endpoint
  scope "/", PrismaticPerimeterWeb do
    pipe_through :api

    get "/health", HealthController, :index
  end

  # Swagger UI documentation
  scope "/api/perimeter" do
    pipe_through :browser

    get "/docs", PrismaticPerimeterWeb.DocsController, :index
  end

  # OpenAPI Spec and Swagger UI
  scope "/api/perimeter" do
    pipe_through :api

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

  # EASM API v1 Endpoints
  scope "/api/v1", PrismaticPerimeterWeb do
    pipe_through :api

    # Security Ratings
    post "/security-ratings", SecurityRatingController, :create
    get "/security-ratings/:domain", SecurityRatingController, :show

    # Asset Discovery (Legacy - Mock Implementation)
    post "/asset-discovery", AssetDiscoveryController, :create
    get "/asset-discovery/:discovery_id", AssetDiscoveryController, :show
    get "/assets", AssetDiscoveryController, :index

    # Discovery API (Phase 2 - STRICT Atomic Implementation)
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
