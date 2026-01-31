defmodule AiDriftWeb.Router do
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
    plug(:put_root_layout, html: {AiDriftWeb.Layouts, :root})
    plug(:protect_from_forgery)
    plug(:put_secure_browser_headers)
  end

  pipeline :api do
    plug(:accepts, ["json"])
    plug(OpenApiSpex.Plug.PutApiSpec, module: AiDriftWeb.ApiSpec)
  end

  # Health check endpoint
  scope "/", AiDriftWeb do
    pipe_through(:api)

    get("/health", HealthController, :index)
  end

  # OpenAPI Spec and Swagger UI
  scope "/api/drift" do
    pipe_through(:browser)

    get("/docs", OpenApiSpex.Plug.SwaggerUI, path: "/api/drift/openapi")
  end

  scope "/api/drift" do
    pipe_through(:api)

    # OpenAPI spec endpoint
    get("/openapi", OpenApiSpex.Plug.RenderSpec, [])
  end

  # AI Drift API v1 Endpoints
  scope "/api/v1", AiDriftWeb do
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
  end

  # LiveView Dashboards
  scope "/", AiDriftWeb do
    pipe_through(:browser)

    live("/drift", DashboardLive)
    live("/drift/analysis", DriftDashboardLive)
  end
end
