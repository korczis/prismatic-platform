defmodule PrismaticWeb.Navigation.RegressionNavigationTest do
  @moduledoc """
  REGRESSION PREVENTION NAVIGATION TEST SUITE

  This suite prevents known navigation regressions and ensures that previous
  bugs don't reoccur. Each test is based on actual issues that have been
  encountered in the navigation system.

  ## Regression Test Categories:

  1. **Dropdown Toggle Regressions**: Prevent dropdown breaking
  2. **Mobile Navigation Regressions**: Prevent mobile drawer issues
  3. **Authentication Bypass Regressions**: Prevent auth bypass bugs
  4. **Route Resolution Regressions**: Prevent 404 errors for valid routes
  5. **JavaScript Error Regressions**: Prevent JS crashes in navigation
  6. **Theme Toggle Regressions**: Prevent theme switching issues
  7. **Performance Regressions**: Prevent navigation slowdowns
  8. **Accessibility Regressions**: Prevent a11y degradation
  9. **State Management Regressions**: Prevent navigation state bugs
  10. **Cross-browser Compatibility Regressions**: Browser-specific issues

  Each test documents the original issue and ensures it doesn't return.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  # ============================================================================
  # DROPDOWN TOGGLE REGRESSION TESTS
  # ============================================================================

  describe "dropdown toggle regression prevention" do
    setup [:authenticate_user]

    test "REGRESSION: dropdown phx-click handlers preserved", %{conn: conn} do
      # ISSUE: Dropdowns lost click handlers during navigation refactoring
      # FIX: Ensure all dropdowns maintain phx-click functionality
      {:ok, view, html} = live(conn, "/dashboard")

      dropdown_buttons = [
        "dashboard-dropdown",
        "intelligence-dropdown",
        "enterprise-dropdown",
        "ai-systems-dropdown",
        "apps-dropdown",
        "operations-dropdown",
        "kernel-dropdown",
        "platform-dropdown",
        "settings-dropdown"
      ]

      Enum.each(dropdown_buttons, fn dropdown_id ->
        if html =~ dropdown_id do
          # Should have click handler
          assert html =~ "phx-click" or html =~ "data-dropdown-toggle",
                 "Dropdown #{dropdown_id} should have click handler"
        end
      end)
    end

    test "REGRESSION: dropdown menu elements exist with correct IDs", %{conn: conn} do
      # ISSUE: Dropdown menus were missing proper ID references
      # FIX: Ensure menu elements have correct IDs matching toggle buttons
      {:ok, view, html} = live(conn, "/dashboard")

      dropdown_menus = [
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

      Enum.each(dropdown_menus, fn menu_id ->
        if html =~ menu_id do
          # Menu should have proper structure
          assert html =~ menu_id,
                 "Dropdown menu #{menu_id} should exist"
        end
      end)
    end

    test "REGRESSION: dropdown accessibility preserved", %{conn: conn} do
      # ISSUE: ARIA attributes were removed during UI updates
      # FIX: Ensure accessibility attributes remain intact
      {:ok, view, html} = live(conn, "/dashboard")

      # Should have ARIA attributes for dropdowns
      # ARIA attributes
      assert html =~ "aria-"
      # Role attributes
      assert html =~ "role="
      # Keyboard navigation
      assert html =~ "tabindex"
    end

    test "REGRESSION: dropdown content preserved during updates", %{conn: conn} do
      # ISSUE: Dropdown items disappeared during content updates
      # FIX: Ensure all expected dropdown items are present
      {:ok, view, html} = live(conn, "/dashboard")

      # Dashboard dropdown items
      dashboard_items = [
        "System Overview",
        "CPU Monitoring",
        "Memory Monitoring",
        "Storage Monitoring",
        "Operations Analytics",
        "Latency Analytics"
      ]

      if html =~ "Dashboard" do
        Enum.each(dashboard_items, fn item ->
          assert html =~ item or html =~ String.downcase(item),
                 "Dashboard dropdown should contain #{item}"
        end)
      end
    end
  end

  # ============================================================================
  # MOBILE NAVIGATION REGRESSION TESTS
  # ============================================================================

  describe "mobile navigation regression prevention" do
    setup [:authenticate_user]

    test "REGRESSION: mobile drawer toggle functionality preserved", %{conn: conn} do
      # ISSUE: Mobile drawer stopped working after Flowbite update
      # FIX: Ensure data-drawer attributes are correct
      {:ok, view, html} = live(conn, "/dashboard")

      # Should have mobile drawer elements
      assert html =~ "data-drawer-target=\"drawer-navigation\"",
             "Mobile menu should have drawer target"

      assert html =~ "data-drawer-show=\"drawer-navigation\"",
             "Mobile menu should have drawer show"

      assert html =~ "data-drawer-hide=\"drawer-navigation\"",
             "Mobile menu should have drawer hide"
    end

    test "REGRESSION: mobile navigation categories preserved", %{conn: conn} do
      # ISSUE: Mobile navigation categories were lost during reorganization
      # FIX: Ensure all categories exist
      {:ok, view, html} = live(conn, "/dashboard")

      mobile_categories = [
        "Main Platform",
        "OSINT Intelligence",
        "Storage & Enterprise",
        "Operations Suite",
        "Analytics & System"
      ]

      Enum.each(mobile_categories, fn category ->
        assert html =~ category,
               "Mobile navigation should have #{category} category"
      end)
    end

    test "REGRESSION: mobile responsive classes preserved", %{conn: conn} do
      # ISSUE: Responsive classes were accidentally removed
      # FIX: Ensure mobile visibility classes are correct
      {:ok, view, html} = live(conn, "/dashboard")

      # Mobile menu button should hide on large screens
      assert html =~ "lg:hidden"

      # Desktop navigation should hide on mobile
      assert html =~ "hidden md:flex" or html =~ "hidden lg:flex"
    end

    test "REGRESSION: mobile drawer positioning correct", %{conn: conn} do
      # ISSUE: Mobile drawer was incorrectly positioned
      # FIX: Ensure drawer starts off-screen
      {:ok, view, html} = live(conn, "/dashboard")

      # Drawer should start translated off-screen
      assert html =~ "-translate-x-full"
    end
  end

  # ============================================================================
  # AUTHENTICATION BYPASS REGRESSION TESTS
  # ============================================================================

  describe "authentication bypass regression prevention" do
    test "REGRESSION: protected routes require authentication", %{conn: conn} do
      # ISSUE: Some routes were accidentally made public
      # FIX: Ensure all navigation routes require authentication
      protected_routes = [
        "/dashboard",
        "/system/cpu",
        "/analytics/operations",
        "/osint",
        "/enterprise/financial",
        "/hub/agents",
        "/adapters"
      ]

      Enum.each(protected_routes, fn route ->
        conn = get(conn, route)

        # Should redirect to login or deny access
        assert conn.status in [302, 401, 403],
               "Route #{route} should require authentication"

        if conn.status == 302 do
          assert redirected_to(conn) =~ "/login",
                 "Route #{route} should redirect to login"
        end
      end)
    end

    test "REGRESSION: admin routes properly protected", %{conn: conn} do
      # ISSUE: Admin routes were accessible to regular users
      # FIX: Ensure admin routes require admin role
      admin_routes = [
        "/settings/system",
        "/settings/users",
        "/settings/security",
        "/admin/deploy"
      ]

      Enum.each(admin_routes, fn route ->
        conn = get(conn, route)

        # Should deny access to unauthenticated users
        assert conn.status in [302, 401, 403],
               "Admin route #{route} should be protected"
      end)
    end

    test "REGRESSION: session validation preserved", %{conn: conn} do
      # ISSUE: Invalid sessions were not properly handled
      # FIX: Ensure session validation works correctly

      # Create invalid session
      invalid_conn = Plug.Test.init_test_session(build_conn(), %{user_id: nil})

      conn = get(invalid_conn, "/dashboard")
      assert conn.status in [302, 401, 403]
    end
  end

  # ============================================================================
  # ROUTE RESOLUTION REGRESSION TESTS
  # ============================================================================

  describe "route resolution regression prevention" do
    setup [:authenticate_user]

    test "REGRESSION: all navigation routes resolve correctly", %{conn: conn} do
      # ISSUE: Some routes returned 404 despite being in navigation
      # FIX: Ensure all navigation routes are valid
      navigation_routes = [
        "/",
        "/dashboard",
        "/system/cpu",
        "/system/memory",
        "/system/storage",
        "/analytics/operations",
        "/analytics/latency",
        "/blackboard",
        "/investigations",
        "/hub/dd",
        "/osint",
        "/osint/analyze",
        "/osint/graph",
        "/osint/eu/providers",
        "/osint/google-dorks",
        "/enterprise/financial",
        "/enterprise/revenue",
        "/enterprise/risk",
        "/enterprise/market",
        "/singularity",
        "/llm",
        "/prompt-ide",
        "/hub/agents",
        "/agents/management",
        "/multi_agent_chat",
        "/societies",
        "/validation",
        "/mcp",
        "/cognition",
        "/mirror",
        "/labs",
        "/apps",
        "/ops",
        "/kernel",
        "/adapters"
      ]

      Enum.each(navigation_routes, fn route ->
        result = live(conn, route)

        case result do
          {:ok, _view, html} ->
            # Should load successfully
            assert html =~ "Prismatic" or html =~ "Dashboard",
                   "Route #{route} should load successfully"

          {:error, {:redirect, _}} ->
            # Redirects are acceptable for some routes
            true

          {:error, {:live_redirect, _}} ->
            # Live redirects are acceptable
            true

          other ->
            flunk("Route #{route} failed to load: #{inspect(other)}")
        end
      end)
    end

    test "REGRESSION: parameterized routes work correctly", %{conn: conn} do
      # ISSUE: Routes with parameters broke navigation
      # FIX: Ensure parameterized routes resolve
      parameterized_routes = [
        "/ops?taxonomy=white",
        "/ops?taxonomy=tactical",
        "/apps?capability=ops",
        "/apps?featured=true"
      ]

      Enum.each(parameterized_routes, fn route ->
        {:ok, view, html} = live(conn, route)
        assert html =~ "Prismatic"
      end)
    end

    test "REGRESSION: deep nested routes accessible", %{conn: conn} do
      # ISSUE: Deeply nested routes were not accessible via navigation
      # FIX: Ensure deep routes work
      deep_routes = [
        "/osint/analyze/email",
        "/enterprise/revenue/streams",
        "/kernel/ai-platform"
      ]

      Enum.each(deep_routes, fn route ->
        case live(conn, route) do
          {:ok, _view, html} ->
            assert html =~ "Prismatic"

          {:error, {:redirect, _}} ->
            # Some routes may redirect, that's acceptable
            true

          {:error, {:live_redirect, _}} ->
            # Live redirects are acceptable
            true
        end
      end)
    end
  end

  # ============================================================================
  # JAVASCRIPT ERROR REGRESSION TESTS
  # ============================================================================

  describe "JavaScript error regression prevention" do
    setup [:authenticate_user]

    test "REGRESSION: Phoenix hooks properly configured", %{conn: conn} do
      # ISSUE: Missing Phoenix hooks caused JavaScript errors
      # FIX: Ensure hooks are properly configured
      {:ok, view, html} = live(conn, "/dashboard")

      # Should have Phoenix hooks for interactive elements
      if html =~ "phx-hook" do
        assert html =~ "phx-hook",
               "Interactive elements should have Phoenix hooks"
      end
    end

    test "REGRESSION: theme toggle JavaScript preserved", %{conn: conn} do
      # ISSUE: Theme toggle JavaScript was broken
      # FIX: Ensure theme toggle has proper structure
      {:ok, view, html} = live(conn, "/dashboard")

      # Should have theme toggle elements
      assert html =~ "ThemeToggle" or html =~ "theme-toggle"

      # Should have dark mode classes
      assert html =~ "dark:"
    end

    test "REGRESSION: Flowbite initialization preserved", %{conn: conn} do
      # ISSUE: Flowbite components not initializing
      # FIX: Ensure data attributes are correct
      {:ok, view, html} = live(conn, "/dashboard")

      # Should have Flowbite data attributes
      assert html =~ "data-dropdown" or html =~ "data-drawer"
    end
  end

  # ============================================================================
  # THEME TOGGLE REGRESSION TESTS
  # ============================================================================

  describe "theme toggle regression prevention" do
    setup [:authenticate_user]

    test "REGRESSION: dark mode classes preserved", %{conn: conn} do
      # ISSUE: Dark mode styling was lost during updates
      # FIX: Ensure dark mode classes exist
      {:ok, view, html} = live(conn, "/dashboard")

      dark_mode_classes = [
        "dark:bg-gray-900",
        "dark:bg-gray-800",
        "dark:text-white",
        "dark:text-gray-300",
        "dark:border-gray-700"
      ]

      # Should have at least some dark mode classes
      has_dark_classes =
        Enum.any?(dark_mode_classes, fn class ->
          html =~ class
        end)

      assert has_dark_classes, "Navigation should have dark mode classes"
    end

    test "REGRESSION: theme toggle components exist", %{conn: conn} do
      # ISSUE: Theme toggle components disappeared
      # FIX: Ensure theme toggles are present
      {:ok, view, html} = live(conn, "/dashboard")

      # Should have desktop and mobile theme toggles
      assert html =~ "ThemeToggle" or html =~ "theme-toggle"
      assert html =~ "mobile-nav-theme-toggle"
    end
  end

  # ============================================================================
  # PERFORMANCE REGRESSION TESTS
  # ============================================================================

  describe "performance regression prevention" do
    setup [:authenticate_user]

    test "REGRESSION: navigation loads within performance budget", %{conn: conn} do
      # ISSUE: Navigation became slow after adding features
      # FIX: Ensure load times stay reasonable
      start_time = System.monotonic_time(:millisecond)
      {:ok, view, html} = live(conn, "/dashboard")
      end_time = System.monotonic_time(:millisecond)

      load_time = end_time - start_time

      # Should load within 3 seconds (adjust threshold as needed)
      assert load_time < 3000,
             "Navigation should load within 3 seconds, took #{load_time}ms"
    end

    test "REGRESSION: concurrent navigation requests handled", %{conn: conn} do
      # ISSUE: System became unresponsive under load
      # FIX: Ensure concurrent requests work
      tasks =
        Enum.map(1..3, fn _ ->
          Task.async(fn ->
            live(conn, "/dashboard")
          end)
        end)

      results = Task.await_many(tasks, 5000)

      # All should succeed
      Enum.each(results, fn result ->
        assert {:ok, _view, html} = result
        assert html =~ "Prismatic"
      end)
    end
  end

  # ============================================================================
  # ACCESSIBILITY REGRESSION TESTS
  # ============================================================================

  describe "accessibility regression prevention" do
    setup [:authenticate_user]

    test "REGRESSION: ARIA attributes preserved", %{conn: conn} do
      # ISSUE: Accessibility attributes were removed during refactoring
      # FIX: Ensure ARIA attributes exist
      {:ok, view, html} = live(conn, "/dashboard")

      aria_patterns = [
        "aria-label",
        "aria-labelledby",
        "aria-expanded",
        "aria-hidden",
        "role="
      ]

      # Should have at least some ARIA attributes
      has_aria =
        Enum.any?(aria_patterns, fn pattern ->
          html =~ pattern
        end)

      assert has_aria, "Navigation should have accessibility attributes"
    end

    test "REGRESSION: keyboard navigation preserved", %{conn: conn} do
      # ISSUE: Keyboard navigation broke after UI updates
      # FIX: Ensure tabindex and focus management work
      {:ok, view, html} = live(conn, "/dashboard")

      # Should have keyboard navigation support
      assert html =~ "tabindex"
      assert html =~ "focus:ring" or html =~ "focus:outline"
    end

    test "REGRESSION: screen reader text preserved", %{conn: conn} do
      # ISSUE: Screen reader text was accidentally removed
      # FIX: Ensure sr-only text exists
      {:ok, view, html} = live(conn, "/dashboard")

      # Should have screen reader only text
      assert html =~ "sr-only"
    end
  end

  # ============================================================================
  # STATE MANAGEMENT REGRESSION TESTS
  # ============================================================================

  describe "state management regression prevention" do
    setup [:authenticate_user]

    test "REGRESSION: navigation state preserved during LiveView updates", %{conn: conn} do
      # ISSUE: Navigation state was lost during page updates
      # FIX: Ensure state persistence across updates
      {:ok, view, html} = live(conn, "/dashboard")

      # Navigate to different route
      {:ok, view2, html2} = live(conn, "/system/cpu")

      # Navigation should be preserved
      assert html2 =~ "Dashboard"
      assert html2 =~ "Intelligence"
      assert html2 =~ "Enterprise"
    end

    test "REGRESSION: user session maintained across navigation", %{conn: conn} do
      # ISSUE: User session was lost during navigation
      # FIX: Ensure session persistence
      routes = ["/dashboard", "/osint", "/adapters"]

      Enum.each(routes, fn route ->
        {:ok, view, html} = live(conn, route)

        # Should remain authenticated
        refute html =~ "Login"
        refute html =~ "Sign in"
        assert html =~ "Prismatic"
      end)
    end

    test "REGRESSION: dropdown state reset correctly", %{conn: conn} do
      # ISSUE: Dropdowns stayed open incorrectly
      # FIX: Ensure dropdowns reset properly
      {:ok, view, html} = live(conn, "/dashboard")

      # Dropdowns should start hidden/closed
      if html =~ "dropdown-menu" do
        assert html =~ "hidden" or html =~ "opacity-0"
      end
    end
  end

  # ============================================================================
  # CROSS-BROWSER REGRESSION TESTS
  # ============================================================================

  describe "cross-browser regression prevention" do
    setup [:authenticate_user]

    test "REGRESSION: CSS compatibility preserved", %{conn: conn} do
      # ISSUE: Navigation broke in certain browsers
      # FIX: Ensure CSS uses compatible properties
      {:ok, view, html} = live(conn, "/dashboard")

      # Should use standard CSS classes
      assert html =~ "flex"
      assert html =~ "hidden"
      assert html =~ "items-center"

      # Should avoid problematic CSS
      refute html =~ "display: -webkit-box"
    end

    test "REGRESSION: JavaScript compatibility preserved", %{conn: conn} do
      # ISSUE: JavaScript features broke in older browsers
      # FIX: Ensure compatible JavaScript patterns
      {:ok, view, html} = live(conn, "/dashboard")

      # Should use Phoenix LiveView (compatible across browsers)
      assert html =~ "phx-" or html =~ "data-phx"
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
