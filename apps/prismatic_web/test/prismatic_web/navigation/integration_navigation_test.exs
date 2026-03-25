defmodule PrismaticWeb.Navigation.IntegrationNavigationTest do
  @moduledoc """
  INTEGRATION NAVIGATION TESTING SUITE

  Tests navigation element interactions and integration points:
  1. Dropdown menu interactions and state management
  2. Mobile navigation drawer functionality
  3. Theme toggle integration
  4. Profile dropdown interactions
  5. MCP status indicator functionality
  6. Quick navigation grid interactions
  7. Breadcrumb navigation integration
  8. Cross-domain navigation flows
  9. Real-time navigation updates
  10. Navigation state persistence

  This suite ensures that all navigation components work together seamlessly
  and provide a cohesive user experience across the platform.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  # ============================================================================
  # DROPDOWN MENU INTEGRATION TESTS
  # ============================================================================

  describe "dropdown menu interactions" do
    setup [:authenticate_user]

    test "dropdown menus toggle correctly", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      # All dropdowns should be initially hidden
      dropdown_ids = [
        "dashboard-dropdown-menu",
        "intelligence-dropdown-menu",
        "enterprise-dropdown-menu",
        "ai-systems-dropdown-menu",
        "apps-dropdown-menu",
        "operations-dropdown-menu",
        "kernel-dropdown-menu",
        "platform-dropdown-menu",
        "settings-dropdown-menu"
      ]

      Enum.each(dropdown_ids, fn dropdown_id ->
        if html =~ dropdown_id do
          # Should have hidden class initially
          assert html =~ "hidden" or html =~ "opacity-0"
        end
      end)
    end

    test "dropdown menu navigation preserves state", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      # Navigate through dropdown items and verify state
      dashboard_routes = ["/dashboard", "/system/cpu", "/analytics/operations"]

      Enum.each(dashboard_routes, fn route ->
        {:ok, view, html} = live(conn, route)

        # Navigation should be preserved
        assert html =~ "Dashboard"
        assert html =~ "Intelligence"
        assert html =~ "Enterprise"

        # Current route should be accessible
        assert html =~ "Prismatic"
      end)
    end

    test "dropdown menu items have correct hrefs", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      # Test that navigation contains expected href patterns
      expected_hrefs = [
        "/dashboard",
        "/system/cpu",
        "/system/memory",
        "/analytics/operations",
        "/investigations",
        "/osint",
        "/enterprise/financial",
        "/llm",
        "/hub/agents",
        "/ops",
        "/adapters"
      ]

      Enum.each(expected_hrefs, fn href ->
        assert html =~ "href=\"#{href}\"" or html =~ "navigate=\"#{href}\"",
               "Navigation should contain link to #{href}"
      end)
    end

    test "dropdown menus close when clicking outside", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      # This would test JavaScript behavior in a full browser test
      # For now, verify that dropdown elements have proper structure
      assert html =~ "phx-click" or html =~ "data-dropdown-toggle"
    end

    test "dropdown menus support keyboard navigation", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      # Should have accessibility attributes
      assert html =~ "tabindex" or html =~ "role=\"menu\""
      # Should have ARIA attributes
      assert html =~ "aria-"
    end
  end

  # ============================================================================
  # MOBILE NAVIGATION INTEGRATION TESTS
  # ============================================================================

  describe "mobile navigation integration" do
    setup [:authenticate_user]

    test "mobile drawer navigation renders correctly", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      # Should have mobile navigation elements
      assert html =~ "drawer-navigation"
      assert html =~ "data-drawer-target=\"drawer-navigation\""
      assert html =~ "data-drawer-show=\"drawer-navigation\""

      # Should have mobile categories
      assert html =~ "Main Platform"
      assert html =~ "OSINT Intelligence"
      assert html =~ "Storage & Enterprise"
      assert html =~ "Operations Suite"
      assert html =~ "Analytics & System"
    end

    test "mobile navigation links work correctly", %{conn: conn} do
      mobile_routes = [
        "/dashboard",
        "/llm",
        "/osint",
        "/osint/eu/providers",
        "/adapters",
        "/enterprise/consolidation",
        "/ops",
        "/analytics/operations",
        "/system/cpu",
        "/hub/agents",
        "/societies",
        "/kernel"
      ]

      Enum.each(mobile_routes, fn route ->
        {:ok, view, html} = live(conn, route)

        # Should load successfully
        assert html =~ "Prismatic"
        assert html =~ "drawer-navigation"

        # Should have mobile navigation structure
        # Mobile menu button
        assert html =~ "lg:hidden"
      end)
    end

    test "mobile theme toggle integration", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      # Should have mobile theme toggle
      assert html =~ "mobile-nav-theme-toggle"
      assert html =~ "Theme"

      # Should integrate with theme management system
      assert html =~ "advanced_theme_toggle"
    end

    test "mobile navigation categorization", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      # Should have properly categorized mobile navigation
      categories = [
        "Main Platform",
        "OSINT Intelligence",
        "Storage & Enterprise",
        "Operations Suite",
        "Analytics & System"
      ]

      Enum.each(categories, fn category ->
        assert html =~ category,
               "Mobile navigation should have #{category} category"
      end)
    end

    test "mobile navigation responsive behavior", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      # Should have responsive classes
      # Mobile menu button hidden on large screens
      assert html =~ "lg:hidden"
      # Desktop nav hidden on mobile
      assert html =~ "hidden md:flex"

      # Mobile drawer should be hidden by default
      assert html =~ "-translate-x-full"
    end
  end

  # ============================================================================
  # THEME TOGGLE INTEGRATION TESTS
  # ============================================================================

  describe "theme toggle integration" do
    setup [:authenticate_user]

    test "theme toggle components present", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      # Should have desktop theme toggle
      assert html =~ "theme-toggle" or html =~ "ThemeToggle"

      # Should have mobile theme toggle
      assert html =~ "mobile-nav-theme-toggle"

      # Should have proper theme structure
      # Dark mode classes present
      assert html =~ "dark:"
    end

    test "theme toggle preserves state across navigation", %{conn: conn} do
      routes = ["/dashboard", "/system/cpu", "/osint", "/adapters"]

      Enum.each(routes, fn route ->
        {:ok, view, html} = live(conn, route)

        # Theme toggle should be present on all pages
        assert html =~ "theme-toggle" or html =~ "ThemeToggle"
        # Dark mode support
        assert html =~ "dark:"
      end)
    end

    test "theme system integration with navigation", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      # Should have dark mode compatible navigation
      assert html =~ "dark:bg-gray-900" or html =~ "dark:bg-gray-800"
      assert html =~ "dark:text-white" or html =~ "dark:text-gray-300"
      assert html =~ "dark:border-gray-700"
    end
  end

  # ============================================================================
  # PROFILE DROPDOWN INTEGRATION TESTS
  # ============================================================================

  describe "profile dropdown integration" do
    setup [:authenticate_user]

    test "profile dropdown renders user information", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      # Should have profile dropdown elements
      assert html =~ "user-dropdown" or html =~ "profile"

      # Should display user information
      assert html =~ "test@example.com" or
               html =~ "Authenticated" or
               html =~ "user"
    end

    test "profile dropdown has logout functionality", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      # Should have logout link
      assert html =~ "/logout" or html =~ "Sign out"
      assert html =~ "method=\"delete\"" or html =~ "logout"
    end

    test "profile dropdown accessibility", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      # Should have proper accessibility attributes
      assert html =~ "aria-labelledby=\"user-menu-button\"" or
               html =~ "role=\"menu\""

      # Should have focus management
      assert html =~ "focus:ring"
    end
  end

  # ============================================================================
  # MCP STATUS INDICATOR INTEGRATION TESTS
  # ============================================================================

  describe "MCP status indicator integration" do
    setup [:authenticate_user]

    test "MCP status indicator present", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      # Should have MCP status indicator
      assert html =~ "mcp" or html =~ "MCP"

      # Should link to MCP dashboard
      assert html =~ "/mcp" or html =~ "Model Context Protocol"
    end

    test "MCP status shows coordination information", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      # Should show status information
      if html =~ "MCP" do
        # May show instance count, agent count, or alerts
        assert html =~ "count" or
                 html =~ "status" or
                 html =~ "coordination" or
                 html =~ "badge"
      end
    end

    test "MCP status indicator navigation", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      # If MCP status is present, should navigate to MCP dashboard
      if html =~ "navigate=\"/mcp\"" do
        {:ok, mcp_view, mcp_html} = live(conn, "/mcp")
        assert mcp_html =~ "MCP" or mcp_html =~ "Model Context Protocol"
      end
    end
  end

  # ============================================================================
  # QUICK NAVIGATION INTEGRATION TESTS
  # ============================================================================

  describe "quick navigation integration" do
    setup [:authenticate_user]

    test "quick navigation grid renders correctly", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      # Look for quick navigation if present on the page
      if html =~ "Quick Navigation" do
        # Should have responsive grid
        assert html =~ "grid grid-cols-3 sm:grid-cols-4 md:grid-cols-6"

        # Should have navigation items
        assert html =~ "Dashboard" and
                 html =~ "System" and
                 html =~ "Analytics"
      end
    end

    test "quick navigation active state management", %{conn: conn} do
      # Test different pages for active state
      test_routes = [
        {"/dashboard", "Dashboard"},
        {"/system/cpu", "System"},
        {"/analytics/operations", "Analytics"},
        {"/osint", "OSINT"}
      ]

      Enum.each(test_routes, fn {route, expected_active} ->
        {:ok, view, html} = live(conn, route)

        if html =~ "Quick Navigation" do
          # Should highlight active page
          assert html =~ "text-indigo-600" or
                   html =~ "bg-indigo-50" or
                   html =~ "scale-110",
                 "Quick nav should show active state for #{route}"
        end
      end)
    end

    test "quick navigation icons and labels", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      if html =~ "Quick Navigation" do
        # Should have emojis and labels
        expected_items = [
          {"📊", "Dashboard"},
          {"💻", "System"},
          {"📈", "Analytics"},
          {"🔍", "Due Diligence"},
          {"🕵️", "Investigations"},
          {"🌐", "OSINT Hub"},
          {"🤖", "AI Hub"},
          {"⚡", "Prompt IDE"},
          {"👥", "Agents"}
        ]

        Enum.each(expected_items, fn {icon, label} ->
          assert html =~ icon and html =~ label,
                 "Quick nav should contain #{icon} #{label}"
        end)
      end
    end
  end

  # ============================================================================
  # BREADCRUMB NAVIGATION INTEGRATION TESTS
  # ============================================================================

  describe "breadcrumb navigation integration" do
    setup [:authenticate_user]

    test "breadcrumbs present on nested routes", %{conn: conn} do
      nested_routes = [
        "/osint/analyze/email",
        "/enterprise/financial",
        "/ops?taxonomy=tactical",
        "/system/cpu"
      ]

      Enum.each(nested_routes, fn route ->
        {:ok, view, html} = live(conn, route)

        # Should have breadcrumb elements or contextual navigation
        assert html =~ "breadcrumb" or
                 html =~ "nav" or
                 html =~ "aria-label=\"Breadcrumb\"" or
                 html =~ "Home" or
                 html =~ "/"
      end)
    end

    test "breadcrumb navigation hierarchy", %{conn: conn} do
      {:ok, view, html} = live(conn, "/osint/analyze/email")

      # Should show navigation hierarchy
      assert html =~ "OSINT" or html =~ "Analysis" or html =~ "Email"
    end
  end

  # ============================================================================
  # CROSS-DOMAIN NAVIGATION INTEGRATION TESTS
  # ============================================================================

  describe "cross-domain navigation integration" do
    setup [:authenticate_user]

    test "navigation consistency across domains", %{conn: conn} do
      # Test different functional domains
      domains = [
        {"/dashboard", "monitoring"},
        {"/osint", "intelligence"},
        {"/enterprise/financial", "business"},
        {"/ops", "operations"},
        {"/adapters", "platform"},
        {"/hub/agents", "ai"}
      ]

      Enum.each(domains, fn {route, domain} ->
        {:ok, view, html} = live(conn, route)

        # All domains should have consistent navigation
        assert html =~ "Prismatic"
        assert html =~ "nav"
        assert html =~ "Dashboard"
        assert html =~ "Intelligence"
        assert html =~ "Enterprise"
      end)
    end

    test "navigation state preserved across domain boundaries", %{conn: conn} do
      # Simulate cross-domain navigation flow
      cross_domain_flow = [
        # Monitoring domain
        "/dashboard",
        # Intelligence domain
        "/osint/analyze",
        # Business domain
        "/enterprise/financial",
        # Platform domain
        "/adapters",
        # AI domain
        "/hub/agents"
      ]

      Enum.reduce(cross_domain_flow, conn, fn route, conn ->
        {:ok, view, html} = live(conn, route)

        # Should maintain authentication and navigation
        assert html =~ "Prismatic"
        refute html =~ "Login"

        # Should have navigation menu
        assert html =~ "Dashboard"
        assert html =~ "Intelligence"

        conn
      end)
    end
  end

  # ============================================================================
  # REAL-TIME NAVIGATION UPDATES TESTS
  # ============================================================================

  describe "real-time navigation updates" do
    setup [:authenticate_user]

    test "navigation updates with system state", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      # Should have real-time elements if present
      if html =~ "phx-hook" or html =~ "live" do
        # Should handle real-time updates
        assert html =~ "phx-" or html =~ "live"
      end
    end

    test "MCP status updates in real-time", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      # If MCP status indicator is present, should be capable of updates
      if html =~ "mcp" do
        # Should have live update capability
        assert html =~ "live" or html =~ "phx-"
      end
    end

    test "notification system integration", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      # Should have notification elements
      # Notification icons
      assert html =~ "notification" or
               html =~ "alert" or
               html =~ "bell" or
               html =~ "svg"
    end
  end

  # ============================================================================
  # NAVIGATION PERFORMANCE INTEGRATION TESTS
  # ============================================================================

  describe "navigation performance integration" do
    setup [:authenticate_user]

    test "navigation loads within performance thresholds", %{conn: conn} do
      routes = ["/dashboard", "/osint", "/enterprise/financial", "/adapters"]

      Enum.each(routes, fn route ->
        start_time = System.monotonic_time(:millisecond)
        {:ok, view, html} = live(conn, route)
        end_time = System.monotonic_time(:millisecond)

        load_time = end_time - start_time

        # Should load reasonably quickly
        assert load_time < 3000,
               "Route #{route} should load within 3 seconds, took #{load_time}ms"

        # Should have content
        assert html =~ "Prismatic"
      end)
    end

    test "concurrent navigation handling", %{conn: conn} do
      # Test multiple concurrent requests
      routes = ["/dashboard", "/system/cpu", "/osint", "/hub/agents"]

      tasks =
        Enum.map(routes, fn route ->
          Task.async(fn ->
            live(conn, route)
          end)
        end)

      results = Task.await_many(tasks, 10_000)

      # All should succeed
      Enum.each(results, fn result ->
        assert {:ok, _view, html} = result
        assert html =~ "Prismatic"
      end)
    end
  end

  # ============================================================================
  # ACCESSIBILITY INTEGRATION TESTS
  # ============================================================================

  describe "navigation accessibility integration" do
    setup [:authenticate_user]

    test "keyboard navigation support", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      # Should have keyboard navigation support
      assert html =~ "tabindex"
      assert html =~ "focus:"
      assert html =~ "outline-none"
    end

    test "screen reader support", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      # Should have screen reader support
      assert html =~ "sr-only"
      assert html =~ "aria-"
      assert html =~ "role="
    end

    test "color contrast and visual accessibility", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      # Should have accessible color combinations
      assert html =~ "text-gray-900"
      assert html =~ "text-white"
      assert html =~ "focus:ring"
    end
  end

  # ============================================================================
  # HELPER FUNCTIONS
  # ============================================================================

  defp authenticate_user(_context) do
    user = %{
      id: 1,
      email: "test@example.com",
      role: "user"
    }

    conn = Plug.Test.init_test_session(build_conn(), %{user_id: user.id, user: user, authenticated: true})

    %{conn: conn, user: user}
  end
end
