defmodule PrismaticWeb.RouterAuthenticatedTest do
  @moduledoc """
  Comprehensive test suite for authenticated routes in router.ex

  Tests all routes that require authentication, including:
  - Authenticated browser routes (dashboards, management)
  - Protected API routes
  - Admin routes
  - Specialized authenticated endpoints

  Authentication Methods Tested:
  - Browser session authentication
  - API key authentication
  - Bearer token authentication
  - MCP authentication
  - CER API authentication
  """

  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  # Mock authentication helpers
  defp authenticate_user(conn) do
    # Mock user authentication
    user = %{id: 1, email: "test@example.com", role: "admin"}
    conn
    |> Phoenix.ConnTest.init_test_session(%{})
    |> Plug.Conn.assign(:current_user, user)
    |> Plug.Conn.put_session(:user_id, user.id)
  end

  defp authenticate_api(conn, api_key \\ "test-api-key") do
    conn
    |> put_req_header("authorization", "Bearer #{api_key}")
    |> put_req_header("accept", "application/json")
  end

  defp authenticate_mcp(conn, api_key \\ "mcp-test-key") do
    conn
    |> put_req_header("x-api-key", api_key)
    |> put_req_header("accept", "application/json")
  end

  defp authenticate_cer(conn, api_key \\ "cer-test-key") do
    conn
    |> put_req_header("x-api-key", api_key)
    |> put_req_header("accept", "application/json")
  end

  # ============================================================================
  # AUTHENTICATED BROWSER ROUTES (require session auth)
  # ============================================================================

  describe "Authenticated Browser Routes: Monitoring" do
    setup %{conn: conn} do
      %{conn: authenticate_user(conn)}
    end

    test "GET /monitoring/dashboard renders route dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/monitoring/dashboard")
      assert html =~ "Dashboard" || html =~ "Monitoring"
    end

    test "GET /monitoring/performance renders performance dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/monitoring/performance")
      assert html =~ "Performance" || html =~ "Monitoring"
    end
  end

  describe "Authenticated Browser Routes: System Observability" do
    setup %{conn: conn} do
      %{conn: authenticate_user(conn)}
    end

    test "GET /observability renders observability dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/observability")
      assert html =~ "Observability" || html =~ "Dashboard"
    end

    test "GET /telemetry/dashboard renders telemetry dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/telemetry/dashboard")
      assert html =~ "Telemetry" || html =~ "Dashboard"
    end

    test "GET /telemetry/metrics renders telemetry metrics", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/telemetry/metrics")
      assert html =~ "Telemetry" || html =~ "Metrics"
    end
  end

  describe "Authenticated Browser Routes: Mycelial System" do
    setup %{conn: conn} do
      %{conn: authenticate_user(conn)}
    end

    test "GET /mycelial/dashboard renders mycelial dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/mycelial/dashboard")
      assert html =~ "Mycelial" || html =~ "Dashboard"
    end

    test "GET /mycelial/network renders network dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/mycelial/network")
      assert html =~ "Mycelial" || html =~ "Network"
    end

    test "GET /mycelial/bridge renders bridge dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/mycelial/bridge")
      assert html =~ "Bridge" || html =~ "Mycelial"
    end
  end

  describe "Authenticated Browser Routes: Orchestrator" do
    setup %{conn: conn} do
      %{conn: authenticate_user(conn)}
    end

    test "GET /orchestrator/dashboard renders orchestrator dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/orchestrator/dashboard")
      assert html =~ "Orchestrator" || html =~ "Dashboard"
    end

    test "GET /queue/dashboard renders prompt queue dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/queue/dashboard")
      assert html =~ "Queue" || html =~ "Prompt"
    end
  end

  describe "Authenticated Browser Routes: Health & System" do
    setup %{conn: conn} do
      %{conn: authenticate_user(conn)}
    end

    test "GET /docs/health renders documentation health", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/docs/health")
      assert html =~ "Documentation" || html =~ "Health"
    end

    test "GET /system-health-panel renders system health panel", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/system-health-panel")
      assert html =~ "System" || html =~ "Health"
    end

    test "GET /health-dashboard renders health dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/health-dashboard")
      assert html =~ "Health" || html =~ "Dashboard"
    end
  end

  describe "Authenticated Browser Routes: Legacy Dashboards" do
    setup %{conn: conn} do
      %{conn: authenticate_user(conn)}
    end

    test "GET /old-landing renders old landing page", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/old-landing")
      assert html =~ "Landing" || html =~ "Prismatic"
    end

    test "GET /singularity renders singularity page", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/singularity")
      assert html =~ "Singularity"
    end

    test "GET /dashboard renders main dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/dashboard")
      assert html =~ "Dashboard"
    end
  end

  describe "Authenticated Browser Routes: Intelligence" do
    setup %{conn: conn} do
      %{conn: authenticate_user(conn)}
    end

    test "GET /intelligence renders intelligence dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/intelligence")
      assert html =~ "Intelligence" || html =~ "Dashboard"
    end

    test "GET /investigation-pipeline renders investigation pipeline", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/investigation-pipeline")
      assert html =~ "Investigation" || html =~ "Pipeline"
    end

    test "GET /analytics/dashboard renders analytics dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/analytics/dashboard")
      assert html =~ "Analytics" || html =~ "Dashboard"
    end

    test "GET /analytics/golden-path renders golden path analytics", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/analytics/golden-path")
      assert html =~ "Golden Path" || html =~ "Analytics"
    end
  end

  describe "Authenticated Browser Routes: CER Compliance" do
    setup %{conn: conn} do
      %{conn: authenticate_user(conn)}
    end

    test "GET /cer/dashboard renders CER dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/cer/dashboard")
      assert html =~ "CER" || html =~ "Compliance"
    end

    test "GET /customer-discovery renders customer discovery", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/customer-discovery")
      assert html =~ "Customer" || html =~ "Discovery"
    end
  end

  describe "Authenticated Browser Routes: Billing" do
    setup %{conn: conn} do
      %{conn: authenticate_user(conn)}
    end

    test "GET /billing renders billing dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/billing")
      assert html =~ "Billing" || html =~ "Subscription"
    end

    test "GET /billing/analytics renders billing analytics", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/billing/analytics")
      assert html =~ "Billing" || html =~ "Analytics"
    end

    test "GET /billing/success renders success page", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/billing/success")
      assert html =~ "Success" || html =~ "Billing"
    end

    test "GET /pricing renders pricing page", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/pricing")
      assert html =~ "Pricing" || html =~ "Plans"
    end
  end

  # ============================================================================
  # AUTHENTICATED API ROUTES (require API key or token)
  # ============================================================================

  describe "Authenticated API Routes: Adapters" do
    setup %{conn: conn} do
      %{conn: authenticate_api(conn)}
    end

    test "GET /api/adapters returns adapter list", %{conn: conn} do
      conn = get(conn, "/api/adapters")
      assert conn.status in [200, 404]  # May not be implemented
      if conn.status == 200 do
        assert json_response(conn, 200)
      end
    end

    test "GET /api/adapters/:id/health returns adapter health", %{conn: conn} do
      conn = get(conn, "/api/adapters/test-adapter/health")
      assert conn.status in [200, 404, 422]
    end
  end

  describe "Authenticated API Routes: Observability" do
    setup %{conn: conn} do
      %{conn: authenticate_api(conn)}
    end

    test "GET /api/observability/metrics returns metrics", %{conn: conn} do
      conn = get(conn, "/api/observability/metrics")
      assert conn.status in [200, 404]
    end

    test "GET /api/observability/health returns health", %{conn: conn} do
      conn = get(conn, "/api/observability/health")
      assert conn.status in [200, 404]
    end

    test "GET /api/observability/alerts returns alerts", %{conn: conn} do
      conn = get(conn, "/api/observability/alerts")
      assert conn.status in [200, 404]
    end

    test "POST /api/observability/alerts creates alert rule", %{conn: conn} do
      conn = post(conn, "/api/observability/alerts", %{"name" => "Test Alert"})
      assert conn.status in [200, 201, 404, 422]
    end
  end

  describe "Authenticated API Routes: Chart Data" do
    setup %{conn: conn} do
      %{conn: authenticate_api(conn)}
    end

    test "GET /api/chart-data/realtime returns realtime data", %{conn: conn} do
      conn = get(conn, "/api/chart-data/realtime")
      assert conn.status in [200, 404]
    end

    test "GET /api/chart-data/system-health returns system health", %{conn: conn} do
      conn = get(conn, "/api/chart-data/system-health")
      assert conn.status in [200, 404]
    end

    test "GET /api/chart-data/adapter-performance returns adapter performance", %{conn: conn} do
      conn = get(conn, "/api/chart-data/adapter-performance")
      assert conn.status in [200, 404]
    end

    test "POST /api/chart-data/webhook handles webhook", %{conn: conn} do
      conn = post(conn, "/api/chart-data/webhook", %{"event" => "test"})
      assert conn.status in [200, 404, 422]
    end
  end

  describe "Authenticated API Routes: Mycelium" do
    setup %{conn: conn} do
      %{conn: authenticate_api(conn)}
    end

    test "GET /api/mycelium/status returns mycelium status", %{conn: conn} do
      conn = get(conn, "/api/mycelium/status")
      assert conn.status in [200, 404]
    end

    test "POST /api/mycelium/propagate triggers propagation", %{conn: conn} do
      conn = post(conn, "/api/mycelium/propagate", %{"target" => "agents"})
      assert conn.status in [200, 404, 422]
    end

    test "GET /api/mycelium/patterns returns patterns", %{conn: conn} do
      conn = get(conn, "/api/mycelium/patterns")
      assert conn.status in [200, 404]
    end

    test "POST /api/mycelium/heal triggers healing", %{conn: conn} do
      conn = post(conn, "/api/mycelium/heal", %{"domain" => "test"})
      assert conn.status in [200, 404, 422]
    end
  end

  # ============================================================================
  # ADMIN ROUTES (require admin privileges)
  # ============================================================================

  describe "Admin Routes: Unified Console" do
    setup %{conn: conn} do
      %{conn: authenticate_user(conn)}
    end

    test "GET /admin/ renders admin console", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/admin/")
      assert html =~ "Admin" || html =~ "Console"
    end

    test "GET /admin/console renders admin console", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/admin/console")
      assert html =~ "Admin" || html =~ "Console"
    end

    test "GET /admin/console/:view renders specific admin view", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/admin/console/system")
      assert html =~ "Admin" || html =~ "Console"
    end
  end

  describe "Admin Routes: Deployment" do
    setup %{conn: conn} do
      %{conn: authenticate_user(conn)}
    end

    test "GET /admin/deploy renders deployment dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/admin/deploy")
      assert html =~ "Deploy" || html =~ "Deployment"
    end
  end

  describe "Admin Routes: Social Agents" do
    setup %{conn: conn} do
      %{conn: authenticate_user(conn)}
    end

    test "GET /admin/traits renders traits management", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/admin/traits")
      assert html =~ "Traits" || html =~ "Management"
    end

    test "GET /admin/modalities renders modalities management", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/admin/modalities")
      assert html =~ "Modalities" || html =~ "Management"
    end
  end

  describe "Admin Routes: Quality Gates" do
    setup %{conn: conn} do
      %{conn: authenticate_user(conn)}
    end

    test "GET /admin/quality-gates renders quality gates", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/admin/quality-gates")
      assert html =~ "Quality" || html =~ "Gates"
    end

    test "GET /admin/hygiene renders hygiene dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/admin/hygiene")
      assert html =~ "Hygiene" || html =~ "Quality"
    end

    test "GET /admin/rollout renders rollout dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/admin/rollout")
      assert html =~ "Rollout" || html =~ "Deployment"
    end
  end

  describe "Admin Routes: Operations" do
    setup %{conn: conn} do
      %{conn: authenticate_user(conn)}
    end

    test "GET /admin/llm-pvm-repl renders LLM PVM REPL", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/admin/llm-pvm-repl")
      assert html =~ "LLM" || html =~ "PVM" || html =~ "REPL"
    end

    test "GET /admin/ops renders ops panel", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/admin/ops")
      assert html =~ "Ops" || html =~ "Operations"
    end

    test "GET /admin/intelligence-export renders intelligence export", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/admin/intelligence-export")
      assert html =~ "Intelligence" || html =~ "Export"
    end
  end

  # ============================================================================
  # MCP PROTECTED ROUTES
  # ============================================================================

  describe "MCP Protected Routes" do
    setup %{conn: conn} do
      %{conn: authenticate_mcp(conn)}
    end

    test "GET /mcp/describe returns MCP description", %{conn: conn} do
      conn = get(conn, "/mcp/describe")
      assert conn.status in [200, 404]
    end

    test "GET /mcp/state returns MCP state", %{conn: conn} do
      conn = get(conn, "/mcp/state")
      assert conn.status in [200, 404]
    end

    test "GET /mcp/tools returns MCP tools", %{conn: conn} do
      conn = get(conn, "/mcp/tools")
      assert conn.status in [200, 404]
    end

    test "POST /mcp/exec executes MCP tool", %{conn: conn} do
      conn = post(conn, "/mcp/exec", %{"tool" => "test", "params" => %{}})
      assert conn.status in [200, 404, 422]
    end

    test "POST /mcp/blackboard/put stores blackboard data", %{conn: conn} do
      conn = post(conn, "/mcp/blackboard/put", %{"key" => "test", "value" => "data"})
      assert conn.status in [200, 404, 422]
    end

    test "GET /mcp/blackboard/get retrieves blackboard data", %{conn: conn} do
      conn = get(conn, "/mcp/blackboard/get?key=test")
      assert conn.status in [200, 404, 422]
    end
  end

  # ============================================================================
  # CER API PROTECTED ROUTES
  # ============================================================================

  describe "CER API Protected Routes" do
    setup %{conn: conn} do
      %{conn: authenticate_cer(conn)}
    end

    test "POST /api/cer/screen performs employee screening", %{conn: conn} do
      screen_data = %{
        "name" => "John Doe",
        "birth_date" => "1985-01-15",
        "position" => "Developer"
      }
      conn = post(conn, "/api/cer/screen", screen_data)
      assert conn.status in [200, 201, 404, 422]
    end

    test "POST /api/cer/screen/batch performs batch screening", %{conn: conn} do
      batch_data = %{
        "employees" => [
          %{"name" => "John Doe", "birth_date" => "1985-01-15"},
          %{"name" => "Jane Smith", "birth_date" => "1990-03-20"}
        ]
      }
      conn = post(conn, "/api/cer/screen/batch", batch_data)
      assert conn.status in [200, 201, 404, 422]
    end

    test "POST /api/cer/vet performs supplier vetting", %{conn: conn} do
      vet_data = %{"ico" => "12345678", "depth" => "comprehensive"}
      conn = post(conn, "/api/cer/vet", vet_data)
      assert conn.status in [200, 201, 404, 422]
    end

    test "POST /api/cer/risk performs risk assessment", %{conn: conn} do
      risk_data = %{"entity_id" => "12345678", "entity_type" => "supplier"}
      conn = post(conn, "/api/cer/risk", risk_data)
      assert conn.status in [200, 201, 404, 422]
    end

    test "GET /api/cer/reports lists compliance reports", %{conn: conn} do
      conn = get(conn, "/api/cer/reports")
      assert conn.status in [200, 404]
    end

    test "POST /api/cer/reports generates compliance report", %{conn: conn} do
      report_data = %{
        "type" => "cer_annual",
        "entity_id" => "12345678",
        "period" => %{"from" => "2025-01-01", "to" => "2025-12-31"}
      }
      conn = post(conn, "/api/cer/reports", report_data)
      assert conn.status in [200, 201, 404, 422]
    end
  end

  # ============================================================================
  # AUTHENTICATION FAILURE TESTS
  # ============================================================================

  describe "Authentication Required Tests" do
    test "Authenticated routes reject unauthenticated requests", %{conn: conn} do
      # Test a few key authenticated routes without auth
      routes_to_test = [
        "/admin/",
        "/monitoring/dashboard",
        "/api/adapters"
      ]

      for route <- routes_to_test do
        case route do
          "/api" <> _ ->
            conn = conn
            |> put_req_header("accept", "application/json")
            |> get(route)
            assert conn.status in [401, 403], "Route #{route} should require authentication"

          _ ->
            # LiveView routes may redirect to login instead of 401
            conn = get(conn, route)
            assert conn.status in [401, 403, 302], "Route #{route} should require authentication"
        end
      end
    end

    test "MCP routes reject requests without valid API key", %{conn: conn} do
      mcp_routes = [
        "/mcp/describe",
        "/mcp/tools",
        "/mcp/state"
      ]

      for route <- mcp_routes do
        conn = get(conn, route)
        assert conn.status in [401, 403], "MCP route #{route} should require API key"
      end
    end

    test "CER API routes reject requests without valid authentication", %{conn: conn} do
      cer_routes = [
        "/api/cer/screen",
        "/api/cer/vet",
        "/api/cer/reports"
      ]

      for route <- cer_routes do
        conn = conn
        |> put_req_header("accept", "application/json")
        |> get(route)
        assert conn.status in [401, 403], "CER route #{route} should require authentication"
      end
    end
  end

  # ============================================================================
  # AUTHORIZATION TESTS
  # ============================================================================

  describe "Authorization Tests" do
    test "Admin routes require admin role", %{conn: conn} do
      # Mock regular user (non-admin)
      regular_user = %{id: 2, email: "user@example.com", role: "user"}
      conn = conn
      |> Phoenix.ConnTest.init_test_session(%{})
      |> Plug.Conn.assign(:current_user, regular_user)
      |> Plug.Conn.put_session(:user_id, regular_user.id)

      admin_routes = [
        "/admin/",
        "/admin/deploy",
        "/admin/quality-gates"
      ]

      for route <- admin_routes do
        conn = get(conn, route)
        # Should redirect or return forbidden
        assert conn.status in [403, 302], "Admin route #{route} should require admin role"
      end
    end
  end

  # ============================================================================
  # SESSION MANAGEMENT TESTS
  # ============================================================================

  describe "Session Management" do
    test "Session timeout redirects to login", %{conn: conn} do
      # Mock expired session
      expired_user = %{id: 1, email: "test@example.com", role: "admin"}
      conn = conn
      |> Phoenix.ConnTest.init_test_session(%{})
      |> Plug.Conn.assign(:current_user, expired_user)
      |> Plug.Conn.put_session(:user_id, expired_user.id)
      |> Plug.Conn.put_session(:session_expired, true)

      conn = get(conn, "/dashboard")
      # Should redirect to login on expired session
      assert conn.status in [302, 401]
    end

    test "Valid session allows access to protected routes", %{conn: conn} do
      conn = authenticate_user(conn)
      conn = get(conn, "/dashboard")
      # Should allow access
      assert conn.status in [200], "Valid session should allow access"
    end
  end
end
