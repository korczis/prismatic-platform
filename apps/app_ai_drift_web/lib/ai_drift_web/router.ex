defmodule AppAiDriftWeb.Router do
  @moduledoc """
  Router for AI Drift Web application.

  Provides REST API endpoints and LiveView dashboards for AI drift detection and monitoring.
  """

  use Phoenix.Router
  import Plug.Conn
  import Phoenix.Controller
  import Phoenix.LiveView.Router

  pipeline :browser do
    plug(:accepts, ["html"])
    plug(:fetch_session)
    plug(:fetch_live_flash)
    plug(:put_root_layout, html: {AppAiDriftWeb.Layouts, :root})
    plug(:protect_from_forgery)
    plug(:put_secure_browser_headers)
  end

  pipeline :api do
    plug(:accepts, ["json"])
    plug(OpenApiSpex.Plug.PutApiSpec, module: AppAiDriftWeb.ApiSpec)

    # Security plugs
    plug(AppAiDriftWeb.Plugs.APIAuth)

    plug(AppAiDriftWeb.Plugs.RateLimiter,
      requests_per_minute: 60,
      burst_size: 10,
      key_type: :combined
    )
  end

  # Separate pipeline for high-rate endpoints
  pipeline :api_high_rate do
    plug(:accepts, ["json"])
    plug(OpenApiSpex.Plug.PutApiSpec, module: AppAiDriftWeb.ApiSpec)
    plug(AppAiDriftWeb.Plugs.APIAuth)

    plug(AppAiDriftWeb.Plugs.RateLimiter,
      requests_per_minute: 300,
      burst_size: 50,
      key_type: :combined
    )
  end

  # Minimal pipeline for Swagger UI (no auth required)
  pipeline :swagger_ui do
    plug(:accepts, ["html"])
  end

  # Health check endpoint
  scope "/", AppAiDriftWeb do
    pipe_through(:api)

    get("/health", HealthController, :index)
  end

  # Swagger UI Documentation (primary route - no auth required)
  scope "/docs" do
    pipe_through(:swagger_ui)

    get("/", OpenApiSpex.Plug.SwaggerUI, path: "/api/drift/openapi")
  end

  # OpenAPI Spec and Swagger UI (legacy route)
  scope "/api/drift" do
    pipe_through(:browser)

    get("/docs", OpenApiSpex.Plug.SwaggerUI, path: "/api/drift/openapi")
  end

  scope "/api/drift", AppAiDriftWeb do
    pipe_through(:api)

    # OpenAPI spec endpoint with schema reference fixes
    get("/openapi", OpenApiController, :spec)
  end

  # AI Drift API v1 Endpoints
  scope "/api/v1", AppAiDriftWeb do
    pipe_through(:api)

    # Events
    post("/events", EventController, :create)
    get("/events", EventController, :index)
    get("/events/:id", EventController, :show)

    # Baselines
    post("/baselines", BaselineController, :create)
    get("/baselines", BaselineController, :index)
    get("/baselines/:id", BaselineController, :show)

    # Drift Detection
    post("/drift/analyze", DriftController, :analyze)
    post("/drift/detect", DriftController, :detect)
    get("/drift/detections", DriftController, :index)

    # Risk Assessment
    get("/risk", RiskController, :show)
    get("/risk/history", RiskController, :index)

    # Analytics
    get("/analytics/trends", AnalyticsController, :trends)
    get("/analytics/distribution", AnalyticsController, :distribution)

    # Alerts
    post("/alerts", AlertController, :create)
    get("/alerts", AlertController, :index)
    get("/alerts/:id", AlertController, :show)
    put("/alerts/:id", AlertController, :update)

    # Governance Framework
    get("/governance/decisions", GovernanceController, :list_decisions)
    post("/governance/decisions", GovernanceController, :create_decision)
    get("/governance/decisions/:id", GovernanceController, :get_decision)

    get("/governance/non-conclusions", GovernanceController, :list_non_conclusions)
    post("/governance/non-conclusions", GovernanceController, :create_non_conclusion)

    get("/governance/risk-accumulation", GovernanceController, :get_risk_accumulation)

    post("/governance/intent/classify", GovernanceController, :classify_intent)

    get("/governance/timing/:decision_id", GovernanceController, :get_timing_context)

    post("/governance/narrative", GovernanceController, :generate_narrative)

    post("/governance/alerts/route", GovernanceController, :route_alert)

    # Epistemic Engine Output Exposure (STEP 2 - Canonical 2026-02-10)
    get("/epistemic/states", EpistemicStateController, :index)
    get("/epistemic/states/:id", EpistemicStateController, :show)

    # Enterprise Layer Endpoints (STEP D - Canonical 2026-02-13)
    post("/enterprise/audit-packs", EnterpriseController, :create_audit_pack)
    get("/enterprise/audit-packs/:pack_id", EnterpriseController, :get_audit_pack)
    get("/enterprise/metrics/board/:year/:month", EnterpriseController, :board_metrics)
    get("/enterprise/compliance/:tenant_id", EnterpriseController, :compliance_report)
    get("/enterprise/oversight/:tenant_id", EnterpriseController, :human_oversight_status)
    get("/enterprise/risk/:tenant_id", EnterpriseController, :risk_management)
    get("/enterprise/monitoring/:tenant_id", EnterpriseController, :monitoring_status)

    # Product Information Endpoints (Strategic Positioning 2026-02-18)
    get("/product/contract", ProductController, :contract)
    get("/product/capabilities", ProductController, :capabilities)
    get("/product/compliance-frameworks", ProductController, :compliance_frameworks)
    get("/product/manifest", ProductController, :manifest)
    get("/product/demo-scenario", ProductController, :demo_scenario)
    get("/product/telemetry", ProductController, :telemetry)
    get("/product/compliance/:tenant_id", ProductController, :compliance_overview)
  end

  # LiveView Dashboards
  scope "/", AppAiDriftWeb do
    pipe_through(:browser)

    live("/drift", DashboardLive)
    live("/drift/analysis", DriftDashboardLive)
    live("/drift/alerts", AlertDashboardLive)
    live("/drift/governance", GovernanceDashboardLive)
    live("/drift/jobs", JobsLive)
  end
end
