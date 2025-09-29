defmodule PrismaticWeb.LandingLiveComprehensiveRegressionTest do
  @moduledoc """
  COMPREHENSIVE REGRESSION TEST SUITE for Prismatic Platform Landing Page
  
  This is the master regression test ensuring ALL landing page functionality works correctly.
  Tests all navigation links, verifies all routes are accessible, and validates the 
  complete user experience.
  
  CRITICAL: This test MUST pass before any deployment.
  """
  use PrismaticWeb.ConnCase
  import Phoenix.LiveViewTest

  @all_critical_routes [
    # Core Platform
    "/dashboard",
    "/llm", 
    "/blackboard",
    "/flowbite-ai",
    "/ide",
    
    # Storage & Adapters
    "/adapters",
    "/adapters/health",
    "/adapters/test",
    "/migrations",
    
    # System Health
    "/system/cpu",
    "/system/memory", 
    "/system/storage",
    
    # Analytics
    "/analytics/operations",
    "/analytics/latency",
    "/analytics/bi",
    
    # OSINT Intelligence
    "/osint",
    "/osint/graph",
    "/osint/analyze",
    "/osint/email",
    "/osint/darkweb",
    "/osint/breach",
    "/osint/social",
    "/osint/czech-legal",
    "/osint/reports",
    "/osint/eu/providers",
    
    # Enterprise Suite
    "/enterprise",
    "/enterprise/consolidation",
    "/enterprise/financial",
    "/enterprise/revenue",
    "/enterprise/risk",
    "/enterprise/market",
    "/enterprise/dependencies",
    
    # Legal Performance
    "/legal/performance",
    "/legal/cases",
    "/legal/compliance",
    "/legal/documents",
    
    # Agents
    "/agents"
  ]

  describe "CRITICAL: Landing Page Regression Tests" do
    test "landing page renders without errors", %{conn: conn} do
      {:ok, view, html} = live(conn, "/")
      
      # Core rendering validation
      assert html =~ "Prismatic"
      assert html =~ "Platform"
      assert view.assigns.page_title =~ "Prismatic Platform"
      
      # Must not have any errors
      refute html =~ "error"
      refute html =~ "undefined"
      refute html =~ "nil"
    end

    test "ALL hero section CTAs are present and working", %{conn: conn} do
      {:ok, view, html} = live(conn, "/")
      
      # Primary CTAs must be present
      assert has_element?(view, "a[href='/dashboard']", "Explore Dashboard")
      assert has_element?(view, "a[href='/osint']", "Start Investigation") 
      
      # Verify CTA styling is correct
      assert html =~ "Launch Dashboard"
      assert html =~ "OSINT Intelligence"
      assert html =~ "Enterprise Suite"
    end

    test "ALL platform statistics are displayed correctly", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")
      
      # Critical platform stats must be shown
      assert html =~ "6+"  # Storage Backends
      assert html =~ "27k+"  # OSINT Sources
      assert html =~ "15+"  # AI Agents
      assert html =~ "Real-time Analytics"
    end

    test "ALL six major feature sections are present and complete", %{conn: conn} do
      {:ok, view, html} = live(conn, "/")
      
      # Storage Ecosystem
      assert html =~ "Storage Ecosystem"
      assert html =~ "Unified abstraction layer"
      assert has_element?(view, "button[phx-value-path='/adapters']")
      
      # OSINT Intelligence
      assert html =~ "OSINT Intelligence"
      assert html =~ "27k+ European sources"
      assert has_element?(view, "button[phx-value-path='/osint']")
      
      # Enterprise Suite
      assert html =~ "Enterprise Suite"
      assert html =~ "business intelligence"
      assert has_element?(view, "button[phx-value-path='/enterprise']")
      
      # Legal Performance
      assert html =~ "Legal Performance"
      assert html =~ "case management"
      assert has_element?(view, "button[phx-value-path='/legal']")
      
      # AI Agent Hub
      assert html =~ "AI Agent Hub"
      assert html =~ "15+ specialized AI agents"
      assert has_element?(view, "button[phx-value-path='/flowbite-ai']")
      
      # Analytics & Monitoring
      assert html =~ "Analytics & Monitoring"
      assert html =~ "Real-time dashboards"
      assert has_element?(view, "button[phx-value-path='/analytics']")
    end

    test "ALL navigation links work and lead to valid routes", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")
      
      # Test critical navigation paths
      Enum.each(@all_critical_routes, fn route ->
        # Verify the route exists in our router
        assert_route_exists(conn, route)
        
        # For routes linked from landing page, verify links exist
        if route in ["/dashboard", "/osint", "/enterprise", "/adapters", "/analytics", "/legal", "/llm", "/agents", "/flowbite-ai"] do
          assert has_element?(view, "a[href='#{route}'], button[phx-value-path='#{route}']")
        end
      end)
    end

    test "responsive design classes are properly implemented", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")
      
      # Critical responsive classes must be present
      assert html =~ "grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3"
      assert html =~ "flex flex-col sm:flex-row"
      assert html =~ "text-4xl md:text-6xl"
      assert html =~ "px-6 sm:px-8 lg:px-12"
    end

    test "accessibility standards are maintained", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")
      
      # Proper heading hierarchy
      assert html =~ "<h1"
      assert html =~ "<h2"
      assert html =~ "<h3"
      
      # Semantic HTML structure
      assert html =~ "<section"
      assert html =~ "<p"
      
      # No accessibility anti-patterns
      refute html =~ "onclick="
      refute html =~ "javascript:"
    end

    test "Flowbite design system compliance", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")
      
      # Mandatory Flowbite classes
      assert html =~ "bg-indigo-600"
      assert html =~ "text-indigo-600"
      assert html =~ "rounded-xl"
      assert html =~ "shadow-lg"
      assert html =~ "hover:shadow-xl"
      assert html =~ "transition-all"
      assert html =~ "duration-300"
    end

    test "performance characteristics are optimal", %{conn: conn} do
      start_time = System.monotonic_time()
      {:ok, _view, html} = live(conn, "/")
      end_time = System.monotonic_time()
      
      load_time = System.convert_time_unit(end_time - start_time, :native, :millisecond)
      
      # Landing page must load quickly
      assert load_time < 1000  # Less than 1 second
      
      # HTML size should be reasonable
      html_size = byte_size(html)
      assert html_size > 10000  # Has substantial content
      assert html_size < 500000  # Not bloated
    end

    test "no broken links or missing assets", %{conn: conn} do
      {:ok, view, html} = live(conn, "/")
      
      # No broken image references
      refute html =~ "alt=\"broken\""
      refute html =~ "src=\"undefined\""
      
      # All SVG icons should be properly embedded
      assert html =~ "<svg"
      
      # Navigation elements should be properly linked
      links = view |> element("a") |> render() |> Floki.find("a")
      assert length(links) > 10  # Should have multiple navigation links
    end

    test "all interactive elements are functional", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")
      
      # Test navigation event handling
      assert has_element?(view, "[phx-click='navigate_to']")
      
      # Test that navigation events can be triggered
      view
      |> element("button[phx-click='navigate_to'][phx-value-path='/dashboard']")
      |> render_click()
      
      # Should redirect to dashboard
      assert_redirected(view, to: "/dashboard")
    end

    test "content accuracy and completeness", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")
      
      # Key platform descriptions must be accurate
      assert html =~ "unified storage"
      assert html =~ "OSINT capabilities"
      assert html =~ "enterprise analytics"
      assert html =~ "AI-powered automation"
      
      # Technology stack must be mentioned
      assert html =~ "Elixir"
      assert html =~ "Phoenix"
      assert html =~ "PostgreSQL"
      assert html =~ "Meilisearch"
      assert html =~ "Chart.js"
      assert html =~ "Flowbite"
    end
  end

  describe "INTEGRATION: End-to-End Navigation" do
    test "complete user journey from landing to features", %{conn: conn} do
      # Start at landing page
      {:ok, view, _html} = live(conn, "/")
      
      # Test hero CTA journey
      dashboard_link = view |> element("a[href='/dashboard']")
      assert render(dashboard_link) =~ "Explore Dashboard"
      
      osint_link = view |> element("a[href='/osint']")
      assert render(osint_link) =~ "Start Investigation"
      
      # Test feature section navigation
      storage_button = view |> element("button[phx-value-path='/adapters']")
      assert render(storage_button) =~ "Explore Adapters"
      
      enterprise_button = view |> element("button[phx-value-path='/enterprise']")
      assert render(enterprise_button) =~ "View Analytics"
    end

    test "mobile navigation experience", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")
      
      # Mobile-specific responsive classes
      assert html =~ "flex flex-col sm:flex-row"
      assert html =~ "text-center"
      assert html =~ "grid grid-cols-2 md:grid-cols-4"
      
      # Buttons should stack on mobile
      assert html =~ "gap-6"
    end
  end

  # Helper function to verify routes exist
  defp assert_route_exists(conn, route) do
    try do
      conn = get(conn, route)
      # Should not be 404
      refute conn.status == 404
    rescue
      # If route doesn't exist in test, that's also an error
      _error -> flunk("Route #{route} does not exist or is not accessible")
    end
  end
end
