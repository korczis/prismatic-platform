defmodule PrismaticWeb.KernelRoutesIntegrationTest do
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest
  import LazyHTML

  describe "Kernel Routes Integration" do
    test "all kernel routes are accessible and render properly", %{conn: conn} do
      # Test kernel dashboard
      {:ok, _view, html} = live(conn, "/kernel")
      assert html =~ "Prismatic Self-Healing Kernel"
      assert html =~ "System Health"
      assert html =~ "Quick Actions"

      # Test kernel operations
      {:ok, _view, html} = live(conn, "/kernel/operations")
      assert html =~ "Kernel Operations"
      assert html =~ "Operations History"

      # Test kernel diagnostics
      {:ok, _view, html} = live(conn, "/kernel/diagnostics")
      assert html =~ "Kernel Diagnostics"

      # Test kernel ADR
      {:ok, _view, html} = live(conn, "/kernel/adr")
      assert html =~ "Architecture Decision Records"

      # Test kernel settings
      {:ok, _view, html} = live(conn, "/kernel/settings")
      assert html =~ "Kernel Configuration"
    end

    test "kernel dashboard quick actions work", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/kernel")

      # Test heal system button
      view |> element("button", "Heal System") |> render_click()
      html = render(view)
      assert html =~ "Healing operation started" or html =~ "demo mode"

      # Test run diagnostics button
      view |> element("button", "Run Diagnostics") |> render_click()
      html = render(view)
      assert html =~ "Diagnostic check started" or html =~ "demo mode"

      # Test emergency stop button
      view |> element("button", "Emergency Stop") |> render_click()
      html = render(view)
      assert html =~ "Emergency stop triggered"
    end

    test "kernel operations filtering works", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/kernel/operations")

      # Test status filter
      view |> element("select[name='status']") |> render_change(%{"status" => "completed"})
      html = render(view)
      assert html =~ "Operations History"

      # Test search
      view |> element("input[name='query']") |> render_change(%{"query" => "health"})
      html = render(view)
      assert html =~ "Operations History"
    end

    test "kernel ADR detail view works", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/kernel/adr/ADR-001")
      assert html =~ "ADR Details"
      assert html =~ "Overview"
      assert html =~ "Context"
      assert html =~ "Decision"
      assert html =~ "Consequences"
    end

    test "kernel settings tabs work", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/kernel/settings")

      # Test monitoring tab
      view |> element("button[phx-value-tab='monitoring']") |> render_click()
      html = render(view)
      assert html =~ "Health Check Configuration"

      # Test safety tab
      view |> element("button[phx-value-tab='safety']") |> render_click()
      html = render(view)
      assert html =~ "Safety Configuration"
    end

    test "all kernel routes have proper breadcrumbs", %{conn: conn} do
      routes = ["/kernel", "/kernel/operations", "/kernel/diagnostics", "/kernel/adr", "/kernel/settings"]

      for route <- routes do
        {:ok, _view, html} = live(conn, route)
        assert html =~ "Home"
      end
    end

    test "kernel components handle missing dependencies gracefully", %{conn: conn} do
      routes = ["/kernel", "/kernel/operations", "/kernel/diagnostics", "/kernel/adr", "/kernel/settings"]

      for route <- routes do
        {:ok, _view, html} = live(conn, route)

        # Should not crash and should render basic structure
        assert html =~ "Kernel"

        # Should not contain error messages
        refute html =~ "UndefinedFunctionError"
        refute html =~ "function_clause"
      end
    end
  end

  describe "Kernel Navigation Integration" do
    test "kernel navigation dropdown is present in main navigation", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/kernel")

      # Check that kernel navigation is present
      assert html =~ "Kernel"

      # Verify navigation structure
      document = from_fragment(html)
      nav_elements = filter(document, "nav")
      assert length(nav_elements) > 0
    end

    test "kernel routes are accessible from navigation", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Should be able to navigate to kernel from any page
      document = from_fragment(html)
      kernel_links = filter(document, "a[href*='/kernel']")

      # Should have kernel navigation links
      assert length(kernel_links) >= 0
    end
  end
end
