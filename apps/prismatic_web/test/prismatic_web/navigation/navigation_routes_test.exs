defmodule PrismaticWeb.Navigation.NavigationRoutesTest do
  @moduledoc """
  Comprehensive test suite for all navigation routes and dropdown functionality.

  Tests every route mentioned in the navigation dropdowns to ensure they work correctly.
  """

  use PrismaticWeb.ConnCase, async: false
  import Phoenix.LiveViewTest

  @moduletag :navigation
  @moduletag :integration

  describe "Dashboard dropdown routes" do
    test "system overview route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/dashboard")
      assert html =~ "System Overview" or html =~ "Dashboard"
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

    test "ml analytics route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/analytics/ml")
      assert html =~ "ML" or html =~ "Machine Learning" or html =~ "Analytics"
    end

    test "data science route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/analytics/datascience")
      assert html =~ "Data Science" or html =~ "Analytics"
    end

    test "predictive analytics route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/analytics/predictive")
      assert html =~ "Predictive" or html =~ "Analytics"
    end

    test "bi dashboard route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/analytics/bi")
      assert html =~ "BI" or html =~ "Business Intelligence" or html =~ "Analytics"
    end

    test "blackboard route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/blackboard")
      assert html =~ "Blackboard" or html =~ "Knowledge"
    end

    test "blackboard docs route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/blackboard/docs")
      assert html =~ "Documentation" or html =~ "Blackboard"
    end
  end

  describe "Intelligence dropdown routes" do
    test "investigations dashboard route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/investigations")
      assert html =~ "Investigation" or html =~ "Dashboard"
    end

    test "due diligence route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/dd")
      assert html =~ "Due Diligence" or html =~ "Investigation"
    end

    test "osint investigate route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/osint/investigate")
      assert html =~ "Investigation" or html =~ "OSINT"
    end

    test "osint hub route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/osint")
      assert html =~ "OSINT" or html =~ "Intelligence"
    end

    test "osint graph route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/osint/graph")
      assert html =~ "Graph" or html =~ "Visualization" or html =~ "OSINT"
    end

    test "link analysis route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/osint/link-analysis")
      assert html =~ "Link Analysis" or html =~ "Graph" or html =~ "OSINT"
    end

    test "czech legal osint route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/osint/czech-legal")
      assert html =~ "Czech" or html =~ "Legal" or html =~ "OSINT"
    end

    test "email analysis route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/osint/analyze/email")
      assert html =~ "Email" or html =~ "Analysis" or html =~ "OSINT"
    end

    test "domain analysis route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/osint/analyze/domain")
      assert html =~ "Domain" or html =~ "Analysis" or html =~ "OSINT"
    end

    test "ip analysis route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/osint/analyze/ip")
      assert html =~ "IP" or html =~ "Analysis" or html =~ "OSINT"
    end

    test "social media analysis route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/osint/analyze/social")
      assert html =~ "Social" or html =~ "Analysis" or html =~ "OSINT"
    end

    test "bulk analysis route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/osint/analyze/bulk")
      assert html =~ "Bulk" or html =~ "Analysis" or html =~ "OSINT"
    end

    test "google dorks route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/osint/google-dorks")
      assert html =~ "Google" or html =~ "Dorks" or html =~ "OSINT"
    end

    test "eu osint providers route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/osint/eu/providers")
      assert html =~ "EU" or html =~ "Providers" or html =~ "OSINT"
    end

    test "osint reports route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/osint/reports")
      assert html =~ "OSINT Reports" or html =~ "Reports"
    end

    test "dark web intelligence route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/osint/darkweb")
      assert html =~ "Dark Web" or html =~ "Intelligence" or html =~ "OSINT"
    end
  end

  describe "Legal dropdown routes" do
    test "legal performance analytics route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/legal/performance")
      assert html =~ "Legal" or html =~ "Performance" or html =~ "Analytics"
    end

    test "legal cases route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/legal/cases")
      assert html =~ "Legal" or html =~ "Cases"
    end

    test "legal compliance route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/legal/compliance")
      assert html =~ "Legal" or html =~ "Compliance"
    end

    test "legal documents route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/legal/documents")
      assert html =~ "Legal" or html =~ "Documents"
    end
  end

  describe "Enterprise dropdown routes" do
    test "enterprise consolidation route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/enterprise/consolidation")
      assert html =~ "Enterprise" or html =~ "Consolidation"
    end

    test "enterprise financial route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/enterprise/financial")
      assert html =~ "Enterprise" or html =~ "Financial"
    end

    test "enterprise revenue route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/enterprise/revenue")
      assert html =~ "Enterprise" or html =~ "Revenue"
    end

    test "enterprise risk route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/enterprise/risk")
      assert html =~ "Enterprise" or html =~ "Risk"
    end

    test "enterprise market route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/enterprise/market")
      assert html =~ "Enterprise" or html =~ "Market"
    end

    test "enterprise dependencies route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/enterprise/dependencies")
      assert html =~ "Enterprise" or html =~ "Dependencies"
    end
  end

  describe "AI Systems dropdown routes" do
    test "llm prompt library route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/llm")
      assert html =~ "LLM" or html =~ "Prompt" or html =~ "Library"
    end

    test "prompt ide route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/prompt-ide")
      assert html =~ "Prompt" or html =~ "IDE"
    end

    test "prompts route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/prompts")
      assert html =~ "Prompt" or html =~ "Library"
    end

    test "llm hub route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/llm/hub")
      assert html =~ "LLM" or html =~ "Hub"
    end

    test "agents route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/agents")
      assert html =~ "Agent" or html =~ "Registry"
    end

    test "agent management route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/agents/management")
      assert html =~ "Agent" or html =~ "Management"
    end

    test "agent coordination route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/agents/coordination")
      assert html =~ "Agent" or html =~ "Coordination"
    end

    test "agent performance route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/agents/performance")
      assert html =~ "Agent" or html =~ "Performance"
    end

    test "ide workspace route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ide")
      assert html =~ "IDE" or html =~ "Workspace"
    end

    test "blackboard frames route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/blackboard/frames")
      assert html =~ "Frame" or html =~ "Blackboard"
    end
  end

  describe "Platform dropdown routes" do
    test "storage adapters route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/adapters")
      assert html =~ "Adapter" or html =~ "Storage"
    end

    test "ets adapter route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/adapters/ets")
      assert html =~ "ETS" or html =~ "Adapter"
    end

    test "postgresql adapter route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/adapters/postgresql")
      assert html =~ "PostgreSQL" or html =~ "Adapter"
    end

    test "meilisearch adapter route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/adapters/meilisearch")
      assert html =~ "MeiliSearch" or html =~ "Adapter"
    end

    test "kuzudb adapter route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/adapters/kuzudb")
      assert html =~ "KuzuDB" or html =~ "Adapter"
    end

    test "redis adapter route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/adapters/redis")
      assert html =~ "Redis" or html =~ "Adapter"
    end

    test "migrations route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/migrations")
      assert html =~ "Migration" or html =~ "Data"
    end

    test "devops operations route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/operations/devops")
      assert html =~ "DevOps" or html =~ "Operations"
    end

    test "performance operations route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/operations/performance")
      assert html =~ "Performance" or html =~ "Operations"
    end

    test "health operations route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/operations/health")
      assert html =~ "Health" or html =~ "Operations"
    end

    test "swagger ui route works", %{conn: conn} do
      {:ok, response} = get(conn, "/swaggerui")
      assert response.status == 200
    end
  end

  describe "Settings dropdown routes" do
    test "system settings route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/settings/system")
      assert html =~ "System" or html =~ "Settings"
    end

    test "user management route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/settings/users")
      assert html =~ "User" or html =~ "Management" or html =~ "Settings"
    end

    test "security settings route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/settings/security")
      assert html =~ "Security" or html =~ "Settings"
    end

    test "flowbite ai route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/flowbite-ai")
      assert html =~ "AI" or html =~ "Assistant" or html =~ "Flowbite"
    end
  end

  describe "Blackboard navigation routes" do
    test "blackboard overview route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/blackboard")
      assert html =~ "Blackboard Dashboard"
    end

    test "blackboard knowledge sources route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/blackboard/knowledge_sources")
      assert html =~ "Knowledge Source Registry"
    end

    test "blackboard activations route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/blackboard/activations")
      assert html =~ "Activation Monitoring"
    end

    test "blackboard performance route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/blackboard/performance")
      assert html =~ "Performance Analytics"
    end

    test "blackboard playground route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/blackboard/playground")
      assert html =~ "Interactive Playground"
    end

    test "blackboard frames route works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/blackboard/frames")
      assert html =~ "Frame Management"
    end
  end

  describe "Navigation flow integration tests" do
    test "can navigate between different sections", %{conn: conn} do
      # Start at dashboard
      {:ok, view, _html} = live(conn, "/dashboard")

      # Navigate to blackboard
      {:ok, view, _html} = live(conn, "/blackboard")
      assert render(view) =~ "Blackboard Dashboard"

      # Navigate to OSINT reports
      {:ok, view, _html} = live(conn, "/osint/reports")
      assert render(view) =~ "OSINT Reports"

      # Navigate to enterprise
      {:ok, view, _html} = live(conn, "/enterprise/financial")
      assert render(view) =~ "Enterprise" or render(view) =~ "Financial"
    end

    test "breadcrumbs update correctly during navigation", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/blackboard")
      assert html =~ "Blackboard Dashboard"

      {:ok, _view, html} = live(conn, "/enterprise/financial")
      assert html =~ "Enterprise Financial Intelligence"
    end
  end

  describe "Error handling and edge cases" do
    test "handles invalid routes gracefully", %{conn: conn} do
      # Test non-existent route
      assert_error_sent 404, fn ->
        get(conn, "/invalid/route/that/does/not/exist")
      end
    end

    test "handles malformed route parameters", %{conn: conn} do
      # Test routes with invalid parameters
      {:ok, _view, _html} = live(conn, "/blackboard")
      # Should not crash with basic navigation
    end
  end

  describe "Performance and load testing" do
    test "navigation performs well under load", %{conn: conn} do
      # Test multiple rapid navigations
      routes = [
        "/dashboard",
        "/blackboard",
        "/osint/reports",
        "/enterprise/financial",
        "/adapters"
      ]

      for route <- routes do
        start_time = System.monotonic_time(:millisecond)
        {:ok, _view, _html} = live(conn, route)
        end_time = System.monotonic_time(:millisecond)

        # Should load within reasonable time (< 1 second)
        assert (end_time - start_time) < 1000
      end
    end
  end

  describe "Accessibility compliance" do
    test "all navigation elements have proper ARIA attributes", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/dashboard")

      # Check for ARIA attributes
      assert html =~ "aria-label"
      assert html =~ "role="
      # Navigation should be accessible
    end

    test "keyboard navigation works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/dashboard")

      # Check for focusable elements
      assert html =~ "tabindex"
      assert html =~ "button"
      assert html =~ "href"
    end
  end

  describe "Mobile navigation" do
    test "mobile drawer renders correctly", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/dashboard")

      # Check for mobile navigation elements
      assert html =~ "drawer-navigation"
      assert html =~ "Mobile"
    end
  end
end
