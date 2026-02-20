defmodule AiDriftStandalone.Router do
  @moduledoc """
  Router for AI Drift Standalone application.

  Provides REST API endpoints and LiveView dashboards for AI drift detection and monitoring
  in standalone mode. This router uses the existing controllers from the AI Drift application.
  """

  use Phoenix.Router
  import Plug.Conn
  import Phoenix.Controller
  import Phoenix.LiveView.Router
  import Phoenix.LiveDashboard.Router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {AiDriftWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  pipeline :api do
    plug :accepts, ["json"]
    plug OpenApiSpex.Plug.PutApiSpec, module: AiDriftWeb.ApiSpec
  end

  # Health check endpoint
  scope "/", AiDriftWeb do
    pipe_through :api

    get "/health", HealthController, :index
    get "/health/detailed", HealthController, :detailed
  end

  # OpenAPI Spec and Swagger UI
  scope "/api/drift" do
    pipe_through :browser

    get "/docs", OpenApiSpex.Plug.SwaggerUI, path: "/api/drift/openapi"
  end

  scope "/api/drift", AiDriftStandalone do
    pipe_through :api

    # OpenAPI spec endpoint with schema reference fixes
    get "/openapi", OpenApiController, :spec
  end

  # AI Drift API v1 Endpoints
  scope "/api/v1", AiDriftWeb do
    pipe_through :api

    # Events
    post "/events", EventController, :create
    get "/events", EventController, :index
    get "/events/:id", EventController, :show
    delete "/events/:id", EventController, :delete

    # Baselines
    post "/baselines", BaselineController, :create
    get "/baselines", BaselineController, :index
    get "/baselines/:id", BaselineController, :show
    put "/baselines/:id", BaselineController, :update
    delete "/baselines/:id", BaselineController, :delete

    # Drift Detection
    post "/drift/analyze", DriftController, :analyze
    post "/drift/detect", DriftController, :detect
    get "/drift/detections", DriftController, :index
    get "/drift/detections/:id", DriftController, :show

    # Risk Assessment
    get "/risk", RiskController, :show
    get "/risk/history", RiskController, :index
    get "/risk/trends", RiskController, :trends

    # Analytics
    get "/analytics/trends", AnalyticsController, :trends
    get "/analytics/distribution", AnalyticsController, :distribution
    get "/analytics/summary", AnalyticsController, :summary

    # Alerts
    post "/alerts", AlertController, :create
    get "/alerts", AlertController, :index
    get "/alerts/:id", AlertController, :show
    put "/alerts/:id", AlertController, :update
    delete "/alerts/:id", AlertController, :delete
    post "/alerts/:id/acknowledge", AlertController, :acknowledge

    # Governance Framework
    get "/governance/decisions", GovernanceController, :list_decisions
    post "/governance/decisions", GovernanceController, :create_decision
    get "/governance/decisions/:id", GovernanceController, :get_decision
    put "/governance/decisions/:id", GovernanceController, :update_decision

    get "/governance/non-conclusions", GovernanceController, :list_non_conclusions
    post "/governance/non-conclusions", GovernanceController, :create_non_conclusion

    get "/governance/risk-accumulation", GovernanceController, :get_risk_accumulation
    post "/governance/risk-accumulation", GovernanceController, :update_risk_accumulation

    post "/governance/intent/classify", GovernanceController, :classify_intent

    get "/governance/timing/:decision_id", GovernanceController, :get_timing_context
    post "/governance/timing", GovernanceController, :create_timing_context

    post "/governance/narrative", GovernanceController, :generate_narrative
    get "/governance/narrative/:id", GovernanceController, :get_narrative

    post "/governance/alerts/route", GovernanceController, :route_alert
    get "/governance/alerts/routes", GovernanceController, :list_alert_routes
  end

  # LiveView Dashboards
  scope "/", AiDriftWeb do
    pipe_through :browser

    # Main dashboard
    live "/", DashboardLive, :index
    live "/drift", DashboardLive, :drift

    # Detailed analysis views
    live "/drift/analysis", DriftDashboardLive, :index
    live "/drift/analysis/:id", DriftDashboardLive, :show

    # Governance dashboard
    live "/drift/governance", GovernanceDashboardLive, :index
    live "/drift/governance/decisions", GovernanceDashboardLive, :decisions
    live "/drift/governance/risk", GovernanceDashboardLive, :risk

    # Alerts dashboard
    live "/drift/alerts", AlertDashboardLive, :index
    live "/drift/alerts/:id", AlertDashboardLive, :show

    # Phoenix LiveDashboard for metrics
    live_dashboard "/dashboard",
      metrics: AiDriftStandalone.Telemetry,
      ecto_repos: [AiDriftStandalone.Repo]
  end

  # Catch-all for unmatched routes
  scope "/", AiDriftWeb do
    pipe_through :api

    match :*, "/*path", FallbackController, :not_found
  end
end