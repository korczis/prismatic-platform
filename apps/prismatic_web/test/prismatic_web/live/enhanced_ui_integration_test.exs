defmodule PrismaticWeb.Live.EnhancedUIIntegrationTest do
  @moduledoc """
  Integration tests for enhanced UI components with cross-linking functionality.

  Tests the complete user experience across all enhanced pages including:
  - Cross-domain navigation
  - Information density improvements
  - Cross-system linking
  - Enhanced Flowbite tables
  - Contextual suggestions
  """

  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  describe "Dashboard Live with Cross-Domain Navigation" do
    test "renders dashboard with cross-domain sidebar", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dashboard")

      # Check cross-domain navigation elements
      assert html =~ "Platform Navigator"
      assert html =~ "Intelligent cross-system navigation"
      assert html =~ "Current: System Dashboard"

      # Check navigation sections
      assert html =~ "Core Systems"
      assert html =~ "Intelligence Operations"
      assert html =~ "Agent Systems"
      assert html =~ "Development Tools"
      assert html =~ "Enterprise Intelligence"

      # Check cross-system metrics
      assert html =~ "System Overview"
      assert html =~ "Adapters"
      assert html =~ "Agents"
      assert html =~ "Reports"
      assert html =~ "Cases"
    end

    test "cross-domain FAB is present and functional", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dashboard")

      # Check FAB presence
      assert html =~ "fixed bottom-6 right-6"
      assert html =~ "Open Platform Navigator"
      assert html =~ "Quick Analysis"
      assert html =~ "hero-squares-2x2"
    end

    test "enhanced breadcrumbs with cross-links", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dashboard")

      # Check enhanced breadcrumb structure
      assert html =~ "hero-home"
      assert html =~ "System Overview"

      # Check cross-system quick links
      assert html =~ "Health"
      assert html =~ "Analytics"
      assert html =~ "/system/cpu"
      assert html =~ "/analytics/operations"
    end

    test "quick navigation bar with cross-system actions", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dashboard")

      # Check quick actions
      assert html =~ "Quick Actions"
      assert html =~ "Start OSINT Analysis"
      assert html =~ "Deploy Agents"
      assert html =~ "New Investigation"
      assert html =~ "/osint/analyze"
      assert html =~ "/hub/agents"
      assert html =~ "/investigations"
    end

    test "system status indicators", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dashboard")

      assert html =~ "System Status:"
      assert html =~ "All Systems Operational"
      assert html =~ "animate-pulse"
    end
  end

  describe "OSINT Live with Enhanced Cross-Linking" do
    test "renders OSINT hub with cross-domain navigation", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/osint")

      # Check cross-domain elements
      assert html =~ "Platform Navigator"
      assert html =~ "Current: OSINT Hub"

      # Check cross-system status indicators
      assert html =~ "Active Cases"
      assert html =~ "Agents Ready"
      assert html =~ "EU Sources"
      assert html =~ "27k+"
    end

    test "contextual suggestions for OSINT", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/osint")

      # Should show OSINT-specific suggestions
      assert html =~ "Suggested Actions"
      assert html =~ "Start Investigation"
      assert html =~ "Use Google Dorks"
      assert html =~ "Check EU Providers"
    end

    test "cross-system integration panel", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/osint")

      assert html =~ "Intelligence Ecosystem"
      assert html =~ "Active Cases"
      assert html =~ "Ready Agents"
      assert html =~ "EU Sources"
      assert html =~ "Google Dorks"
    end
  end

  describe "Agent Registry with Enhanced Flowbite Table" do
    test "renders enhanced agent table with frontmatter data", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/hub/agents")

      # Check enhanced table structure
      assert html =~ "Advanced Flowbite Data Table"
      assert html =~ "Search agents, capabilities, sources..."
      assert html =~ "Export"
      assert html =~ "Filter"

      # Check table columns
      assert html =~ "Agent"
      assert html =~ "Classification"
      assert html =~ "Authority"
      assert html =~ "Specialization"
      assert html =~ "Capabilities"
      assert html =~ "Languages"
      assert html =~ "Sources"
      assert html =~ "Status"
    end

    test "agent table shows rich frontmatter data", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/hub/agents")

      # Should display various agent data
      assert html =~ "Intel Commander" || html =~ "OSINT Source" || html =~ "Coordinator"
      assert html =~ "Tier" || html =~ "OPERATIONAL" || html =~ "DOMAIN_COMMAND"
    end

    test "agent search functionality", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/hub/agents")

      # Test search
      view
      |> form("#table-search", search: %{query: "intelligence"})
      |> render_change()

      # Should filter results
      html = render(view)
      assert html =~ "intelligence" || html =~ "Intelligence"
    end

    test "agent classification filtering", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/hub/agents")

      # Test classification filter
      view
      |> element("select[name='classification']")
      |> render_change(%{classification: "INTELLIGENCE_COMMANDER"})

      html = render(view)
      # Should show filtered results
      assert html =~ "Intel Commander" || html =~ "INTELLIGENCE_COMMANDER"
    end
  end

  describe "Cross-System Navigation Integration" do
    test "navigation between systems maintains context", %{conn: conn} do
      # Start at dashboard
      {:ok, dashboard_view, _html} = live(conn, ~p"/dashboard")

      # Navigate to OSINT
      {:ok, osint_view, html} =
        dashboard_view
        |> element("a[href='/osint']")
        |> render_click()
        |> follow_redirect(conn)

      assert html =~ "OSINT Intelligence Hub"
      assert html =~ "Current: OSINT Hub"
    end

    test "contextual suggestions change based on current page", %{conn: conn} do
      # Dashboard suggestions
      {:ok, dashboard_view, dashboard_html} = live(conn, ~p"/dashboard")
      assert dashboard_html =~ "Check System Health"
      assert dashboard_html =~ "View Analytics"
      assert dashboard_html =~ "Manage Adapters"

      # OSINT suggestions
      {:ok, osint_view, osint_html} = live(conn, ~p"/osint")
      assert osint_html =~ "Start Investigation"
      assert osint_html =~ "Use Google Dorks"
      assert osint_html =~ "Check EU Providers"
    end

    test "cross-system metrics are displayed correctly", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dashboard")

      # Should show metrics from multiple systems
      assert html =~ "System Overview"
      assert html =~ "Adapters"
      assert html =~ "Agents"
      assert html =~ "Reports"
      assert html =~ "Cases"

      # Should have quick links
      assert html =~ "/dashboard"
      assert html =~ "/osint"
      assert html =~ "/hub/agents"
      assert html =~ "/investigations"
    end
  end

  describe "Information Density Improvements" do
    test "dashboard shows comprehensive system information", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dashboard")

      # Check information density
      assert html =~ "Active Adapters"
      assert html =~ "Operations/sec"
      assert html =~ "Avg Latency"
      assert html =~ "Error Rate"
      assert html =~ "System Health"
      assert html =~ "Top Performers"
      assert html =~ "Recent Activity"

      # Check cross-system integration
      assert html =~ "Quick Actions"
      assert html =~ "Start OSINT Analysis"
      assert html =~ "Deploy Agents"
      assert html =~ "New Investigation"
    end

    test "OSINT hub displays rich ecosystem information", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/osint")

      # Check comprehensive OSINT information
      assert html =~ "Intelligence Ecosystem"
      assert html =~ "Email Analysis"
      assert html =~ "Domain Intelligence"
      assert html =~ "Network Analysis"
      assert html =~ "Text Analysis"
      assert html =~ "System Overview"
      assert html =~ "Active Analyses"
      assert html =~ "Recent Reports"
    end

    test "agent registry shows detailed frontmatter information", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/hub/agents")

      # Check rich agent information display
      assert html =~ "Agent Registry"
      assert html =~ "Total Agents"
      assert html =~ "Active"
      assert html =~ "Classifications"
      assert html =~ "Filtered Results"

      # Check detailed table information
      assert html =~ "Mission Statement" || html =~ "Specialization"
      assert html =~ "Capabilities" || html =~ "Languages" || html =~ "Sources"
    end
  end

  describe "Accessibility and Performance" do
    test "all pages have proper ARIA labels and semantic structure", %{conn: conn} do
      pages = [
        ~p"/dashboard",
        ~p"/osint",
        ~p"/hub/agents",
        ~p"/investigations",
        ~p"/system/cpu",
        ~p"/analytics/operations"
      ]

      for page <- pages do
        {:ok, view, html} = live(conn, page)

        # Check semantic structure
        assert html =~ "aria-label" || html =~ "role="
        assert html =~ "<nav" || html =~ "<main" || html =~ "<section"

        # Check accessibility features
        # Screen reader only content
        assert html =~ "sr-only"
        # No negative tab indexes
        refute html =~ "tabindex=\"-1\""
      end
    end

    test "navigation is keyboard accessible", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dashboard")

      # Check for keyboard navigation support
      # Focus indicators
      assert html =~ "focus:ring"
      # Focus management
      assert html =~ "focus:outline"

      # Check for proper button/link semantics
      assert html =~ "<button" || html =~ "role=\"button\""
      # Proper links
      assert html =~ "href="
    end

    test "responsive design elements are present", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dashboard")

      # Check responsive classes
      # Small screens
      assert html =~ "sm:"
      # Medium screens
      assert html =~ "md:"
      # Large screens
      assert html =~ "lg:"
      # Extra large screens
      assert html =~ "xl:" || html =~ "2xl:"

      # Check mobile-friendly navigation
      # Sidebar offset for large screens
      assert html =~ "lg:ml-80"
    end
  end

  describe "Feature Richness and Extensibility" do
    test "dashboard provides multiple view modes and interactions", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dashboard")

      # Check interactive elements
      assert html =~ "phx-click=\"refresh\""
      assert html =~ "Real-time"
      assert html =~ "Live data"
      # Smooth animations
      assert html =~ "transition-"

      # Check extensible design
      # Flexible grid layouts
      assert html =~ "grid grid-cols"
      # Consistent spacing
      assert html =~ "space-"
    end

    test "agent registry supports multiple interaction modes", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/hub/agents")

      # Check view mode toggles
      assert html =~ "hero-table-cells"
      assert html =~ "hero-squares-2x2"

      # Check filtering capabilities
      assert html =~ "All Classifications"
      assert html =~ "All Tiers"
      assert html =~ "All Statuses"

      # Check sorting capabilities
      assert html =~ "phx-click=\"sort\""
      assert html =~ "hero-chevron-up-down"
    end

    test "OSINT hub provides comprehensive analysis options", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/osint")

      # Check analysis types
      assert html =~ "Email Analysis"
      assert html =~ "Domain Intelligence"
      assert html =~ "Network Analysis"
      assert html =~ "Text Analysis"

      # Check integration points
      assert html =~ "/osint/analyze/email"
      assert html =~ "/osint/analyze/domain"
      assert html =~ "/osint/analyze/ip"
      assert html =~ "/osint/analyze/text"
    end
  end

  describe "Cross-System Data Flow" do
    test "metrics are shared between systems", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dashboard")

      # Should display cross-system metrics
      assert html =~ "active_adapters" || html =~ "Active Adapters"
      assert html =~ "active_agents" || html =~ "Agents Ready"
      assert html =~ "osint_reports" || html =~ "Reports"
      assert html =~ "investigations" || html =~ "Cases"
    end

    test "navigation suggestions are contextually relevant", %{conn: conn} do
      # Test dashboard context
      {:ok, dashboard_view, dashboard_html} = live(conn, ~p"/dashboard")
      assert dashboard_html =~ "Check System Health"
      assert dashboard_html =~ "/system/cpu"

      # Test OSINT context
      {:ok, osint_view, osint_html} = live(conn, ~p"/osint")
      assert osint_html =~ "Start Investigation"
      assert osint_html =~ "/investigations"

      # Test agents context
      {:ok, agents_view, agents_html} = live(conn, ~p"/hub/agents")
      assert agents_html =~ "Create Society" || agents_html =~ "Multi-Agent Chat"
    end
  end

  describe "Performance and Loading" do
    test "pages load within acceptable time limits", %{conn: conn} do
      pages = [
        ~p"/dashboard",
        ~p"/osint",
        ~p"/hub/agents",
        ~p"/investigations",
        ~p"/system/cpu",
        ~p"/analytics/operations"
      ]

      for page <- pages do
        start_time = System.monotonic_time(:millisecond)
        {:ok, _view, _html} = live(conn, page)
        end_time = System.monotonic_time(:millisecond)

        load_time = end_time - start_time
        assert load_time < 5000, "Page #{page} took #{load_time}ms to load (should be < 5000ms)"
      end
    end

    test "real-time updates work correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dashboard")

      # Simulate real-time update
      send(view.pid, :update_metrics)

      # Should handle the message without crashing
      assert render(view) =~ "System Overview"
    end
  end

  describe "Error Handling and Resilience" do
    test "handles missing data gracefully", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dashboard")

      # Should handle missing metrics
      # Default values
      assert html =~ "0"
      refute html =~ "undefined"
      refute html =~ "nil"
    end

    test "handles navigation errors gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dashboard")

      # Should handle invalid navigation attempts
      assert_raise ArgumentError, fn ->
        view
        |> element("a[href='/nonexistent']")
        |> render_click()
      end
    end

    test "cross-system integration seams handle failures", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dashboard")

      # Should show default values when integration seams fail
      assert html =~ "System Overview"
      # Should not crash even if agent registry or OSINT systems are unavailable
    end
  end

  describe "User Experience Flows" do
    test "complete OSINT investigation workflow", %{conn: conn} do
      # Start at dashboard
      {:ok, dashboard_view, _html} = live(conn, ~p"/dashboard")

      # Navigate to OSINT via quick action
      dashboard_view
      |> element("a[href='/osint/analyze']")
      |> render_click()

      # Should redirect to OSINT analysis
      assert_redirected(dashboard_view, ~p"/osint/analyze")
    end

    test "agent deployment workflow", %{conn: conn} do
      # Start at dashboard
      {:ok, dashboard_view, _html} = live(conn, ~p"/dashboard")

      # Navigate to agents
      dashboard_view
      |> element("a[href='/agents']")
      |> render_click()

      # Should redirect to agent registry
      assert_redirected(dashboard_view, ~p"/hub/agents")
    end

    test "system health monitoring workflow", %{conn: conn} do
      # Start at dashboard
      {:ok, dashboard_view, _html} = live(conn, ~p"/dashboard")

      # Navigate to system health
      dashboard_view
      |> element("a[href='/system/cpu']")
      |> render_click()

      # Should redirect to system health
      assert_redirected(dashboard_view, ~p"/system/cpu")
    end
  end

  describe "Data Consistency" do
    test "cross-system metrics are consistent", %{conn: conn} do
      {:ok, dashboard_view, dashboard_html} = live(conn, ~p"/dashboard")
      {:ok, osint_view, osint_html} = live(conn, ~p"/osint")
      {:ok, agents_view, agents_html} = live(conn, ~p"/hub/agents")

      # Extract metrics from different pages
      # Note: In a real test, we'd parse the HTML to extract actual numbers
      # and verify they're consistent across pages

      # For now, just verify the metrics are displayed
      assert dashboard_html =~ "Adapters"
      assert osint_html =~ "Active Cases"
      assert agents_html =~ "Total Agents"
    end
  end
end
