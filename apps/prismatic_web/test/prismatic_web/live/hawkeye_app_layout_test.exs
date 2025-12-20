defmodule PrismaticWeb.HawkeyeAppLayoutTest do
  @moduledoc """
  Tests for HAWKEYE App Layout (Issue #282)

  Tests sidebar navigation, topbar, and layout rendering across all HAWKEYE app pages.
  """
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  # All HAWKEYE routes require authentication (Issue #283)
  setup [:register_and_log_in_user]

  describe "HAWKEYE App Layout - Sidebar Navigation" do
    test "renders sidebar with HAWKEYE branding", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      # Verify HAWKEYE logo and subtitle
      assert html =~ "HAWKEYE"
      assert html =~ "Visitor Intelligence"
    end

    test "displays all 8 navigation items in sidebar", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      # Verify all menu items present
      assert html =~ "Dashboard"
      assert html =~ "Person Intelligence"
      assert html =~ "Company Intelligence"
      assert html =~ "Exports"
      assert html =~ "Alerts"
      assert html =~ "Integrations"
      assert html =~ "Script"
      assert html =~ "Support"
    end

    test "highlights active Dashboard nav item", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      # Dashboard link should have active styling (blue background)
      assert html =~ "bg-blue-100"
      assert html =~ "Dashboard"
    end

    test "highlights active Person nav item", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/person")

      # Person link should have active styling
      assert html =~ "bg-blue-100"
      assert html =~ "Person Intelligence"
    end

    test "highlights active Company nav item", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/company")

      # Company link should have active styling
      assert html =~ "bg-blue-100"
      assert html =~ "Company Intelligence"
    end

    test "inactive nav items have gray styling", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      # Non-active items should have gray text
      assert html =~ "text-gray-700"
      assert html =~ "Person Intelligence"
      assert html =~ "Company Intelligence"
    end

    test "all sidebar links use correct /hawkeye/* paths", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      # Verify all navigation links point to /hawkeye/* routes
      assert html =~ "/hawkeye/dashboard"
      assert html =~ "/hawkeye/person"
      assert html =~ "/hawkeye/company"
      assert html =~ "/hawkeye/exports"
      assert html =~ "/hawkeye/alerts"
      assert html =~ "/hawkeye/integrations"
      assert html =~ "/hawkeye/script"
      assert html =~ "/hawkeye/support"
    end

    test "sidebar navigation is accessible across all pages", %{conn: conn} do
      # Test that sidebar appears consistently on all HAWKEYE pages
      pages = [
        "/hawkeye/dashboard",
        "/hawkeye/person",
        "/hawkeye/company",
        "/hawkeye/exports",
        "/hawkeye/alerts"
      ]

      for page <- pages do
        {:ok, _view, html} = live(conn, page)
        assert html =~ "HAWKEYE"
        assert html =~ "Dashboard"
      end
    end
  end

  describe "HAWKEYE App Layout - Topbar" do
    test "displays page title in topbar", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      # Page title should be displayed
      assert html =~ "Dashboard"
    end

    test "shows user email in topbar", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      # Should show user email in topbar (email format: test_user_XXX@example.com)
      # Authentication is working (verified by other tests), just check for email pattern
      assert html =~ ~r/@example\.com/
    end

    test "renders logout link in topbar", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hawkeye/dashboard")

      # Logout link should be present
      assert has_element?(view, "a[href='/logout']", "Logout")
    end

    test "page titles change based on active page", %{conn: conn} do
      # Dashboard page
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")
      assert html =~ "Dashboard"

      # Person page
      {:ok, _view, html} = live(conn, "/hawkeye/person")
      assert html =~ "Person Intelligence"

      # Company page
      {:ok, _view, html} = live(conn, "/hawkeye/company")
      assert html =~ "Company Intelligence"
    end
  end

  describe "HAWKEYE App Layout - Responsive Design" do
    test "layout uses flexbox with fixed sidebar and scrollable content", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      # Verify responsive layout structure
      assert html =~ ~r/flex.*h-screen/s
      # Sidebar width
      assert html =~ ~r/w-64.*bg-white/s
      # Scrollable content
      assert html =~ ~r/flex-1.*overflow-y-auto/s
    end

    test "sidebar has fixed width and dark mode support", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      # Verify dark mode classes
      assert html =~ "dark:bg-gray-800"
      assert html =~ "dark:text-white"
      assert html =~ "dark:border-gray-700"
    end
  end

  describe "HAWKEYE App Pages - Content Rendering" do
    test "Dashboard page renders placeholder content", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      assert html =~ "Welcome to HAWKEYE Dashboard"
      assert html =~ "Real-time visitor intelligence dashboard coming soon"
    end

    test "Person Intelligence page renders placeholder", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/person")

      assert html =~ "Person Intelligence"
      assert html =~ "Individual visitor profiling coming soon"
    end

    test "Company Intelligence page renders placeholder", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/company")

      assert html =~ "Company Intelligence"
      assert html =~ "Organization-level insights coming soon"
    end

    test "Exports page renders placeholder", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/exports")

      assert html =~ "Data Exports"
      assert html =~ "Export functionality coming in future release"
    end

    test "Alerts page renders placeholder", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/alerts")

      assert html =~ "Alerts"
      assert html =~ "alert system coming in future release"
    end

    test "Integrations page renders placeholder", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/integrations")

      assert html =~ "Integrations"
      assert html =~ "Third-party integrations coming in future release"
    end

    test "Script page renders placeholder", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/script")

      assert html =~ "Tracking Script"
      assert html =~ "Script installation and configuration coming in future release"
    end

    test "Support page renders placeholder", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/support")

      assert html =~ "Support"
      assert html =~ "documentation coming in future release"
    end
  end

  describe "HAWKEYE App Layout - Accessibility" do
    test "requires authentication for all HAWKEYE routes (Issue #283)", %{conn: conn} do
      # All HAWKEYE pages require authentication
      # Authenticated connection is provided by setup [:register_and_log_in_user]
      assert {:ok, _view, _html} = live(conn, "/hawkeye/dashboard")
      assert {:ok, _view, _html} = live(conn, "/hawkeye/person")
      assert {:ok, _view, _html} = live(conn, "/hawkeye/company")
    end

    test "layout uses semantic HTML structure", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      # Verify semantic HTML elements
      assert html =~ "<aside"
      assert html =~ "<nav"
      assert html =~ "<header"
      assert html =~ "<main"
    end

    test "navigation icons are properly rendered", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      # SVG icons should be present for all nav items
      assert html =~ ~r/<svg.*viewBox="0 0 20 20"/
      # Should have at least 8 SVG icons (one for each menu item)
      svg_count = ~r/<svg/ |> Regex.scan(html) |> length()
      assert svg_count >= 8
    end
  end

  describe "HAWKEYE Authentication - Route Protection" do
    test "unauthenticated users are redirected to login", %{conn: _conn} do
      # Create a fresh unauthenticated connection (bypasses setup's authenticated conn)
      unauthenticated_conn = Phoenix.ConnTest.build_conn()

      # Should redirect to login
      {:error, {:redirect, %{to: redirect_path}}} =
        live(unauthenticated_conn, "/hawkeye/dashboard")

      assert redirect_path == "/login"
    end

    test "all HAWKEYE routes require authentication", %{conn: _conn} do
      # Create a fresh unauthenticated connection
      unauthenticated_conn = Phoenix.ConnTest.build_conn()

      protected_routes = [
        "/hawkeye/dashboard",
        "/hawkeye/person",
        "/hawkeye/company",
        "/hawkeye/exports",
        "/hawkeye/alerts",
        "/hawkeye/integrations",
        "/hawkeye/script",
        "/hawkeye/support"
      ]

      for route <- protected_routes do
        {:error, {:redirect, %{to: redirect_path}}} =
          live(unauthenticated_conn, route)

        assert redirect_path == "/login",
               "Route #{route} should redirect to /login but redirected to #{redirect_path}"
      end
    end
  end
end
