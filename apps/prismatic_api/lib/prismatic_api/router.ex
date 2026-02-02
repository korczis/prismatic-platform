defmodule PrismaticApi.Router do
  @moduledoc """
  Router for the Prismatic API application.

  Defines pipelines for public and authenticated API access:

  - `:api` - Base JSON pipeline with OpenAPI spec
  - `:authenticated` - Adds Bearer token auth, rate limiting, telemetry, and version validation

  ## Public Endpoints (no auth required)

  - `GET /api/openapi` - OpenAPI 3.0 specification
  - `GET /api/swaggerui` - Swagger UI interactive documentation
  - `GET /api/v1/health` - Health check endpoint
  - `GET /api/v1/endpoints` - List all discovered endpoints

  ## Protected Endpoints (auth required)

  - `GET /api/v1/:app/:action` - Dispatch to discovered module functions
  - `POST /api/v1/:app/:action` - Dispatch to discovered module functions
  """

  use Phoenix.Router, helpers: false

  import Plug.Conn
  import Phoenix.Controller

  # Base API pipeline - JSON handling and OpenAPI spec
  pipeline :api do
    plug :accepts, ["json"]
    plug OpenApiSpex.Plug.PutApiSpec, module: PrismaticApi.Spec.ApiSpec
  end

  # Authenticated API pipeline - adds auth, rate limiting, telemetry, versioning
  pipeline :authenticated do
    plug PrismaticWeb.Plugs.APIAuth
    plug PrismaticWeb.Plugs.RateLimiter, rate_limit: 1000, window_size: 60
    plug PrismaticApi.Plugs.TelemetryPlug
    plug PrismaticApi.Plugs.ApiVersion
  end

  # OpenAPI documentation (no auth required)
  scope "/api" do
    pipe_through :api

    get "/openapi", OpenApiSpex.Plug.RenderSpec, []
    get "/swaggerui", OpenApiSpex.Plug.SwaggerUI, path: "/api/openapi"
  end

  # Public endpoints (no auth required)
  scope "/api/v1" do
    pipe_through :api

    get "/health", PrismaticApi.Controllers.DispatchController, :health
    get "/endpoints", PrismaticApi.Controllers.DispatchController, :list_endpoints
  end

  # Asset Discovery endpoints (Phase 2 - synchronous discovery)
  scope "/api/v1" do
    pipe_through [:api, :authenticated]

    # Synchronous asset discovery
    post "/asset-discovery", PrismaticApi.Controllers.AssetDiscoveryController, :create
    get "/asset-discovery/:id", PrismaticApi.Controllers.AssetDiscoveryController, :show
  end

  # Auto-discovered endpoints (auth required)
  scope "/api/v1" do
    pipe_through [:api, :authenticated]

    get "/:app/:action", PrismaticApi.Controllers.DispatchController, :dispatch
    post "/:app/:action", PrismaticApi.Controllers.DispatchController, :dispatch
  end
end
