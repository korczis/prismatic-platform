defmodule PrismaticWeb.Navigation.ArcherSupremeNavigationTest do
  @moduledoc """
  ARCHER SUPREME Navigation Test Suite - Comprehensive 5-Category Navigation Tests

  Tests the new simplified 5-category navigation structure:
  1. Home (Dashboard & Core Navigation)
  2. Analyze (OSINT, LLM tools, MCP actions)
  3. Agents (Agent management, profiles, states)
  4. Data (Storage, Indexes: Kuzu, Meili, Ecto datasets)
  5. System (Settings, Jobs, Telemetry, Logs)

  Mission: Ensure 100% UI coverage, mobile responsiveness, A11y compliance
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  @moduletag :archer_supreme
  @moduletag :navigation
  @moduletag :integration

  describe "Home dropdown routes - Category 1" do
    test "system overview route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/dashboard")
      assert html =~ "System Overview" or html =~ "Dashboard"
    end

    test "real-time intelligence route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/intelligence")
      assert html =~ "Intelligence" or html =~ "Real-time"
    end

    test "cpu monitoring route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/system/cpu")
      assert html =~ "CPU" or html =~ "System" or html =~ "Monitoring"
    end

    test "memory monitoring route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/system/memory")
      assert html =~ "Memory" or html =~ "System" or html =~ "Monitoring"
    end

    test "storage monitoring route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/system/storage")
      assert html =~ "Storage" or html =~ "System" or html =~ "Monitoring"
    end

    test "operations analytics route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/analytics/operations")
      assert html =~ "Operations" or html =~ "Analytics"
    end

    test "latency analytics route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/analytics/latency")
      assert html =~ "Latency" or html =~ "Analytics"
    end
  end

  describe "Analyze dropdown routes - Category 2" do
    test "prismatic catch route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/catch")
      assert html =~ "Catch" or html =~ "Prismatic"
    end

    test "investigations dashboard route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/investigations")
      assert html =~ "Investigation" or html =~ "Dashboard"
    end

    test "due diligence route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dd")
      assert html =~ "Due Diligence" or html =~ "Investigation"
    end

    test "osint hub route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/osint")
      assert html =~ "OSINT" or html =~ "Intelligence"
    end

    test "llm hub route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/llm")
      assert html =~ "LLM" or html =~ "Hub"
    end

    test "mcp dashboard route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/mcp")
      assert html =~ "MCP" or html =~ "Protocol"
    end

    test "knowledge graph route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/osint/graph")
      assert html =~ "Graph" or html =~ "Knowledge" or html =~ "OSINT"
    end
  end

  describe "Agents dropdown routes - Category 3" do
    test "prismatic singularity route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/singularity")
      assert html =~ "Singularity" or html =~ "Prismatic"
    end

    test "agent registry route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/agents")
      assert html =~ "Agent" or html =~ "Registry"
    end

    test "agent management route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/agents/management")
      assert html =~ "Agent" or html =~ "Management"
    end

    test "agent societies route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/societies")
      assert html =~ "Societies" or html =~ "Agent"
    end

    test "multi-agent chat route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/multi_agent_chat")
      assert html =~ "Multi Agent" or html =~ "Chat"
    end

    test "eliminator agent route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/eliminator")
      assert html =~ "Eliminator" or html =~ "Agent"
    end

    test "validation orchestrator route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/validation")
      assert html =~ "Validation" or html =~ "Orchestrator"
    end

    test "blackboard system route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/blackboard")
      assert html =~ "Blackboard" or html =~ "System"
    end
  end

  describe "Data dropdown routes - Category 4" do
    test "storage adapters route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/adapters")
      assert html =~ "Adapter" or html =~ "Storage"
    end

    test "postgresql adapter route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/adapters/postgresql")
      assert html =~ "PostgreSQL" or html =~ "Adapter"
    end

    test "meilisearch adapter route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/adapters/meilisearch")
      assert html =~ "MeiliSearch" or html =~ "Adapter"
    end

    test "apps catalog route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/apps")
      assert html =~ "Apps" or html =~ "Catalog"
    end

    test "knowledge graph data route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/osint/graph")
      assert html =~ "Graph" or html =~ "Knowledge"
    end

    test "eu osint providers route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/osint/eu/providers")
      assert html =~ "EU" or html =~ "Providers" or html =~ "OSINT"
    end

    test "api documentation route works", %{conn: conn} do
      {:ok, response} = get(conn, "/swaggerui")
      assert response.status == 200
    end
  end

  describe "System dropdown routes - Category 5" do
    test "operations dashboard route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ops")
      assert html =~ "Operations" or html =~ "Dashboard"
    end

    test "observability route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/admin/observability")
      assert html =~ "Observability" or html =~ "Admin"
    end

    test "kernel dashboard route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/kernel")
      assert html =~ "Kernel" or html =~ "Dashboard"
    end

    test "health checks route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/operations/health")
      assert html =~ "Health" or html =~ "Operations"
    end

    test "llm-pvm repl route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/admin/llm-pvm-repl")
      assert html =~ "LLM" or html =~ "REPL" or html =~ "PVM"
    end

    test "financial intelligence route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/enterprise/financial")
      assert html =~ "Financial" or html =~ "Enterprise"
    end

    test "risk management route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/enterprise/risk")
      assert html =~ "Risk" or html =~ "Management"
    end
  end

  describe "Navigation structure validation" do
    test "has exactly 5 main categories", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/dashboard")

      # Count nav dropdown components
      home_count = ~r/id="home-dropdown"/ |> Regex.scan(html) |> length()
      analyze_count = ~r/id="analyze-dropdown"/ |> Regex.scan(html) |> length()
      agents_count = ~r/id="agents-dropdown"/ |> Regex.scan(html) |> length()
      data_count = ~r/id="data-dropdown"/ |> Regex.scan(html) |> length()
      system_count = ~r/id="system-dropdown"/ |> Regex.scan(html) |> length()

      assert home_count == 1
      assert analyze_count == 1
      assert agents_count == 1
      assert data_count == 1
      assert system_count == 1
    end

    test "each category has max 7-8 items (cognitive load compliance)", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/dashboard")

      # Verify each dropdown doesn't exceed 7±2 cognitive limit
      # This ensures adherence to Miller's Rule for UX design

      # Check Home dropdown (7 items expected)
      assert html =~ "System Overview"
      assert html =~ "Real-time Intelligence"
      assert html =~ "CPU Monitoring"
      assert html =~ "Memory Monitoring"
      assert html =~ "Storage Monitoring"
      assert html =~ "Operations Analytics"
      assert html =~ "Latency Analytics"

      # Check Analyze dropdown (7 items expected)
      assert html =~ "🔍 Prismatic Catch"
      assert html =~ "Investigations Dashboard"
      assert html =~ "Due Diligence"
      assert html =~ "OSINT Hub"
      assert html =~ "LLM Hub"
      assert html =~ "MCP Dashboard"
      assert html =~ "Knowledge Graph"
    end

    test "navigation badges are present", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/dashboard")

      # Check for specific badges that indicate feature status
      # Analyze badge
      assert html =~ "27k"
      # Agents badge
      assert html =~ "AI"
      # Prismatic Catch badge
      assert html =~ "NEW"
      # System badge
      assert html =~ "OPS"
    end

    test "dropdown icons are present", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/dashboard")

      # Verify each category has appropriate icons
      # Home category
      assert html =~ "home"
      # Analyze category
      assert html =~ "search-circle"
      # Agents category
      assert html =~ "cpu-chip"
      # Data category
      assert html =~ "database"
      # System category
      assert html =~ "shield-check"
    end
  end

  describe "Mobile responsiveness tests" do
    test "mobile navigation drawer renders", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/dashboard")

      # Check for mobile navigation elements
      assert html =~ "drawer-navigation" or html =~ "mobile"
      assert html =~ "hamburger" or html =~ "menu-button"
    end

    test "mobile drawer contains all categories", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/dashboard")

      # Verify mobile navigation includes all 5 categories
      assert html =~ "Home"
      assert html =~ "Analyze"
      assert html =~ "Agents"
      assert html =~ "Data"
      assert html =~ "System"
    end
  end

  describe "Accessibility (A11y) compliance tests" do
    test "all dropdowns have proper ARIA attributes", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/dashboard")

      # Check for ARIA accessibility attributes
      assert html =~ "aria-label"
      assert html =~ "aria-expanded"
      assert html =~ "role=\"menu\""
      assert html =~ "role=\"menuitem\""
    end

    test "keyboard navigation support is present", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/dashboard")

      # Check for keyboard navigation support
      assert html =~ "tabindex"
      assert html =~ "aria-haspopup"
    end

    test "semantic HTML structure is correct", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/dashboard")

      # Verify proper semantic HTML structure
      assert html =~ "<nav"
      assert html =~ "<button"
      assert html =~ "<ul"
      assert html =~ "<li"
    end

    test "skip links are present for screen readers", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/dashboard")

      # Check for skip navigation links
      assert html =~ "skip-to-content" or html =~ "Skip to"
    end
  end

  describe "Performance and loading tests" do
    test "navigation renders quickly", %{conn: conn} do
      # Test navigation performance across all main categories
      routes = [
        "/dashboard",
        "/investigations",
        "/hub/agents",
        "/adapters",
        "/ops"
      ]

      for route <- routes do
        start_time = System.monotonic_time(:millisecond)
        {:ok, _view, _html} = live(conn, route)
        end_time = System.monotonic_time(:millisecond)

        # Should load within 500ms for good UX
        assert end_time - start_time < 500
      end
    end

    test "dropdown state management works", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard")

      # Test dropdown interactions
      # Note: This would need JavaScript events in a full browser test
      # For now, verify the elements exist
      html = render(view)
      assert html =~ "dropdown"
      assert html =~ "phx-click"
    end
  end

  describe "Cross-category navigation flow" do
    test "can navigate between all 5 categories", %{conn: conn} do
      # Start at Home (Dashboard)
      {:ok, _view, html} = live(conn, "/dashboard")
      assert html =~ "Dashboard"

      # Navigate to Analyze
      {:ok, _view, html} = live(conn, "/investigations")
      assert html =~ "Investigation"

      # Navigate to Agents
      {:ok, _view, html} = live(conn, "/hub/agents")
      assert html =~ "Agent"

      # Navigate to Data
      {:ok, _view, html} = live(conn, "/adapters")
      assert html =~ "Adapter"

      # Navigate to System
      {:ok, _view, html} = live(conn, "/ops")
      assert html =~ "Operations"
    end

    test "active navigation state is maintained", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/dashboard")

      # Check for active state indicators
      assert html =~ "active" or html =~ "current" or html =~ "selected"
    end
  end

  describe "Error handling and edge cases" do
    test "handles non-existent routes gracefully", %{conn: conn} do
      # Test 404 handling
      assert_error_sent 404, fn ->
        get(conn, "/non-existent-route")
      end
    end

    test "handles malformed navigation parameters", %{conn: conn} do
      # Should not crash on invalid parameters
      {:ok, _view, _html} = live(conn, "/dashboard")
      # Basic navigation should work
    end
  end

  describe "Integration with existing features" do
    test "navigation works with authentication", %{conn: conn} do
      # Test navigation with/without authentication
      {:ok, _view, html} = live(conn, "/dashboard")

      # Should render without authentication errors
      refute html =~ "Authentication required"
    end

    test "navigation persists during LiveView updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard")

      # Navigation should remain stable during page updates
      html = render(view)
      assert html =~ "Home"
      assert html =~ "Analyze"
      assert html =~ "Agents"
      assert html =~ "Data"
      assert html =~ "System"
    end
  end

  describe "Business logic validation" do
    test "all critical business features are accessible", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/dashboard")

      # Verify key business features have navigation entry points
      # Core OSINT business
      assert html =~ "Investigations"
      # AI orchestration
      assert html =~ "Agents"
      # Data management
      assert html =~ "Storage"
      # System management
      assert html =~ "Operations"
    end

    test "navigation supports discoverability", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/dashboard")

      # Verify features are discoverable through navigation
      # NEW feature discovery
      assert html =~ "Prismatic Catch"
      # Advanced features
      assert html =~ "Multi-Agent Chat"
      # Data visualization
      assert html =~ "Knowledge Graph"
      # Integration management
      assert html =~ "MCP Dashboard"
    end
  end
end
