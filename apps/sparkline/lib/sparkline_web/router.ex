defmodule SparklineWeb.Router do
  @moduledoc """
  Router for Sparkline Web Application

  ## API Contract Enforcement

  **MANDATORY**: All API controllers MUST use OpenAPI specifications.

  ### Requirements for API Controllers:

  1. Use `OpenApiSpex.ControllerSpecs` in your controller
  2. Define `operation/2` for EVERY action
  3. Use schema modules for ALL request/response bodies
  4. NEVER use raw maps or `:map` for schemas
  5. Run contract tests after adding/modifying endpoints

  ### Example Controller Setup:

      defmodule MyApiController do
        use SparklineWeb, :controller
        use OpenApiSpex.ControllerSpecs  # REQUIRED

        alias SparklineWeb.Schemas.MyApi.{Request, Response, ErrorResponse}

        operation :create,
          summary: "Create resource",
          request_body: {"Resource data", "application/json", Request},
          responses: [
            ok: {"Resource created", "application/json", Response},
            unprocessable_entity: {"Validation failed", "application/json", ErrorResponse}
          ]

        def create(conn, params) do
          # Implementation
        end
      end

  ### Validation Commands:

      # Generate OpenAPI spec
      mix sparkline.openapi.generate

      # Run contract tests
      mix test test/sparkline_web/controllers/api/v1/*_contract_test.exs

      # View Swagger UI (in dev)
      http://localhost:4000/api/swaggerui

  ### Pre-commit Hook:

  The `.githooks/pre-commit-api-contract` hook enforces these rules automatically.
  Install with: `git config core.hooksPath .githooks`

  **VIOLATIONS WILL BLOCK COMMITS AND CI/CD PIPELINES**
  """

  use SparklineWeb, :router
  import Plug.Conn

  pipeline :api_spec do
    plug OpenApiSpex.Plug.PutApiSpec, module: SparklineWeb.ApiSpec
  end

  pipeline :swagger_ui_auth do
    plug SparklineWeb.Plugs.SwaggerBasicAuth
  end

  # Dedicated pipeline for Swagger UI that accepts HTML and fetches session
  pipeline :swagger_ui do
    # Accept HTML for UI, JSON for API calls
    plug :accepts, ["html", "json"]
    # Required for SwaggerBasicAuth
    plug :fetch_session
    plug :api_spec
    # SwaggerBasicAuth is applied via :swagger_ui_auth pipeline, not here
  end

  # Admin pipeline for business dashboard - Basic Auth + minimal browser support for LiveView
  pipeline :admin do
    plug :accepts, ["html"]
    plug :fetch_session
    plug SparklineWeb.Plugs.SwaggerBasicAuth
    plug :fetch_live_flash
    plug :put_root_layout, html: {SparklineWeb.Layouts, :admin}
    plug :put_secure_browser_headers
  end

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {SparklineWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
    plug :fetch_current_user
  end

  pipeline :require_authenticated_user do
    plug :ensure_authenticated
  end

  defp fetch_current_user(conn, _opts) do
    if user_token = get_session(conn, :user_token) do
      user = Sparkline.Auth.get_user_by_session_token(user_token)
      assign(conn, :current_user, user)
    else
      assign(conn, :current_user, nil)
    end
  end

  defp ensure_authenticated(conn, _opts) do
    if conn.assigns[:current_user] do
      conn
    else
      conn
      |> put_flash(:error, "You must be logged in to access this page")
      |> redirect(to: "/auth/log-in")
      |> halt()
    end
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  # Pipeline for endpoints that accept both HTML and JSON (like email confirmation)
  pipeline :api_or_browser do
    plug :accepts, ["html", "json"]
  end

  pipeline :api_auth do
    # In staging, check for test auth first before normal auth
    plug SparklineWeb.Plugs.StagingTestAuth
    plug SparklineWeb.Plugs.ApiAuth
  end

  pipeline :webhook do
    plug :accepts, ["json"]
    plug SparklineWeb.Plugs.CaptureRawBody
  end

  pipeline :jwt_auth do
    plug SparklineWeb.Plugs.JwtAuthWithCORS
  end

  # JWT auth with workspace loading for billing/workspace operations
  pipeline :jwt_auth_with_workspace do
    plug SparklineWeb.Plugs.JwtAuthWithCORS
    plug SparklineWeb.Plugs.LoadWorkspaceWithCORS
  end

  pipeline :security do
    plug SparklineWeb.Plugs.RateLimiterPlug
    plug SparklineWeb.Plugs.RequestValidator
    plug SparklineWeb.Plugs.AuditLogger
  end

  # API security pipeline without RequestValidator (which consumes request body)
  # This is necessary for API endpoints that need to read the body in controllers
  pipeline :api_security do
    plug SparklineWeb.Plugs.RateLimiterPlug
    plug SparklineWeb.Plugs.AuditLogger
  end

  # Health check endpoints (no auth required)
  scope "/health", SparklineWeb do
    pipe_through :api

    get "/", HealthController, :health
    get "/ready", HealthController, :ready
    get "/live", HealthController, :liveness
    get "/metrics", HealthController, :metrics
    get "/version", HealthController, :version
  end

  # Version discovery endpoints (no auth required)
  scope "/api/sparkline", SparklineWeb do
    pipe_through :api

    get "/versions", VersionController, :versions
    get "/versions/:version", VersionController, :show
    get "/versions/:from/migrate/:to", VersionController, :migration
  end

  # Webhook endpoints (no auth, signature verification in controller)
  scope "/webhooks", SparklineWeb do
    pipe_through :webhook

    post "/dodo", WebhookController, :dodo
    post "/aiad", WebhookController, :aiad
    get "/health", WebhookController, :health

    # TEMPORARY: Test endpoint to verify Dodo configuration (REMOVE AFTER TESTING)
    get "/test-dodo-config", Api.V1.DodoTestController, :test_config
  end

  # Billing webhook endpoints
  scope "/api/v1/billing/webhooks", SparklineWeb.Api.V1 do
    pipe_through :webhook

    post "/dodo", BillingController, :process_dodo_webhook
  end

  # Credits webhook endpoints
  scope "/api/v1/credits/webhooks", SparklineWeb.Api.V1 do
    pipe_through :webhook

    post "/credits", CreditsController, :webhook
  end

  scope "/", SparklineWeb do
    pipe_through :browser

    # Landing page (classic controller, no LiveView)
    get "/", PageController, :landing
    get "/elegant", PageController, :landing_elegant

    # Test route for development (NO AUTH - REMOVE IN PRODUCTION)
    # WARNING: Test routes - protected by dev-only guards, not accessible in production
    get "/test", TestAppController, :index
    post "/test/analyze", TestAppController, :analyze
    post "/test/clear", TestAppController, :clear

    # Authentication pages (no auth required)
    scope "/auth" do
      live "/sign-up", Auth.SignUpLive, :index
      live "/log-in", Auth.LogInLive, :index
      post "/register", UserSessionController, :register
      post "/session", UserSessionController, :create
      delete "/session", UserSessionController, :delete
    end

    # App pages (authentication required)
    scope "/app" do
      pipe_through :require_authenticated_user

      # Classic controller routes (non-LiveView)
      get "/", AppHomeController, :index
      post "/analyze", AppAnalyzeController, :analyze
      post "/clear", AppHomeController, :clear

      # UI-based analysis with file upload
      get "/ui", UIAppController, :index
      post "/ui/analyze", UIAppController, :analyze
      post "/ui/clear", UIAppController, :clear

      live_session :authenticated,
        on_mount: [{SparklineWeb.UserAuth, :ensure_authenticated}] do
        live "/usage", App.UsageLive, :index
        live "/subscription", App.SubscriptionLive, :index
        live "/settings", App.SettingsLive, :index
        live "/business-dashboard", App.BusinessDashboardLive, :index

        # Perimeter Security
        live "/perimeter/risk-scorecard", PerimeterLive.RiskScorecard, :index
        live "/perimeter/risk-scorecard/:domain", PerimeterLive.RiskScorecard, :show

        # Continuous Monitoring Dashboard
        live "/perimeter/monitoring", PerimeterLive.MonitoringDashboard, :index
        live "/perimeter/changes", PerimeterLive.ChangeAnalysis, :index
        live "/perimeter/changes/:domain", PerimeterLive.ChangeAnalysis, :show
        live "/perimeter/alerts", PerimeterLive.AlertManager, :index
      end
    end

    # Legacy routes (keeping for compatibility)
    get "/legacy", PageController, :home
    live "/vision", VisionUploadLive, :index
    live "/vision/demo", VisionDemoLive, :index
  end

  # OpenAPI documentation endpoints
  scope "/api" do
    pipe_through [:api, :api_spec, SparklineWeb.Plugs.DynamicApiSpec]

    # OpenAPI spec endpoint (no auth - publicly accessible)
    get "/openapi", OpenApiSpex.Plug.RenderSpec, []
  end

  # Swagger UI endpoint (protected with basic auth in production)
  scope "/api" do
    pipe_through [
      # Use dedicated pipeline that accepts HTML and fetches session
      :swagger_ui,
      # Basic Auth protection
      :swagger_ui_auth,
      SparklineWeb.Plugs.DynamicApiSpec
    ]

    get "/swaggerui", SparklineWeb.SwaggerUIController, :index
  end

  # Admin Business Dashboard (protected with basic auth like SwaggerUI)
  scope "/admin", SparklineWeb do
    pipe_through :admin

    live "/business-dashboard", App.BusinessDashboardLive, :index
  end

  # STAGING-ONLY DEBUG ENDPOINTS (E2E verification)
  # Protected with Basic Auth + STAGING_ENV gate
  scope "/debug", SparklineWeb do
    pipe_through [
      :api,
      # Reuse Basic Auth from Swagger
      :swagger_ui_auth
    ]

    get "/health", StagingDebugController, :debug_health
    get "/workspace/:workspace_id/credits", StagingDebugController, :workspace_balance_debug
    get "/workspace/:workspace_id/transactions", StagingDebugController, :credit_ledger_debug
    # ALPHA SQUAD: Fair Billing verification endpoint
    get "/workspace/:workspace_id/fair_billing", StagingDebugController, :fair_billing_status
  end

  # =========================================================================
  # Sparkline API v1 - FROZEN as of v1.0.0
  # =========================================================================
  # CRITICAL: This API is contract-protected. Any breaking changes MUST
  # result in a new version (v2). See docs/api-versioning.md for policy.

  scope "/api/sparkline/v1", SparklineWeb do
    pipe_through [:api, :api_spec, :api_auth]

    post "/analyze", SparklineAnalyzeController, :analyze

    # Email testing endpoint
    post "/test-email", EmailTestController, :send_test
  end

  # Future v2 support (when breaking changes are needed)
  # scope "/api/sparkline/v2", SparklineWeb.Api.V2 do
  #   pipe_through [:api, :api_spec]
  #   # New v2 endpoints here
  # end

  # API endpoints - Public
  scope "/api/v1", SparklineWeb.Api.V1, as: :api_v1 do
    pipe_through [:api, :api_security]

    # Authentication endpoints (no auth required)
    scope "/auth" do
      post "/register", AuthController, :register
      post "/login", AuthController, :login
      post "/refresh", AuthController, :refresh
      post "/forgot_password", AuthController, :forgot_password
      post "/reset_password", AuthController, :reset_password
      post "/request_confirmation", AuthController, :request_confirmation
    end

    # Staging-only endpoints (protected by environment check)
    get "/staging/mint_token", StagingMintController, :mint_token
  end

  # Email confirmation endpoint that accepts both HTML and JSON
  scope "/api/v1/auth", SparklineWeb.Api.V1 do
    pipe_through [:api_or_browser, :api_security]

    get "/confirm", AuthController, :confirm_email
  end

  # Authenticated endpoints with JWT (no workspace needed)
  scope "/api/v1", SparklineWeb.Api.V1, as: :api_v1 do
    pipe_through [:api, :api_spec, :api_security, :jwt_auth]

    # Auth endpoints requiring authentication
    post "/auth/logout", AuthController, :logout

    # User profile management (no workspace needed)
    get "/me", UserController, :me
    put "/me", UserController, :update
    put "/me/password", UserController, :change_password
    delete "/me", UserController, :delete

    # JWT-based analysis endpoints (frontend-friendly, no API key handling required)
    post "/analyze_jwt", AnalysisController, :create_jwt
    post "/analyze_jwt_dual", AnalysisController, :create_jwt_dual
    get "/analyze_jwt_dual/history", AnalysisController, :dual_history
    get "/jwt_analyses/:id", AnalysisController, :show_jwt
  end

  # Authenticated endpoints with JWT + Workspace context
  scope "/api/v1", SparklineWeb.Api.V1, as: :api_v1 do
    pipe_through [:api, :api_spec, :api_security, :jwt_auth_with_workspace]

    # Simplified API key provisioning for Lovable integration
    post "/sparkline_api_key", SparklineApiKeyController, :provision

    # Workspace management
    resources "/workspaces", WorkspaceController do
      resources "/members", WorkspaceMemberController
      resources "/api_keys", ApiKeyController
    end

    # Credits management (requires workspace context) - JWT endpoints
    scope "/credits" do
      get "/packages", CreditsController, :packages
      get "/balance", CreditsController, :balance
      # User purchase endpoint (moved from API key auth)
      post "/purchase", CreditsController, :purchase
    end

    # Billing management (requires workspace context) - JWT endpoints
    scope "/billing" do
      get "/subscription", BillingController, :subscription
      put "/subscription", BillingController, :update_subscription
      delete "/subscription", BillingController, :cancel_subscription
      get "/usage", BillingController, :usage
      get "/purchases", BillingController, :purchases
      get "/quota/:event_type", BillingController, :check_quota
      get "/invoices", BillingController, :invoices
      get "/invoices/:id", BillingController, :invoice
      get "/reconciliation", BillingController, :reconciliation_report

      # User checkout endpoint (moved from API key auth)
      post "/checkout", BillingController, :create_checkout_session

      # Payment methods
      get "/payment_methods", BillingController, :payment_methods
      post "/payment_methods", BillingController, :add_payment_method
      delete "/payment_methods/:id", BillingController, :remove_payment_method
      put "/payment_methods/:id/default", BillingController, :set_default_payment_method

      # Portal (JWT auth for customer portal)
      post "/portal", BillingController, :create_portal_session
      get "/plans", BillingController, :plans
    end

    # Analysis history endpoints (JWT auth with workspace context)
    get "/history", AnalysisHistoryController, :index
    delete "/history/:id", AnalysisHistoryController, :delete
  end

  # Authenticated API endpoints
  scope "/api/v1", SparklineWeb.Api.V1, as: :api_v1 do
    pipe_through [:api, :api_spec, :api_auth]

    # Main analysis endpoint
    post "/analyze", AnalysisController, :create

    # Analysis management
    resources "/analyses", AnalysisController, only: [:index, :delete] do
      post "/retry", AnalysisController, :retry, as: :retry
    end

    # Analysis statistics
    get "/analyses/stats", AnalysisController, :stats

    # Future endpoints (pending implementation)
    # resources "/workspaces", WorkspaceController
    # get "/usage", UsageController, :index
    # get "/billing/subscription", BillingController, :subscription
  end

  # Enable LiveDashboard and Swoosh mailbox preview in development
  if Application.compile_env(:sparkline, :dev_routes) do
    # If you want to use the LiveDashboard in production, you should put
    # it behind authentication and allow only admins to access it.
    # If your application does not have an admins-only section yet,
    # you can use Plug.BasicAuth to set up some basic authentication
    # as long as you are also using SSL (which you should anyway).
    import Phoenix.LiveDashboard.Router

    scope "/dev", SparklineWeb do
      pipe_through :browser

      live_dashboard "/dashboard", metrics: SparklineWeb.Telemetry

      # Sparkline Test Console - DEV ONLY
      # Controller-based interface (no LiveView) for simple click-only testing
      # Protection is enforced by the controller itself (DevSparklineConsoleController.enforce_dev_gates/2)
      get "/sparkline_console", DevSparklineConsoleController, :index
      post "/sparkline_console/register", DevSparklineConsoleController, :register
      post "/sparkline_console/login", DevSparklineConsoleController, :login
      post "/sparkline_console/logout", DevSparklineConsoleController, :logout
      post "/sparkline_console/grant_100", DevSparklineConsoleController, :grant_100
      post "/sparkline_console/analyze", DevSparklineConsoleController, :analyze

      # UI Playground Routes - DEV ONLY
      # Pure HEEx templates with Prismatic UI components for layout/spacing tuning
      # NO authentication, NO database calls, hardcoded mock data only
      get "/ui/landing", DevUIController, :landing
      get "/ui/landing-alt", DevUIController, :landing_alt
      get "/ui/auth", DevUIController, :auth
      get "/ui/app", DevUIController, :app
      get "/ui/analyze", DevUIController, :analyze
      get "/ui/components", DevUIController, :components
    end

    # Risk Scorecard Test Page - DEV ONLY
    get "/dev/perimeter-test", SparklineWeb.PerimeterTestController, :index

    # Development API endpoints for Swagger UI testing
    scope "/api/v1/dev", SparklineWeb.Api.V1 do
      pipe_through [:api, :api_spec]

      # Token retrieval endpoints for testing auth flows
      get "/confirmation_token", DevController, :get_confirmation_token
      get "/reset_token", DevController, :get_reset_token

      # JWT token generation for staging testing (STAGING_ENV only)
      get "/jwt_token", DevController, :get_test_jwt
    end

    # Development billing sandbox endpoints for Swagger UI testing
    scope "/api/v1/dev/billing", SparklineWeb.Api.V1.Dev do
      pipe_through [:api, :api_spec]

      get "/test_cards", BillingSandboxController, :test_cards
      post "/simulate_payment", BillingSandboxController, :simulate_payment
      post "/generate_invoice", BillingSandboxController, :generate_invoice
      post "/simulate_usage", BillingSandboxController, :simulate_usage
      post "/reset_subscription", BillingSandboxController, :reset_subscription
    end

    # Development credit granting endpoint for Swagger UI testing (JWT auth required)
    # CRITICAL: This endpoint is ONLY available in dev/staging environments
    # Production access is blocked at multiple levels for safety
    if Application.compile_env(:sparkline, :environment, :dev) in [:dev, :staging, :test] do
      scope "/api/v1/dev/credits", SparklineWeb.Api.V1.Dev do
        pipe_through [:api, :api_spec, :jwt_auth_with_workspace]

        post "/grant", CreditsController, :grant
      end
    end

    # Mailbox Preview needs to be in separate scope without the SparklineWeb alias
    scope "/dev" do
      pipe_through :browser
      forward "/mailbox", Plug.Swoosh.MailboxPreview
    end
  end
end
