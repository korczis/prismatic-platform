defmodule PrismaticWeb.E2E.RouterE2ETest do
  use PrismaticWeb.ConnCase, async: false
  use Wallaby.Feature

  import Phoenix.LiveViewTest
  import Wallaby.Query, only: [css: 1, css: 2]

  @moduletag :e2e

  describe "E2E Tests for All Routes in Router.ex" do
    setup %{session: session} do
      # Create test user for authenticated routes
      user = %{
        id: 1,
        email: "test@example.com",
        role: "admin",
        active: true
      }

      {:ok, session: session, user: user}
    end

    # ==========================================
    # PUBLIC LANDING PAGES (browser pipeline)
    # ==========================================

    feature "GET / - Home page loads correctly", %{session: session} do
      session
      |> visit("/")
      |> assert_has(css("body"))
      |> assert_has(css("[data-test='home-page']", text: "Prismatic"))
    end

    feature "GET /catch - Catch page loads", %{session: session} do
      session
      |> visit("/catch")
      |> assert_has(css("body"))
    end

    feature "GET /contact - Contact page loads", %{session: session} do
      session
      |> visit("/contact")
      |> assert_has(css("body"))
    end

    feature "GET /landing-enhanced - Enhanced landing page", %{session: session} do
      session
      |> visit("/landing-enhanced")
      |> assert_has(css("body"))
    end

    feature "GET /osint-dossier - OSINT Dossier landing", %{session: session} do
      session
      |> visit("/osint-dossier")
      |> assert_has(css("body"))
    end

    feature "GET /corporate-dd - Corporate DD landing", %{session: session} do
      session
      |> visit("/corporate-dd")
      |> assert_has(css("body"))
    end

    feature "GET /hr-screening - HR Screening landing", %{session: session} do
      session
      |> visit("/hr-screening")
      |> assert_has(css("body"))
    end

    feature "GET /app - Investigation Dashboard", %{session: session} do
      session
      |> visit("/app")
      |> assert_has(css("body"))
    end

    feature "GET /revenue-dashboard - Revenue Dashboard", %{session: session} do
      session
      |> visit("/revenue-dashboard")
      |> assert_has(css("body"))
    end

    feature "GET /cer - CER Public Dashboard", %{session: session} do
      session
      |> visit("/cer")
      |> assert_has(css("body"))
    end

    feature "GET /investigate - Golden Path Investigation", %{session: session} do
      session
      |> visit("/investigate")
      |> assert_has(css("body"))
    end

    # ==========================================
    # PUBLIC OSINT DEMO (secure_browser)
    # ==========================================

    feature "GET /osint/public/email - Public OSINT Email", %{session: session} do
      session
      |> visit("/osint/public/email")
      |> assert_has(css("body"))
    end

    feature "GET /osint/public/email/:email - Email investigation", %{session: session} do
      session
      |> visit("/osint/public/email/test@example.com")
      |> assert_has(css("body"))
    end

    feature "GET /osint/demo - Public OSINT Demo", %{session: session} do
      session
      |> visit("/osint/demo")
      |> assert_has(css("body"))
    end

    # ==========================================
    # AUTHENTICATION ROUTES (secure_browser)
    # ==========================================

    feature "GET /users/register - User registration", %{session: session} do
      session
      |> visit("/users/register")
      |> assert_has(css("body"))
      |> assert_has(css("form"))
    end

    feature "GET /users/log_in - User login", %{session: session} do
      session
      |> visit("/users/log_in")
      |> assert_has(css("body"))
      |> assert_has(css("form"))
    end

    feature "GET /login - Login page (backward compatibility)", %{session: session} do
      session
      |> visit("/login")
      |> assert_has(css("body"))
      |> assert_has(css("form"))
    end

    feature "GET /auth/mfa/verify - MFA verification", %{session: session} do
      session
      |> visit("/auth/mfa/verify")
      |> assert_has(css("body"))
    end

    # ==========================================
    # HEALTH & MONITORING
    # ==========================================

    feature "GET /health - Health check endpoint", %{session: session} do
      # This is typically a JSON endpoint, but test it loads
      session
      |> visit("/health")
      |> assert_has(css("body"))
    end

    feature "GET /health.json - Health JSON endpoint", %{session: session} do
      session
      |> visit("/health.json")
      |> assert_has(css("body"))
    end

    feature "GET /metrics - Metrics endpoint", %{session: session} do
      session
      |> visit("/metrics")
      |> assert_has(css("body"))
    end

    # ==========================================
    # ADDITIONAL PUBLIC ROUTES (Tasks 11-26)
    # ==========================================

    # Additional public routes from browser pipeline
    feature "GET /_todo/not-implemented - Not implemented page", %{session: session} do
      session
      |> visit("/_todo/not-implemented")
      |> assert_has(css("body"))
    end

    # Health endpoints
    feature "GET /health/deep - Deep health check", %{session: session} do
      session
      |> visit("/health/deep")
      |> assert_has(css("body"))
    end

    feature "GET /ready - Readiness endpoint", %{session: session} do
      session
      |> visit("/ready")
      |> assert_has(css("body"))
    end

    feature "GET /live - Liveness endpoint", %{session: session} do
      session
      |> visit("/live")
      |> assert_has(css("body"))
    end

    # ==========================================
    # AUTHENTICATED LIVEVIEW ROUTES (Tasks 27-50)
    # ==========================================

    feature "GET /observability - Observability dashboard", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/observability")
      |> assert_has(css("body"))
      |> assert_has(css("[data-test='observability-dashboard']"))
    end

    feature "GET /telemetry/dashboard - Telemetry dashboard", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/telemetry/dashboard")
      |> assert_has(css("body"))
      |> assert_has(css("[data-test='telemetry-dashboard']"))
    end

    feature "GET /telemetry/metrics - Telemetry metrics", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/telemetry/metrics")
      |> assert_has(css("body"))
    end

    feature "GET /mycelial/dashboard - Mycelial dashboard", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/mycelial/dashboard")
      |> assert_has(css("body"))
    end

    feature "GET /mycelial/network - Mycelial network", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/mycelial/network")
      |> assert_has(css("body"))
    end

    feature "GET /mycelial/bridge - Mycelial bridge dashboard", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/mycelial/bridge")
      |> assert_has(css("body"))
    end

    feature "GET /orchestrator/dashboard - Orchestrator dashboard", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/orchestrator/dashboard")
      |> assert_has(css("body"))
    end

    feature "GET /queue/dashboard - Prompt queue dashboard", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/queue/dashboard")
      |> assert_has(css("body"))
    end

    feature "GET /docs/health - Health documentation", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/docs/health")
      |> assert_has(css("body"))
    end

    feature "GET /system-health-panel - System health panel", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/system-health-panel")
      |> assert_has(css("body"))
    end

    feature "GET /health-dashboard - Health dashboard", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/health-dashboard")
      |> assert_has(css("body"))
    end

    feature "GET /old-landing - Old landing page", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/old-landing")
      |> assert_has(css("body"))
    end

    feature "GET /singularity - Singularity page", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/singularity")
      |> assert_has(css("body"))
    end

    feature "GET /dashboard - Main dashboard", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/dashboard")
      |> assert_has(css("body"))
      |> assert_has(css("[data-test='dashboard']"))
    end

    feature "GET /intelligence - Intelligence dashboard", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/intelligence")
      |> assert_has(css("body"))
    end

    feature "GET /investigation-pipeline - Investigation pipeline", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/investigation-pipeline")
      |> assert_has(css("body"))
    end

    feature "GET /analytics/dashboard - Analytics dashboard", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/analytics/dashboard")
      |> assert_has(css("body"))
    end

    feature "GET /analytics/golden-path - Golden path analytics", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/analytics/golden-path")
      |> assert_has(css("body"))
    end

    feature "GET /cer/dashboard - CER dashboard", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/cer/dashboard")
      |> assert_has(css("body"))
    end

    feature "GET /customer-discovery - Customer discovery", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/customer-discovery")
      |> assert_has(css("body"))
    end

    feature "GET /billing - Billing dashboard", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/billing")
      |> assert_has(css("body"))
    end

    feature "GET /billing/analytics - Billing analytics", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/billing/analytics")
      |> assert_has(css("body"))
    end

    feature "GET /billing/success - Billing success", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/billing/success")
      |> assert_has(css("body"))
    end

    feature "GET /pricing - Pricing page", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/pricing")
      |> assert_has(css("body"))
    end

    feature "GET /voice-test - Voice test", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/voice-test")
      |> assert_has(css("body"))
    end

    feature "GET /chat - LLM IRC demo", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/chat")
      |> assert_has(css("body"))
    end

    feature "GET /demo-run - Demo run", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/demo-run")
      |> assert_has(css("body"))
    end

    feature "GET /demo/end-to-end - End-to-end demo", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/demo/end-to-end")
      |> assert_has(css("body"))
    end

    # ==========================================
    # BLACKBOARD ROUTES (Tasks 51-65)
    # ==========================================

    feature "GET /blackboard - Blackboard main", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/blackboard")
      |> assert_has(css("body"))
    end

    feature "GET /blackboard/frames - Blackboard frames", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/blackboard/frames")
      |> assert_has(css("body"))
    end

    feature "GET /blackboard/docs - Blackboard documentation", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/blackboard/docs")
      |> assert_has(css("body"))
    end

    feature "GET /blackboard/knowledge_sources - Knowledge sources", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/blackboard/knowledge_sources")
      |> assert_has(css("body"))
    end

    feature "GET /blackboard/activations - Blackboard activations", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/blackboard/activations")
      |> assert_has(css("body"))
    end

    feature "GET /blackboard/performance - Blackboard performance", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/blackboard/performance")
      |> assert_has(css("body"))
    end

    feature "GET /blackboard/playground - Blackboard playground", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/blackboard/playground")
      |> assert_has(css("body"))
    end

    # ==========================================
    # LLM & PROMPT ROUTES (Tasks 66-80)
    # ==========================================

    feature "GET /llm - LLM prompt library", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/llm")
      |> assert_has(css("body"))
    end

    feature "GET /llm/dashboard - LLM dashboard", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/llm/dashboard")
      |> assert_has(css("body"))
    end

    feature "GET /llm/models - LLM models", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/llm/models")
      |> assert_has(css("body"))
    end

    feature "GET /llm/control - LLM routing control", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/llm/control")
      |> assert_has(css("body"))
    end

    feature "GET /llm/prompts - LLM prompts", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/llm/prompts")
      |> assert_has(css("body"))
    end

    feature "GET /llm/manager - Prompt manager", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/llm/manager")
      |> assert_has(css("body"))
    end

    feature "GET /llm/hub - LLM hub", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/llm/hub")
      |> assert_has(css("body"))
    end

    feature "GET /prompt-ide - Prompt IDE", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/prompt-ide")
      |> assert_has(css("body"))
    end

    feature "GET /prompts - Prompt library", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/prompts")
      |> assert_has(css("body"))
    end

    feature "GET /prompts/new - New prompt", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/prompts/new")
      |> assert_has(css("body"))
    end

    # ==========================================
    # SYSTEM & ADAPTER ROUTES (Tasks 81-95)
    # ==========================================

    feature "GET /adapters - Adapters overview", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/adapters")
      |> assert_has(css("body"))
    end

    feature "GET /adapters/new - New adapter", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/adapters/new")
      |> assert_has(css("body"))
    end

    feature "GET /adapters/status - Adapter status", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/adapters/status")
      |> assert_has(css("body"))
    end

    feature "GET /adapters/health - Adapter health", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/adapters/health")
      |> assert_has(css("body"))
    end

    feature "GET /system/cpu - System CPU", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/system/cpu")
      |> assert_has(css("body"))
    end

    feature "GET /system/memory - System memory", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/system/memory")
      |> assert_has(css("body"))
    end

    feature "GET /system/storage - System storage", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/system/storage")
      |> assert_has(css("body"))
    end

    feature "GET /system/chaos - System chaos dashboard", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/system/chaos")
      |> assert_has(css("body"))
    end

    feature "GET /migrations - Migrations", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/migrations")
      |> assert_has(css("body"))
    end

    # ==========================================
    # INVESTIGATION ROUTES (Tasks 96-110)
    # ==========================================

    feature "GET /investigations - Investigations list", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/investigations")
      |> assert_has(css("body"))
    end

    feature "GET /investigations/cases - Investigation cases", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/investigations/cases")
      |> assert_has(css("body"))
    end

    feature "GET /investigations/console - Investigation console", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/investigations/console")
      |> assert_has(css("body"))
    end

    feature "GET /investigations/runs - Investigation runs", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/investigations/runs")
      |> assert_has(css("body"))
    end

    # ==========================================
    # ADMIN ROUTES (Tasks 111-125)
    # ==========================================

    feature "GET /admin - Admin unified console", %{session: session, user: user} do
      session
      |> authenticate_admin_user(user)
      |> visit("/admin")
      |> assert_has(css("body"))
    end

    feature "GET /admin/console - Admin console", %{session: session, user: user} do
      session
      |> authenticate_admin_user(user)
      |> visit("/admin/console")
      |> assert_has(css("body"))
    end

    feature "GET /admin/deploy - Admin deploy", %{session: session, user: user} do
      session
      |> authenticate_admin_user(user)
      |> visit("/admin/deploy")
      |> assert_has(css("body"))
    end

    feature "GET /admin/traits - Admin traits", %{session: session, user: user} do
      session
      |> authenticate_admin_user(user)
      |> visit("/admin/traits")
      |> assert_has(css("body"))
    end

    feature "GET /admin/modalities - Admin modalities", %{session: session, user: user} do
      session
      |> authenticate_admin_user(user)
      |> visit("/admin/modalities")
      |> assert_has(css("body"))
    end

    feature "GET /admin/quality-gates - Admin quality gates", %{session: session, user: user} do
      session
      |> authenticate_admin_user(user)
      |> visit("/admin/quality-gates")
      |> assert_has(css("body"))
    end

    feature "GET /admin/hygiene - Admin hygiene", %{session: session, user: user} do
      session
      |> authenticate_admin_user(user)
      |> visit("/admin/hygiene")
      |> assert_has(css("body"))
    end

    feature "GET /admin/rollout - Admin rollout", %{session: session, user: user} do
      session
      |> authenticate_admin_user(user)
      |> visit("/admin/rollout")
      |> assert_has(css("body"))
    end

    feature "GET /admin/chaos - Admin chaos", %{session: session, user: user} do
      session
      |> authenticate_admin_user(user)
      |> visit("/admin/chaos")
      |> assert_has(css("body"))
    end

    feature "GET /admin/observability - Admin observability", %{session: session, user: user} do
      session
      |> authenticate_admin_user(user)
      |> visit("/admin/observability")
      |> assert_has(css("body"))
    end

    # ==========================================
    # API HEALTH ROUTES (Tasks 126-140)
    # ==========================================

    test "GET /api/health - API health check" do
      conn = build_conn()
      conn = get(conn, "/api/health")
      assert json_response(conn, 200)
    end

    test "GET /api/metrics - API metrics" do
      conn = build_conn()
      conn = get(conn, "/api/metrics")
      assert json_response(conn, 200)
    end

    test "GET /mcp/describe - MCP describe" do
      conn = build_conn()
      conn = get(conn, "/mcp/describe")
      assert json_response(conn, 200)
    end

    test "GET /mcp/state - MCP state" do
      conn = build_conn()
      conn = get(conn, "/mcp/state")
      assert json_response(conn, 200)
    end

    test "GET /mcp/tools - MCP tools" do
      conn = build_conn()
      conn = get(conn, "/mcp/tools")
      assert json_response(conn, 200)
    end

    # ==========================================
    # API POST ROUTES (Tasks 141-160)
    # ==========================================

    test "POST /investigate/export/pdf - Export investigation PDF" do
      conn = build_conn()
      |> put_req_header("x-api-key", "test-api-key")

      conn = post(conn, "/investigate/export/pdf", %{
        target: "test@example.com",
        format: "pdf"
      })

      assert json_response(conn, 200)
    end

    test "POST /users/log_in - User login API" do
      conn = build_conn()
      conn = post(conn, "/users/log_in", %{
        email: "test@example.com",
        password: "password123"
      })
      assert response(conn, 302) # Redirect after login
    end

    test "DELETE /logout - User logout" do
      conn = build_conn()
      conn = delete(conn, "/logout")
      assert response(conn, 302) # Redirect after logout
    end

    test "POST /mcp/exec - MCP execution" do
      conn = build_conn()
      |> put_req_header("x-api-key", "test-api-key")

      conn = post(conn, "/mcp/exec", %{
        tool: "test_tool",
        arguments: %{}
      })

      assert json_response(conn, 200)
    end

    test "POST /api/auth/login - API authentication" do
      conn = build_conn()
      conn = post(conn, "/api/auth/login", %{
        email: "test@example.com",
        password: "password123"
      })
      assert json_response(conn, 200)
    end

    test "POST /mcp/blackboard/put - MCP blackboard put" do
      conn = build_conn()
      |> put_req_header("x-api-key", "test-api-key")

      conn = post(conn, "/mcp/blackboard/put", %{
        key: "test_key",
        value: "test_value"
      })

      assert json_response(conn, 200)
    end

    test "POST /mcp/blackboard/query - MCP blackboard query" do
      conn = build_conn()
      |> put_req_header("x-api-key", "test-api-key")

      conn = post(conn, "/mcp/blackboard/query", %{
        query: "test_query"
      })

      assert json_response(conn, 200)
    end

    # ==========================================
    # WEBHOOK ROUTES (Tasks 161-170)
    # ==========================================

    test "POST /webhooks/billing/stripe - Stripe webhook" do
      conn = build_conn()
      |> put_req_header("stripe-signature", "test-signature")

      conn = post(conn, "/webhooks/billing/stripe", %{
        type: "payment_intent.succeeded",
        data: %{object: %{id: "pi_test"}}
      })

      assert response(conn, 200)
    end

    # ==========================================
    # INVESTIGATION ROUTES (Tasks 171-190)
    # ==========================================

    feature "GET /kernel - Kernel overview", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/kernel")
      |> assert_has(css("body"))
    end

    feature "GET /kernel/overview - Kernel overview detailed", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/kernel/overview")
      |> assert_has(css("body"))
    end

    feature "GET /kernel/blackboard - Kernel blackboard", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/kernel/blackboard")
      |> assert_has(css("body"))
    end

    feature "GET /kernel/agents - Kernel agents", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/kernel/agents")
      |> assert_has(css("body"))
    end

    feature "GET /kernel/llm - Kernel LLM", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/kernel/llm")
      |> assert_has(css("body"))
    end

    feature "GET /kernel/llm/comparison - LLM comparison", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/kernel/llm/comparison")
      |> assert_has(css("body"))
    end

    feature "GET /kernel/system - Kernel system", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/kernel/system")
      |> assert_has(css("body"))
    end

    feature "GET /kernel/routes - Routes diagnostics", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/kernel/routes")
      |> assert_has(css("body"))
    end

    feature "GET /kernel/operations - Kernel operations", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/kernel/operations")
      |> assert_has(css("body"))
    end

    feature "GET /kernel/diagnostics - Kernel diagnostics", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/kernel/diagnostics")
      |> assert_has(css("body"))
    end

    feature "GET /kernel/adr - Kernel ADR", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/kernel/adr")
      |> assert_has(css("body"))
    end

    feature "GET /kernel/settings - Kernel settings", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/kernel/settings")
      |> assert_has(css("body"))
    end

    feature "GET /kernel/ai-platform - Kernel AI platform", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/kernel/ai-platform")
      |> assert_has(css("body"))
    end

    feature "GET /biological-systems - Biological systems", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/biological-systems")
      |> assert_has(css("body"))
    end

    feature "GET /workflows/monitor - Workflow monitor", %{session: session, user: user} do
      session
      |> authenticate_user(user)
      |> visit("/workflows/monitor")
      |> assert_has(css("body"))
    end
  end

  # Helper function to authenticate a regular user via session
  defp authenticate_user(session, user) do
    session
    |> visit("/users/log_in")
    |> fill_in(css("input[name='email']"), with: user.email)
    |> fill_in(css("input[name='password']"), with: "password123")
    |> click(css("button[type='submit']"))
    |> assert_has(css("[data-test='authenticated']"))
  end

  # Helper function to authenticate an admin user via session
  defp authenticate_admin_user(session, user) do
    admin_user = Map.put(user, :role, "admin")

    session
    |> visit("/users/log_in")
    |> fill_in(css("input[name='email']"), with: admin_user.email)
    |> fill_in(css("input[name='password']"), with: "password123")
    |> click(css("button[type='submit']"))
    |> assert_has(css("[data-test='authenticated']"))
    |> assert_has(css("[data-test='admin-role']"))
  end
end
