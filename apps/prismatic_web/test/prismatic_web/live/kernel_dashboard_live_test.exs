defmodule PrismaticWeb.KernelDashboardLiveTest do
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest
  import LazyHTML

  describe "Kernel Dashboard LiveView" do
    test "renders kernel dashboard with system health overview", %{conn: conn} do
      {:ok, view, html} = live(conn, "/kernel")

      # Check page structure
      assert html =~ "Prismatic Self-Healing Kernel"
      assert html =~ "Real-time monitoring and control"

      # Check status overview cards
      assert html =~ "System Health"
      assert html =~ "Operational Mode"
      assert html =~ "Active Operations"
      assert html =~ "System Uptime"

      # Check quick actions
      assert html =~ "Heal System"
      assert html =~ "Run Diagnostics"
      assert html =~ "Emergency Stop"

      # Check system metrics section
      assert html =~ "System Metrics"
      assert html =~ "CPU Usage"
      assert html =~ "Memory Usage"
      assert html =~ "Disk Usage"

      # Check recent operations section
      assert html =~ "Recent Operations"
    end

    test "displays proper breadcrumbs", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/kernel")

      # Check breadcrumb structure
      assert html =~ "Home"
      assert html =~ "Kernel Dashboard"
    end

    test "includes proper navigation elements", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/kernel")

      # Check for navigation to operations
      assert html =~ "View All"

      # Verify link structure
      document = from_fragment(html)
      view_all_links = filter(document, "a")
      assert length(view_all_links) > 0
    end

    test "shows system metrics with progress bars", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/kernel")

      # Check for progress bar elements
      document = from_fragment(html)
      progress_elements = filter(document, "div[style*='width:']")
      assert length(progress_elements) > 0
    end

    test "handles mode selection dropdown", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/kernel")

      # Check mode selection options
      assert html =~ "AUTO Mode"
      assert html =~ "ASSIST Mode"
      assert html =~ "DRIVE Mode"
    end
  end

  describe "Kernel Dashboard accessibility" do
    test "includes proper semantic structure", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/kernel")

      # Check for semantic HTML structure
      document = from_fragment(html)

      # Check for proper headings
      headings = filter(document, "h1, h2, h3, h4")
      assert length(headings) > 0

      # Check for proper button labels
      buttons = filter(document, "button")
      assert length(buttons) > 0
    end
  end
end
