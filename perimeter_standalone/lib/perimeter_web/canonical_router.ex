defmodule PrismaticPerimeterWeb.CanonicalRouter do
  @moduledoc """
  Canonical MVP router containing ONLY specification-compliant endpoints.

  This router is used exclusively for OpenAPI spec generation to ensure
  only canonical MVP endpoints appear in Swagger UI and API documentation.

  Source of Truth: docs/CANONICAL_MVP_SPECIFICATION.md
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

  # CANONICAL PHASE 1 ENDPOINTS (MVP Specification)
  scope "/" do
    pipe_through :api

    # CANONICAL OpenAPI spec at /api/openapi (Phase 1 DoD)
    get "/api/openapi", OpenApiSpex.Plug.RenderSpec, []
  end

  scope "/" do
    pipe_through :browser

    # CANONICAL Swagger UI at /swaggerui/ (Phase 1 DoD)
    get "/swaggerui", OpenApiSpex.Plug.SwaggerUI, path: "/api/openapi"
  end

  # CANONICAL API v1 Endpoints (MVP Specification ONLY)
  scope "/api/v1", PrismaticPerimeterWeb do
    pipe_through :api

    # CANONICAL Health endpoint (Phase 1 DoD)
    get "/health", HealthController, :index

    # CANONICAL Security Ratings (Phase 3 DoD)
    post "/security-ratings", SecurityRatingController, :create
    get "/security-ratings/:domain", SecurityRatingController, :show

    # CANONICAL Asset Discovery (Phase 2 DoD)
    post "/asset-discovery", DiscoveryController, :create
    get "/asset-discovery/:discovery_id", DiscoveryController, :show

    # CANONICAL Discovery List (Phase 4 DoD)
    get "/discoveries", DiscoveryController, :index
  end
end