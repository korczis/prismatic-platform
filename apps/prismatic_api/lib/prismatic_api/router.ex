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
    plug PrismaticApi.Security.APIShield
  end

  # Authenticated API pipeline - production authentication and security
  pipeline :authenticated do
    plug PrismaticApi.Security.ApiAuthPlug,
      methods: [:api_key, :jwt],
      required_scope: :read,
      rate_limit: true,
      domain_check: true,
      shield_protection: true,
      audit_logging: true

    plug PrismaticApi.Plugs.TelemetryPlug
    plug PrismaticApi.Plugs.ApiVersion
  end

  # Admin API pipeline - requires elevated permissions
  pipeline :admin do
    plug PrismaticApi.Security.ApiAuthPlug,
      methods: [:api_key, :jwt],
      required_scope: :admin,
      rate_limit: true,
      domain_check: true,
      shield_protection: true,
      audit_logging: true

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

    # Basic health endpoints
    get "/health", PrismaticApiWeb.HealthController, :index
    get "/endpoints", PrismaticApi.Controllers.DispatchController, :list_endpoints

    # Comprehensive health monitoring endpoints
    get "/health/platform", PrismaticApiWeb.HealthController, :platform
    get "/health/deployment", PrismaticApiWeb.HealthController, :deployment
    get "/health/tiers", PrismaticApiWeb.HealthController, :tiers
    get "/health/apps/:app", PrismaticApiWeb.HealthController, :app_health
    get "/health/endpoints", PrismaticApiWeb.HealthController, :health_endpoints
    post "/health/refresh", PrismaticApiWeb.HealthController, :refresh
  end

  # Authenticated health endpoints (recovery actions require admin)
  scope "/api/v1" do
    pipe_through [:api, :admin]

    post "/health/recovery/:app", PrismaticApiWeb.HealthController, :trigger_recovery
    post "/admin/rescan", PrismaticApi.Controllers.DispatchController, :rescan_endpoints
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
