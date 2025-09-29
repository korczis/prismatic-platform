defmodule PrismaticWeb.DashboardLiveTest do
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  describe "Dashboard LiveView" do
    test "displays dashboard page with correct structure", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/dashboard")

      assert html =~ "System Overview"
      assert html =~ "Real-time monitoring and performance metrics"
      assert html =~ "System Healthy"
      assert html =~ "Active Adapters"
      assert html =~ "Operations/sec"
      assert html =~ "Avg Latency"
      assert html =~ "Error Rate"
    end

    test "displays storage adapters section", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/dashboard")

      assert html =~ "Storage Adapters"
      assert html =~ "Monitor the health and performance of all storage adapters"
    end

    test "displays real-time charts section with BI metrics", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/dashboard")

      # Check operations chart BI section
      assert html =~ "Operations per Second"
      assert html =~ "Real-time storage operations throughput"
      assert html =~ "Current"
      assert html =~ "vs Yesterday"
      assert html =~ "Peak Today"
      assert html =~ "operations-chart"

      # Check latency chart BI section
      assert html =~ "Average Latency"
      assert html =~ "Response time trends across adapters"
      assert html =~ "Current Avg"
      assert html =~ "vs Hour Ago"
      assert html =~ "Best Today"
      assert html =~ "latency-chart"
    end

    test "displays enhanced system health section", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/dashboard")

      # Check system health metrics
      assert html =~ "System Health"
      assert html =~ "CPU Usage"
      assert html =~ "Memory Usage"
      assert html =~ "Disk Usage"

      # Check that metrics are clickable (have navigate attributes)
      assert html =~ "navigate=\"/system/cpu\""
      assert html =~ "navigate=\"/system/memory\""
      assert html =~ "navigate=\"/system/storage\""
    end

    test "displays top performers with rankings", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/dashboard")

      assert html =~ "Top Performers"
      assert html =~ "ETS Cache"
      assert html =~ "PostgreSQL"
      assert html =~ "Meilisearch"
      assert html =~ "ops/s"

      # Check rankings are present
      # First place styling
      assert html =~ "rounded-full bg-yellow-100 text-yellow-800"
    end

    test "displays recent activity section", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/dashboard")

      assert html =~ "Recent Activity"
      assert html =~ "Migration completed"
      assert html =~ "New adapter connected"
      assert html =~ "Performance alert"
      assert html =~ "Index rebuild started"
    end

    test "automatically updates metrics with real-time data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dashboard")

      # Simulate automatic metric update
      send(view.pid, :update_metrics)

      # Should not crash and should update the view
      updated_html = render(view)
      assert updated_html =~ "Active Adapters"
      assert updated_html =~ "Operations/sec"
      assert updated_html =~ "Avg Latency"
    end

    test "updates metrics with realistic data ranges", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dashboard")

      # Trigger multiple updates to test data generation
      send(view.pid, :update_metrics)
      send(view.pid, :update_metrics)
      send(view.pid, :update_metrics)

      html = render(view)

      # Should contain some metrics (not just zeros)
      # At least some numbers present
      assert html =~ ~r/\d+/
      # Percentage values for CPU, Memory, Disk
      assert html =~ "%"
      # Latency values
      assert html =~ "ms"
    end

    test "has proper breadcrumb navigation", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/dashboard")

      assert html =~ "Home"
      assert html =~ "Dashboard"
      assert html =~ "breadcrumb"
    end

    test "has clickable BI summary cards", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/dashboard")

      # Operations chart should be clickable
      assert html =~ "navigate=\"/analytics/operations\""
      assert html =~ "cursor-pointer"

      # Latency chart should be clickable
      assert html =~ "navigate=\"/analytics/latency\""
    end

    test "handles refresh event", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dashboard")

      # Should handle refresh event without crashing
      assert view |> element("button", "Refresh") |> render_click() =~ "System Overview"
    end

    test "displays proper status indicators", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/dashboard")

      # Check for health status indicators
      # Animated health indicator
      assert html =~ "animate-pulse"
      # Health indicator color
      assert html =~ "bg-green-500"
      assert html =~ "System Healthy"
    end
  end
end
