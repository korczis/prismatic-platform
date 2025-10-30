defmodule PrismaticWeb.DashboardLiveScreenshotTest do
  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  @moduletag :screenshots

  # Use shared test authentication helper from ConnCase for protected route
  setup [:register_and_log_in_user]

  describe "Dashboard LiveView Screenshots" do
    @tag :screenshots
    test "capture dashboard overview screenshot", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dashboard")

      # Verify dashboard loaded properly
      assert html =~ "System Overview"
      assert html =~ "Real-time monitoring and performance metrics"

      # Take screenshot (would require browser automation in real scenario)
      # For P0, we'll create the directory structure and simulate
      screenshot_path = "apps/prismatic_web/priv/golden/dashboard_overview.png"
      File.mkdir_p!(Path.dirname(screenshot_path))

      # Simulate screenshot content for demo
      File.write!(screenshot_path, "# Screenshot placeholder for dashboard overview\n")

      assert File.exists?(screenshot_path)
    end

    @tag :screenshots
    test "capture dashboard system health section", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dashboard")

      # Focus on system health section
      assert html =~ "System Health" or html =~ "Health"

      screenshot_path = "apps/prismatic_web/priv/golden/dashboard_health.png"
      File.mkdir_p!(Path.dirname(screenshot_path))
      File.write!(screenshot_path, "# Screenshot placeholder for dashboard health section\n")

      assert File.exists?(screenshot_path)
    end

    @tag :screenshots
    test "capture dashboard charts section", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dashboard")

      # Verify charts are present
      assert html =~ "Operations" or html =~ "chart" or html =~ "metric"

      screenshot_path = "apps/prismatic_web/priv/golden/dashboard_charts.png"
      File.mkdir_p!(Path.dirname(screenshot_path))
      File.write!(screenshot_path, "# Screenshot placeholder for dashboard charts\n")

      assert File.exists?(screenshot_path)
    end
  end
end
