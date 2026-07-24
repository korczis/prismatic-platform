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

  # MCP HTTP surface pipeline — three layers, in order:
  #   1. Loopback guard: refuse non-127.0.0.1/::1 requests unless
  #      PRISMATIC_MCP_ALLOW_EXTERNAL=true.
  #   2. Token plug: no-op when PRISMATIC_MCP_TOKEN is unset (loopback dev).
  #   3. Rate limit plug: delegates to PrismaticApi.Security.RateLimiter
  #      (fail-open if the GenServer is unavailable).
  pipeline :mcp do
    plug PrismaticApi.Plugs.McpLoopbackGuard
    plug PrismaticApi.Plugs.McpTokenAuth
    plug PrismaticApi.Plugs.McpRateLimit
  end

  # OpenTTD ↔ Prismatic bridge decision surface (~/dev/openttd-prismatic-bridge).
  # Same loopback-guard/optional-bearer-token shape as :mcp above, via
  # dedicated OpenTTD-scoped plugs/env vars (PRISMATIC_OPENTTD_*) rather than
  # sharing the MCP ones. No dedicated rate limiter: this is called by one
  # local, low-frequency caller (the bridge's /decision/pull), not a public
  # surface -- add PrismaticApi.Plugs.McpRateLimit-style protection if that
  # changes.
  pipeline :openttd do
    plug PrismaticApi.Plugs.OpenttdLoopbackGuard
    plug PrismaticApi.Plugs.OpenttdTokenAuth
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

    # Blog API (public, no auth required)
    get "/blog/articles", PrismaticApi.Controllers.BlogController, :list
    get "/blog/articles/search", PrismaticApi.Controllers.BlogController, :search
    get "/blog/articles/meta", PrismaticApi.Controllers.BlogController, :meta
    get "/blog/articles/:slug", PrismaticApi.Controllers.BlogController, :show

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

  # Real-time Glossary Chart.js Integration Endpoints
  scope "/api/v1" do
    pipe_through [:api, :authenticated]

    # Quality metrics endpoints for Chart.js visualizations
    get "/quality/mutations_real", PrismaticApi.Controllers.QualityController, :mutations_real
    get "/quality/coverage_real", PrismaticApi.Controllers.QualityController, :coverage_real
    get "/quality/dna_evolution", PrismaticApi.Controllers.QualityController, :dna_evolution

    # DD entity graph endpoints for network visualizations
    get "/dd/entities_graph_live", PrismaticApi.Controllers.DdController, :entities_graph_live
    get "/dd/pipeline_status", PrismaticApi.Controllers.DdController, :pipeline_status
    get "/dd/search_entities", PrismaticApi.Controllers.DdController, :search_entities

    # DD Decision Envelopes & Reconciliation
    get "/dd/decisions/calibration",
        PrismaticApi.Controllers.DecisionController,
        :calibration

    get "/dd/decisions/reconciliation-summary",
        PrismaticApi.Controllers.DecisionController,
        :reconciliation_summary

    get "/dd/decisions/:case_id/envelope",
        PrismaticApi.Controllers.DecisionController,
        :envelope

    get "/dd/decisions/:case_id/reconcile/:outcome_id",
        PrismaticApi.Controllers.DecisionController,
        :reconcile

    # DD Quick Investigate - One-shot API: target → OSINT → findings
    post "/dd/quick-investigate", PrismaticApi.Controllers.DdController, :quick_investigate

    # DD Cases CRUD
    get "/dd/cases", PrismaticApi.Controllers.DdController, :list_cases
    post "/dd/cases", PrismaticApi.Controllers.DdController, :create_case
    get "/dd/cases/:id", PrismaticApi.Controllers.DdController, :show_case
    put "/dd/cases/:id", PrismaticApi.Controllers.DdController, :update_case
    delete "/dd/cases/:id", PrismaticApi.Controllers.DdController, :delete_case

    # Telemetry performance endpoints for real-time metrics
    get "/telemetry/performance_live",
        PrismaticApi.Controllers.TelemetryController,
        :performance_live

    get "/telemetry/health_metrics", PrismaticApi.Controllers.TelemetryController, :health_metrics

    get "/telemetry/liveview_metrics",
        PrismaticApi.Controllers.TelemetryController,
        :liveview_metrics

    # Evolution SEADF fitness endpoints for evolution tracking
    get "/evolution/fitness_current",
        PrismaticApi.Controllers.EvolutionController,
        :fitness_current

    get "/evolution/system_status", PrismaticApi.Controllers.EvolutionController, :system_status
    get "/evolution/components", PrismaticApi.Controllers.EvolutionController, :components
  end

  # DD report export API (explicit route for external integrations)
  scope "/api/v1/dd" do
    pipe_through [:api]

    get "/sessions/:session_id/report",
        PrismaticApi.Controllers.DdController,
        :session_report
  end

  # MCP HTTP surface (must be declared BEFORE the /api/v1/:app/:action catch-all
  # below; otherwise the dispatcher would shadow these explicit routes).
  # The :mcp pipeline enforces bearer-token auth when PRISMATIC_MCP_TOKEN is set.
  scope "/api/mcp", PrismaticApi.Controllers do
    pipe_through [:api, :mcp]

    get "/describe", McpController, :describe
    get "/health", McpController, :health
    get "/tools", McpController, :tools
    post "/exec", McpController, :execute_tool
    post "/jsonrpc", McpController, :jsonrpc
    get "/events", McpController, :events
  end

  # MCP discovery manifests at well-known root paths (no /api prefix).
  scope "/", PrismaticApi.Controllers do
    pipe_through :api

    get "/.well-known/mcp", McpController, :well_known
    get "/mcp.json", McpController, :mcp_json
  end

  # OpenTTD ↔ Prismatic bridge decision endpoint (see OpenttdController for
  # the full contract). Declared before the /api/v1/:app/:action catch-all
  # for the same shadowing reason as the MCP scope above, though it lives
  # under a different prefix (/api/openttd, not /api/v1) so it wouldn't
  # collide regardless.
  scope "/api/openttd", PrismaticApi.Controllers do
    pipe_through [:api, :openttd]

    get "/decision", OpenttdController, :decision
  end

  # Auto-discovered endpoints (auth required)
  scope "/api/v1" do
    pipe_through [:api, :authenticated]

    get "/:app/:action", PrismaticApi.Controllers.DispatchController, :dispatch
    post "/:app/:action", PrismaticApi.Controllers.DispatchController, :dispatch
  end
end
