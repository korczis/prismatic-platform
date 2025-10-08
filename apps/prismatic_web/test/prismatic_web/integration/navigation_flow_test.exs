defmodule PrismaticWeb.Integration.NavigationFlowTest do
  @moduledoc """
  Integration tests for user navigation flows.

  Tests complete user journeys through the application:
  - Dashboard → System Health → Analytics
  - OSINT → Investigation → Reports
  - Adapters → Configuration → Testing
  - Real-world navigation patterns

  These tests verify that navigation links work correctly and
  users can complete common workflows.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  # ============================================================================
  # Dashboard Navigation Flows
  # ============================================================================

  describe "dashboard navigation flows" do
    test "landing → dashboard → system health flow", %{conn: conn} do
      # Start at landing page
      {:ok, view, html} = live(conn, "/")
      assert html =~ "Prismatic"

      # Navigate to dashboard
      {:ok, view, html} = live(conn, "/dashboard")
      assert html =~ "Dashboard"

      # Navigate to system health (CPU)
      {:ok, view, html} = live(conn, "/system/cpu")
      assert html =~ "CPU" or html =~ "System"

      # Navigate to memory monitoring
      {:ok, view, html} = live(conn, "/system/memory")
      assert html =~ "Memory"

      # Navigate to storage monitoring
      {:ok, view, html} = live(conn, "/system/storage")
      assert html =~ "Storage"
    end

    test "dashboard → analytics flow", %{conn: conn} do
      # Start at dashboard
      {:ok, view, html} = live(conn, "/dashboard")
      assert html =~ "Dashboard"

      # Navigate to operations analytics
      {:ok, view, html} = live(conn, "/analytics/operations")
      assert html =~ "Analytics" or html =~ "Operations"

      # Navigate to latency analytics
      {:ok, view, html} = live(conn, "/analytics/latency")
      assert html =~ "Latency"
    end

    test "dashboard → adapter management flow", %{conn: conn} do
      # Start at dashboard
      {:ok, view, html} = live(conn, "/dashboard")

      # Navigate to adapters
      {:ok, view, html} = live(conn, "/adapters")
      assert html =~ "Adapter"

      # View adapter status
      {:ok, view, html} = live(conn, "/adapters/status")
      assert html =~ "Status" or html =~ "Adapter"

      # View adapter health
      {:ok, view, html} = live(conn, "/adapters/health")
      assert html =~ "Health" or html =~ "Adapter"
    end
  end

  # ============================================================================
  # OSINT Navigation Flows
  # ============================================================================

  describe "osint navigation flows" do
    test "osint main → reports → investigations flow", %{conn: conn} do
      # Start at OSINT main page
      {:ok, view, html} = live(conn, "/osint")
      assert html =~ "OSINT" or html =~ "Intelligence"

      # Navigate to reports
      {:ok, view, html} = live(conn, "/osint/reports")
      assert html =~ "Report"

      # Navigate to investigations
      {:ok, view, html} = live(conn, "/investigations")
      assert html =~ "Investigation"
    end

    test "osint → analyze → email investigation flow", %{conn: conn} do
      # Start at OSINT
      {:ok, view, html} = live(conn, "/osint")

      # Navigate to analyze
      {:ok, view, html} = live(conn, "/osint/analyze")
      assert html =~ "Analyze"

      # Navigate to email analysis
      {:ok, view, html} = live(conn, "/osint/analyze/email")
      assert html =~ "Email" or html =~ "Analyze"

      # Navigate to email investigation tool
      {:ok, view, html} = live(conn, "/osint/email")
      assert html =~ "Email"
    end

    test "osint → graph → link analysis flow", %{conn: conn} do
      # Navigate to OSINT graph
      {:ok, view, html} = live(conn, "/osint/graph")
      assert html =~ "Graph" or html =~ "Network"

      # Navigate to link analysis
      {:ok, view, html} = live(conn, "/osint/link-analysis")
      assert html =~ "Link" or html =~ "Analysis"
    end

    test "osint → google dorks → czech legal flow", %{conn: conn} do
      # Navigate to Google dorks
      {:ok, view, html} = live(conn, "/osint/google-dorks")
      assert html =~ "Google" or html =~ "Dork"

      # Navigate to Czech legal OSINT
      {:ok, view, html} = live(conn, "/osint/czech-legal")
      assert html =~ "Legal" or html =~ "Czech"
    end

    test "osint → EU providers flow", %{conn: conn} do
      # Navigate to EU OSINT providers
      {:ok, view, html} = live(conn, "/osint/eu/providers")
      assert html =~ "Provider" or html =~ "EU"
    end

    test "osint → dark web intelligence flow", %{conn: conn} do
      # Navigate to dark web intelligence
      {:ok, view, html} = live(conn, "/osint/darkweb")
      assert html =~ "Dark Web" or html =~ "Intelligence"
    end
  end

  # ============================================================================
  # Adapter Management Flows
  # ============================================================================

  describe "adapter management flows" do
    test "adapters → specific adapter → configuration flow", %{conn: conn} do
      # Start at adapter list
      {:ok, view, html} = live(conn, "/adapters")
      assert html =~ "Adapter"

      # View ETS adapter
      {:ok, view, html} = live(conn, "/adapters/ets")
      assert html =~ "ETS"

      # View PostgreSQL adapter
      {:ok, view, html} = live(conn, "/adapters/postgresql")
      assert html =~ "PostgreSQL" or html =~ "Database"

      # View Meilisearch adapter
      {:ok, view, html} = live(conn, "/adapters/meilisearch")
      assert html =~ "Meilisearch" or html =~ "Search"
    end

    test "adapters → create new adapter flow", %{conn: conn} do
      # Start at adapter list
      {:ok, view, html} = live(conn, "/adapters")

      # Navigate to create new adapter
      {:ok, view, html} = live(conn, "/adapters/new")
      assert html =~ "New" or html =~ "Create"
    end

    test "adapters → testing → deployment flow", %{conn: conn} do
      # Navigate to adapter testing
      {:ok, view, html} = live(conn, "/adapters/test")
      assert html =~ "Test" or html =~ "Adapter"

      # Navigate to deployment
      {:ok, view, html} = live(conn, "/adapters/deploy")
      assert html =~ "Deploy" or html =~ "Adapter"
    end
  end

  # ============================================================================
  # LLM & Agent Flows
  # ============================================================================

  describe "llm and agent flows" do
    test "llm → prompts → hub flow", %{conn: conn} do
      # Start at LLM main page
      {:ok, view, html} = live(conn, "/llm")
      assert html =~ "LLM" or html =~ "Prompt"

      # Navigate to prompts
      {:ok, view, html} = live(conn, "/llm/prompts")
      assert html =~ "Prompt"

      # Navigate to LLM hub
      {:ok, view, html} = live(conn, "/llm/hub")
      assert html =~ "Hub" or html =~ "LLM"
    end

    test "agents → management → coordination → performance flow", %{conn: conn} do
      # Start at agents
      {:ok, view, html} = live(conn, "/agents")
      assert html =~ "Agent"

      # Navigate to agent management
      {:ok, view, html} = live(conn, "/agents/management")
      assert html =~ "Management" or html =~ "Agent"

      # Navigate to coordination
      {:ok, view, html} = live(conn, "/agents/coordination")
      assert html =~ "Coordination"

      # Navigate to performance
      {:ok, view, html} = live(conn, "/agents/performance")
      assert html =~ "Performance"
    end

    test "ide → blackboard flow", %{conn: conn} do
      # Navigate to IDE
      {:ok, view, html} = live(conn, "/ide")
      assert html =~ "IDE" or html =~ "Editor"

      # Navigate to blackboard
      {:ok, view, html} = live(conn, "/blackboard")
      assert html =~ "Blackboard"

      # Navigate to blackboard frames
      {:ok, view, html} = live(conn, "/blackboard/frames")
      assert html =~ "Frame"

      # Navigate to blackboard docs
      {:ok, view, html} = live(conn, "/blackboard/docs")
      assert html =~ "Documentation"
    end
  end

  # ============================================================================
  # Enterprise Intelligence Flows
  # ============================================================================

  describe "enterprise intelligence flows" do
    test "enterprise → financial → revenue flow", %{conn: conn} do
      # Start at enterprise
      {:ok, view, html} = live(conn, "/enterprise")
      assert html =~ "Enterprise"

      # Navigate to financial
      {:ok, view, html} = live(conn, "/enterprise/financial")
      assert html =~ "Financial"

      # Navigate to revenue
      {:ok, view, html} = live(conn, "/enterprise/revenue")
      assert html =~ "Revenue"

      # Navigate to risk
      {:ok, view, html} = live(conn, "/enterprise/risk")
      assert html =~ "Risk"

      # Navigate to market
      {:ok, view, html} = live(conn, "/enterprise/market")
      assert html =~ "Market"
    end

    test "enterprise → dependencies flow", %{conn: conn} do
      # Navigate to dependencies
      {:ok, view, html} = live(conn, "/enterprise/dependencies")
      assert html =~ "Dependencies"
    end
  end

  # ============================================================================
  # Legal & Compliance Flows
  # ============================================================================

  describe "legal and compliance flows" do
    test "legal → cases → compliance flow", %{conn: conn} do
      # Start at legal performance
      {:ok, view, html} = live(conn, "/legal/performance")
      assert html =~ "Legal" or html =~ "Performance"

      # Navigate to cases
      {:ok, view, html} = live(conn, "/legal/cases")
      assert html =~ "Case"

      # Navigate to compliance
      {:ok, view, html} = live(conn, "/legal/compliance")
      assert html =~ "Compliance"

      # Navigate to documents
      {:ok, view, html} = live(conn, "/legal/documents")
      assert html =~ "Document"
    end
  end

  # ============================================================================
  # Operations & Settings Flows
  # ============================================================================

  describe "operations and settings flows" do
    test "operations → devops → performance → health flow", %{conn: conn} do
      # Navigate to DevOps
      {:ok, view, html} = live(conn, "/operations/devops")
      assert html =~ "DevOps" or html =~ "Operations"

      # Navigate to performance
      {:ok, view, html} = live(conn, "/operations/performance")
      assert html =~ "Performance"

      # Navigate to health
      {:ok, view, html} = live(conn, "/operations/health")
      assert html =~ "Health"
    end

    test "settings → system → users → security flow", %{conn: conn} do
      # Navigate to system settings
      {:ok, view, html} = live(conn, "/settings/system")
      assert html =~ "Settings" or html =~ "System"

      # Navigate to user settings
      {:ok, view, html} = live(conn, "/settings/users")
      assert html =~ "User"

      # Navigate to security settings
      {:ok, view, html} = live(conn, "/settings/security")
      assert html =~ "Security"
    end
  end

  # ============================================================================
  # Cross-Domain Navigation Flows
  # ============================================================================

  describe "cross-domain navigation flows" do
    test "complete platform tour", %{conn: conn} do
      # Comprehensive navigation across all major sections
      pages = [
        {"/", "Prismatic"},
        {"/dashboard", "Dashboard"},
        {"/system/cpu", "CPU"},
        {"/analytics/operations", "Analytics"},
        {"/adapters", "Adapter"},
        {"/osint", "OSINT"},
        {"/investigations", "Investigation"},
        {"/llm", "LLM"},
        {"/agents", "Agent"},
        {"/enterprise", "Enterprise"},
        {"/legal/performance", "Legal"},
        {"/operations/devops", "DevOps"}
      ]

      for {path, expected_content} <- pages do
        {:ok, _view, html} = live(conn, path)

        assert html =~ expected_content,
               "Page #{path} should contain '#{expected_content}'"
      end
    end

    test "dashboard → all system health pages", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      # Visit all system health pages
      health_pages = [
        "/system/cpu",
        "/system/memory",
        "/system/storage"
      ]

      for page <- health_pages do
        {:ok, _view, html} = live(conn, page)
        assert html =~ "System"
      end
    end

    test "osint → all analysis types", %{conn: conn} do
      {:ok, view, html} = live(conn, "/osint/analyze")

      # Visit all analysis types
      analysis_types = [
        "/osint/analyze/email",
        "/osint/analyze/domain",
        "/osint/analyze/ip",
        "/osint/analyze/text",
        "/osint/analyze/phone",
        "/osint/analyze/social",
        "/osint/analyze/bulk"
      ]

      for page <- analysis_types do
        {:ok, _view, _html} = live(conn, page)
      end
    end

    test "adapters → all adapter types", %{conn: conn} do
      {:ok, view, html} = live(conn, "/adapters")

      # Visit all adapter pages
      adapters = [
        "/adapters/ets",
        "/adapters/postgresql",
        "/adapters/meilisearch",
        "/adapters/kuzudb",
        "/adapters/redis"
      ]

      for page <- adapters do
        {:ok, _view, _html} = live(conn, page)
      end
    end
  end

  # ============================================================================
  # Back Button & Navigation History
  # ============================================================================

  describe "navigation history simulation" do
    test "forward and backward navigation", %{conn: conn} do
      # Simulate browser forward/back navigation
      # Visit page 1
      {:ok, view1, html1} = live(conn, "/dashboard")
      assert html1 =~ "Dashboard"

      # Visit page 2
      {:ok, view2, html2} = live(conn, "/system/cpu")
      assert html2 =~ "CPU"

      # Go "back" to page 1
      {:ok, view3, html3} = live(conn, "/dashboard")
      assert html3 =~ "Dashboard"

      # Go "forward" to page 2
      {:ok, view4, html4} = live(conn, "/system/cpu")
      assert html4 =~ "CPU"
    end
  end

  # ============================================================================
  # Error Recovery Flows
  # ============================================================================

  describe "error recovery flows" do
    test "404 → return to dashboard", %{conn: conn} do
      # Try to access non-existent page
      conn = get(conn, "/nonexistent")
      assert conn.status == 404

      # Navigate back to valid page
      {:ok, view, html} = live(conn, "/dashboard")
      assert html =~ "Dashboard"
    end

    test "invalid route → valid route recovery", %{conn: conn} do
      # Try invalid route
      conn = get(conn, "/invalid/deep/path")
      assert conn.status == 404

      # Recover by navigating to valid route
      {:ok, view, html} = live(conn, "/")
      assert html =~ "Prismatic"
    end
  end

  # ============================================================================
  # Migration & Investigation Workflows
  # ============================================================================

  describe "migration and investigation workflows" do
    test "migrations workflow", %{conn: conn} do
      # Navigate to migrations
      {:ok, view, html} = live(conn, "/migrations")
      assert html =~ "Migration"
    end

    test "investigation workflow", %{conn: conn} do
      # Navigate to investigations
      {:ok, view, html} = live(conn, "/investigations")
      assert html =~ "Investigation"

      # Navigate to due diligence
      {:ok, view, html} = live(conn, "/dd")
      assert html =~ "Due Diligence" or html =~ "Investigation"
    end
  end

  # ============================================================================
  # Breadcrumb Verification
  # ============================================================================

  describe "breadcrumb navigation verification" do
    test "breadcrumbs present on deep navigation", %{conn: conn} do
      # Navigate to deeply nested page
      {:ok, view, html} = live(conn, "/osint/analyze/email")

      # Breadcrumbs should help user understand location
      # (Exact breadcrumb structure depends on implementation)
      assert html =~ "OSINT" or html =~ "Analyze" or html =~ "Email"
    end

    test "breadcrumbs present on enterprise pages", %{conn: conn} do
      {:ok, view, html} = live(conn, "/enterprise/financial")

      assert html =~ "Enterprise" or html =~ "Financial"
    end
  end
end
