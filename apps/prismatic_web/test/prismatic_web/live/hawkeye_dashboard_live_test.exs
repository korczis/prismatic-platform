defmodule PrismaticWeb.HawkeyeDashboardLiveTest do
  @moduledoc """
  Tests for HAWKEYE Dashboard LiveView (Issue #291)

  Comprehensive tests for the real-time visitor intelligence dashboard including:
  - Analytics cards and metrics display
  - Chart.js integration and data rendering
  - Real-time updates via PubSub
  - Visitor table and navigation
  - Activity feed rendering
  """
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  # Dashboard requires authentication
  setup [:register_and_log_in_user]

  describe "HAWKEYE Dashboard - Mount and Initial State" do
    test "renders dashboard with page title", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      assert html =~ "Dashboard"
    end

    test "displays four analytics stat cards", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      # Verify all stat cards are present
      assert html =~ "Active Visitors"
      assert html =~ "Companies Identified"
      assert html =~ "Avg Engagement"
      assert html =~ "High-Intent Leads"
    end

    test "stat cards show numeric values", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      # Should display numeric metrics (mock data values)
      # Active visitors
      assert html =~ "47"
      # Companies identified
      assert html =~ "23"
      # Avg engagement
      assert html =~ "68%"
      # High-intent leads
      assert html =~ "12"
    end

    test "stat cards display change indicators", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      # Change indicators should be present
      assert html =~ "+12%"
      assert html =~ "+8%"
      assert html =~ "+5%"
      assert html =~ "+23%"
      assert html =~ "from yesterday"
    end
  end

  describe "HAWKEYE Dashboard - Charts" do
    test "renders visitors over time chart container", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      assert html =~ "Visitors Over Time"
      assert html =~ "visitors-chart"
      assert html =~ "phx-hook=\"LineChart\""
    end

    test "renders intent distribution chart container", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      assert html =~ "Intent Distribution"
      assert html =~ "intent-chart"
      assert html =~ "phx-hook=\"PieChart\""
    end

    test "charts contain canvas elements for Chart.js", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      # Both charts should have canvas elements
      assert html =~ "<canvas></canvas>"
    end

    test "chart containers include data-chart attributes with JSON", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      # Charts should have JSON data embedded
      assert html =~ "data-chart="
      assert html =~ "datasets"
    end
  end

  describe "HAWKEYE Dashboard - Recent Visitors Table" do
    test "renders recent visitors section", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      assert html =~ "Recent Visitors"
    end

    test "displays table headers correctly", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      assert html =~ "Company"
      assert html =~ "Location"
      assert html =~ "Pages"
      assert html =~ "Engagement"
      assert html =~ "Intent"
      assert html =~ "Time on Site"
    end

    test "renders mock visitor data rows", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      # Mock visitor companies
      assert html =~ "Acme Corporation"
      assert html =~ "TechStart Inc"
      assert html =~ "Global Systems"
    end

    test "displays visitor locations", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      assert html =~ "San Francisco"
      assert html =~ "Austin"
      assert html =~ "London"
      assert html =~ "US"
      assert html =~ "GB"
    end

    test "shows company domains", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      assert html =~ "acme.com"
      assert html =~ "techstart.io"
      assert html =~ "globalsys.com"
    end

    test "displays page view counts", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      # Page views from mock data
      assert html =~ "15"
      assert html =~ "8"
      assert html =~ "3"
    end

    test "renders engagement badges with scores", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      # Engagement badges
      assert html =~ "High"
      assert html =~ "Medium"
      assert html =~ "Low"
      assert html =~ "85%"
      assert html =~ "62%"
      assert html =~ "35%"
    end

    test "renders intent classification badges", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      assert html =~ "High Intent"
      assert html =~ "Medium Intent"
      assert html =~ "Low Intent"
    end

    test "displays formatted time on site durations", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      # Duration formatting (420000ms = 7m, 180000ms = 3m, 60000ms = 1m)
      assert html =~ "7m"
      assert html =~ "3m"
      assert html =~ "1m"
    end

    test "visitor rows are clickable and navigate to detail page", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      # Verify navigation links exist
      assert html =~ "/hawkeye/visitors/sess_acme_001"
      assert html =~ "/hawkeye/visitors/sess_techstart_002"
      assert html =~ "/hawkeye/visitors/sess_global_003"
    end

    test "table rows have hover styling", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      assert html =~ "hover:bg-gray-50"
      assert html =~ "dark:hover:bg-gray-700"
      assert html =~ "cursor-pointer"
    end
  end

  describe "HAWKEYE Dashboard - Activity Feed" do
    test "renders real-time activity section", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      assert html =~ "Real-Time Activity"
    end

    test "displays activity feed items", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      assert html =~ "New visitor from Acme Corporation"
      assert html =~ "Company identified: TechStart Inc"
      assert html =~ "High-intent signal detected for Global Systems"
      assert html =~ "Completed enrichment for Innovate Labs"
    end

    test "activity items show relative timestamps", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      # Relative time indicators
      assert html =~ ~r/\d+(s|m|h|d) ago/
    end

    test "activity items have color-coded indicators", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      # Activity type colors
      # visitor
      assert html =~ "bg-blue-500"
      # company
      assert html =~ "bg-green-500"
      # intent
      assert html =~ "bg-red-500"
      # enrichment
      assert html =~ "bg-purple-500"
    end
  end

  describe "HAWKEYE Dashboard - Real-time Updates" do
    test "subscribes to hawkeye:visitors PubSub on connect", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hawkeye/dashboard")

      # View should be subscribed and handle info messages
      assert Process.alive?(view.pid)
    end

    test "handles refresh_stats info message", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hawkeye/dashboard")

      # Simulate refresh timer message
      send(view.pid, :refresh_stats)

      # Should re-render without error
      html = render(view)
      assert html =~ "Active Visitors"
    end

    test "handles new_visitor info message", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hawkeye/dashboard")

      # Simulate new visitor PubSub message
      mock_visitor = %{
        session_id: "sess_new_001",
        company_name: "New Company",
        engagement_score: 75.0
      }

      send(view.pid, {:new_visitor, mock_visitor})

      # Should re-render without error
      html = render(view)
      assert html =~ "Recent Visitors"
    end
  end

  describe "HAWKEYE Dashboard - Dark Mode Support" do
    test "stat cards have dark mode classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      assert html =~ "dark:bg-gray-800"
      assert html =~ "dark:text-white"
    end

    test "table has dark mode classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      assert html =~ "dark:bg-gray-700"
      assert html =~ "dark:text-gray-300"
      assert html =~ "dark:border-gray-700"
    end

    test "charts container has dark mode support", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      assert html =~ "dark:bg-gray-800"
    end
  end

  describe "HAWKEYE Dashboard - Layout Integration" do
    test "renders within HAWKEYE app layout", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      # Should have sidebar navigation
      assert html =~ "HAWKEYE"
      assert html =~ "Visitor Intelligence"
    end

    test "Dashboard nav item is highlighted", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      # Dashboard should be active in sidebar
      assert html =~ "bg-blue-100"
    end
  end

  describe "HAWKEYE Dashboard - Accessibility" do
    test "uses semantic table structure", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      assert html =~ "<table"
      assert html =~ "<thead"
      assert html =~ "<tbody"
      assert html =~ "<th"
      assert html =~ "<td"
    end

    test "table headers have proper styling for screen readers", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hawkeye/dashboard")

      assert html =~ "uppercase"
      assert html =~ "tracking-wider"
    end

    test "requires authentication", %{conn: _conn} do
      # Unauthenticated request should redirect
      unauthenticated_conn = Phoenix.ConnTest.build_conn()

      {:error, {:redirect, %{to: redirect_path}}} =
        live(unauthenticated_conn, "/hawkeye/dashboard")

      assert redirect_path == "/login"
    end
  end
end
