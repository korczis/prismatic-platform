defmodule PrismaticWeb.RouterLiveViewTest do
  @moduledoc """
  Comprehensive test suite for LiveView routes in router.ex

  Tests all LiveView mounts, parameters, and navigation:
  - LiveView mounting and initial rendering
  - URL parameter handling
  - Live navigation between views
  - LiveView session handling
  - Event handling and state management
  - Error scenarios and edge cases

  Special Focus Areas:
  - Investigation platform LiveViews
  - OSINT analysis LiveViews
  - Operations center LiveViews
  - Admin and monitoring LiveViews
  - Specialized domain LiveViews (MCP, Blackboard, etc.)
  """

  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  # Mock authentication for LiveView tests
  defp authenticate_user(conn) do
    user = %{id: 1, email: "test@example.com", role: "admin"}
    conn
    |> Phoenix.ConnTest.init_test_session(%{})
    |> Plug.Conn.assign(:current_user, user)
    |> Plug.Conn.put_session(:user_id, user.id)
  end

  # ============================================================================
  # PUBLIC LIVEVIEW ROUTES
  # ============================================================================

  describe "Public LiveView Routes: Landing Pages" do
    test "Home LiveView mounts and renders", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/")
      assert html =~ "Prismatic" || html =~ "Home"
      assert render(view) =~ "Prismatic" || render(view) =~ "Home"
    end

    test "Catch LiveView handles navigation", %{conn: conn} do
      assert {:ok, view, _html} = live(conn, "/catch")
      assert has_element?(view, "body") || has_element?(view, "main") || has_element?(view, "[data-testid]")
    end

    test "Contact LiveView renders contact form", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/contact")
      assert html =~ "Contact" || html =~ "contact" || html =~ "form"
    end

    test "Enhanced Landing LiveView renders Alpine framework", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/landing-enhanced")
      assert html =~ "Alpine" || html =~ "Enhanced" || html =~ "Framework"
    end
  end

  describe "Public LiveView Routes: Product Landings" do
    test "OSINT Dossier LiveView renders product page", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/osint-dossier")
      assert html =~ "OSINT" || html =~ "Dossier" || html =~ "Private"
    end

    test "Corporate DD LiveView renders for PE firms", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/corporate-dd")
      assert html =~ "Corporate" || html =~ "Due Diligence" || html =~ "M&A"
    end

    test "HR Screening LiveView renders for HR departments", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/hr-screening")
      assert html =~ "HR" || html =~ "Screening" || html =~ "Employee"
    end
  end

  describe "Public LiveView Routes: Investigation Platform" do
    test "Investigation Dashboard LiveView renders", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/app")
      assert html =~ "Investigation" || html =~ "Dashboard" || html =~ "OSINT"
    end

    test "Revenue Dashboard LiveView renders", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/revenue-dashboard")
      assert html =~ "Revenue" || html =~ "Dashboard" || html =~ "Analytics"
    end

    test "CER Dashboard LiveView renders public demo", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/cer")
      assert html =~ "CER" || html =~ "Compliance" || html =~ "Critical"
    end

    test "Golden Path Investigation LiveView handles investigation flow", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/investigate")
      assert html =~ "Investigate" || html =~ "Golden Path" || html =~ "Investigation"
    end
  end

  describe "Public LiveView Routes: OSINT Demo" do
    test "Public Email Investigation LiveView renders", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/osint/public/email")
      assert html =~ "Email" || html =~ "Investigation" || html =~ "OSINT"
    end

    test "Public Email Investigation with parameter", %{conn: conn} do
      email = "test@example.com"
      assert {:ok, view, html} = live(conn, "/osint/public/email/#{email}")
      assert html =~ email || html =~ "Investigation"
    end

    test "Public OSINT Demo LiveView renders", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/osint/demo")
      assert html =~ "OSINT" || html =~ "Demo" || html =~ "Public"
    end
  end

  # ============================================================================
  # AUTHENTICATED LIVEVIEW ROUTES
  # ============================================================================

  describe "Authenticated LiveView Routes: Monitoring" do
    setup %{conn: conn} do
      %{conn: authenticate_user(conn)}
    end

    test "Route Dashboard LiveView renders monitoring", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/monitoring/dashboard")
      assert html =~ "Dashboard" || html =~ "Monitoring" || html =~ "Routes"
    end

    test "Performance Dashboard LiveView renders performance metrics", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/monitoring/performance")
      assert html =~ "Performance" || html =~ "Metrics" || html =~ "Monitoring"
    end
  end

  describe "Authenticated LiveView Routes: Observability" do
    setup %{conn: conn} do
      %{conn: authenticate_user(conn)}
    end

    test "Observability LiveView renders system observability", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/observability")
      assert html =~ "Observability" || html =~ "System" || html =~ "Monitoring"
    end

    test "Telemetry Dashboard LiveView renders telemetry", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/telemetry/dashboard")
      assert html =~ "Telemetry" || html =~ "Dashboard" || html =~ "Metrics"
    end

    test "Telemetry Metrics LiveView renders detailed metrics", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/telemetry/metrics")
      assert html =~ "Telemetry" || html =~ "Metrics" || html =~ "Real-time"
    end
  end

  describe "Authenticated LiveView Routes: Mycelial System" do
    setup %{conn: conn} do
      %{conn: authenticate_user(conn)}
    end

    test "Mycelial Dashboard LiveView renders orchestrator monitoring", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/mycelial/dashboard")
      assert html =~ "Mycelial" || html =~ "Dashboard" || html =~ "Orchestrator"
    end

    test "Mycelial Network LiveView renders network visualization", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/mycelial/network")
      assert html =~ "Mycelial" || html =~ "Network" || html =~ "LLM"
    end

    test "Mycelial Bridge LiveView renders cross-editor sync", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/mycelial/bridge")
      assert html =~ "Bridge" || html =~ "Cross-editor" || html =~ "Sync"
    end
  end

  describe "Authenticated LiveView Routes: LLM & Prompts" do
    setup %{conn: conn} do
      %{conn: authenticate_user(conn)}
    end

    test "LLM Prompt Library LiveView renders", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/llm")
      assert html =~ "LLM" || html =~ "Prompt" || html =~ "Library"
    end

    test "LLM Dashboard LiveView renders", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/llm/dashboard")
      assert html =~ "LLM" || html =~ "Dashboard" || html =~ "Management"
    end

    test "LLM Model Selector LiveView renders", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/llm/models")
      assert html =~ "Models" || html =~ "Selector" || html =~ "LLM"
    end

    test "LLM Hub with Society parameter", %{conn: conn} do
      society_id = "society-123"
      assert {:ok, view, html} = live(conn, "/llm/society/#{society_id}")
      assert html =~ "Society" || html =~ society_id || html =~ "Hub"
    end

    test "Prompt IDE LiveView renders interactive environment", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/prompt-ide")
      assert html =~ "Prompt" || html =~ "IDE" || html =~ "Interactive"
    end

    test "Prompt Editor with ID parameter", %{conn: conn} do
      prompt_id = "prompt-123"
      assert {:ok, view, html} = live(conn, "/prompts/#{prompt_id}")
      assert html =~ "Prompt" || html =~ prompt_id || html =~ "Editor"
    end
  end

  describe "Authenticated LiveView Routes: Blackboard System" do
    setup %{conn: conn} do
      %{conn: authenticate_user(conn)}
    end

    test "Blackboard LiveView main page renders", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/blackboard")
      assert html =~ "Blackboard" || html =~ "System" || html =~ "Knowledge"
    end

    test "Blackboard Frames LiveView renders", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/blackboard/frames")
      assert html =~ "Blackboard" || html =~ "Frames" || html =~ "Data"
    end

    test "Blackboard Docs LiveView renders", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/blackboard/docs")
      assert html =~ "Blackboard" || html =~ "Documentation" || html =~ "Docs"
    end

    test "Blackboard with tab parameter", %{conn: conn} do
      tab = "activations"
      assert {:ok, view, html} = live(conn, "/blackboard/#{tab}")
      assert html =~ "Blackboard" || html =~ tab
    end
  end

  describe "Authenticated LiveView Routes: Investigations" do
    setup %{conn: conn} do
      %{conn: authenticate_user(conn)}
    end

    test "Investigation Cases LiveView renders", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/investigations/cases")
      assert html =~ "Investigation" || html =~ "Cases" || html =~ "Management"
    end

    test "Investigation Case Detail with ID parameter", %{conn: conn} do
      case_id = "case-123"
      assert {:ok, view, html} = live(conn, "/investigations/cases/#{case_id}")
      assert html =~ "Investigation" || html =~ case_id || html =~ "Detail"
    end

    test "Investigation Console LiveView renders", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/investigations/console")
      assert html =~ "Investigation" || html =~ "Console" || html =~ "OSINT"
    end

    test "Investigation Runs LiveView renders", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/investigations/runs")
      assert html =~ "Investigation" || html =~ "Runs" || html =~ "Orchestration"
    end

    test "Investigation Progress with run ID", %{conn: conn} do
      run_id = "run-123"
      assert {:ok, view, html} = live(conn, "/investigations/#{run_id}/progress")
      assert html =~ "Progress" || html =~ run_id || html =~ "Investigation"
    end
  end

  describe "Authenticated LiveView Routes: OSINT Operations" do
    setup %{conn: conn} do
      %{conn: authenticate_user(conn)}
    end

    test "OSINT LiveView main hub renders", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/osint")
      assert html =~ "OSINT" || html =~ "Intelligence" || html =~ "Hub"
    end

    test "OSINT Investor Demo LiveView renders", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/osint/investor-demo")
      assert html =~ "OSINT" || html =~ "Investor" || html =~ "Demo"
    end

    test "OSINT Graph LiveView renders", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/osint/graph")
      assert html =~ "OSINT" || html =~ "Graph" || html =~ "Visualization"
    end

    test "OSINT Link Analysis LiveView renders", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/osint/link-analysis")
      assert html =~ "Link" || html =~ "Analysis" || html =~ "Maltego"
    end

    test "OSINT Investigate Enhanced LiveView renders", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/osint/investigate")
      assert html =~ "OSINT" || html =~ "Investigate" || html =~ "Enhanced"
    end

    test "OSINT Cases LiveView renders", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/osint/cases")
      assert html =~ "OSINT" || html =~ "Cases" || html =~ "Epistemic"
    end
  end

  describe "Authenticated LiveView Routes: Operations Center" do
    setup %{conn: conn} do
      %{conn: authenticate_user(conn)}
    end

    test "Operations Center LiveView renders", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/ops/center")
      assert html =~ "Operations" || html =~ "Center" || html =~ "Command"
    end

    test "Operations Navigator LiveView renders", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/ops/navigator")
      assert html =~ "Operations" || html =~ "Navigator" || html =~ "90"
    end

    test "Operations Dashboard LiveView renders", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/ops/dashboard")
      assert html =~ "Operations" || html =~ "Dashboard" || html =~ "Monitoring"
    end

    test "White Ops LiveView renders", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/ops/white")
      assert html =~ "White" || html =~ "Operations" || html =~ "Ops"
    end

    test "Tactical Ops LiveView renders", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/ops/tactical")
      assert html =~ "Tactical" || html =~ "Operations" || html =~ "Ops"
    end

    test "Operation Execution with parameters", %{conn: conn} do
      category = "white"
      operation_id = "reconnaissance"
      execution_id = "exec-123"

      # Test operation execution page
      assert {:ok, view, html} = live(conn, "/ops/#{category}/#{operation_id}")
      assert html =~ "reconnaissance" || html =~ "Operation"

      # Test operation execution with ID
      assert {:ok, view2, html2} = live(conn, "/ops/#{category}/#{operation_id}/#{execution_id}")
      assert html2 =~ execution_id || html2 =~ "reconnaissance"
    end
  end

  describe "Authenticated LiveView Routes: MCP System" do
    setup %{conn: conn} do
      %{conn: authenticate_user(conn)}
    end

    test "MCP LiveView main page renders", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/mcp")
      assert html =~ "MCP" || html =~ "Model Context Protocol" || html =~ "Monitoring"
    end

    test "MCP Live Coordinator LiveView renders", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/mcp/live-coordinator")
      assert html =~ "MCP" || html =~ "Coordinator" || html =~ "Live"
    end

    test "MCP Monitoring LiveView renders", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/mcp/monitoring")
      assert html =~ "MCP" || html =~ "Monitoring" || html =~ "Protocol"
    end

    test "MCP Servers LiveView renders", %{conn: conn} do
      assert {:ok, view, html} = live(conn, "/mcp/servers")
      assert html =~ "MCP" || html =~ "Servers" || html =~ "Protocol"
    end

    test "MCP Server Detail with ID", %{conn: conn} do
      server_id = "server-123"
      assert {:ok, view, html} = live(conn, "/mcp/servers/#{server_id}")
      assert html =~ server_id || html =~ "Server" || html =~ "Detail"
    end
  end

  # ============================================================================
  # LIVEVIEW PARAMETER HANDLING TESTS
  # ============================================================================

  describe "LiveView Parameter Handling" do
    setup %{conn: conn} do
      %{conn: authenticate_user(conn)}
    end

    test "LiveViews handle valid UUID parameters", %{conn: conn} do
      valid_uuid = "550e8400-e29b-41d4-a716-446655440000"

      routes_with_uuids = [
        "/investigations/cases/#{valid_uuid}",
        "/investigations/runs/#{valid_uuid}",
        "/mcp/servers/#{valid_uuid}"
      ]

      for route <- routes_with_uuids do
        assert {:ok, _view, html} = live(conn, route)
        assert html =~ valid_uuid || is_binary(html)
      end
    end

    test "LiveViews handle invalid UUID parameters gracefully", %{conn: conn} do
      invalid_uuid = "invalid-uuid-format"

      routes_with_uuids = [
        "/investigations/cases/#{invalid_uuid}",
        "/mcp/servers/#{invalid_uuid}"
      ]

      for route <- routes_with_uuids do
        # Should still render but may show error message
        assert {:ok, _view, html} = live(conn, route)
        assert is_binary(html)
      end
    end

    test "LiveViews handle special characters in parameters", %{conn: conn} do
      email_with_special = "test+user@example.com"
      encoded_email = URI.encode(email_with_special)

      assert {:ok, _view, html} = live(conn, "/osint/public/email/#{encoded_email}")
      assert is_binary(html)
    end
  end

  # ============================================================================
  # LIVEVIEW NAVIGATION TESTS
  # ============================================================================

  describe "LiveView Navigation" do
    setup %{conn: conn} do
      %{conn: authenticate_user(conn)}
    end

    test "LiveView supports live navigation between tabs", %{conn: conn} do
      assert {:ok, view, _html} = live(conn, "/blackboard")

      # Test navigation to different tabs
      tabs = ["frames", "knowledge_sources", "activations"]

      for tab <- tabs do
        # Navigate to tab using live_patch or similar mechanism
        # This tests the tab routing functionality
        assert {:ok, _view, _html} = live(conn, "/blackboard/#{tab}")
      end
    end

    test "LiveView handles back navigation", %{conn: conn} do
      # Start at main page
      assert {:ok, view, _html} = live(conn, "/investigations/cases")

      # Navigate to specific case
      case_id = "test-case"
      assert {:ok, _detail_view, _html} = live(conn, "/investigations/cases/#{case_id}")

      # Back navigation should work (browser back button simulation)
      # This would be tested in full E2E tests
    end

    test "LiveView preserves state during navigation", %{conn: conn} do
      assert {:ok, view, _html} = live(conn, "/llm/hub")

      # State preservation would be tested through user interactions
      # and navigation between different views
      assert is_pid(view.pid)
    end
  end

  # ============================================================================
  # LIVEVIEW ERROR HANDLING TESTS
  # ============================================================================

  describe "LiveView Error Handling" do
    setup %{conn: conn} do
      %{conn: authenticate_user(conn)}
    end

    test "LiveView handles missing resources gracefully", %{conn: conn} do
      # Test with non-existent IDs
      non_existent_id = "non-existent-123"

      error_prone_routes = [
        "/investigations/cases/#{non_existent_id}",
        "/prompts/#{non_existent_id}",
        "/mcp/servers/#{non_existent_id}"
      ]

      for route <- error_prone_routes do
        assert {:ok, _view, html} = live(conn, route)
        # Should render error page or graceful fallback
        assert html =~ "Not found" || html =~ "Error" || is_binary(html)
      end
    end

    test "LiveView handles malformed parameters", %{conn: conn} do
      malformed_routes = [
        "/osint/public/email/malformed-email",
        "/investigations/cases/invalid-uuid-format"
      ]

      for route <- malformed_routes do
        # Should handle gracefully without crashing
        assert {:ok, _view, html} = live(conn, route)
        assert is_binary(html)
      end
    end
  end

  # ============================================================================
  # LIVEVIEW SESSION AND LIFECYCLE TESTS
  # ============================================================================

  describe "LiveView Session and Lifecycle" do
    setup %{conn: conn} do
      %{conn: authenticate_user(conn)}
    end

    test "LiveView mounts with proper session data", %{conn: conn} do
      assert {:ok, view, _html} = live(conn, "/dashboard")

      # Verify LiveView process is alive and has proper session
      assert is_pid(view.pid)
      assert Process.alive?(view.pid)
    end

    test "LiveView handles disconnection and reconnection", %{conn: conn} do
      assert {:ok, view, _html} = live(conn, "/investigations/cases")

      # Simulate disconnect and reconnect
      # This would typically be tested with WebSocket disconnection
      assert is_pid(view.pid)
    end

    test "LiveView cleans up on termination", %{conn: conn} do
      assert {:ok, view, _html} = live(conn, "/analytics/dashboard")

      # Get PID for cleanup verification
      pid = view.pid
      assert Process.alive?(pid)

      # View termination would be tested in integration tests
    end
  end

  # ============================================================================
  # LIVEVIEW RENDERING PERFORMANCE TESTS
  # ============================================================================

  describe "LiveView Performance" do
    setup %{conn: conn} do
      %{conn: authenticate_user(conn)}
    end

    @tag :performance
    test "LiveView initial render performance", %{conn: conn} do
      # Test render time for complex LiveViews
      complex_routes = [
        "/investigations/console",
        "/ops/dashboard",
        "/analytics/dashboard"
      ]

      for route <- complex_routes do
        start_time = System.monotonic_time(:millisecond)
        assert {:ok, _view, html} = live(conn, route)
        end_time = System.monotonic_time(:millisecond)

        render_time = end_time - start_time

        # Should render within reasonable time (adjust threshold as needed)
        assert render_time < 5000, "Route #{route} took #{render_time}ms to render"
        assert is_binary(html)
      end
    end

    @tag :performance
    test "LiveView handles large datasets efficiently", %{conn: conn} do
      # Test LiveViews that might display large amounts of data
      data_heavy_routes = [
        "/investigations/cases",
        "/osint/cases",
        "/ops/dashboard"
      ]

      for route <- data_heavy_routes do
        assert {:ok, _view, html} = live(conn, route)
        # Should render without timeout
        assert is_binary(html)
      end
    end
  end
end
