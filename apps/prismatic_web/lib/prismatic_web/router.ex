# TACH:PROPERTY_OK - Router is a Phoenix macro module, not a pure function module
defmodule PrismaticWeb.Router do
  @moduledoc """
  Main Phoenix router for the Prismatic Web Interface.

  Defines comprehensive routing for the Prismatic Platform web interface, including:
  - Real-time LiveView dashboards for system monitoring and analytics
  - REST API endpoints for programmatic access to platform features
  - OSINT toolbox interface with 157+ self-registering intelligence adapters
  - Administrative interfaces for system management and configuration
  - Authentication and authorization pipelines with RBAC
  - Integration endpoints for various platform services and external systems

  The router supports multiple authentication methods (session-based, API keys, tracking tokens)
  and implements comprehensive security measures including rate limiting, CORS handling,
  and input validation across all endpoints.

  ## Key Route Groups

  - `/` - Public landing pages and marketing content
  - `/dashboard` - Real-time system monitoring with Chart.js visualizations
  - `/admin/*` - Administrative interfaces requiring authentication
  - `/api/*` - REST API endpoints with OpenAPI 3.0 documentation
  - `/osint/*` - OSINT toolbox interface with dynamic tool execution
  - `/mycelial/*` - Living intelligence system monitoring and control
  - `/investigations/*` - Investigation report management and analysis
  - `/perimeter/*` - External Attack Surface Management (EASM) dashboard
  - `/hawkeye/*` - Visitor intelligence and behavioral analytics
  - Various specialized interfaces for quality monitoring, deployment, and diagnostics
  """

  use PrismaticWeb, :router

  alias Api.V1.CreditWebhookController
  alias OpenApiSpex.Plug.PutApiSpec
  alias OpenApiSpex.Plug.RenderSpec
  alias PrismaticWeb.DevTools.Docs.IndexLive
  alias PrismaticWeb.Plugs.APIAuth
  alias PrismaticWeb.Plugs.CerApiAuth
  alias PrismaticWeb.Plugs.CerRateLimiter
  alias PrismaticWeb.Plugs.CORS
  alias PrismaticWeb.Plugs.InputValidator
  alias PrismaticWeb.Plugs.RateLimiter
  alias PrismaticWeb.Plugs.RBAC
  alias PrismaticWeb.Plugs.RequestLogger
  alias PrismaticWeb.Plugs.RequireAuthenticatedUser
  alias PrismaticWeb.Plugs.TrackingKeyAuth
  alias PrismaticWeb.Plugs.VisitorIntelligenceRateLimit

  # Configurable mount path for the unified Hawkeye HTML landing page.
  # The standalone PrismaticHawkeyeWeb.Endpoint is retired; its landing page is
  # served here from the single PrismaticWeb endpoint. Override via
  # `config :prismatic_web, :hawkeye_landing_path, "/your/path"`.
  @hawkeye_landing_path Application.compile_env(
                          :prismatic_web,
                          :hawkeye_landing_path,
                          "/hawkeye/landing"
                        )

  # Pipeline for Trait Modality Browser
  pipeline :trait_modality_browser do
    plug(:accepts, ["json"])
    plug(PutApiSpec, module: PrismaticWeb.ApiSpecs.TraitModalityBrowserSpec)
  end

  scope "/api/browser/traits-modalities", PrismaticWeb do
    pipe_through(:trait_modality_browser)

    get("/traits", TraitModalityBrowserController, :index_traits)
    get("/modalities", TraitModalityBrowserController, :index_modalities)
    get("/categories", TraitModalityBrowserController, :index_categories)
  end

  scope "/browser/traits-modalities" do
    pipe_through(:trait_modality_browser)
    get("/", OpenApiSpex.Plug.SwaggerUI, path: "/api/browser/traits-modalities/openapi")
    get("/openapi", RenderSpec, [])
  end

  pipeline :browser do
    plug(:accepts, ["html"])
    plug(:fetch_session)
    plug(:fetch_live_flash)
    plug(:put_root_layout, html: {PrismaticWeb.Layouts, :root})
    plug(:protect_from_forgery)
    plug(:put_secure_browser_headers)
    plug(PrismaticWeb.Plugs.Locale)
  end

  pipeline :authenticated_browser do
    plug(:browser)
    plug(PrismaticWeb.Plugs.Auth)
    plug(RequireAuthenticatedUser)
  end

  pipeline :api do
    plug(:accepts, ["json"])
    plug(RateLimiter, rate_limit: 100, window_size: 60)
    plug(PutApiSpec, module: PrismaticWeb.ApiSpec)
  end

  # SSE-compatible API pipeline for Server-Sent Events endpoints
  pipeline :sse_api do
    plug(:accepts, ["json", "event-stream"])
    plug(PutApiSpec, module: PrismaticWeb.ApiSpec)
  end

  pipeline :authenticated_api do
    plug(:api)
    plug(APIAuth)
  end

  # SSE-compatible authenticated API pipeline
  pipeline :sse_authenticated_api do
    plug(:sse_api)
    plug(APIAuth)
  end

  # Visitor Intelligence pipeline with authentication and rate limiting protection
  pipeline :visitor_intelligence_api do
    plug(:accepts, ["json"])
    plug(TrackingKeyAuth)
    plug(VisitorIntelligenceRateLimit)
  end

  pipeline :protected_browser do
    plug(:authenticated_browser)
    plug(RBAC, action: :read_dashboards)
  end

  pipeline :protected_api do
    plug(:authenticated_api)
    plug(RBAC, action: :read_dashboards)
  end

  # Security-enhanced pipelines
  pipeline :secure_browser do
    plug(RequestLogger)
    plug(PrismaticWeb.Plugs.DemoModeGuard)
    plug(RateLimiter, rate_limit: 200, window_size: 60)
    plug(InputValidator)
    plug(:accepts, ["html"])
    plug(:fetch_session)
    plug(:fetch_live_flash)
    plug(:put_root_layout, html: {PrismaticWeb.Layouts, :root})
    plug(:protect_from_forgery)
    plug(:put_secure_browser_headers)
  end

  pipeline :secure_api do
    plug(RequestLogger)
    plug(CORS)
    plug(RateLimiter, rate_limit: 100, window_size: 60)
    plug(InputValidator)
    plug(:accepts, ["json"])
    plug(:fetch_session)
    plug(PrismaticWeb.Plugs.Auth)
    plug(PutApiSpec, module: PrismaticWeb.ApiSpec)
  end

  # SSE-compatible secure API pipeline
  pipeline :secure_sse_api do
    plug(RequestLogger)
    plug(CORS)
    plug(RateLimiter, rate_limit: 100, window_size: 60)
    plug(InputValidator)
    plug(:accepts, ["json", "event-stream"])
    plug(PutApiSpec, module: PrismaticWeb.ApiSpec)
  end

  # Webhook pipeline with raw body parsing for signature verification
  pipeline :webhook do
    plug(Plug.Parsers,
      parsers: [],
      pass: ["*/*"]
    )

    plug(PrismaticWeb.Plugs.RawBodyParser)
    plug(:accepts, ["json"])
  end

  pipeline :secure_authenticated_browser do
    plug(:secure_browser)
    plug(PrismaticWeb.Plugs.Auth)
    plug(RequireAuthenticatedUser)
  end

  pipeline :secure_authenticated_api do
    plug(:secure_api)
    plug(APIAuth)
  end

  # SSE-compatible secure authenticated API pipeline
  pipeline :secure_sse_authenticated_api do
    plug(:secure_sse_api)
    plug(APIAuth)
  end

  pipeline :secure_protected_browser do
    plug(:secure_authenticated_browser)
    plug(RBAC, action: :read_dashboards)
  end

  pipeline :secure_protected_api do
    plug(:secure_authenticated_api)
    plug(RBAC, action: :read_dashboards)
  end

  # LLM-specific pipeline with rate limiting
  pipeline :llm_protected do
    plug(:secure_authenticated_browser)
    plug(PrismaticWeb.Plugs.LLMRateLimit)
  end

  # SSE-compatible secure protected API pipeline
  pipeline :secure_sse_protected_api do
    plug(:secure_sse_authenticated_api)
    plug(RBAC, action: :read_dashboards)
  end

  # MCP-specific authentication pipeline (development bypass, production API key)
  pipeline :mcp_protected do
    plug(RequestLogger)
    plug(CORS)
    plug(RateLimiter, rate_limit: 100, window_size: 60)
    plug(:accepts, ["json", "event-stream"])
    plug(PrismaticWeb.Plugs.McpAuth)
    plug(PutApiSpec, module: PrismaticWeb.ApiSpec)
  end

  # Orchestration API pipeline (Custom GPT integration)
  pipeline :orchestration_api do
    plug(RequestLogger)
    plug(CORS)
    plug(RateLimiter, rate_limit: 100, window_size: 60)
    plug(:accepts, ["json"])
    plug(PrismaticWeb.Plugs.OrchestrationAuth)
    plug(PutApiSpec, module: PrismaticWeb.ApiSpec)
  end

  # CER API pipeline (Critical Entity Resilience - Law 266/2025, Law 264/2025)
  # Dedicated authentication with X-API-Key, Bearer tokens, and per-endpoint rate limiting
  pipeline :cer_api do
    plug(RequestLogger)
    plug(CORS)
    plug(:accepts, ["json"])
    plug(CerApiAuth)
    plug(CerRateLimiter)
    plug(PutApiSpec, module: PrismaticWeb.ApiSpec)
  end

  # CER Upload API - Bearer token authentication for report upload from local execution
  pipeline :cer_upload_api do
    plug(RequestLogger)
    plug(CORS)
    plug(:accepts, ["json"])
    plug(PrismaticWeb.Plugs.CerUploadAuth)
    plug(PutApiSpec, module: PrismaticWeb.ApiSpec)
  end

  # Locale switching endpoint
  scope "/locale", PrismaticWeb do
    pipe_through(:browser)
    post("/switch", LocaleController, :switch)
  end

  # Public landing page scope - NO authentication required
  scope "/", PrismaticWeb do
    pipe_through(:browser)

    live_session :landing,
      root_layout: {PrismaticWeb.Layouts, :landing},
      on_mount: [
        PrismaticWeb.LocaleHook,
        PrismaticWeb.SocialMetaHook,
        {PrismaticWeb.LiveSessionHook, :landing}
      ] do
      live("/home", HomeLive, :index)

      # Interactive Lab Experiments - SEO-friendly individual experiment routes
      live("/labs/experiments", Labs.ExperimentCatalogLive, :index)
      live("/labs/experiment/ai-governance-simulator", Labs.ExperimentLive, :show, as: :ai_governance_experiment)
      live("/labs/experiment/security-scanner", Labs.ExperimentLive, :show, as: :security_scanner_experiment)
      live("/labs/experiment/osint-intelligence", Labs.ExperimentLive, :show, as: :osint_intelligence_experiment)
      live("/labs/experiment/compliance-simulator", Labs.ExperimentLive, :show, as: :compliance_simulator_experiment)
      live("/labs/experiment/:id", Labs.ExperimentLive, :show)

      # Visitor Intelligence Demo - specific routes MUST come before wildcard /labs/:id
      live("/labs/visitor-intelligence/demo", Labs.VisitorIntelligenceDemoLive, :index)
      live("/labs/visitor-intelligence/detail/:visitor_id", Labs.VisitorIntelligenceDetailLive, :show)
      live("/labs/glossary", Lab.GlossaryLive, :index)
      live("/labs/glossary/:tab", Lab.GlossaryLive, :tab)
      live("/labs/glossary/:tab/:term_id", Lab.GlossaryLive, :term_detail)
      live("/labs/executor", Labs.ExecutorLive, :index)
      live("/labs/new", Labs.NewLive, :new)
      live("/labs/:id", Labs.ShowLive, :show)
      live("/labs/:id/sessions", Labs.SessionsLive, :sessions)
      live("/labs", Labs.IndexLive, :index)

      live("/catch", CatchLive, :index)
      live("/contact", ContactLive, :index)

      # Public DD case studies (data-driven from cases/*/manifest.json)
      live("/cases", PublicCasesLive, :index)

      # Executive Command Center - C-level strategic dashboard
      live("/executive", ExecutiveLive, :index)
      live("/executive/:category", ExecutiveDetailLive, :show)

      # Public homepage / early-access landing (primary public brand entry)
      live("/", Live.Public.LandingLive, :index)

      # Controlled Dark - Decision Infrastructure landing (moved off / to /platform)
      live("/platform", Landing.DecisionLandingLive, :index)
      live("/decisions", Landing.DecisionLandingLive, :index)

      # Legacy landing page (preserved at /landing-enhanced)
      live("/landing-enhanced", LandingLiveEnhanced, :index)

      # Product Landing Pages
      live("/osint-dossier", Landing.OsintDossierLive, :index)
      live("/corporate-dd", Landing.CorporateDdLive, :index)
      live("/hr-screening", Landing.HrScreeningLive, :index)
    end

    # Platform product pages - with main navbar (root layout)
    # Developer Portal, SDK, Glossary, and developer tooling pages need full platform navigation context
    live_session :platform_pages,
      root_layout: {PrismaticWeb.Layouts, :root},
      on_mount: [
        PrismaticWeb.LocaleHook,
        PrismaticWeb.SocialMetaHook,
        {PrismaticWeb.LiveSessionHook, :platform_pages}
      ] do
      # Developer Portal - Comprehensive documentation and API access
      live("/developers", DeveloperPortalLive, :index)
      live("/developers/:tab", DeveloperPortalLive, :tab)

      # SDK - Language-specific client libraries and playground
      live("/sdk", SdkLive, :index)
      live("/sdk/playground", SdkPlaygroundLive, :index)

      # Developer Tools - Plugin Kit, UI Components, Security Framework
      live("/plugin-kit", PluginKitLive, :index)
      live("/ui-components", UiComponentsLive, :index)
      live("/security", Security.SecurityDashboardLive, :index)

      # Commands - Interactive command browser and execution interface
      live("/commands", Commands.IndexLive, :index)
      live("/commands/:command_name", Commands.DetailLive, :show)

      # Blog - Platform articles on evolution, engineering, architecture
      live("/blog", Blog.IndexLive, :index)
      live("/blog/tag/:tag", Blog.TagLive, :show)
      live("/blog/category/:category", Blog.CategoryLive, :show)
      live("/blog/:slug", Blog.ShowLive, :show)

      # Glossary - Public-facing terminology browser (also available at /hub/glossary for authenticated users)
      # Consolidated from /hub/glossary (legacy stub) to public access with main navbar
      live("/glossary", GlossaryLive, :index)
      live("/glossary/:slug", GlossaryTermLive, :show)
    end

    # Simple landing page controller for UI_PREVIEW mode (no database dependencies)
    get("/legacy-static-landing", LandingController, :index)
  end

  scope "/", PrismaticWeb do
    pipe_through(:browser)

    # SECURITY: Investigation Platform and Revenue Dashboard moved to authenticated hub scope
    # These routes contain sensitive business data and MUST require authentication

    # CER Employee Screening - Public Demo (no authentication required)
    # Production deployment for Lovable frontend integration
    live_session :cer_public,
      root_layout: {PrismaticWeb.Layouts, :root},
      layout: {PrismaticWeb.Layouts, :app},
      on_mount: [
        PrismaticWeb.LocaleHook,
        PrismaticWeb.SocialMetaHook,
        {PrismaticWeb.LiveSessionHook, :cer_public}
      ] do
      live("/cer", CerDashboardLive, :index)
      live("/cer/results", CerResultsLive, :index)
      live("/cer/results/:id", CerResultsLive, :show)
    end

    # Golden Path Investigation + Learn/Try - Customer-facing public routes
    live_session :public_tools,
      root_layout: {PrismaticWeb.Layouts, :root},
      layout: {PrismaticWeb.Layouts, :app},
      on_mount: [
        PrismaticWeb.LocaleHook,
        PrismaticWeb.SocialMetaHook,
        {PrismaticWeb.LiveSessionHook, :public_tools}
      ] do
      # Golden Path Investigation - Customer-facing investigation flow (ALPINE REGIME)
      live("/investigate", GoldenPathInvestigationLive, :index)

      # ADR-028: drill-down from a dossier citation to its raw provenance
      # artifact (source response, fetch timestamp, integrity verification).
      live("/investigate/artifact/:hash", ProvenanceArtifactLive, :show)

      # Universal Learn/Try System - Academy × Labs UI orchestration
      # Client-side routing with context preservation (NO new backend APIs)
      live("/learn/:type/:slug", LearnRouterLive, :show)
    end

    # Golden Path PDF Export - Generate and download investigation reports
    post("/investigate/export/pdf", GoldenPathExportController, :export_pdf)
  end

  # PUBLIC OSINT Demo - No authentication required
  # Production deployment for OSINT capabilities showcase
  scope "/", PrismaticWeb do
    pipe_through(:secure_browser)

    live_session :osint_public,
      root_layout: {PrismaticWeb.Layouts, :root},
      layout: {PrismaticWeb.Layouts, :app},
      on_mount: [
        PrismaticWeb.LocaleHook,
        PrismaticWeb.SocialMetaHook,
        {PrismaticWeb.LiveSessionHook, :osint_public}
      ] do
      # Public OSINT Email Investigation - Multi-engine intelligence
      live("/osint/public/email", Osint.PublicEmailInvestigationLive, :index)
      live("/osint/public/email/:email", Osint.PublicEmailInvestigationLive, :investigate)

      # Public OSINT Demo Landing
      live("/osint/demo", Osint.PublicDemoLive, :index)

      # Public OSINT Tools - SEO-optimized toolbox (read-only discovery)
      live("/osint/tools", Osint.ToolboxLive, :index)
      live("/osint/tools/:category", Osint.CategoryLive, :show)
      live("/osint/tools/:category/:slug", Osint.ToolDetailLive, :show)
    end
  end

  # ============================================================================
  # PUBLIC DEMO SCOPE - Safe simulated demonstrations
  # ============================================================================
  # All routes here use SimulationEngine - NO real data, NO external calls.
  # Rate limited aggressively (30 req/min per IP).
  scope "/demo", PrismaticWeb.Demo do
    pipe_through(:secure_browser)

    live_session :demo,
      root_layout: {PrismaticWeb.Layouts, :root},
      layout: {PrismaticWeb.Layouts, :app},
      on_mount: [PrismaticWeb.LocaleHook, {PrismaticWeb.LiveSessionHook, :demo}] do
      live("/", DemoHubLive, :index)
      live("/decision-trace", DecisionTraceLive, :index)
      live("/decision-trace/:id", DecisionTraceLive, :show)
      live("/osint/email", OsintEmailDemoLive, :index)
      live("/dd", DdDemoLive, :index)
      live("/agents", AgentsDemoLive, :index)
      live("/investigate", DecisionTraceLive, :index)
      live("/architecture", ArchitectureDemoLive, :index)
      live("/health", HealthDemoLive, :index)
    end
  end

  # ============================================================================
  # CFO CYBER-RISK DEMO SCOPE - CFO-grade DD wedge for paying-customer demos
  # ============================================================================
  # Real backend (PrismaticDd.QuickInvestigate + Decision.RuntimePipeline).
  # Public access; rate limited via :secure_browser pipeline.
  scope "/cfo-demo", PrismaticWeb do
    pipe_through(:secure_browser)

    live_session :cfo_demo,
      root_layout: {PrismaticWeb.Layouts, :root},
      layout: {PrismaticWeb.Layouts, :app},
      on_mount: [PrismaticWeb.LocaleHook, {PrismaticWeb.LiveSessionHook, :cfo_demo}] do
      live("/cyber-risk/new", CfoDemo.CyberRiskLive, :new)
      live("/cyber-risk/:id", CfoDemo.CyberRiskLive, :show)
    end
  end

  scope "/", PrismaticWeb do
    pipe_through(:secure_browser)

    # Handle form submissions
    post("/users/register", AuthController, :register_user)
    post("/users/log_in", AuthController, :login)
    # Public registration page (LiveView) — restores route for Auth.RegisterLive
    live("/auth/register", Auth.RegisterLive, :index)
    # Backward compatibility aliases
    live("/login", Auth.LoginLive, :index)
    live("/auth/login", Auth.LoginLive, :index)
    delete("/logout", AuthController, :logout)

    # Email confirmation (public)
    get("/users/confirm/:token", AuthController, :confirm_user)

    # MFA verification (public - requires pending session)
    live("/auth/mfa/verify", Auth.MfaVerifyLive, :index)
    get("/auth/mfa/complete", AuthController, :mfa_complete)

    # HAWKEYE HEADLESS MODE - Redirects to Visitor Intelligence dashboard
    # API-only backend service - no dedicated UI components
    # See /api/v1/visitor-intelligence/* for API endpoints
    get("/hawkeye", PageController, :hawkeye_redirect)

    # UNIFIED HAWKEYE LANDING - HTML landing page folded in from the retired
    # standalone PrismaticHawkeyeWeb.Endpoint. Served by this single endpoint.
    # Path configurable via `config :prismatic_web, :hawkeye_landing_path`.
    get(@hawkeye_landing_path, HawkeyeLandingPageController, :index)

    get("/visitors", PageController, :visitors_redirect)

    # Backward-compat redirects: bare paths -> /hub/* scope (user muscle memory)
    get("/dashboard", PageController, :redirect_to_hub)
    get("/osint", PageController, :redirect_to_hub)
    get("/perimeter", PageController, :redirect_to_hub)
    get("/mcp", PageController, :redirect_to_hub)

    # Health check endpoint for deployment monitoring (less strict rate limiting)
    # Health check endpoint for deployment monitoring (less strict rate limiting)
    get("/health", ApiController, :health)
    get("/health.json", HealthController, :index)
    # Kubernetes liveness probe
    get("/health/live", HealthController, :live)
    # Kubernetes readiness probe
    get("/health/ready", HealthController, :ready)

    # SEO Sitemaps - Public access for search engines
    get("/sitemap.xml", SitemapController, :index)
    get("/osint-sitemap.xml", SitemapController, :osint)
    get("/glossary-sitemap.xml", SitemapController, :glossary)
    get("/sitemap/category/:category", SitemapController, :category)

    # Prometheus metrics endpoint for monitoring (less strict rate limiting)
    get("/metrics", MetricsController, :index)

    # Version and release information endpoints
    get("/api/version", HealthController, :version)
    get("/api/releases/changelog", HealthController, :changelog)
  end

  # Monitoring routes
  scope "/monitoring", PrismaticWeb.Monitoring do
    pipe_through(:secure_authenticated_browser)

    live_session :monitoring,
      layout: {PrismaticWeb.Layouts, :app},
      on_mount: [
        PrismaticWeb.LocaleHook,
        PrismaticWeb.SocialMetaHook,
        {PrismaticWeb.LiveSessionHook, :monitoring}
      ] do
      live("/dashboard", RouteDashboardLive, :index)
      live("/performance", PerformanceDashboardLive, :index)
    end
  end

  # System monitoring routes
  scope "/system", PrismaticWeb.Live.System do
    pipe_through(:secure_authenticated_browser)

    live("/monitoring", MonitoringLive, :index)
  end

  # Redirect /hub root to the product entry point (DD Quick Investigate)
  # Redirect /hub/labs to /labs (Labs is in the public scope, not /hub)
  scope "/hub", PrismaticWeb do
    pipe_through(:browser)
    get("/", API.RedirectController, :hub_root)
    get("/labs", API.RedirectController, :labs)
  end

  # Hub non-LiveView routes (GET/POST that can't go inside live_session)
  scope "/hub", PrismaticWeb do
    pipe_through(:secure_authenticated_browser)

    # Billing checkout callbacks
    get("/billing/checkout/success", Billing.CheckoutController, :success)
    get("/billing/checkout/cancel", Billing.CheckoutController, :cancel)

    # Investigation export downloads
    get("/investigations/export/case/:id", InvestigationExportController, :export_case)
    get("/investigations/export/report/:id", InvestigationExportController, :export_report)

    # DD session report export (one-click DD report download)
    get("/dd/sessions/:session_id/report", DdSessionReportController, :export)

    # Czech entity exports
    get("/czech-entities/export/csv", CzechEntitiesController, :export_csv)
    get("/czech-entities/export/json", CzechEntitiesController, :export_json)

    # API documentation redirect
    get("/docs/api", API.RedirectController, :api_docs)

    # Self-contained strategic presentation (Prismatic × Progressus × REDACTED) — authenticated:
    # contains sensitive REDACTED deal terms, named individuals and financial figures
    get("/strategic-presentation", StrategicPresentationController, :index)

    # NOTE: DD, OSINT, Academy, Agents LiveView routes are all in /hub scope
    # (see live_session :hub below). DO NOT add GET redirect routes here -
    # they intercept LiveView routes because Phoenix matches routes in order.
  end

  scope "/hub", PrismaticWeb do
    pipe_through(:secure_authenticated_browser)

    live_session :hub,
      layout: {PrismaticWeb.Layouts, :app},
      on_mount: [
        PrismaticWeb.LocaleHook,
        PrismaticWeb.SocialMetaHook,
        {PrismaticWeb.LiveSessionHook, :hub}
      ] do
      live("/dashboard/visitors", VisitorsDashboardLive, :index)

      # SECURITY FIX: Investigation Platform and Revenue Dashboard (moved from public scope)
      # These routes contain sensitive business data and require authentication
      live("/app", InvestigationDashboardLive, :index)
      live("/revenue-dashboard", RevenueDashboardLive, :index)

      # Visitor Intelligence Dashboard with Recent Company Visitors Panel
      live("/visitor-intelligence", Live.VisitorIntelligence.DashboardLive, :index)
      live("/visitor-intelligence/:session_id", Live.VisitorIntelligence.DashboardLive, :show)

      # Release Management Dashboard
      live("/releases", ReleasesLive, :index)
      live("/releases/:version", ReleasesLive, :show)

      # Browser Task Orchestration (policy-gated browser automation)
      live("/browser-tasks", BrowserTasksLive, :index)
      live("/browser-tasks/:task_id", BrowserTasksLive, :detail)

      # Block B - Observability Dashboard (existing simple version)
      live("/observability", ObservabilityLive, :index)

      # Unified Platform Observability Dashboard - comprehensive cross-app health monitoring
      live("/observability/platform", Hub.ObservabilityLive, :index)

      # Telemetry Infrastructure Dashboard
      live("/telemetry/dashboard", TelemetryDashboardLive, :index)
      live("/telemetry/metrics", TelemetryMetricsLive, :index)

      # Mycelial Event Spine Dashboard - Real-time orchestrator monitoring (100% integration complete)
      live("/mycelial/dashboard", MycelialDashboardLive, :index)

      # Mycelial Network Dashboard - Living LLM network visualization with organic patterns
      live("/mycelial/network", MycelialNetworkLive, :index)

      # Mycelial Bridge Dashboard - Cross-editor synchronization and monitoring
      live("/mycelial/bridge", MycelialBridgeDashboardLive, :index)

      # Living Intelligence Dashboard - Control and monitor the living mycelial intelligence system
      live("/mycelial/living", LivingIntelligenceLive, :index)

      # Orchestrator Dashboard - BRAVO SQUAD Phase 1 (Week 2 LiveView Foundation)
      live("/orchestrator/dashboard", OrchestratorDashboardLive, :index)

      # /dashboards/orchestrate - Phase 2 pilot per docs/dashboard-build-plan.md
      # New canonical orchestration dashboard built on Phase 1 foundation
      # (DashboardTheme + DashboardComponents.{Sparkline,Pipeline}).
      # Will eventually replace /orchestrator/dashboard per D1 (NWB).
      live("/dashboards/orchestrate", Dashboards.OrchestrateLive, :index)

      # Prompt Queue Dashboard
      live("/queue/dashboard", PromptQueueDashboardLive, :index)

      # Block D - Documentation Health Dashboard
      live("/docs/health", Docs.HealthLive, :index)

      live("/system-health-panel", SystemHealthPanelLive, :index)

      # Platform Health Dashboard - Comprehensive component monitoring
      live("/health-dashboard", HealthLive, :index)

      # Monitoring dashboard disabled: MonitoringDashboardLive defined in PrismaticTelemetry
      # namespace, requires cross-app LiveView routing or module relocation to PrismaticWeb.
      # live "/monitoring", PrismaticTelemetry.MonitoringDashboardLive, :index

      # Agent Registry - browsable agent directory
      live("/agents", AgentRegistryLive, :index)
      live("/agents/:id", AgentRegistryLive, :show)

      # Main Dashboard (keep existing)
      live("/dashboard", DashboardLive, :index)

      # Interactive components disabled: InteractiveDashboardLive and DataTableDemoLive
      # modules not yet created. Implement in apps/prismatic_web/lib/prismatic_web/live/.
      # live "/interactive-dashboard", InteractiveDashboardLive, :index
      # live "/data-table-demo", DataTableDemoLive, :index

      # CORE CONTROL INTERFACES - Flagship Living System Innovations
      # Real-Time Management UI for introspection, control, and management
      live("/core/adaptive-system", Core.AdaptiveSystemLive, :index)
      live("/core/evolution-control", Core.EvolutionControlLive, :index)
      live("/core/quantum-optimizer", Core.QuantumOptimizerLive, :index)
      live("/core/system-control", Core.SystemControlLive, :index)

      # External Attack Surface Management (EASM) Dashboard - Enterprise security monitoring
      # Competes with BitSight, Black Kite, SecurityScorecard
      live("/perimeter", Perimeter.DashboardLive, :index)
      live("/perimeter/assets", Perimeter.AssetsLive, :index)
      live("/perimeter/assets/:asset_id", Perimeter.AssetDetailLive, :show)
      live("/perimeter/rating/:domain", Perimeter.SecurityRatingLive, :show)
      live("/perimeter/compliance", Perimeter.ComplianceLive, :index)
      live("/perimeter/easm", Perimeter.EasmDashboardLive, :index)

      # DevOps Excellence Dashboard - COSMIC CLEARANCE
      # Real-time CI/CD, deployment, infrastructure monitoring
      live("/devops/excellence", DevOps.ExcellenceLive, :index)

      # Keep old landing pages for reference
      live("/old-landing", LandingLive, :index)
      live("/singularity", SingularityLive, :index)

      # Real-time Intelligence Dashboard - Live intelligence from RealtimeIntelligenceGenerator
      live("/intelligence", IntelligenceDashboardLive, :index)

      # Quality Reports - Production test results, Benchee reports, coverage dashboard
      live("/quality/reports", Hub.QualityReportsLive, :index)

      # Intelligence Dashboards - Quality Prediction, Debt Monitor, Integration Health, Self-Healing
      live("/intelligence/quality", IntelligenceLive.QualityLive, :index)
      live("/intelligence/debt", IntelligenceLive.DebtLive, :index)
      live("/intelligence/integration", IntelligenceLive.IntegrationLive, :index)
      live("/intelligence/healing", IntelligenceLive.HealingLive, :index)

      # Intelligence Fusion MVP - Unified OSINT → DD → Academy workflow orchestration
      live("/intelligence/fusion", Intelligence.FusionLive, :index)

      # Investigation Pipeline - Due Diligence AIAD Pipeline (ARCHER SUPREME)
      live("/investigation-pipeline", InvestigationPipelineLive, :index)

      # Analytics Dashboard - STEROID 5: ML-powered platform intelligence
      # Path-based tabs for SEO/social/canonical-URL routability:
      # /hub/analytics/dashboard            — overview (default)
      # /hub/analytics/dashboard/threats    — bookmarkable, shareable
      # /hub/analytics/dashboard/compliance — etc.
      live("/analytics/dashboard", AnalyticsDashboardLive, :index)
      live("/analytics/dashboard/:tab", AnalyticsDashboardLive, :show)

      # Golden Path Analytics - Business Intelligence for Investigation Feature
      live("/analytics/golden-path", GoldenPathAnalyticsLive, :index)

      # EvoStats Dashboard - Monte Carlo + Genetics evolutionary optimization
      live("/evo_stats", EvoStatsLive, :index)

      # CER Compliance Dashboard - Critical Entity Resilience (Law 266/2025, Law 264/2025)
      live("/cer/dashboard", CerDashboardLive, :index)

      # Customer Discovery Dashboard - Beta Launch Initiative Week 2
      live("/customer-discovery", CustomerDiscoveryLive, :index)

      # AI Sales Acceleration Engine - Breakthrough Customer Acquisition Singularity
      live("/ai-sales-acceleration", AiSalesAccelerationLive, :index)
      live("/ai-sales-acceleration/lead-generation", AiSalesAccelerationLive, :lead_generation)
      live("/ai-sales-acceleration/deal-acceleration", AiSalesAccelerationLive, :deal_acceleration)
      live("/ai-sales-acceleration/fortune-500", AiSalesAccelerationLive, :fortune_500)
      live("/ai-sales-acceleration/analytics", AiSalesAccelerationLive, :analytics)

      # Manipulation Detection Dashboard - Defensive manipulation detection system
      # WHITE variant only - detection, protection, alerting
      live("/manipulation/dashboard", Manipulation.DashboardLive, :index)
      live("/manipulation/dashboard/:tab", Manipulation.DashboardLive, :tab)

      # Billing & Subscription Management
      live("/billing", Billing.DashboardLive, :index)
      live("/billing/analytics", Billing.AnalyticsLive, :index)
      live("/billing/success", Billing.SuccessLive, :index)
      live("/pricing", Billing.PricingLive, :index)

      # TASK F.2: Checkout flow routes - moved to hub_non_live scope

      # Voice I/O Test Page
      live("/voice-test", VoiceTestLive, :index)

      # Live Audio Transcription - Real-time STT with provider selection
      live("/audio/live", AudioTranscriptionLive, :index)

      # LLM IRC Demo - Interactive chat interface demonstration
      live("/chat", LlmIrcDemoLive, :index)

      # One-Click Demo Run - 90-second time-to-value demonstration
      live("/demo-run", DemoRunLive, :index)

      # End-to-End Streaming Demo - LLM → Agent → Society → Blackboard → UI
      live("/demo/end-to-end", Demo.EndToEndStreamingLive, :index)

      # Cross-Domain Integration Dashboard - Ultimate Platform Oversight
      # live "/cross-domain", CrossDomainDashboardLive, :index
      # live "/cross-domain/:domain", CrossDomainDashboardLive, :domain_focus
      # live "/cross-domain/correlation", CrossDomainDashboardLive, :correlation_analysis
      # live "/cross-domain/insights", CrossDomainDashboardLive, :performance_insights

      # Blackboard System routes (legacy frame-store — PrismaticBlackboard.*)
      live("/blackboard", BlackboardLive, :index)
      # Specific routes must come before parameterized routes
      live("/blackboard/frames", BlackboardFramesLive, :index)
      live("/blackboard/docs", BlackboardDocsLive, :index)
      live("/blackboard/knowledge_sources", BlackboardLive, :knowledge_sources)
      live("/blackboard/activations", BlackboardLive, :activations)
      live("/blackboard/performance", BlackboardLive, :performance)
      live("/blackboard/playground", BlackboardLive, :playground)
      # Generic tab route (must be last)
      live("/blackboard/:tab", BlackboardLive, :tab)

      # Event-sourced Blackboards (Prismatic.Blackboard.*) — boards/entries/events/snapshots
      live("/blackboards", Blackboards.IndexLive, :index)
      live("/blackboards/:id", Blackboards.BoardLive, :show)
      live("/blackboards/:id/tabs/:tab", Blackboards.BoardLive, :tab)

      # Knowledge Search - DuckDB-powered unified search interface
      live("/knowledge/search", KnowledgeSearchLive, :index)

      # LLM - Comprehensive LLM management and chat interface
      live("/llm", LlmPromptLibraryLive, :index)
      live("/llm/dashboard", LLM.DashboardLive, :index)
      live("/llm/models", LLM.ModelSelectorLive, :index)
      live("/llm/control", LLM.RoutingControlLive, :index)
      live("/llm/prompts", LlmPromptLibraryLive, :prompts)
      live("/llm/manager", PromptManagerLive, :index)
      live("/llm/manager/:id", PromptManagerLive, :show)
      live("/llm/hub", LlmHubLive, :hub)
      live("/llm/society/:society_id", LlmHubLive, :society)
      live("/llm/agent/:agent_id", LlmHubLive, :agent)
      live("/llm/conversation/:conversation_id", LlmHubLive, :conversation)

      # Prompt IDE - Interactive prompt engineering environment
      live("/prompt-ide", PromptIdeLiveSimple, :index)

      # Prompt Library - Browse, search, and execute prompts
      live("/prompts", PromptLibraryBrowseLive, :index)
      live("/prompts/:prompt_id", PromptLibraryRunLive, :run)
      live("/prompts/:prompt_id/runs/:run_id", PromptLibraryResultLive, :show)

      # IDE - Smalltalk-like IDE workspace
      live("/ide", IdeLive, :index)
      live("/ide/:pane", IdeLive, :pane)
      live("/ide-revamped", IdeLiveRevamped, :index)

      live("/adapters", AdapterLive, :index)
      live("/adapters/new", AdapterCreationLive, :new)
      live("/adapters/status", AdapterLive, :status)
      live("/adapters/health", AdapterLive, :health)
      live("/adapters/test", AdapterLive, :test)
      live("/adapters/deploy", AdapterLive, :deploy)
      live("/adapters/ets", AdapterLive, :ets)
      live("/adapters/postgresql", AdapterLive, :postgresql)
      live("/adapters/meilisearch", AdapterLive, :meilisearch)
      live("/adapters/kuzudb", AdapterLive, :kuzudb)
      live("/adapters/redis", AdapterLive, :redis)
      live("/adapters/:id", AdapterLive, :show)
      live("/adapters/:id/edit", AdapterLive, :edit)
      live("/migrations", MigrationLive, :index)

      # Session Context Collaboration - Real-time multi-user session editing
      live("/sessions/:session_id/collaborate", SessionCollaborationLive, :show)
      live("/migrations/:id", MigrationLive, :show)
      live("/flowbite-ai", FlowbiteLive, :index)

      live("/system/cpu", SystemHealthLive, :cpu)
      live("/system/memory", SystemHealthLive, :memory)
      live("/system/storage", SystemHealthLive, :storage)
      live("/system/chaos", ChaosDashboardLive, :index)
      live("/analytics/operations", AnalyticsLive, :operations)
      live("/analytics/latency", AnalyticsLive, :latency)
      live("/analytics/ml", AnalyticsLive, :ml)
      live("/analytics/datascience", AnalyticsLive, :datascience)
      live("/analytics/predictive", AnalyticsLive, :predictive)
      live("/analytics/bi", AnalyticsLive, :bi)

      # System health monitoring
      live("/system/health", System.HealthLive, :index)

      # Platform Health Dashboard - 5-tier platform monitoring via PlatformCoordinator
      live("/health/platform", Health.PlatformLive, :index)

      # ADR Runner
      live("/adrs/run", Adrs.RunLive, :index)

      # Kernel Management routes - Real data, SEO-friendly
      live("/kernel", KernelOverviewLive, :index)
      live("/kernel/overview", KernelOverviewLive, :index)
      live("/kernel/blackboard", KernelBlackboardLive, :index)
      live("/kernel/agents", KernelAgentsLive, :index)
      live("/kernel/llm", KernelLlmLive, :index)
      live("/kernel/llm/comparison", LlmComparisonLive, :index)
      live("/kernel/llm/:backend", KernelLlmDetailLive, :show)
      live("/kernel/system", KernelSystemLive, :index)

      # Routes Diagnostics - BEAM introspection powered
      live("/kernel/routes", RoutesDiagnosticsLive, :index)

      # Legacy operations routes (keep for existing functionality)
      live("/kernel/operations", KernelOperationsLive, :index)
      live("/kernel/operations/:id", KernelOperationsLive, :show)
      live("/kernel/diagnostics", KernelDiagnosticsLive, :index)
      live("/kernel/diagnostics/:id", KernelDiagnosticsLive, :show)
      live("/kernel/adr", KernelAdrLive, :index)
      live("/kernel/adr/:id", KernelAdrLive, :show)
      live("/kernel/settings", KernelSettingsLive, :index)

      # Biological Systems Dashboard
      live("/biological-systems", BiologicalSystemsLive, :index)

      # AI Platform (keep existing)
      live("/kernel/ai-platform", KernelAiPlatformLive, :index)
      live("/kernel/ai-platform/:tab", KernelAiPlatformLive, :tab)

      # Investigation Platform - Corporate network analysis & anomaly detection
      live("/investigations", InvestigationLive, :index)

      # Investigation Platform - Case Management & Multi-Tenant Architecture (GOLF Wave 2)
      live("/investigations/cases", Investigation.CasesLive, :index)
      live("/investigations/cases/:id", Investigation.CaseDetailLive, :show)

      # OSINT Investigation Console - Step 6 of OSINT MVP 7×7 protocol (ARCHER SUPREME)
      live("/investigations/console", InvestigationConsoleLive, :index)
      live("/investigations/console/:case_id", InvestigationConsoleLive, :show)

      # Investigation Platform - Epistemic Run Orchestration (Wave 2 - CHARLIE SQUAD)
      live("/investigations/runs", RunOrchestratorLive, :index)
      live("/investigations/runs/:id", RunProgressLive, :show)
      live("/investigations/reports/:id", Investigation.ReportDetailLive, :show)

      # Investigation Progress Dashboard - Real-time 8-phase progress visualization (DELTA SQUAD)
      live("/investigations/:run_id/progress", InvestigationProgressLive, :show)

      # Investigation Platform - Generic investigation detail (MUST be after all static routes)
      live("/investigations/:investigation_id", InvestigationLive, :show)

      # Workflow Orchestration - Real-time workflow monitoring and control
      live("/workflows/monitor", WorkflowMonitorLive, :index)
      live("/workflows/:session_id/monitor", WorkflowMonitorLive, :show)

      # Canonical Orchestration - Session monitoring for canonical Session→Job→Artifact execution
      live("/orchestration/:session_id", OrchestrationSessionLive, :show)

      # Investigation Export - moved to hub_non_live scope

      # Investigation Platform - Source Template Registry
      live("/investigations/sources/templates", SourceTemplateLibraryLive, :index)
      live("/investigations/sources/templates/:template_id", SourceTemplateDetailLive, :show)

      # Model Context Protocol (MCP) Dashboard - Comprehensive MCP monitoring
      live("/mcp", McpLive, :index)
      live("/mcp/live-coordinator", Mcp.LiveCoordinatorLive, :index)
      live("/mcp/monitoring", MCPMonitoringLive, :index)
      live("/mcp/servers", Mcp.ServersLive, :index)
      live("/mcp/servers/:id", Mcp.ServerDetailLive, :show)
      live("/mcp/tools", Mcp.ToolsLive, :index)
      live("/mcp/runs", Mcp.RunsLive, :index)
      live("/mcp/events", Mcp.EventsLive, :index)
      live("/mcp/blackboard", Mcp.BlackboardLive, :index)
      live("/mcp/health", Mcp.HealthLive, :index)
      live("/mcp/config", Mcp.ConfigLive, :index)

      # Bifurcation Dashboard - Real-time platform bifurcation monitoring (Supreme Integration)
      live("/bifurcation", BifurcationDashboardLive, :index)

      # Auto Development Loop - Autonomous GitLab issue processing
      live("/auto", AutoDashboardLive, :index)
      live("/auto/:tab", AutoDashboardLive, :tab)

      # AutoEvolve Dashboard - Autonomous self-evolving development with genetic algorithms
      live("/autoevolve", AutoevolveDashboardLive, :index)
      live("/autoevolve/:tab", AutoevolveDashboardLive, :tab)

      # AutoHeal Dashboard - Autonomous self-healing with 5-level healing capabilities
      live("/autoheal", AutohealDashboardLive, :index)
      live("/autoheal/:tab", AutohealDashboardLive, :tab)

      # Cognition Management - Traits and Modalities system interface
      live("/cognition", CognitionDashboardLive, :index)
      live("/cognition/traits", CognitionTraitsLive, :index)
      live("/cognition/modalities", CognitionModalitiesLive, :index)
      live("/cognition/entities/:entity_type/:entity_id", CognitionEntityLive, :show)

      # Prolog Reasoning Engine - Interactive logical query interface with SLD resolution
      live("/prolog", PrologLive, :index)

      # Validation Orchestrator Dashboard - Tri-modal validation system
      live("/validation", ValidationOrchestratorLive, :index)
      live("/validation/sessions", ValidationSessionsLive, :index)
      live("/validation/sessions/:id", ValidationSessionLive, :show)

      # OSINT Analytics Dashboard - Real-time operational metrics
      live("/osint-analytics", OsintAnalyticsLive, :index)

      # OSINT Reports - Enhanced persistent storage interface
      live("/osint/reports", OsintReportsLiveEnhanced, :index)
      live("/osint/reports/new", OsintReportsLiveEnhanced, :new)
      live("/osint/reports/:id", OsintReportsLiveEnhanced, :show)
      live("/osint/reports/:id/edit", OsintReportsLiveEnhanced, :edit)

      # OSINT Investigation Dashboard
      live("/osint", OsintInvestigateLive, :index)
      live("/osint/investigate", OsintInvestigateLive, :index)
      live("/osint/investigate/:id", OsintInvestigateLive, :show)
      live("/osint/person/profile/:id", Osint.PersonProfileLive, :show)

      # Legal Performance Analytics routes
      live("/legal/performance", LegalPerformanceAnalyticsLive, :index)
      live("/legal/cases", LegalCasesLive, :index)
      live("/legal/cases/new", LegalCasesLive, :new)
      live("/legal/cases/:id", LegalCasesLive, :show)
      live("/legal/compliance", LegalComplianceLive, :index)
      live("/legal/compliance/:id", LegalComplianceLive, :show)
      live("/legal/documents", LegalDocumentsLive, :index)
      live("/legal/documents/:id/preview", LegalDocumentsLive, :preview)

      # Operations routes (legacy)
      live("/operations/devops", OperationsLive, :devops)
      live("/operations/performance", OperationsLive, :performance)
      live("/operations/health", OperationsLive, :health)

      # Ops Suite routes - Comprehensive operational task management with 90 operations
      live("/ops", OperationsCenterLive, :index)
      live("/ops/center", OperationsCenterLive, :index)
      live("/ops/navigator", Ops.OperationsNavigatorLive, :index)
      live("/ops/operation/:id", Ops.OperationLive, :show)

      # Operations Navigation (1-10)
      live("/ops/navigation", Ops.NavigationLive, :index)
      live("/ops/navigation/:operation_type", Ops.NavigationLive, :execute)

      # Operations Dashboard (11-20) - Enhanced real-time monitoring dashboard
      live("/ops/dashboard", Ops.OperationsDashboardLive, :index)
      live("/ops/dashboard/:view", Ops.OperationsDashboardLive, :view)
      # Keep legacy for backwards compatibility
      live("/ops/dashboard-legacy", Ops.DashboardLive, :index)

      # Individual operation execution endpoints
      live("/ops/execute/:operation_type", Ops.OperationExecutorLive, :execute)

      # SEO-friendly routes for specific operations with persistent results
      # White Ops operations
      live("/ops/white/reconnaissance", Ops.OperationExecutionLive, :execute,
        private: %{operation_category: "white", operation_id: "reconnaissance"}
      )

      live("/ops/white/reconnaissance/:execution_id", Ops.OperationExecutionLive, :show,
        private: %{operation_category: "white", operation_id: "reconnaissance"}
      )

      live("/ops/white/anomaly-scanner", Ops.OperationExecutionLive, :execute,
        private: %{operation_category: "white", operation_id: "anomaly_scanner"}
      )

      live("/ops/white/anomaly-scanner/:execution_id", Ops.OperationExecutionLive, :show,
        private: %{operation_category: "white", operation_id: "anomaly_scanner"}
      )

      live("/ops/white/compliance-verifier", Ops.OperationExecutionLive, :execute,
        private: %{operation_category: "white", operation_id: "compliance_verifier"}
      )

      live("/ops/white/compliance-verifier/:execution_id", Ops.OperationExecutionLive, :show,
        private: %{operation_category: "white", operation_id: "compliance_verifier"}
      )

      live("/ops/white/public-records", Ops.OperationExecutionLive, :execute,
        private: %{operation_category: "white", operation_id: "public_records"}
      )

      live("/ops/white/public-records/:execution_id", Ops.OperationExecutionLive, :show,
        private: %{operation_category: "white", operation_id: "public_records"}
      )

      live("/ops/white/media-monitor", Ops.OperationExecutionLive, :execute,
        private: %{operation_category: "white", operation_id: "media_monitor"}
      )

      live("/ops/white/media-monitor/:execution_id", Ops.OperationExecutionLive, :show,
        private: %{operation_category: "white", operation_id: "media_monitor"}
      )

      # Gray Ops operations
      live("/ops/gray/competitive-intel", Ops.OperationExecutionLive, :execute,
        private: %{operation_category: "gray", operation_id: "competitive_intel"}
      )

      live("/ops/gray/competitive-intel/:execution_id", Ops.OperationExecutionLive, :show,
        private: %{operation_category: "gray", operation_id: "competitive_intel"}
      )

      live("/ops/gray/social-engineering", Ops.OperationExecutionLive, :execute,
        private: %{operation_category: "gray", operation_id: "social_engineering"}
      )

      live("/ops/gray/social-engineering/:execution_id", Ops.OperationExecutionLive, :show,
        private: %{operation_category: "gray", operation_id: "social_engineering"}
      )

      live("/ops/gray/osint-boundary", Ops.OperationExecutionLive, :execute,
        private: %{operation_category: "gray", operation_id: "osint_boundary"}
      )

      live("/ops/gray/osint-boundary/:execution_id", Ops.OperationExecutionLive, :show,
        private: %{operation_category: "gray", operation_id: "osint_boundary"}
      )

      # Tactical Ops operations
      live("/ops/tactical/rapid-intel", Ops.OperationExecutionLive, :execute,
        private: %{operation_category: "tactical", operation_id: "rapid_intel"}
      )

      live("/ops/tactical/rapid-intel/:execution_id", Ops.OperationExecutionLive, :show,
        private: %{operation_category: "tactical", operation_id: "rapid_intel"}
      )

      live("/ops/tactical/emergency-response", Ops.OperationExecutionLive, :execute,
        private: %{operation_category: "tactical", operation_id: "emergency_response"}
      )

      live("/ops/tactical/emergency-response/:execution_id", Ops.OperationExecutionLive, :show,
        private: %{operation_category: "tactical", operation_id: "emergency_response"}
      )

      live("/ops/tactical/threat-assessment", Ops.OperationExecutionLive, :execute,
        private: %{operation_category: "tactical", operation_id: "threat_assessment"}
      )

      live("/ops/tactical/threat-assessment/:execution_id", Ops.OperationExecutionLive, :show,
        private: %{operation_category: "tactical", operation_id: "threat_assessment"}
      )

      # Strategic Ops operations
      live("/ops/strategic/intelligence-campaign", Ops.OperationExecutionLive, :execute,
        private: %{operation_category: "strategic", operation_id: "intelligence_campaign"}
      )

      live("/ops/strategic/intelligence-campaign/:execution_id", Ops.OperationExecutionLive, :show,
        private: %{operation_category: "strategic", operation_id: "intelligence_campaign"}
      )

      live("/ops/strategic/competitive-landscape", Ops.OperationExecutionLive, :execute,
        private: %{operation_category: "strategic", operation_id: "competitive_landscape"}
      )

      live("/ops/strategic/competitive-landscape/:execution_id", Ops.OperationExecutionLive, :show,
        private: %{operation_category: "strategic", operation_id: "competitive_landscape"}
      )

      live("/ops/strategic/scenario-planning", Ops.OperationExecutionLive, :execute,
        private: %{operation_category: "strategic", operation_id: "scenario_planning"}
      )

      live("/ops/strategic/scenario-planning/:execution_id", Ops.OperationExecutionLive, :show,
        private: %{operation_category: "strategic", operation_id: "scenario_planning"}
      )

      # Psychological Ops operations
      live("/ops/psychological/profile-analysis", Ops.OperationExecutionLive, :execute,
        private: %{operation_category: "psychological", operation_id: "profile_analysis"}
      )

      live("/ops/psychological/profile-analysis/:execution_id", Ops.OperationExecutionLive, :show,
        private: %{operation_category: "psychological", operation_id: "profile_analysis"}
      )

      live("/ops/psychological/influence-campaign", Ops.OperationExecutionLive, :execute,
        private: %{operation_category: "psychological", operation_id: "influence_campaign"}
      )

      live("/ops/psychological/influence-campaign/:execution_id", Ops.OperationExecutionLive, :show,
        private: %{operation_category: "psychological", operation_id: "influence_campaign"}
      )

      live("/ops/psychological/behavioral-pattern", Ops.OperationExecutionLive, :execute,
        private: %{operation_category: "psychological", operation_id: "behavioral_pattern"}
      )

      live("/ops/psychological/behavioral-pattern/:execution_id", Ops.OperationExecutionLive, :show,
        private: %{operation_category: "psychological", operation_id: "behavioral_pattern"}
      )

      # Cognitive Ops operations
      live("/ops/cognitive/model-ensemble", Ops.OperationExecutionLive, :execute,
        private: %{operation_category: "cognitive", operation_id: "model_ensemble"}
      )

      live("/ops/cognitive/model-ensemble/:execution_id", Ops.OperationExecutionLive, :show,
        private: %{operation_category: "cognitive", operation_id: "model_ensemble"}
      )

      live("/ops/cognitive/decision-support", Ops.OperationExecutionLive, :execute,
        private: %{operation_category: "cognitive", operation_id: "decision_support"}
      )

      live("/ops/cognitive/decision-support/:execution_id", Ops.OperationExecutionLive, :show,
        private: %{operation_category: "cognitive", operation_id: "decision_support"}
      )

      live("/ops/cognitive/knowledge-synthesis", Ops.OperationExecutionLive, :execute,
        private: %{operation_category: "cognitive", operation_id: "knowledge_synthesis"}
      )

      live("/ops/cognitive/knowledge-synthesis/:execution_id", Ops.OperationExecutionLive, :show,
        private: %{operation_category: "cognitive", operation_id: "knowledge_synthesis"}
      )

      # Defensive Ops operations
      live("/ops/defensive/security-scan", Ops.OperationExecutionLive, :execute,
        private: %{operation_category: "defensive", operation_id: "security_scan"}
      )

      live("/ops/defensive/security-scan/:execution_id", Ops.OperationExecutionLive, :show,
        private: %{operation_category: "defensive", operation_id: "security_scan"}
      )

      live("/ops/defensive/threat-mitigation", Ops.OperationExecutionLive, :execute,
        private: %{operation_category: "defensive", operation_id: "threat_mitigation"}
      )

      live("/ops/defensive/threat-mitigation/:execution_id", Ops.OperationExecutionLive, :show,
        private: %{operation_category: "defensive", operation_id: "threat_mitigation"}
      )

      live("/ops/defensive/vulnerability-assessment", Ops.OperationExecutionLive, :execute,
        private: %{operation_category: "defensive", operation_id: "vulnerability_assessment"}
      )

      live("/ops/defensive/vulnerability-assessment/:execution_id", Ops.OperationExecutionLive, :show,
        private: %{operation_category: "defensive", operation_id: "vulnerability_assessment"}
      )

      # Claude Import & Diff - Mycelial 3-way merge with preview/apply
      live("/claude-import", ClaudeImportLive, :index)

      # Database Performance Dashboard - Real-time database monitoring
      live("/database/performance", Admin.DatabasePerformanceLive, :index)

      # A/B Test Results - Mendel evolutionary testing results dashboard
      live("/ab-results", AbResultsLive, :index)

      # Crawler Dashboard - Real-time idner.cz crawler monitoring
      live("/crawler", CrawlerLive, :index)

      # Czech Crawler Dashboard - Real-time Czech public data crawler monitoring
      live("/czech-crawler", CzechCrawlerLive, :index)

      # Czech Entities Search - Entity search and exploration UI
      live("/czech-entities", CzechEntitiesLive, :index)
      # czech-entities export GET routes moved to hub_non_live scope

      # Investigation Platform routes (root is /, also accessible via /investigations)
      # NOTE: Primary route is defined earlier at line ~352

      # Agent System Monitoring (main registry at root /agents)
      live("/agent-monitoring", AgentMonitoringLive, :index)
      live("/agent-management", AgentManagementLive, :index)
      live("/agent-coordination", AgentCoordinationLive, :index)
      live("/agent-performance", AgentPerformanceLive, :index)

      # ARCHER Supreme Investor Demo - Real OSINT Capabilities Showcase
      live("/osint/investor-demo", Osint.InvestorDemoLive, :index)

      live("/osint/graph", OsintGraphLive, :index)
      live("/osint/graph/:investigation_id", OsintGraphLive, :investigation)

      # Visual Link Analysis - Maltego-grade graph visualization
      live("/osint/link-analysis", LinkAnalysisLive, :index)
      live("/osint/link-analysis/:case_id", LinkAnalysisLive, :case)

      # OSINT Investigation routes - AI-powered investigation orchestration
      live("/osint/person/:id", OsintPersonProfileLive, :show)
      live("/osint/relationships/:id", OsintRelationshipsLive, :show)
      live("/osint/timeline/:id", OsintTimelineLive, :show)

      # Modern Epistemic Investigation System (Phase 1+2 Implementation)
      live("/osint/cases", OsintCasesLive, :index)
      live("/osint/cases/:id", OsintCaseDetailLive, :show)
      live("/osint/runs/:id/progress", OsintRunProgressLive, :show)
      live("/osint/runs/:id/results", OsintReportsLiveEnhanced, :show)

      # OSINT Investigation Orchestration Dashboard - Multi-source intelligence coordination
      live("/osint/investigations", Osint.InvestigationLive, :index)
      live("/osint/investigations/new", Osint.InvestigationLive, :new)
      live("/osint/investigations/:id", Osint.InvestigationLive, :show)

      # OSINT Settings - Configuration management for sources and orchestration (WAVE 2)
      live("/osint/settings", Osint.SettingsLive, :index)

      # OSINT Source Health - Real-time monitoring dashboard for OSINT sources (WAVE 2)
      live("/osint/health", Osint.SourceHealthLive, :index)

      # Czech Registry Direct Access - Tab-based registry search interface
      live("/czech-registries", CzechRegistriesLive, :index)
      live("/czech-registries/:registry", CzechRegistriesLive, :show)

      # OSINT Intelligence Dashboard - Real-time intelligence operations center
      live("/osint-intelligence", OSINTIntelligenceLive, :index)

      # System Command Center - Real-time system monitoring and control
      live("/system/command-center", SystemCommandCenterLive, :index)

      # Live Intelligence Command Center - Real-time cross-system intelligence orchestration
      live("/intelligence/live", Intelligence.LiveCommandCenterLive, :index)

      # Investigation Intelligence Platform Routes (Note: /investigations is defined earlier at line ~299)
      live("/investigation", InvestigationLive, :index)
      live("/investigation/:id", InvestigationLive, :show)
      live("/evidence", EvidenceLive, :index)
      live("/evidence/:investigation_id", EvidenceLive, :show)
      live("/graph", GraphAnalysisLive, :index)
      live("/graph/:investigation_id", GraphAnalysisLive, :investigation)
      live("/graph/entity/:entity_id", GraphAnalysisLive, :entity)
      live("/disclosure", DisclosureLive, :index)
      live("/disclosure/:id", DisclosureLive, :show)

      # Due Diligence Platform - Entity-centric investigations with graph exploration
      # Using PrismaticDd OTP application for persistence
      live("/dd", DD.DashboardLive, :index)

      # DD Capital - M&A and High-Stakes Due Diligence with structured intake
      # Uses PrismaticDd.Capital.* canonical engine (consolidated from web-level duplicate)
      live("/dd/capital", DD.Capital.IntakeLive, :index)
      live("/dd/capital/:id", DD.Capital.FrameLive, :show)

      # DD Quick Investigate - Generic investigation entry point (any target)
      live("/dd/investigate", DD.QuickInvestigateLive, :index)

      # DD Pipeline Run - End-to-end DD execution via Prismatic.DueDiligence.run/1
      # Single-entrypoint UI: collects subject input, renders structured DD report
      live("/dd/pipeline-run", DD.PipelineRunLive, :index)

      # Unified Cases - Merged DD + OSINT cases view
      live("/dd/cases/unified", Cases.UnifiedCasesLive, :index)
      # Sidebar "All Cases" link points to /hub/cases (app.html.heex:48).
      live("/cases", Cases.UnifiedCasesLive, :index)

      # DD Cases - Investigation case management
      live("/dd/cases", DD.CasesLiveNew, :index)
      live("/dd/cases/new", DD.CasesLiveNew, :new)
      live("/dd/cases/:id", DD.CasesLiveNew, :show)
      live("/dd/cases/:case_id/investigate", DD.InvestigateLive, :investigate)
      live("/dd/cases/:case_id/blackboard", Blackboards.BoardLive, :case_bound)

      # DD Entities - Person, company, domain management
      live("/dd/entities", DD.EntitiesLive, :index)
      live("/dd/entities/new", DD.EntitiesLive, :new)
      live("/dd/entities/:id", DD.EntitiesLive, :show)
      live("/dd/entities/:id/profile", DD.EntityProfileLive, :show)

      # DD Graph - Interactive relationship explorer
      live("/dd/graph", DD.GraphLive, :index)

      # DD Dataroom - Seller-side M&A dataroom management
      live("/dd/dataroom", DD.Dataroom.OverviewLive, :index)
      live("/dd/dataroom/:deal_id", DD.Dataroom.DealLive, :show)
      live("/dd/dataroom/:deal_id/documents", DD.Dataroom.DocumentsLive, :index)
      live("/dd/dataroom/:deal_id/qa", DD.Dataroom.QALive, :index)
      live("/dd/dataroom/:deal_id/qa/:question_id", DD.Dataroom.QADetailLive, :show)

      # Decision Infrastructure - 7-layer pipeline overview dashboard
      live("/decisions/infrastructure", DecisionInfrastructureLive, :index)

      # Decision Core - Generic closed-loop decision infrastructure
      live("/decision-core", DecisionCore.DecisionCoreLive, :index)
      live("/decision-core/:id", DecisionCore.DecisionCoreLive, :show)

      # DD Decision Engine - Evidence-based decision support
      live("/dd/decisions", DD.DecisionsLive, :index)
      live("/dd/decisions/calibration", DD.CalibrationLive, :index)
      live("/dd/decisions/runtime", DD.RuntimePipelineLive, :index)
      live("/dd/decisions/:id", DD.DecisionDetailLive, :show)
      live("/dd/decisions/:id/report", DD.ReportLive, :show)

      # DD Pipeline Dashboard - Client/Loader pipeline monitoring
      live("/dd/pipeline", DD.PipelineLive, :index)

      # DD Bulk Seeding Dashboard - Entity group status overview (legacy)
      live("/dd/bulk", DD.BulkLive, :index)

      # Due Diligence Legacy routes REMOVED 2026-05-05 (ARCHER-SUPREME Tier A.1):
      # /dd/legacy/cases     → use /hub/dd/cases (DD.CasesLiveNew, canonical)
      # /dd/legacy/cases/:id → use /hub/dd/cases/:id
      # /dd/legacy           → use /hub/dd       (DD.DashboardLive)
      # /dd/legacy/:id       → use /hub/dd/cases/:id
      # Original file-based DD.CasesLive + DueDiligenceLive modules deleted.

      # Git Commit Browser - Repository history exploration
      live("/commits", Commits.CommitsLive, :index)
      live("/commits/:sha", Commits.CommitDetailLive, :show)

      # Glossary - Terminology browser (accessible from sidebar within :hub session)
      live("/glossary", GlossaryLive, :index)
      live("/glossary/:slug", GlossaryTermLive, :show)

      # Academy - Interactive Learning Platform
      live("/academy", Academy.DashboardLive, :index)
      live("/academy/cases", Academy.CasesLive, :index)
      live("/academy/cases/:slug", Academy.CaseLive, :show)
      live("/academy/cases/:slug/lab", Academy.LabLive, :lab)
      live("/academy/learn/:type/:slug", Academy.LearnLive, :show)

      # Power Graph - Knowledge Intelligence Graph (OSINT + KuzuDB)
      live("/power-graph", PowerGraph.KnowledgeGraphLive, :index)
      live("/power-graph/:view", PowerGraph.KnowledgeGraphLive, :view)

      # Reference Topology - Operator UI for the typed bidirectional reference
      # graph (ADR-035). canonical_id may contain slashes/dots (e.g.
      # "docs/foo.md"); the ~p sigil percent-encodes it into this single
      # segment automatically (see Reference.NodeLive moduledoc).
      live("/reference/nodes/:canonical_id", Reference.NodeLive, :show)

      # Meta Registry - Unified view of all platform entities
      live("/meta/registry", Meta.RegistryLive, :index)

      # Transcendence Center - Gen 20+ Evolution Dashboard
      live("/transcendence", TranscendenceLive, :index)

      # Crisis Simulation Training Labs
      live("/crisis/simulation-lab", Crisis.SimulationLabLive, :index)
      live("/crisis/negotiation-trainer", Crisis.NegotiationTrainerLive, :index)
      live("/crisis/emergency-response", Crisis.EmergencyResponseLive, :index)

      # API Dashboard - REST API overview and documentation links
      live("/api", ApiDashboardLive, :index)

      live("/osint/analyze", OsintAnalyzeLive, :index)
      live("/osint/analyze/email", OsintAnalyzeLive, :email)
      live("/osint/analyze/domain", OsintAnalyzeLive, :domain)
      live("/osint/analyze/ip", OsintAnalyzeLive, :ip)
      live("/osint/analyze/text", OsintAnalyzeLive, :text)
      live("/osint/analyze/phone", OsintAnalyzeLive, :phone)
      live("/osint/analyze/social", OsintAnalyzeLive, :social)
      live("/osint/analyze/bulk", OsintAnalyzeLive, :bulk)
      live("/osint/analyze/results/:id", OsintAnalyzeLive, :results)
      live("/osint/analyze/:type", OsintAnalyzeLive, :type)
      # Removed duplicate OSINT reports routes (using enhanced version above)
      live("/osint/breach", OsintLive, :breach)
      live("/osint/social", OsintLive, :social)
      # Enterprise Email Investigation - Production Quality OSINT Engine
      live("/osint/email", EmailInvestigationLive, :index)
      live("/osint/email/:email", EmailInvestigationLive, :investigate)
      # Dark Web Intelligence Hub - Comprehensive threat intelligence platform
      live("/osint/darkweb", DarkWebIntelligenceLive, :index)
      # Specific darkweb routes MUST come before generic patterns
      live("/osint/darkweb/monitoring/:entity_id", DarkWebIntelligenceLive, :monitoring)
      live("/osint/darkweb/threats/:entity_id", DarkWebIntelligenceLive, :threats)
      live("/osint/darkweb/marketplace/:entity_id", DarkWebIntelligenceLive, :marketplace)
      live("/osint/darkweb/credentials/:entity_id", DarkWebIntelligenceLive, :credentials)
      live("/osint/darkweb/forums/:entity_id", DarkWebIntelligenceLive, :forums)
      live("/osint/darkweb/reports/:entity_id", DarkWebIntelligenceLive, :reports)
      # Generic patterns come after specific routes
      live("/osint/darkweb/:sub_route", DarkWebIntelligenceLive, :sub_route)
      live("/osint/darkweb/:sub_route/:entity_id", DarkWebIntelligenceLive, :entity)

      # ARCHER Supreme Czech Legal OSINT routes
      live("/osint/czech-legal", CzechLegalOsintLive, :index)
      live("/osint/czech-legal/results/:investigation_id", CzechLegalResultsLive, :show)

      # Google Dorks - Advanced Google search queries for OSINT
      live("/osint/google-dorks", GoogleDorksLive, :index)
      live("/osint/google-dorks/:slug", GoogleDorkLive, :show)

      # OSINT Tools - SEO-Optimized Unified access to 157+ OSINT adapters
      live("/osint/tools", Osint.ToolboxLive, :index)
      live("/osint/tools/:category", Osint.CategoryLive, :show)
      live("/osint/tools/:category/:slug", Osint.ToolDetailLive, :show)

      # Legacy redirects for backward compatibility
      live("/osint/toolbox", Osint.ToolboxLive, :index_redirect)

      # EU OSINT Providers - Comprehensive 27k provider registry
      live("/osint/eu/providers", EuOsintProvidersLive, :index)
      live("/osint/eu/providers/:id", EuOsintProviderShowLive, :show)
      live("/osint/eu/providers/*path", EuOsintProvidersLive, :hierarchical)

      # ENTERPRISE CONSOLIDATION PLATFORM - Comprehensive Business Intelligence
      live("/enterprise", EnterpriseConsolidationLive, :index)
      live("/enterprise/consolidation", EnterpriseConsolidationLive, :index)
      live("/enterprise/financial", EnterpriseFinancialLive, :index)
      live("/enterprise/financial/:id", EnterpriseFinancialLive, :show)
      live("/enterprise/revenue", EnterpriseRevenueLive, :index)
      live("/enterprise/revenue/:tab", EnterpriseRevenueLive, :index)

      # Revenue Analytics Detail Routes - ARCHER Supreme Implementation
      live("/enterprise/revenue/streams/:stream_id", EnterpriseRevenueStreamLive, :show)
      live("/enterprise/revenue/metrics/:metric_id", EnterpriseRevenueMetricLive, :show)
      live("/enterprise/revenue/forecasts/:model_id", EnterpriseRevenueForecastLive, :show)
      live("/enterprise/revenue/cohorts/:cohort_id", EnterpriseRevenueCohortLive, :show)
      live("/enterprise/revenue/channels/:channel_id", EnterpriseRevenueChannelLive, :show)
      live("/enterprise/risk", EnterpriseRiskLive, :index)
      live("/enterprise/risk/:tab", EnterpriseRiskLive, :show)
      live("/enterprise/market", EnterpriseMarketLive, :index)
      live("/enterprise/market/segments/:segment", EnterpriseMarketLive, :segment_detail)
      live("/enterprise/market/competitors/:competitor", EnterpriseMarketLive, :competitor_detail)
      live("/enterprise/market/trends/:trend", EnterpriseMarketLive, :trend_detail)
      live("/enterprise/market/regions/:region", EnterpriseMarketLive, :region_detail)
      live("/enterprise/market/analysis/:type", EnterpriseMarketLive, :analysis_detail)
      live("/enterprise/dependencies", EnterpriseDependenciesLive, :index)

      # ENTERPRISE INTELLIGENCE COMMANDER - Advanced Analytics
      live("/enterprise-intelligence/:target", EnterpriseIntelligenceLive, :index)

      # FINANCIAL INTELLIGENCE COMMANDER - Financial Analytics Operations
      live("/financial-intelligence/:target", FinancialIntelligenceLive, :index)

      # ARCHER SUPREME - Supreme Command & Control Dashboard
      live("/archer-supreme", ArcherSupreme.MissionOrchestrationLive, :index)
      live("/archer-supreme/mission-orchestration", ArcherSupreme.MissionOrchestrationLive, :index)
      live("/archer-supreme/multi-agent-coordination", ArcherSupreme.MultiAgentCoordinationLive, :index)
      live("/archer-supreme/crisis-management", ArcherSupreme.CrisisManagementLive, :index)
      live("/archer-supreme/risk-matrix", ArcherSupreme.RiskMatrixLive, :index)
      live("/archer-supreme/quality-gates", ArcherSupreme.QualityGatesLive, :index)
      live("/archer-supreme/optimization", ArcherSupreme.OptimizationDashboardLive, :index)
      live("/archer-supreme/osint", ArcherSupreme.OsintDashboardLive, :index)
      live("/archer-supreme/storage", ArcherSupreme.StorageOperationsLive, :index)
      live("/archer-supreme/strategic-planning", ArcherSupreme.StrategicPlanningLive, :index)

      # AGENT REGISTRY - Agent builder (main agents routes defined above at line 543-544)
      live("/agent-builder", AgentBuilderLive, :index)

      # AI ASSISTANT - Production-grade AI Assistant with streaming and society integration
      live("/ai-assistant", AiAssistantLive, :index)

      # AI ROUTER DASHBOARD - Intelligent AI model routing and adaptive selection
      live("/ai/dashboard", AI.DashboardLive, :show)

      # AI DRIFT CALIBRATION LABORATORY - Enterprise-grade drift detection and monitoring
      live("/ai-drift/dashboard", AiDrift.DashboardLive, :index)
      live("/ai-drift/production", AiDrift.ProductionLive, :index)
      live("/ai-drift/hr", AiDrift.HrDashboardLive, :index)

      # SOCIETIES DASHBOARD - Comprehensive society management and task orchestration
      live("/societies", SocietiesDashboardLive, :index)
      live("/societies/:tab", SocietiesDashboardLive, :tab)

      live("/eliminator", EliminatorLive, :index)

      # OPERATIONS COMMAND CENTER - Enhanced with 90 Operations
      # Keep legacy route
      live("/ops/legacy", OpsDashboardLive, :index)
      live("/ops/white", Ops.WhiteOpsLive, :index)
      live("/ops/black", Ops.BlackOpsLive, :index)
      live("/ops/gray", Ops.GrayOpsLive, :index)
      live("/ops/tactical", Ops.TacticalOpsLive, :index)
      live("/ops/strategic", Ops.StrategicOpsLive, :index)
      live("/ops/psychological", Ops.PsychologicalOpsLive, :index)
      live("/ops/cognitive", Ops.CognitiveOpsLive, :index)
      live("/ops/defensive", Ops.DefensiveOpsLive, :index)
      live("/ops/recon", Ops.ReconOpsLive, :index)
      live("/ops/synthesis", Ops.SynthesisOpsLive, :index)

      # Black Ops special routes with enhanced security
      live("/ops/black/authorize/:operation_id", Ops.BlackOpsAuthorizationLive, :authorize)
      live("/ops/black/audit/:execution_id", Ops.BlackOpsAuditLive, :show)
      live("/ops/black/vault", Ops.EvidenceVaultLive, :index)
      live("/ops/black/oversight", Ops.OversightBoardLive, :index)

      # SETTINGS AND CONFIGURATION routes
      live("/settings/system", SettingsSystemLive, :index)
      live("/settings/users", SettingsUsersLive, :index)
      live("/settings/security", SettingsSecurityLive, :index)
      live("/settings/security/mfa", Auth.MfaSetupLive, :index)
      live("/settings/llm-providers", SettingsLlmProvidersLive, :index)

      # ROUTE STATUS CHECK - Debug route availability
      live("/routes/status", RouteStatusLive, :index)

      # AGENT SOCIETIES AND COLLABORATION routes
      live("/societies/detail", Societies.IndexLive, :index)
      live("/societies/detail/:id", Societies.ShowLive, :show)
      live("/societies/:society_id/room", Societies.SocietyLive, :show)
      live("/societies/:id/investigations", Societies.InvestigationLive, :index)
      live("/societies/:id/investigations/:investigation_id", Societies.InvestigationLive, :show)

      # COGNITIVE PLAYGROUND - Unified cognitive system interface
      live("/playground", CognitivePlaygroundLive, :index)
      live("/playground/:panel", CognitivePlaygroundLive, :panel)

      # SYSTEM MIRROR - Introspective system monitoring (DISABLED - conflicts with diagnostic mirror)
      # live "/mirror", SystemMirrorLive, :index
      live("/system/mirror", SystemMirrorLive, :index)

      # CONCEPT LABS - Moved to public scope (see line ~199)

      # APPS CATALOG - Production application registry
      live("/apps", Apps.AppsLive, :index)
      live("/apps/:slug", Apps.AppLive, :show)

      # MULTI-AGENT CHAT INTERFACE
      live("/multi-agent-chat", MultiAgentChatLive, :index)

      # API DOCUMENTATION routes (redirect to SwaggerUI) - moved to hub_non_live scope

      # =====================================================================
      # HAWKEYE - HEADLESS BACKEND SERVICE (NO UI)
      # =====================================================================
      # All Hawkeye UI routes have been removed per HEADLESS_ARCHITECTURE.md
      # Hawkeye is now a pure API backend service with no UI components
      # Access Hawkeye functionality via REST API: /api/v1/visitor-intelligence/*
      # =====================================================================

      # =====================================================================
      # AutoCrawler Dashboard - ML-Powered Web Intelligence (M8 LiveView)
      # =====================================================================
      # Main AutoCrawler dashboard with real-time monitoring
      live("/autocrawler", AutoCrawlerDashboardLive, :index)
      live("/autocrawler/runs", AutoCrawlerDashboardLive, :runs)
      live("/autocrawler/evidence", AutoCrawlerDashboardLive, :evidence)

      # =====================================================================
      # Presales Analyzer Presentation - Unified Showcase (UIDL Compliant)
      # =====================================================================
      live("/presales/presentation", PresalesPresentationLive, :index)
      live("/presales/presentation/:tab", PresalesPresentationLive, :tab)
    end

    # end of live_session :hub
  end

  # NOTE: All DD, OSINT, Academy routes are in /hub scope via live_session :hub.
  # No backward compatibility redirects needed.

  # Admin routes for deployment management
  scope "/admin", PrismaticWeb.Admin do
    pipe_through(:secure_authenticated_browser)

    # ARCHER SUPREME Unified Console - Total System Visibility
    live("/", UnifiedConsoleLive, :index)
    live("/console", UnifiedConsoleLive, :index)
    live("/console/:view", UnifiedConsoleLive, :view)

    # Block C - Deployment Management Dashboard
    live("/deploy", DeployLive, :index)

    # Social Agents Administration
    live("/traits", TraitsLive, :index)
    live("/modalities", ModalitiesLive, :index)

    # Quality Gates Administration
    live("/quality-gates", QualityGatesLive, :index)
    live("/hygiene", HygieneLive, :index)
    live("/rollout", RolloutLive, :index)
    live("/chaos", ChaosLive, :index)
    live("/observability", ObservabilityLive, :index)
    live("/observability/logs", ObservabilityLogsLive, :index)
    live("/observability/logs/:id", ObservabilityLogDetailLive, :show)
    live("/error-feed", ErrorFeedLive, :index)
    live("/error-intelligence", ErrorIntelligenceLive, :index)
    live("/supervision-tree", SupervisionTreeLive, :index)

    # Generation 18 Safety Proofs Dashboard - Real-time Safety Monitoring
    live("/safety-proofs", SafetyProofsLive, :index)

    # LLM-PVM REPL - Interactive Prompt Virtual Machine
    live("/llm-pvm-repl", LlmPvmReplLive, :index)

    # LLM Cost Dashboard - Unified LLM Integration Phase 5
    live("/llm/costs", LLMCostDashboardLive, :index)
    live("/llm/costs/:tenant_id", LLMCostDashboardLive, :tenant)

    # OPS Panel - MR-first operational automation
    live("/ops", OpsLive, :index)

    # Intelligence Export System - Archer Supreme Intelligence Operations
    live("/intelligence-export", IntelligenceExportLive, :index)
    live("/intelligence-export/history", IntelligenceExportLive, :history)
    live("/intelligence-export/preview/:export_id", IntelligenceExportLive, :preview)
  end

  # OpenAPI Documentation routes (public - no auth/validation needed for spec)
  scope "/api" do
    pipe_through(:api)
    get("/openapi", RenderSpec, [])
  end

  scope "/swaggerui" do
    pipe_through(:secure_browser)
    get("/", PrismaticWeb.SwaggerUIController, :index)
  end

  # Billing Provider Webhooks (dedicated pipeline for raw body parsing)
  scope "/api/billing/webhooks", PrismaticWeb.Billing do
    pipe_through(:webhook)

    post("/stripe", WebhookController, :handle_event)
  end

  # Dodo Payment Webhooks (security-first signature verification)
  scope "/webhooks", PrismaticWeb.Webhooks do
    pipe_through(:webhook)

    post("/dodo", DodoController, :create)
  end

  # MCP Context Sync Webhook (Project Synapse - ai_context_sync.sh)
  scope "/webhooks/mcp", PrismaticWeb.MCP do
    pipe_through(:api)

    post("/context-sync", WebhookController, :handle_webhook)
  end

  # Visitor Intelligence API routes (public - no authentication for tracking)
  scope "/api/v1/visitor-intelligence", PrismaticWeb do
    pipe_through(:visitor_intelligence_api)

    # Tracker script serving
    get("/tracker.js", VisitorIntelligenceController, :tracker_script)

    # Event collection endpoints
    post("/beacon", VisitorIntelligenceController, :beacon)
    get("/beacon/pixel", VisitorIntelligenceController, :pixel)
    post("/events", VisitorIntelligenceController, :events)
    post("/heartbeat", VisitorIntelligenceController, :heartbeat)

    # Fingerprint storage
    post("/fingerprint", VisitorIntelligenceController, :fingerprint)

    # Session and stats
    get("/session/:visitor_id", VisitorIntelligenceController, :session)
    get("/fingerprints/:visitor_id", VisitorIntelligenceController, :fingerprints)
    get("/stats", VisitorIntelligenceController, :stats)
  end

  scope "/api/v1", PrismaticWeb.API do
    pipe_through(:visitor_intelligence_api)

    # JavaScript beacon script serving
    get("/beacon.js", BeaconController, :script)

    # REDIRECT: Beacon endpoint moved to /api/v1/visitor-intelligence/beacon
    # Using 307 to preserve POST method and request body
    post("/beacon", RedirectController, :beacon_redirect)
    options("/beacon", BeaconController, :options)

    # 1x1 pixel tracking fallback
    get("/beacon/pixel", BeaconController, :pixel)

    # Test page removed for production - use proper API testing tools instead
  end

  # Supports both HMAC-SHA256 (server-to-server) and Bearer token (SDK/client) authentication
  scope "/api/v1/ingestion", PrismaticWeb.API do
    pipe_through(:api)

    # Single event ingestion
    post("/events", IngestionController, :ingest)

    # Batch event ingestion (up to 1000 events)
    post("/batch", IngestionController, :ingest_batch)

    # Health check
    get("/health", IngestionController, :health)
  end

  # Event-sourced Blackboard REST API
  scope "/api/v1/blackboards", PrismaticWeb.API do
    pipe_through(:api)

    get("/", BlackboardController, :index)
    post("/", BlackboardController, :create)
    get("/:id", BlackboardController, :show)
    get("/:id/entries", BlackboardController, :list_entries)
    post("/:id/entries", BlackboardController, :append_entry)
    get("/:id/events", BlackboardController, :list_events)
    post("/:id/conflicts/:conflict_entry_id/resolve", BlackboardController, :resolve_conflict)
    post("/:id/archive", BlackboardController, :archive)
  end

  scope "/api/v1/visitors", PrismaticWeb do
    pipe_through(:api)

    # Session endpoints
    get("/sessions", VisitorIntelligenceApiController, :list_sessions)
    get("/sessions/:id", VisitorIntelligenceApiController, :get_session)

    # Visitor profile
    get("/visitors/:fingerprint", VisitorIntelligenceApiController, :get_visitor_profile)

    # Company intelligence
    get("/companies/:domain", VisitorIntelligenceApiController, :get_company_visitors)

    # Analytics
    get("/analytics", VisitorIntelligenceApiController, :get_analytics)
    get("/high-intent", VisitorIntelligenceApiController, :get_high_intent_visitors)

    # Advanced search
    post("/search", VisitorIntelligenceApiController, :search)

    # Intelligence features
    get("/roles/:session_id", VisitorIntelligenceApiController, :get_role_inference)
    get("/intent/:session_id", VisitorIntelligenceApiController, :get_intent_analysis)
    get("/timing/:session_id", VisitorIntelligenceApiController, :get_timing_patterns)

    # Health check
    get("/health", VisitorIntelligenceApiController, :health)
  end

  scope "/api/v1", PrismaticWeb.API do
    pipe_through(:api)

    # Health endpoint for production monitoring
    get("/health", HealthController, :index)

    # Customer-facing visitor endpoints with epistemic metadata
    # List recent visitors
    get("/visitors", VisitorsController, :index)
    # Get visitor profile with PII protection
    get("/visitors/:session_id", VisitorsController, :show)

    # Academy API — topic interconnections + learning data (called from
    # academy dashboard JS / topic hover component). Public, no auth.
    get("/academy/topic_connections/:slug", AcademyController, :topic_connections)
    get("/academy/get_interconnections", AcademyController, :get_interconnections)
    get("/academy/get_recommendations", AcademyController, :get_recommendations)
  end

  # Decision Core REST API
  scope "/api/v1/decisions", PrismaticWeb.API do
    pipe_through(:api)

    get("/calibration", DecisionCoreController, :calibration)
    get("/", DecisionCoreController, :index)
    post("/", DecisionCoreController, :create)
    get("/:id", DecisionCoreController, :show)
    post("/:id/outcomes", DecisionCoreController, :record_outcome)
  end

  # DD Cases REST API (public, port 4000)
  scope "/api/v1/dd", PrismaticWeb do
    pipe_through(:api)

    get("/cases", DdCasesApiController, :index)
    post("/cases", DdCasesApiController, :create)
    get("/cases/:id", DdCasesApiController, :show)
    put("/cases/:id", DdCasesApiController, :update)
    delete("/cases/:id", DdCasesApiController, :delete)

    # Entities
    get("/entities", DdCasesApiController, :list_entities)
    post("/entities", DdCasesApiController, :create_entity)

    # Case-Entity linking
    post("/cases/:case_id/entities/:entity_id", DdCasesApiController, :add_entity_to_case)

    # Relationships
    post("/relationships", DdCasesApiController, :create_relationship)

    # Decision Engine 10-stage runtime pipeline
    post("/decisions/runtime", API.V1.DdRuntimePipelineController, :runtime)

    # Static case manifests — canonical export (read-only, filesystem-backed)
    get("/static-cases", DdStaticCasesApiController, :index)
    get("/static-cases/:slug", DdStaticCasesApiController, :show)
  end

  # Authenticated Visitor API - Workspace-scoped data retrieval
  scope "/api/visitors", PrismaticWeb.API do
    pipe_through(:authenticated_api)

    # Session endpoints with workspace isolation
    get("/sessions", VisitorsController, :sessions)
    get("/sessions/:session_id", VisitorsController, :session_detail)

    # Workspace analytics summary
    get("/summary", VisitorsController, :summary)
  end

  # Candidate API - People Intelligence Pipeline (Issues #179-182)
  # ARCHER SUPREME Implementation
  scope "/api/candidates", PrismaticWeb.API do
    # Requires API key authentication
    pipe_through(:authenticated_api)

    # Candidate search and retrieval
    get("/search", CandidatesController, :search)
    get("/:id", CandidatesController, :show)

    # Shortlist management
    post("/shortlist", CandidatesController, :create_shortlist)
    get("/shortlist/:list_id", CandidatesController, :get_shortlist)
    put("/shortlist/:list_id/candidates/:candidate_id", CandidatesController, :update_candidate_status)
  end

  # Enhanced Beacon API - High-frequency event capture with TimescaleDB (Issue #169)
  # ARCHER SUPREME COSMIC IMPLEMENTATION
  scope "/api/beacon", PrismaticWeb do
    pipe_through(:visitor_intelligence_api)

    # REDIRECT: Main beacon endpoint moved to /api/v1/visitor-intelligence/beacon
    # Using 307 to preserve POST method and request body
    post("/", API.RedirectController, :beacon_redirect)

    # Batch processing for high volume
    post("/batch", BeaconApiController, :batch)

    # Lightweight tracking pixel
    get("/pixel", BeaconApiController, :pixel)

    # B2B visitor identification
    post("/identify", BeaconApiController, :identify)

    # Company enrichment trigger
    post("/enrich", BeaconApiController, :enrich)
  end

  # Enrichment API with entitlement enforcement
  scope "/api/enrichment", PrismaticWeb.Api do
    pipe_through(:authenticated_api)

    # IP enrichment with entitlement checking
    post("/ip", EnrichmentController, :enrich_ip)

    # Usage and entitlement status
    get("/usage", EnrichmentController, :usage)
    get("/entitlements", EnrichmentController, :check_entitlements)
  end

  # Living Intelligence API - Mycelial living system monitoring and control
  scope "/api/mycelial/living", PrismaticWeb.API do
    pipe_through(:api)

    # Status and monitoring
    get("/status", LivingIntelligenceController, :status)
    get("/consciousness", LivingIntelligenceController, :consciousness)
    get("/subsystems", LivingIntelligenceController, :subsystems)

    # Action execution
    post("/execute", LivingIntelligenceController, :execute)
    post("/cycle", LivingIntelligenceController, :cycle)
    post("/continuous", LivingIntelligenceController, :continuous)
  end

  # Public API routes (no authentication required)
  scope "/api", PrismaticWeb do
    pipe_through(:secure_api)

    get("/health", ApiController, :health)

    # Error Intelligence - frontend error ingestion (no auth - browser reports)
    post("/error-intelligence/ingest", ErrorIntelligenceController, :ingest)

    # Glossary API (Foundation for Academy content composition)
    # NO Learn-specific endpoints - pure glossary operations only
    get("/glossary", GlossaryController, :index)
    get("/glossary/domain/:domain", GlossaryController, :by_domain)
    get("/glossary/:slug", GlossaryController, :show)
    get("/glossary/:slug/related", GlossaryController, :related)
    get("/metrics", ApiController, :metrics)

    # Session API - Guest user management
    scope "/session", API do
      get("/", SessionController, :show)
      post("/guest", SessionController, :create_guest)
      delete("/", SessionController, :delete)
    end

    # Sparkline LITE ↔ CORE Analysis API (Issue #1230)
    scope "/sparkline" do
      post("/analyze", Api.SparklineController, :analyze)
      post("/lite", Api.SparklineController, :lite)
      post("/core", Api.SparklineController, :core)
      get("/status", Api.SparklineController, :status)

      # V1 OpenAPI Testing Endpoint (OpenApiSpex + Swagger UI)
      scope "/v1" do
        post("/analyze", SparklineAnalyzeController, :analyze)
      end
    end

    # Investigation reports download (ARCHER SUPREME)
    get("/reports/:investigation_id/download.pdf", ReportController, :download_pdf)
    get("/reports/:investigation_id/preview", ReportController, :preview_html)

    # Czech Registry Intelligence API (v1) - ML-powered autocrawler with self-evolution
    scope "/v1/czech", API do
      # Search operations
      get("/search", CzechIntelligenceController, :search)
      get("/search/:query", CzechIntelligenceController, :search_direct)
      post("/search/bulk", CzechIntelligenceController, :bulk_search)

      # Entity operations
      get("/entity/:ico", CzechIntelligenceController, :get_entity)
      get("/entity/:ico/details", CzechIntelligenceController, :get_entity_details)
      get("/entity/:ico/validate", CzechIntelligenceController, :validate_entity)

      # Intelligence operations
      get("/insights/:ico", CzechIntelligenceController, :get_insights)
      get("/related/:ico", CzechIntelligenceController, :get_related)
      get("/risk/:ico", CzechIntelligenceController, :get_risk_assessment)

      # System operations
      get("/status", CzechIntelligenceController, :get_status)
      get("/performance", CzechIntelligenceController, :get_performance)
      post("/optimize", CzechIntelligenceController, :trigger_optimization)
    end

    # Authentication API - JWT-based auth for mobile apps (Cheetah)
    scope "/auth", API do
      post("/login", AuthController, :login)
      post("/refresh", AuthController, :refresh)
      post("/logout", AuthController, :logout)
    end

    # CI/CD Metrics API - Performance tracking and monitoring
    scope "/ci" do
      get("/metrics", CIMetricsController, :index)
      get("/metrics/lead_time", CIMetricsController, :lead_time)
      get("/metrics/mttr", CIMetricsController, :mttr)
      get("/metrics/cache", CIMetricsController, :cache)
      get("/metrics/flaky_tests", CIMetricsController, :flaky_tests)
      get("/metrics/deployment_success", CIMetricsController, :deployment_success)
      get("/metrics/change_failure", CIMetricsController, :change_failure)
      get("/metrics/health", CIMetricsController, :health)
      post("/deployments", CIMetricsController, :record_deployment)
    end

    # Flowbite UI Generation API - LLM-powered component generation
    scope "/flowbite" do
      post("/generate", FlowbiteController, :generate)
      post("/enhance", FlowbiteController, :enhance)
      get("/components", FlowbiteController, :list_components)
      get("/knowledge", FlowbiteController, :get_knowledge)
      get("/health", FlowbiteController, :health)
    end

    # MCP (Model Context Protocol) API - subsystem health endpoints only
    # Core MCP API (describe/state/tools/exec/events) is served by MCPProtocolController
    # at /mcp/* and /api/mcp/* scopes below. Old McpController routes removed.
    scope "/mcp" do
      get("/agents/health", MCPAgentController, :health)
      get("/storage/health", ApiController, :health)
      get("/analytics/health", ApiController, :health)
      get("/osint/health", ApiController, :health)
    end

    # Mirror diagnostic endpoints - HTTP/SSE/WS echo with chaos engineering
    match(:*, "/mirror/echo", MirrorController, :echo)
    get("/mirror/stream", MirrorController, :stream)

    # Billing Health Endpoints - Monitoring and diagnostics
    scope "/billing" do
      get("/health", BillingHealthController, :health)
      get("/health/supervisor", BillingHealthController, :supervisor_status)
    end

    # Credit API v1 - Customer-facing credit management
    scope "/v1/credits", Api.V1 do
      get("/packages", CreditController, :packages)
      post("/purchase", CreditController, :purchase)
      get("/balance", CreditController, :balance)
    end

    # Billing Webhooks v1 - Payment provider webhooks (no auth, signature verified)
    scope "/v1/billing/webhooks" do
      post("/credits", CreditWebhookController, :credits)
      post("/simplified", CreditWebhookController, :simplified)
    end
  end

  scope "/mcp", PrismaticWeb do
    pipe_through(:mcp_protected)

    # MCP Core API - Model Context Protocol introspection
    # (protected with API key in production)
    # Refactored to MCPProtocolController
    get("/manifest.json", MCPProtocolController, :describe)
    get("/describe", MCPProtocolController, :describe)
    get("/state", MCPProtocolController, :state)
    get("/tools", MCPProtocolController, :tools)
    get("/tools/:name", MCPProtocolController, :tool_detail)
    post("/exec", MCPProtocolController, :exec)
    get("/events", MCPProtocolController, :events)
    get("/stream", MCPProtocolController, :stream)
    post("/jsonrpc", MCPProtocolController, :jsonrpc)

    # Inter-instance communication endpoints - refactored to MCPPubSubController
    post("/handshake", MCPPubSubController, :handshake)
    post("/pub", MCPPubSubController, :pub)
    post("/sub", MCPPubSubController, :sub)
    post("/unsub", MCPPubSubController, :unsub)
    get("/resources", MCPPubSubController, :resources)

    # Blackboard endpoints - refactored to MCPBlackboardController
    post("/blackboard/put", MCPBlackboardController, :blackboard_put)
    get("/blackboard/get", MCPBlackboardController, :blackboard_get)
    post("/blackboard/query", MCPBlackboardController, :blackboard_query)
    get("/blackboard/health", MCPBlackboardController, :health)

    # Agent endpoints - Specialized agent invocation - refactored to MCPAgentController
    post("/agent/invoke", MCPAgentController, :agent_invoke)
    get("/agent/list", MCPAgentController, :agent_list)
    get("/agent/get", MCPAgentController, :agent_get)

    # Chat endpoints - UI transparency - refactored to MCPChatController
    post("/chat/post", MCPChatController, :chat_post)

    # Diagnostic endpoints - refactored to MCPDiagnosticsController
    post("/diag/compile_scan", MCPDiagnosticsController, :compile_scan)
    post("/diag/credo_scan", MCPDiagnosticsController, :credo_scan)
    post("/diag/tests_run", MCPDiagnosticsController, :tests_run)
    post("/diag/routes_snapshot", MCPDiagnosticsController, :routes_snapshot)
    post("/diag/routes_coverage", MCPDiagnosticsController, :routes_coverage)
    post("/diag/routes_scaffold", MCPDiagnosticsController, :routes_scaffold)
    get("/health", MCPDiagnosticsController, :health)

    # VALIDATION API routes - Tri-modal validation orchestration
    scope "/validation", API do
      # Submit validation request
      post("/", ValidationController, :create)

      # Static routes MUST come before parameterized routes
      # List active sessions
      get("/sessions/active", ValidationController, :sessions)

      # Health check
      get("/health/status", ValidationController, :health)

      # Get validation result (parameterized - comes after static routes)
      get("/:session_id", ValidationController, :show)
    end
  end

  # Protected API routes (authentication required)
  scope "/api", PrismaticWeb do
    pipe_through(:secure_sse_protected_api)

    get("/adapters", ApiController, :adapters)
    get("/adapters/:id/health", ApiController, :adapter_health)

    # Epistemic Pipeline Demo API
    scope "/epistemic" do
      get("/demo", API.EpistemicDemoController, :index)
      post("/demo/quick-test", API.EpistemicDemoController, :quick_test)
      post("/demo/run-pipeline", API.EpistemicDemoController, :run_pipeline)
      post("/demo/conflict-demo", API.EpistemicDemoController, :conflict_demo)
      get("/demo/sources", API.EpistemicDemoController, :sources)
    end

    # Block B - Observability API endpoints
    scope "/observability" do
      get("/metrics", ObservabilityController, :get_metrics)
      get("/health", ObservabilityController, :get_health)
      get("/alerts", ObservabilityController, :list_alerts)
      post("/alerts", ObservabilityController, :create_alert_rule)
      post("/alerts/:alert_id/acknowledge", ObservabilityController, :acknowledge_alert)
      get("/circuit-breakers", ObservabilityController, :get_circuit_breakers)
      get("/performance", ObservabilityController, :get_performance)
      get("/metrics/export", ObservabilityController, :export_metrics)
    end

    # Chart data API endpoints
    scope "/chart-data" do
      get("/realtime", ChartDataController, :realtime)
      get("/system-health", ChartDataController, :system_health)
      get("/adapter-performance", ChartDataController, :adapter_performance)
      get("/operations-analytics", ChartDataController, :operations_analytics)
      get("/latency-analytics", ChartDataController, :latency_analytics)
      get("/historical", ChartDataController, :historical)
      get("/capacity-planning", ChartDataController, :capacity_planning)
      get("/migration-metrics", ChartDataController, :migration_metrics)
      get("/health-summary", ChartDataController, :health_summary)
      get("/adapter/:adapter_name", ChartDataController, :adapter_detail)
      post("/webhook", ChartDataController, :webhook)
    end

    # Prompt Queue Export API - A3: Export + Visualization (Mycelial Unlock Plan)
    scope "/queue" do
      get("/export.json", PromptQueueExportController, :export_json)
      get("/export.csv", PromptQueueExportController, :export_csv)
    end

    # Mycelium API - Cross-editor synchronization and network coordination
    scope "/mycelium" do
      get("/status", MyceliumApiController, :status)
      post("/propagate", MyceliumApiController, :propagate)
      get("/patterns", MyceliumApiController, :patterns)
      post("/heal", MyceliumApiController, :heal)
      get("/health", MyceliumApiController, :health)
      post("/sync", MyceliumApiController, :sync)
    end

    # Project Synapse API - Universal AI Context Bridge notifications
    scope "/api/v1/synapse" do
      pipe_through(:secure_api)

      post("/context-update", API.SynapseController, :context_update)
    end

    # AutoEvolve API - Autonomous self-evolving development with genetic algorithms
    scope "/autoevolve" do
      get("/status", API.AutoevolveController, :status)
      post("/evolve", API.AutoevolveController, :evolve)
      post("/analyze", API.AutoevolveController, :analyze)
      post("/mendelize", API.AutoevolveController, :mendelize)
      post("/mycelialize", API.AutoevolveController, :mycelialize)
      post("/mega", API.AutoevolveController, :mega_evolve)
      get("/agents", API.AutoevolveController, :agents)
      get("/trinity", API.AutoevolveController, :trinity)
    end

    # AutoHeal API - Autonomous self-healing with 5-level capabilities
    scope "/autoheal" do
      get("/health", API.AutohealController, :health)
      post("/scan", API.AutohealController, :scan)
      post("/fix", API.AutohealController, :fix)
      post("/continuous", API.AutohealController, :continuous)
      get("/report", API.AutohealController, :report)
      get("/levels", API.AutohealController, :levels)
      get("/seadf", API.AutohealController, :seadf)
      get("/history", API.AutohealController, :history)
      get("/trinity", API.AutohealController, :trinity)
    end

    # Knowledge Base API - DuckDB-powered knowledge queries (2,544 records)
    scope "/knowledge" do
      # Agent search and retrieval
      get("/agents/search", KnowledgeApiController, :search_agents)
      get("/agents/:name", KnowledgeApiController, :get_agent)

      # Command search and retrieval
      get("/commands/search", KnowledgeApiController, :search_commands)
      get("/commands/:name", KnowledgeApiController, :get_command)

      # Documentation search
      get("/docs/search", KnowledgeApiController, :search_docs)

      # Global search across all types
      get("/search", KnowledgeApiController, :global_search)

      # Analytics and statistics
      get("/analytics", KnowledgeApiController, :analytics)
    end
  end

  # CER API - Critical Entity Resilience compliance (Law 266/2025, Law 264/2025)
  # Uses dedicated CerApiAuth (X-API-Key, Bearer, Basic) and per-endpoint rate limiting
  scope "/api/cer", PrismaticWeb.API do
    pipe_through(:cer_api)

    # Health check (more permissive rate limit)
    get("/health", CerController, :health)

    # Employee Screening
    post("/screen", CerController, :screen)
    post("/screen/batch", CerController, :screen_batch)
    get("/screenings/:id", CerController, :get_screening)

    # Supplier Vetting
    post("/vet", CerController, :vet)
    get("/vettings/:ico", CerController, :get_vetting)

    # Risk Assessment
    post("/risk", CerController, :assess_risk)

    # Compliance Reports - Complete CRUD API
    get("/reports", CerController, :list_reports)
    post("/reports", CerController, :generate_report)
    get("/reports/:id", CerController, :get_report)
    delete("/reports/:id", CerController, :delete_report)
    get("/reports/:id/status", CerController, :get_report_status)
    get("/reports/:id/download/:format", CerController, :download_report)
  end

  # CER Report Upload API - Bearer token authentication for local audit report uploads
  # This endpoint uses Bearer token auth (CER_UPLOAD_API_KEY) instead of X-API-Key
  scope "/api/cer", PrismaticWeb.API do
    pipe_through(:cer_upload_api)

    # Report Upload - Upload CER audit reports from local execution
    post("/reports/upload", CerController, :upload_report)
  end

  # PERIMETER API - External Attack Surface Management (EASM)
  # Enterprise-grade API competitive with BitSight, SecurityScorecard
  scope "/api/perimeter", PrismaticWeb.API do
    pipe_through(:cer_api)

    # Health check
    get("/health", PerimeterController, :health)

    # Discovery endpoints
    post("/discover", PerimeterController, :discover)

    # Rating endpoints
    get("/rating/:domain", PerimeterController, :rating)

    # Risk assessment
    get("/risk/:domain", PerimeterController, :risk)

    # Compliance endpoints
    post("/compliance/:domain", PerimeterController, :compliance)

    # Monitoring endpoints
    post("/monitoring/:domain/start", PerimeterController, :start_monitoring)
    delete("/monitoring/:monitor_id/stop", PerimeterController, :stop_monitoring)
    get("/monitoring/:monitor_id/status", PerimeterController, :monitoring_status)

    # Analysis endpoints
    get("/exposure/:domain", PerimeterController, :exposure)
    get("/cve/:domain", PerimeterController, :cve_inference)
    get("/breaches/:domain", PerimeterController, :breaches)

    # Remediation endpoints
    get("/remediation/:domain", PerimeterController, :remediation)

    # Audit export endpoints
    get("/audit/:domain/export", PerimeterController, :audit_export)
    post("/audit/:domain/snapshot", PerimeterController, :create_snapshot)
    get("/audit/replay/:snapshot_id", PerimeterController, :replay_snapshot)
  end

  # Perimeter API Documentation (public access)
  scope "/api/perimeter" do
    pipe_through(:browser)

    # Interactive Swagger UI
    get("/docs", PrismaticWeb.PerimeterDocsController, :index)
    # Aliases for backward compatibility and documentation consistency
    get("/swagger", PrismaticWeb.PerimeterDocsController, :index)
    get("/swaggerui", PrismaticWeb.PerimeterDocsController, :index)
  end

  scope "/api/perimeter" do
    pipe_through(:secure_api)

    # OpenAPI JSON specification
    get("/openapi.json", RenderSpec, spec: PrismaticWeb.ApiSpecs.PerimeterSpec)
  end

  # Orchestration API routes removed - feature not implemented in current architecture

  # Protected API routes (authentication required)
  scope "/api", PrismaticWeb do
    pipe_through(:secure_sse_protected_api)

    # DISABLED: Controller deleted - awaiting reimplementation (PLAT-9001)
    # scope "/investigations" do
    # # Case Management
    # get "/cases", Api.InvestigationApiController, :list_cases
    # post "/cases", Api.InvestigationApiController, :create_case
    # get "/cases/:case_id", Api.InvestigationApiController, :get_case
    # put "/cases/:case_id", Api.InvestigationApiController, :update_case
    # delete "/cases/:case_id", Api.InvestigationApiController, :archive_case
    # get "/cases/:case_id/state", Api.InvestigationApiController, :get_case_state
    # post "/cases/:case_id/advance", Api.InvestigationApiController, :advance_phase
    #     # # Source Template Registry
    # get "/sources/templates", Api.InvestigationApiController, :list_templates
    # get "/sources/templates/:template_id", Api.InvestigationApiController, :get_template
    # post "/sources/templates/:template_id/probe", Api.InvestigationApiController, :probe_template
    #     # # Case Source Management
    # get "/cases/:case_id/sources", Api.InvestigationApiController, :list_case_sources
    # post "/cases/:case_id/sources/attach", Api.InvestigationApiController, :attach_source
    # delete "/cases/:case_id/sources/:template_id", Api.InvestigationApiController, :detach_source
    # post "/cases/:case_id/sources/:template_id/dry-run", Api.InvestigationApiController, :dry_run_source
    # post "/cases/:case_id/sources/validate", Api.InvestigationApiController, :validate_source_config
    #     # # Evidence Vault
    # get "/cases/:case_id/evidence", Api.InvestigationApiController, :list_evidence
    # post "/cases/:case_id/evidence", Api.InvestigationApiController, :upload_evidence
    # get "/cases/:case_id/evidence/:evidence_id", Api.InvestigationApiController, :get_evidence
    # delete "/cases/:case_id/evidence/:evidence_id", Api.InvestigationApiController, :delete_evidence
    # post "/cases/:case_id/evidence/package", Api.InvestigationApiController, :create_evidence_package
    #     # # Graph Data
    # get "/cases/:case_id/graph", Api.InvestigationApiController, :get_graph_data
    # get "/cases/:case_id/graph/nodes", Api.InvestigationApiController, :list_graph_nodes
    # get "/cases/:case_id/graph/edges", Api.InvestigationApiController, :list_graph_edges
    # post "/cases/:case_id/graph/analyze", Api.InvestigationApiController, :analyze_graph
    #     # # Legal Workflow
    # get "/cases/:case_id/legal", Api.InvestigationApiController, :get_legal_status
    # post "/cases/:case_id/legal/signoff", Api.InvestigationApiController, :request_legal_signoff
    #     # # Future API Endpoints (documented in PLAT backlog):
    # # - INVEST-127: Legal workflow (approve, audit)
    # # - INVEST-128: Disclosure pipeline
    # # - INVEST-129: Metrics and monitoring
    # # - INVEST-130: Audit and compliance
    # # - INVEST-131: Namespace isolation
    # end

    # Due Diligence Investigations API
    post("/investigations", Api.InvestigationsController, :create)
    get("/investigations/:id", Api.InvestigationsController, :show)

    # EvoStats API routes - Monte Carlo + Genetics evolutionary optimization
    scope "/evo_stats", API do
      # Evolution runs
      post("/evolve", EvoStatsController, :evolve)
      get("/status/:session_id", EvoStatsController, :status)
      post("/stop/:session_id", EvoStatsController, :stop)

      # Data access
      get("/landscape/:session_id", EvoStatsController, :landscape)
      get("/population/:session_id", EvoStatsController, :population)
      get("/convergence/:session_id", EvoStatsController, :convergence)
      get("/aiad/:session_id", EvoStatsController, :aiad_recommendations)

      # Configuration
      put("/bayesian/:session_id", EvoStatsController, :update_bayesian_config)

      # Export and management
      get("/export/:session_id", EvoStatsController, :export)
      get("/sessions", EvoStatsController, :list_sessions)
      get("/health", EvoStatsController, :health)
    end

    # Prompt Library API routes (v1)
    scope "/v1/prompts" do
      get("/", PromptApiController, :index)
      post("/", PromptApiController, :create)
      get("/:id", PromptApiController, :show)
      put("/:id", PromptApiController, :update)
      delete("/:id", PromptApiController, :delete)

      # Testing & Execution
      post("/:id/test", PromptApiController, :test)
      post("/:id/execute", PromptApiController, :execute)

      # Version Management
      get("/:id/versions", PromptApiController, :versions)
      get("/:id/versions/:version", PromptApiController, :show_version)
      post("/:id/versions", PromptApiController, :create_version)

      # Analytics
      get("/:id/analytics", PromptApiController, :analytics)
    end

    # OSINT API routes
    scope "/osint" do
      get("/reports", OsintApiController, :list_reports)
      get("/reports/:id", OsintApiController, :get_report)
      get("/reports/:id/status", OsintApiController, :get_status)
      put("/reports/:id", OsintApiController, :update_report)
      delete("/reports/:id", OsintApiController, :delete_report)
      get("/reports/:id/export/:format", OsintApiController, :export_report)
      post("/analyze/:type", OsintApiController, :start_analysis)

      # EU OSINT Provider API routes
      get("/eu/providers", EuOsintProviderApiController, :list_providers)
      get("/eu/providers/:id", EuOsintProviderApiController, :get_provider)
      post("/eu/providers/:id/test", EuOsintProviderApiController, :test_provider)
      get("/eu/providers/:id/metrics", EuOsintProviderApiController, :get_metrics)
      get("/eu/providers/:id/health", EuOsintProviderApiController, :health_check)
    end

    # Epistemic Report Export API routes - ECHO SQUAD
    scope "/reports" do
      get("/:report_id/export", ReportExportController, :export)
    end

    # Czech Legal Cache API routes
    scope "/czech-legal-cache", API do
      # CRUD Operations
      get("/", CzechLegalCacheController, :index)
      get("/by-key/:cache_key", CzechLegalCacheController, :show_by_key)
      get("/:id", CzechLegalCacheController, :show)
      post("/", CzechLegalCacheController, :create)
      post("/upsert", CzechLegalCacheController, :upsert)
      put("/:id", CzechLegalCacheController, :update)
      delete("/:id", CzechLegalCacheController, :delete)

      # Search
      get("/search", CzechLegalCacheController, :search)

      # Statistics & Analytics
      get("/stats/statistics", CzechLegalCacheController, :statistics)
      get("/stats/top-accessed", CzechLegalCacheController, :top_accessed)
      get("/stats/recently-accessed", CzechLegalCacheController, :recently_accessed)

      # Cache Management
      post("/management/evict-expired", CzechLegalCacheController, :evict_expired)
      post("/management/evict-stale", CzechLegalCacheController, :evict_stale)
      post("/management/auto-promote", CzechLegalCacheController, :auto_promote)
      post("/management/:id/promote", CzechLegalCacheController, :promote)
      post("/management/:id/refresh", CzechLegalCacheController, :refresh)
    end

    # AGENT REGISTRY API routes
    scope "/agents" do
      get("/", AgentRegistryController, :index)
      get("/stats", AgentRegistryController, :stats)
      get("/classifications", AgentRegistryController, :classifications)
      get("/health", AgentRegistryController, :health)
      get("/:id", AgentRegistryController, :show)
    end

    # NOTE: DUE DILIGENCE API routes for /investigations are defined earlier (line ~840-900)
    # This prevents duplicate route definitions

    # MODEL CONTEXT PROTOCOL (MCP) API routes - Claude Code introspection
    scope "/mcp" do
      # MCP Core API - refactored to MCPProtocolController
      get("/describe", MCPProtocolController, :describe)
      get("/state", MCPProtocolController, :state)
      get("/tools", MCPProtocolController, :tools)
      get("/tools/:name", MCPProtocolController, :tool_detail)
      post("/exec", MCPProtocolController, :exec)
      get("/events", MCPProtocolController, :events)
      post("/jsonrpc", MCPProtocolController, :jsonrpc)

      # Inter-instance communication endpoints - refactored to MCPPubSubController
      post("/handshake", MCPPubSubController, :handshake)
      post("/pub", MCPPubSubController, :pub)
      post("/sub", MCPPubSubController, :sub)
      post("/unsub", MCPPubSubController, :unsub)
      get("/resources", MCPPubSubController, :resources)

      # Blackboard endpoints - refactored to MCPBlackboardController
      post("/blackboard/put", MCPBlackboardController, :blackboard_put)
      get("/blackboard/get", MCPBlackboardController, :blackboard_get)
      post("/blackboard/query", MCPBlackboardController, :blackboard_query)

      # Agent endpoints - Specialized agent invocation - refactored to MCPAgentController
      post("/agent/invoke", MCPAgentController, :agent_invoke)
      get("/agent/list", MCPAgentController, :agent_list)
      get("/agent/get", MCPAgentController, :agent_get)

      # Chat endpoints - UI transparency - refactored to MCPChatController
      post("/chat/post", MCPChatController, :chat_post)

      # Diagnostic endpoints for healing system - refactored to MCPDiagnosticsController
      post("/diag/compile_scan", MCPDiagnosticsController, :compile_scan)
      post("/diag/credo_scan", MCPDiagnosticsController, :credo_scan)
      post("/diag/tests_run", MCPDiagnosticsController, :tests_run)
      get("/health", MCPDiagnosticsController, :health)
    end

    # MCP v1 scope removed — zero production callers, was exact duplicate of /api/mcp/*.
    # Use /mcp/* (dev/tooling) or /api/mcp/* (production API) instead.

    # AIAD API routes - AI-Assisted Development operations
    scope "/aiad", API do
      # Plan generation and validation
      post("/plan_from_conversation", AiadController, :plan_from_conversation)
      post("/validate_plan", AiadController, :validate_plan)
      get("/plans/:plan_id", AiadController, :get_plan)
      get("/health", AiadController, :health)
    end

    # SOCIETIES API routes - Agent society management
    scope "/societies" do
      get("/", SocietiesApiController, :index)
      post("/", SocietiesApiController, :create)
      get("/:id", SocietiesApiController, :show)
      put("/:id", SocietiesApiController, :update)
      delete("/:id", SocietiesApiController, :delete)

      # Society members
      get("/:id/members", SocietiesApiController, :list_members)
      post("/:id/members", SocietiesApiController, :add_member)
      delete("/:id/members/:agent_id", SocietiesApiController, :remove_member)

      # Society tasks and investigations
      get("/:id/tasks", SocietiesApiController, :list_tasks)
      post("/:id/investigations", SocietiesApiController, :start_investigation)
      get("/:id/investigations/:investigation_id", SocietiesApiController, :get_investigation)

      # Runtime management
      post("/:id/runtime/start", SocietiesApiController, :start_runtime)
      post("/:id/runtime/stop", SocietiesApiController, :stop_runtime)
      get("/:id/runtime/status", SocietiesApiController, :runtime_status)
    end

    # Block C - CI/CD Pipeline + Auto-rollback API routes
    scope "/admin/deploy" do
      get("/deployments", Admin.DeployController, :list_deployments)
      post("/deployments", Admin.DeployController, :create_deployment)
      put("/deployments/:deployment_id", Admin.DeployController, :update_deployment)
      post("/rollback", Admin.DeployController, :trigger_rollback)
      get("/status", Admin.DeployController, :get_pipeline_status)
    end

    # Audit Log Export API routes (Admin only)
    scope "/audit", API do
      get("/export", AuditController, :export)
    end

    # Intelligence Export API routes (Admin only) - Archer Supreme Intelligence Operations
    scope "/intel-export" do
      get("/", IntelExportController, :index)
      get("/:id", IntelExportController, :show)
      get("/:id/download", IntelExportController, :download)
      get("/:id/status", IntelExportController, :status)
      get("/:id/preview", IntelExportController, :preview)
      post("/", IntelExportController, :create)
      delete("/:id", IntelExportController, :delete)
    end

    # Block D - Documentation Health API routes
    scope "/docs" do
      get("/health", Docs.HealthController, :get_health_report)
      post("/health/validate", Docs.HealthController, :run_validation)
      get("/health/export", Docs.HealthController, :export_health_report)
    end

    # Health check endpoints for deployment validation
    get("/health/ready", Admin.DeployController, :get_health_ready)
  end

  # Stripe webhook endpoint (no authentication - Stripe signature verification)
  scope "/webhooks", PrismaticWeb do
    pipe_through(:api)

    post("/stripe", StripeWebhookController, :handle_webhook)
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
      pipe_through(:browser)

      live_dashboard("/dashboard", metrics: PrismaticWeb.Telemetry)
      forward("/mailbox", Plug.Swoosh.MailboxPreview)

      # Mirror - Diagnostic endpoints console (HTTP/SSE/WebSocket testing)
      live("/mirror", PrismaticWeb.MirrorLive, :index)

      # DevCode - Distributed code generation with RuntimeAdapter + Blackboard
      live("/code", PrismaticWeb.DevCodeLive, :index)

      # Developer Tools - Coverage, Docs, Tests, Benchmarks
      live_session :dev_tools,
        layout: {PrismaticWeb.Layouts, :app},
        on_mount: [PrismaticWeb.LocaleHook, {PrismaticWeb.LiveSessionHook, :dev_tools}] do
        live("/tools", PrismaticWeb.DevTools.DashboardLive, :index)

        # Documentation - SEO-friendly hierarchical routes
        live("/docs", IndexLive, :index)
        live("/docs/:app", IndexLive, :app)
        live("/docs/:app/:module", PrismaticWeb.DevTools.Docs.ModuleLive, :show)

        # Coverage (disabled - modules removed)
        # live "/coverage", PrismaticWeb.DevTools.Coverage.IndexLive, :index
        # live "/coverage/:app", PrismaticWeb.DevTools.Coverage.AppLive, :show
        # live "/coverage/:app/:module", PrismaticWeb.DevTools.Coverage.ModuleLive, :show

        # Tests
        live("/tests", PrismaticWeb.DevTools.Tests.IndexLive, :index)
        live("/tests/:app", PrismaticWeb.DevTools.Tests.IndexLive, :app)

        # Benchmarks
        live("/benchmarks", PrismaticWeb.DevTools.Benchmarks.IndexLive, :index)
        live("/benchmarks/:app", PrismaticWeb.DevTools.Benchmarks.IndexLive, :app)

        # Dashboard component stylebook (P1.2 — dashboard build plan)
        # Renders DashboardTheme tokens + new Phase 1 components in isolation
        # so designers can inspect them without booting a full dashboard.
        live("/dashboards/_preview", PrismaticWeb.Dashboards.PreviewLive, :index)

        # Prismatic Visual Runtime — dynamic widget substrate
        # /dev/prismatic-ui/runtime renders the WidgetRegistry-backed dashboard.
        # See PrismaticWeb.PrismaticUIRuntimeLive + Prismatic.PrismaticUI.*
        live("/prismatic-ui/runtime", PrismaticWeb.PrismaticUIRuntimeLive, :index)
      end
    end
  end

  # Catch-all route for unmatched paths (404)
  match(:*, "/*path", PrismaticWeb.ErrorController, :not_found)
end
