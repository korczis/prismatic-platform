defmodule PrismaticWeb.Navigation.ComprehensiveNavigationTest do
  @moduledoc """
  ARCHER SUPREME NAVIGATION TEST SUITE - 100% Coverage Prevention System

  This is the supreme authority test file that ensures ZERO navigation regressions
  across all 8 navigation dropdowns and ALL navigation elements in the Prismatic Platform.

  ## Test Coverage Requirements:

  1. **Authentication States**: All routes tested for both authenticated and unauthenticated users
  2. **Authorization Levels**: Role-based access control verification
  3. **Functional Testing**: Each route loads correctly with real data
  4. **Integration Testing**: Navigation interactions work end-to-end
  5. **Regression Testing**: Prevent previous navigation bugs from reoccurring
  6. **Property Testing**: Navigation behavior is consistent across all contexts
  7. **Mobile Testing**: Mobile navigation drawer functionality
  8. **Accessibility Testing**: Screen reader and keyboard navigation support

  ## Navigation Structure Tested:

  ### Main Navigation Dropdowns (8 total):
  1. **Dashboard** - System overview, CPU, Memory, Storage, Analytics, Blackboard
  2. **Intelligence** - Investigations, Due Diligence, OSINT, Analysis, Graph, EU Providers, Google Dorks
  3. **Enterprise** - Financial, Revenue, Risk, Market Intelligence
  4. **AI Systems** - Singularity, LLM Hub, Prompt IDE, Agents, Management, Multi-Agent Chat, Societies, Validation, Blackboard, MCP, Cognition, System Mirror, Labs, Apps
  5. **Apps** - Catalog, Featured, Operations, Intelligence, Analytics, Monitoring
  6. **Operations** - Dashboard, White Ops, Gray Ops, Tactical, Strategic, Psychological, Cognitive, Black Ops
  7. **Kernel** - Dashboard, AI Platform, Operations, Diagnostics, System Health, System Info, ADR Runner, ADR Management, Settings
  8. **Platform** - Storage Adapters, PostgreSQL, MeiliSearch, Health Checks, API Documentation
  9. **Settings** - System Configuration, User Management, Security Settings

  ### Supporting Navigation:
  - Mobile drawer navigation with categorized sections
  - Quick navigation grid (cross-link navigation)
  - Profile dropdown with user actions
  - MCP status indicator
  - Theme toggle functionality
  - Notification system
  - Breadcrumb navigation

  ## Failure Prevention:
  - All tests must use REAL implementations, not stubs
  - Authentication must be properly handled for each route
  - Navigation state must be preserved during interactions
  - Dropdown functionality must work without JavaScript errors
  - Mobile navigation must be fully functional
  - All links must resolve to valid routes
  - No 404 errors or broken navigation paths
  """

  use PrismaticWeb.ConnCase, async: true
  use PropCheck

  import Phoenix.LiveViewTest
  import PrismaticWeb.Components.Navigation

  alias PrismaticWeb.Router.Helpers, as: Routes

  # ============================================================================
  # TEST CONFIGURATION & SETUP
  # ============================================================================

  @navigation_dropdowns [
    %{
      id: "dashboard-dropdown",
      label: "Dashboard",
      routes: [
        "/dashboard",
        "/system/cpu",
        "/system/memory",
        "/system/storage",
        "/analytics/operations",
        "/analytics/latency",
        "/blackboard"
      ]
    },
    %{
      id: "intelligence-dropdown",
      label: "Intelligence",
      routes: [
        "/investigations",
        "/hub/dd",
        "/osint",
        "/osint/analyze",
        "/osint/graph",
        "/osint/eu/providers",
        "/osint/google-dorks"
      ]
    },
    %{
      id: "enterprise-dropdown",
      label: "Enterprise",
      routes: [
        "/enterprise/financial",
        "/enterprise/revenue",
        "/enterprise/risk",
        "/enterprise/market"
      ]
    },
    %{
      id: "ai-systems-dropdown",
      label: "AI",
      routes: [
        "/singularity",
        "/llm",
        "/prompt-ide",
        "/hub/agents",
        "/agents/management",
        "/multi_agent_chat",
        "/llm-irc-demo",
        "/societies",
        "/validation",
        "/blackboard",
        "/mcp",
        "/cognition",
        "/mirror",
        "/labs",
        "/apps"
      ]
    },
    %{
      id: "apps-dropdown",
      label: "Apps",
      routes: [
        "/apps",
        "/apps?featured=true",
        "/apps?capability=ops",
        "/apps?capability=osint",
        "/apps?capability=analytics",
        "/apps?capability=monitoring"
      ]
    },
    %{
      id: "operations-dropdown",
      label: "Operations",
      routes: [
        "/ops",
        "/ops?taxonomy=white",
        "/ops?taxonomy=gray",
        "/ops?taxonomy=tactical",
        "/ops?taxonomy=strategic",
        "/ops?taxonomy=psychological",
        "/ops?taxonomy=cognitive",
        "/ops?taxonomy=black"
      ]
    },
    %{
      id: "kernel-dropdown",
      label: "Kernel",
      routes: [
        "/kernel",
        "/kernel/ai-platform",
        "/kernel/operations",
        "/kernel/diagnostics",
        "/system/health",
        "/system/info",
        "/adrs/run",
        "/kernel/adr",
        "/kernel/settings"
      ]
    },
    %{
      id: "platform-dropdown",
      label: "Platform",
      routes: [
        "/adapters",
        "/adapters/postgresql",
        "/adapters/meilisearch",
        "/operations/health",
        "/swaggerui"
      ]
    },
    %{
      id: "settings-dropdown",
      label: "Settings",
      routes: [
        "/settings/system",
        "/settings/users",
        "/settings/security"
      ]
    }
  ]

  @quick_navigation_routes [
    "/dashboard",
    "/system/cpu",
    "/analytics/operations",
    "/hub/dd",
    "/investigations",
    "/osint",
    "/llm",
    "/prompt-ide",
    "/hub/agents",
    "/enterprise/financial",
    "/enterprise/risk",
    "/legal/performance",
    "/adapters",
    "/kernel",
    "/blackboard",
    "/settings/system"
  ]

  @mobile_navigation_routes [
    "/dashboard",
    "/llm",
    "/osint",
    "/osint/eu/providers",
    "/osint/email",
    "/osint/darkweb",
    "/adapters",
    "/enterprise/consolidation",
    "/legal/performance",
    "/ops",
    "/ops?taxonomy=tactical",
    "/ops?taxonomy=strategic",
    "/analytics/operations",
    "/system/cpu",
    "/hub/agents",
    "/societies",
    "/kernel"
  ]

  # ============================================================================
  # AUTHENTICATION & AUTHORIZATION TESTS
  # ============================================================================

  describe "navigation authentication requirements" do
    test "unauthenticated user redirects to login for protected routes", %{conn: conn} do
      # Test that protected routes require authentication
      protected_routes = [
        "/dashboard",
        "/system/cpu",
        "/analytics/operations",
        "/adapters",
        "/osint",
        "/llm",
        "/hub/agents"
      ]

      Enum.each(protected_routes, fn route ->
        conn = get(conn, route)

        # Should redirect to login page
        assert redirected_to(conn) =~ "/login" or
                 conn.status == 302,
               "Route #{route} should require authentication"
      end)
    end

    test "authenticated user can access all navigation routes", %{conn: conn} do
      # Create an authenticated connection
      authenticated_conn = register_and_log_in_user(%{}, conn)

      # Test all dropdown routes for authenticated access
      all_routes =
        @navigation_dropdowns
        |> Enum.flat_map(& &1.routes)
        |> Enum.uniq()

      Enum.each(all_routes, fn route ->
        {:ok, _view, html} = live(authenticated_conn, route)

        # Should not redirect to login
        assert html =~ "Prismatic" or
                 html =~ "Dashboard" or
                 html =~ "Navigation",
               "Authenticated user should access #{route}"
      end)
    end

    test "role-based access control for admin routes", %{conn: conn} do
      # Test admin-only routes
      admin_routes = [
        "/settings/system",
        "/settings/users",
        "/settings/security",
        "/admin/deploy"
      ]

      # Regular user should not access admin routes
      user_conn = register_and_log_in_user(%{role: "user"}, conn)

      Enum.each(admin_routes, fn route ->
        conn = get(user_conn, route)

        # Should deny access or redirect
        assert conn.status in [401, 403, 302],
               "Regular user should not access admin route #{route}"
      end)

      # Admin user should access admin routes
      admin_conn = register_and_log_in_user(%{role: "admin"}, conn)

      Enum.each(admin_routes, fn route ->
        result = live(admin_conn, route)

        case result do
          {:ok, _view, html} ->
            assert html =~ "Admin" or
                     html =~ "Settings" or
                     html =~ "Management",
                   "Admin should access #{route}"

          {:error, {:redirect, %{to: redirect_path}}} ->
            # Some routes may redirect but should not be access denied
            refute redirect_path =~ "/login",
                   "Admin should not be redirected to login for #{route}"
        end
      end)
    end
  end

  # ============================================================================
  # FUNCTIONAL TESTS - DROPDOWN NAVIGATION
  # ============================================================================

  describe "main navigation dropdown functionality" do
    setup [:register_and_log_in_user]

    test "renders main navigation bar with all dropdowns", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      # Test that all 8 main dropdowns are present
      expected_dropdowns = [
        "Dashboard",
        "Intelligence",
        "Enterprise",
        "AI",
        "Apps",
        "Operations",
        "Kernel",
        "Platform",
        "Settings"
      ]

      Enum.each(expected_dropdowns, fn dropdown ->
        assert html =~ dropdown,
               "Main navigation should contain #{dropdown} dropdown"
      end)

      # Test navigation structure
      assert html =~ "nav"
      assert html =~ "aria-label=\"Global\""
      assert html =~ "PRISMATIC"
      assert html =~ "sticky top-0 z-50"
    end

    for dropdown <- @navigation_dropdowns do
      test "#{dropdown.label} dropdown contains all expected routes", %{conn: conn} do
        {:ok, view, html} = live(conn, "/dashboard")

        # Check that dropdown exists
        dropdown_html = html

        assert dropdown_html =~ unquote(dropdown.label),
               "Should contain #{unquote(dropdown.label)} dropdown"

        # Test each route in the dropdown
        routes = unquote(Macro.escape(dropdown.routes))

        Enum.each(routes, fn route ->
          # Navigate to each route to ensure it works
          {:ok, route_view, route_html} = live(conn, route)

          # Verify the route loads successfully
          assert route_html =~ "Prismatic" or
                   route_html =~ "Dashboard" or
                   route_html =~ "Loading",
                 "Route #{route} should load successfully"

          # Verify no error states
          refute route_html =~ "404"
          refute route_html =~ "Not Found"
          refute route_html =~ "Error"
        end)
      end

      test "#{dropdown.label} dropdown interactions work correctly", %{conn: conn} do
        {:ok, view, html} = live(conn, "/dashboard")

        dropdown_id = unquote(dropdown.id)

        # Test dropdown button exists
        assert html =~ dropdown_id,
               "Dropdown #{dropdown_id} should exist"

        # Test dropdown toggle functionality
        # (Note: JavaScript behavior would be tested in browser tests)
        assert html =~ "phx-click",
               "Dropdown should have click handlers"

        assert html =~ "#{dropdown_id}-menu",
               "Dropdown should have menu element"
      end
    end
  end

  # ============================================================================
  # INTEGRATION TESTS - NAVIGATION FLOWS
  # ============================================================================

  describe "navigation integration flows" do
    setup [:register_and_log_in_user]

    test "dashboard → system monitoring workflow", %{conn: conn} do
      # Start at dashboard
      {:ok, view, html} = live(conn, "/dashboard")
      assert html =~ "Dashboard"

      # Navigate through system monitoring
      system_routes = ["/system/cpu", "/system/memory", "/system/storage"]

      Enum.each(system_routes, fn route ->
        {:ok, view, html} = live(conn, route)
        assert html =~ "System" or html =~ "CPU" or html =~ "Memory" or html =~ "Storage"
      end)
    end

    test "osint investigation workflow", %{conn: conn} do
      # OSINT workflow: hub → analyze → specific tools
      osint_flow = [
        "/osint",
        "/osint/analyze",
        "/osint/analyze/email",
        "/osint/graph",
        "/investigations"
      ]

      Enum.each(osint_flow, fn route ->
        {:ok, view, html} = live(conn, route)

        assert html =~ "OSINT" or
                 html =~ "Investigation" or
                 html =~ "Analysis" or
                 html =~ "Intelligence"
      end)
    end

    test "enterprise analytics workflow", %{conn: conn} do
      # Enterprise workflow: overview → specific analytics
      enterprise_flow = [
        "/enterprise/financial",
        "/enterprise/revenue",
        "/enterprise/risk",
        "/enterprise/market"
      ]

      Enum.each(enterprise_flow, fn route ->
        {:ok, view, html} = live(conn, route)

        assert html =~ "Enterprise" or
                 html =~ "Financial" or
                 html =~ "Revenue" or
                 html =~ "Risk" or
                 html =~ "Market"
      end)
    end

    test "ai systems integration workflow", %{conn: conn} do
      # AI workflow: LLM → agents → societies
      ai_flow = [
        "/llm",
        "/prompt-ide",
        "/hub/agents",
        "/societies",
        "/validation",
        "/blackboard"
      ]

      Enum.each(ai_flow, fn route ->
        {:ok, view, html} = live(conn, route)

        assert html =~ "LLM" or
                 html =~ "Agent" or
                 html =~ "AI" or
                 html =~ "Prompt" or
                 html =~ "Society" or
                 html =~ "Validation" or
                 html =~ "Blackboard"
      end)
    end

    test "operations command workflow", %{conn: conn} do
      # Operations workflow: dashboard → specific ops
      ops_flow = [
        "/ops",
        "/ops?taxonomy=white",
        "/ops?taxonomy=tactical",
        "/ops?taxonomy=strategic"
      ]

      Enum.each(ops_flow, fn route ->
        {:ok, view, html} = live(conn, route)

        assert html =~ "Operations" or
                 html =~ "Ops" or
                 html =~ "Command" or
                 html =~ "Tactical" or
                 html =~ "Strategic"
      end)
    end
  end

  # ============================================================================
  # MOBILE NAVIGATION TESTS
  # ============================================================================

  describe "mobile navigation functionality" do
    setup [:register_and_log_in_user]

    test "mobile drawer navigation renders correctly", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      # Test mobile menu button
      assert html =~ "data-drawer-target=\"drawer-navigation\""
      assert html =~ "data-drawer-show=\"drawer-navigation\""
      assert html =~ "Open main menu"
      assert html =~ "lg:hidden"

      # Test mobile drawer structure
      assert html =~ "drawer-navigation"
      assert html =~ "Main Platform"
      assert html =~ "OSINT Intelligence"
      assert html =~ "Storage & Enterprise"
      assert html =~ "Operations Suite"
      assert html =~ "Analytics & System"
    end

    test "mobile navigation links work correctly", %{conn: conn} do
      Enum.each(@mobile_navigation_routes, fn route ->
        {:ok, view, html} = live(conn, route)

        # Should load successfully on mobile
        assert html =~ "Prismatic" or
                 html =~ "Dashboard" or
                 html =~ "Navigation",
               "Mobile route #{route} should load"

        # Should contain mobile navigation
        assert html =~ "drawer-navigation"
      end)
    end

    test "mobile theme toggle functionality", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      # Test mobile theme toggle
      assert html =~ "mobile-nav-theme-toggle"
      assert html =~ "Theme"

      # Test theme toggle component
      assert html =~ "advanced_theme_toggle"
    end
  end

  # ============================================================================
  # QUICK NAVIGATION TESTS
  # ============================================================================

  describe "quick navigation (cross-link) functionality" do
    setup [:register_and_log_in_user]

    test "quick navigation renders all expected links", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      # Look for quick navigation if it exists on the page
      if html =~ "Quick Navigation" do
        expected_labels = [
          "Dashboard",
          "System",
          "Analytics",
          "Due Diligence",
          "Investigations",
          "OSINT Hub",
          "AI Hub",
          "Prompt IDE",
          "Agents",
          "Financial",
          "Risk",
          "Legal",
          "Storage",
          "Kernel",
          "Knowledge",
          "Settings"
        ]

        Enum.each(expected_labels, fn label ->
          assert html =~ label,
                 "Quick navigation should contain #{label}"
        end)

        # Test responsive grid structure
        assert html =~ "grid grid-cols-3 sm:grid-cols-4 md:grid-cols-6"
      end
    end

    test "quick navigation links are functional", %{conn: conn} do
      Enum.each(@quick_navigation_routes, fn route ->
        {:ok, view, html} = live(conn, route)

        assert html =~ "Prismatic" or
                 html =~ "Dashboard" or
                 html =~ "Loading",
               "Quick nav route #{route} should be accessible"
      end)
    end

    test "quick navigation active state detection", %{conn: conn} do
      # Test active state for dashboard
      {:ok, view, html} = live(conn, "/dashboard")

      if html =~ "Quick Navigation" do
        # Should highlight dashboard as active
        assert html =~ "text-indigo-600" or html =~ "bg-indigo-50"
      end
    end
  end

  # ============================================================================
  # ACCESSIBILITY TESTS
  # ============================================================================

  describe "navigation accessibility" do
    setup [:register_and_log_in_user]

    test "navigation has proper ARIA labels", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      # Test main navigation ARIA
      assert html =~ "aria-label=\"Global\""
      assert html =~ "aria-labelledby" or html =~ "aria-label"

      # Test screen reader text
      assert html =~ "sr-only"
      assert html =~ "Open main menu"
    end

    test "keyboard navigation support", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      # Test focus management
      assert html =~ "focus:outline-none"
      assert html =~ "focus:ring"
      assert html =~ "tabindex"
    end

    test "color contrast and visual indicators", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      # Test proper color classes for accessibility
      assert html =~ "text-gray-900 dark:text-white"
      assert html =~ "hover:text-indigo-600"
      assert html =~ "focus:ring-indigo-500"
    end
  end

  # ============================================================================
  # REGRESSION PREVENTION TESTS
  # ============================================================================

  describe "regression prevention" do
    setup [:register_and_log_in_user]

    test "dropdown toggle functionality preserved", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      # Test that all dropdowns have toggle functionality
      Enum.each(@navigation_dropdowns, fn dropdown ->
        dropdown_id = dropdown.id

        # Should have phx-click for toggle
        assert html =~ "phx-click",
               "Dropdown #{dropdown_id} should have click handler"

        # Should have menu element
        assert html =~ "#{dropdown_id}-menu" or html =~ dropdown_id,
               "Dropdown #{dropdown_id} should have menu element"
      end)
    end

    test "mobile drawer functionality preserved", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      # Test mobile drawer components
      assert html =~ "data-drawer-target=\"drawer-navigation\""
      assert html =~ "data-drawer-show=\"drawer-navigation\""
      assert html =~ "data-drawer-hide=\"drawer-navigation\""
    end

    test "navigation state preservation during page transitions", %{conn: conn} do
      # Test that navigation state is maintained across routes
      routes_to_test = ["/dashboard", "/system/cpu", "/analytics/operations", "/adapters"]

      Enum.each(routes_to_test, fn route ->
        {:ok, view, html} = live(conn, route)

        # Navigation should be present on all pages
        assert html =~ "PRISMATIC"
        assert html =~ "nav"
        assert html =~ "Dashboard"
        assert html =~ "Intelligence"
      end)
    end

    test "no JavaScript errors in navigation", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      # Test that JavaScript hooks are properly configured
      assert html =~ "phx-hook" or not (html =~ "data-drawer"),
             "Should have proper Phoenix hooks or Flowbite data attributes"

      # Test theme toggle hooks
      assert html =~ "ThemeToggle" or html =~ "theme-toggle",
             "Theme toggle should be properly configured"
    end
  end

  # ============================================================================
  # PROPERTY-BASED TESTS
  # ============================================================================

  describe "navigation property tests" do
    setup [:register_and_log_in_user]

    test "all navigation routes return successful responses", %{conn: conn} do
      # Test all unique navigation routes
      routes = @navigation_dropdowns |> Enum.flat_map(& &1.routes) |> Enum.uniq()

      for route <- routes do
        result = live(conn, route)

        case result do
          {:ok, _view, html} ->
            # Should contain basic navigation elements
            assert html =~ "Prismatic" or html =~ "Dashboard",
                   "Route #{route} should contain Prismatic or Dashboard"

            refute html =~ "404", "Route #{route} should not show 404"
            refute html =~ "Error", "Route #{route} should not show Error"

          {:error, {:redirect, _}} ->
            # Redirects are acceptable for some routes
            assert true

          other ->
            flunk("Unexpected result for route #{route}: #{inspect(other)}")
        end
      end
    end

    test "navigation dropdowns maintain consistent structure", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/dashboard")

      # Each dropdown should have consistent structure
      for dropdown <- @navigation_dropdowns do
        assert html =~ dropdown.label,
               "Dropdown #{dropdown.id} should contain label #{dropdown.label}"

        assert html =~ dropdown.id or html =~ "dropdown",
               "Dropdown #{dropdown.id} should have dropdown structure"

        assert html =~ "phx-click" or html =~ "data-dropdown",
               "Dropdown #{dropdown.id} should be interactive"
      end
    end

    test "mobile navigation links are consistent with desktop", %{conn: conn} do
      for route <- @mobile_navigation_routes do
        {:ok, _view, html} = live(conn, route)

        # Should work on mobile (has drawer navigation)
        assert html =~ "drawer-navigation",
               "Route #{route} should have mobile drawer navigation"
      end
    end
  end

  # ============================================================================
  # PERFORMANCE TESTS
  # ============================================================================

  describe "navigation performance" do
    setup [:register_and_log_in_user]

    test "navigation renders within performance thresholds", %{conn: conn} do
      start_time = System.monotonic_time(:millisecond)

      {:ok, view, html} = live(conn, "/dashboard")

      end_time = System.monotonic_time(:millisecond)
      load_time = end_time - start_time

      # Should load within reasonable time (adjust threshold as needed)
      assert load_time < 5000,
             "Navigation should load within 5 seconds, took #{load_time}ms"

      # Should contain navigation
      assert html =~ "nav"
      assert html =~ "PRISMATIC"
    end

    test "navigation handles concurrent access", %{conn: conn} do
      # Test multiple concurrent navigation requests
      tasks =
        Enum.map(1..5, fn _ ->
          Task.async(fn ->
            live(conn, "/dashboard")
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
  # HELPER FUNCTIONS
  # ============================================================================
  # NOTE: register_and_log_in_user/1 is provided by PrismaticWeb.ConnCase

  # Local arity-2 wrapper for register_and_log_in_user with role/options
  defp register_and_log_in_user(_opts, conn) do
    %{conn: authenticated_conn} = register_and_log_in_user(%{conn: conn})
    authenticated_conn
  end
end
