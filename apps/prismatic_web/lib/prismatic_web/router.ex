defmodule PrismaticWeb.Router do
  use PrismaticWeb, :router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {PrismaticWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/", PrismaticWeb do
    pipe_through :browser

    # Health check endpoint for deployment monitoring
    get "/health", ApiController, :health

    live "/", LandingLive, :index
    live "/dashboard", DashboardLive, :index
    live "/adapters", AdapterLive, :index
    live "/adapters/new", AdapterCreationLive, :new
    live "/adapters/status", AdapterLive, :status
    live "/adapters/health", AdapterLive, :health
    live "/adapters/test", AdapterLive, :test
    live "/adapters/deploy", AdapterLive, :deploy
    live "/adapters/ets", AdapterLive, :ets
    live "/adapters/postgresql", AdapterLive, :postgresql
    live "/adapters/meilisearch", AdapterLive, :meilisearch
    live "/adapters/kuzudb", AdapterLive, :kuzudb
    live "/adapters/redis", AdapterLive, :redis
    live "/adapters/:id", AdapterLive, :show
    live "/adapters/:id/edit", AdapterLive, :edit
    live "/migrations", MigrationLive, :index
    live "/migrations/:id", MigrationLive, :show
    live "/flowbite-ai", FlowbiteLive, :index
    live "/system/cpu", SystemHealthLive, :cpu
    live "/system/memory", SystemHealthLive, :memory
    live "/system/storage", SystemHealthLive, :storage
    live "/analytics/operations", AnalyticsLive, :operations
    live "/analytics/latency", AnalyticsLive, :latency
    live "/analytics/ml", AnalyticsLive, :ml
    live "/analytics/datascience", AnalyticsLive, :datascience
    live "/analytics/predictive", AnalyticsLive, :predictive
    live "/analytics/bi", AnalyticsLive, :bi

    # Operations routes
    live "/operations/devops", OperationsLive, :devops
    live "/operations/performance", OperationsLive, :performance
    live "/operations/health", OperationsLive, :health

    # OSINT Intelligence Hub routes
    live "/osint", OsintLive, :index
    live "/osint/analyze", OsintAnalyzeLive, :index
    live "/osint/analyze/email", OsintAnalyzeLive, :email
    live "/osint/analyze/domain", OsintAnalyzeLive, :domain
    live "/osint/analyze/ip", OsintAnalyzeLive, :ip
    live "/osint/analyze/text", OsintAnalyzeLive, :text
    live "/osint/analyze/phone", OsintAnalyzeLive, :phone
    live "/osint/analyze/social", OsintAnalyzeLive, :social
    live "/osint/analyze/bulk", OsintAnalyzeLive, :bulk
    live "/osint/analyze/:type", OsintAnalyzeLive, :type
    live "/osint/reports", OsintReportsLive, :index
    live "/osint/reports/:id", OsintReportsLive, :show
    live "/osint/reports/:id/edit", OsintReportsLive, :edit
    live "/osint/breach", OsintLive, :breach
    live "/osint/social", OsintLive, :social
    live "/osint/email", OsintLive, :email
    live "/osint/darkweb", OsintLive, :darkweb

    # ARCHER Supreme Czech Legal OSINT routes
    live "/osint/czech-legal", CzechLegalOsintLive, :index

    # CONSOLIDATION ARCHITECT - Enterprise System Streamlining
    live "/enterprise/consolidation", EnterpriseConsolidationLive, :index
    live "/enterprise/vit-kalvoda", EnterpriseConsolidationLive, :vit_kalvoda

    # ANALYTICS INTELLIGENCE COMMANDER - Financial Intelligence Operations
    live "/financial-intelligence/:target", FinancialIntelligenceLive, :index

    # KONOVO s.r.o. Comprehensive Financial Intelligence Dashboard
    live "/konovo-financial", KonovoFinancialLive, :index
    live "/konovo-financial/revenue", KonovoFinancialLive, :revenue_analysis
    live "/konovo-financial/risk", KonovoFinancialLive, :risk_assessment
    live "/konovo-financial/market", KonovoFinancialLive, :market_position

    # CONSOLIDATION ARCHITECT - KONOVO s.r.o. Enterprise Intelligence Integration
    live "/konovo-enterprise", KonovoEnterpriseLive, :index
    live "/konovo-enterprise/government", KonovoEnterpriseLive, :government_data
    live "/konovo-enterprise/financial", KonovoEnterpriseLive, :financial_intelligence
    live "/konovo-enterprise/dependencies", KonovoEnterpriseLive, :dependency_mapping
    live "/konovo-enterprise/risk", KonovoEnterpriseLive, :risk_assessment
    live "/konovo-enterprise/monitoring", KonovoEnterpriseLive, :monitoring

    # AGENT REGISTRY - Comprehensive agent directory and management
    live "/agents", AgentRegistryLive, :index
    live "/agents/:id", AgentRegistryLive, :show
  end

  # API routes
  scope "/api", PrismaticWeb do
    pipe_through :api

    get "/health", ApiController, :health
    get "/adapters", ApiController, :adapters
    get "/adapters/:id/health", ApiController, :adapter_health
    get "/metrics", ApiController, :metrics

    # Chart data API endpoints
    scope "/chart-data" do
      get "/realtime", ChartDataController, :realtime
      get "/system-health", ChartDataController, :system_health
      get "/adapter-performance", ChartDataController, :adapter_performance
      get "/operations-analytics", ChartDataController, :operations_analytics
      get "/latency-analytics", ChartDataController, :latency_analytics
      get "/historical", ChartDataController, :historical
      get "/capacity-planning", ChartDataController, :capacity_planning
      get "/migration-metrics", ChartDataController, :migration_metrics
      get "/health-summary", ChartDataController, :health_summary
      get "/adapter/:adapter_name", ChartDataController, :adapter_detail
      post "/webhook", ChartDataController, :webhook
    end

    # OSINT API routes
    scope "/osint" do
      get "/reports", OsintApiController, :list_reports
      get "/reports/:id", OsintApiController, :get_report
      get "/reports/:id/status", OsintApiController, :get_status
      put "/reports/:id", OsintApiController, :update_report
      delete "/reports/:id", OsintApiController, :delete_report
      get "/reports/:id/export/:format", OsintApiController, :export_report
      post "/analyze/:type", OsintApiController, :start_analysis
    end

    # AGENT REGISTRY API routes
    scope "/agents" do
      get "/", AgentRegistryController, :index
      get "/stats", AgentRegistryController, :stats
      get "/classifications", AgentRegistryController, :classifications
      get "/health", AgentRegistryController, :health
      get "/:id", AgentRegistryController, :show
    end
  end

  # Enable LiveDashboard and Swoosh mailbox preview in development
  if Application.compile_env(:prismatic_web, :dev_routes) do
    # If you want to use the LiveDashboard in production, you should put
    # it behind authentication and allow only admins to access it.
    # If your application does not have an admins-only section yet,
    # you can use Plug.BasicAuth to set up some basic authentication
    # as long as you are also using SSL (which you should anyway).
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through :browser

      live_dashboard "/phoenix-dashboard", metrics: PrismaticWeb.Telemetry
      forward "/mailbox", Plug.Swoosh.MailboxPreview
    end
  end
end
