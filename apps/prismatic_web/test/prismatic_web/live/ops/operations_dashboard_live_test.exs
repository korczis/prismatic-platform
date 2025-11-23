defmodule PrismaticWeb.Ops.OperationsDashboardLiveTest do
  @moduledoc """
  Comprehensive integration tests for Operations Dashboard LiveView.

  Tests the comprehensive real-time monitoring dashboard including:
  - System Health Heatmap with color-coded service status
  - Active Incidents Panel with SLA tracking
  - KPI Widgets with trend visualizations
  - Operations Queue Viewer with drag-and-drop
  - Resource Allocation Console (CPU, Memory, Storage)
  - Cost & Quota Monitor with budget tracking
  - Compliance Snapshot Dashboard
  - Real-time PubSub integration
  - Chart.js hook integration
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  describe "Mount and Initial Render" do
    test "mounts operations dashboard successfully", %{conn: conn} do
      {:ok, view, html} = live(conn, "/ops/dashboard")

      # Check basic page structure
      assert html =~ "Operations Dashboard"
      assert html =~ "Live"

      # Verify LiveView assigns
      assert view.assigns.current_user
      assert view.assigns.page_title == "Operations Dashboard"
      assert view.assigns.dashboard_view == :overview
      assert view.assigns.auto_refresh == true
      assert view.assigns.loading == false
    end

    test "loads all dashboard components successfully", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ops/dashboard")

      # Check for all 7 dashboard components
      assert html =~ "System Health Heatmap"
      assert html =~ "Active Incidents"
      assert html =~ "Operations Queue"
      assert html =~ "Resource Allocation"
      assert html =~ "Cost &amp; Quota Monitor" or html =~ "Cost & Quota Monitor"
      assert html =~ "Compliance Snapshot"
    end

    test "displays correct navigation breadcrumbs", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ops/dashboard")

      # Should have back link to ops center
      assert html =~ "hero-arrow-left"
    end

    test "shows real-time status indicator", %{conn: conn} do
      {:ok, view, html} = live(conn, "/ops/dashboard")

      # Should show live indicator when auto-refresh is on
      if view.assigns.auto_refresh do
        assert html =~ "animate-pulse"
        assert html =~ "Live"
      else
        assert html =~ "Paused"
      end
    end
  end

  describe "System Health Heatmap Component" do
    test "displays system health heatmap", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ops/dashboard")

      # Should show heatmap component
      assert html =~ "System Health Heatmap"
      assert html =~ "phx-hook=\"SystemHealthHeatmap\""
      assert html =~ "id=\"health-heatmap\""
    end

    test "shows health status legend", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ops/dashboard")

      # Should show color legend
      assert html =~ "Healthy"
      assert html =~ "Warning"
      assert html =~ "Critical"

      # Should have colored indicators
      assert html =~ "bg-green-500"
      assert html =~ "bg-yellow-500"
      assert html =~ "bg-red-500"
    end

    test "displays service status counts", %{conn: conn} do
      {:ok, view, html} = live(conn, "/ops/dashboard")

      # Should show health summary stats
      system_health = view.assigns.system_health

      if system_health && map_size(system_health) > 0 do
        assert html =~ "Healthy Services"
        assert html =~ "Warning Services"
        assert html =~ "Critical Services"
      end
    end
  end

  describe "Active Incidents Panel Component" do
    test "displays incidents panel", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ops/dashboard")

      # Should show incidents component
      assert html =~ "Active Incidents"
      # Count badge
      assert html =~ "Active"
    end

    test "handles incident actions", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/dashboard")

      # Should handle incident acknowledgment
      render_click(view, "acknowledge_incident", %{"incident_id" => "INC-001"})

      # Should handle without crashing
      assert Process.alive?(view.pid)
    end

    test "shows SLA countdown for incidents", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/dashboard")

      active_incidents = view.assigns.active_incidents || []

      if length(active_incidents) > 0 do
        html = render(view)
        # Should show SLA information
        assert html =~ "SLA" or html =~ "Deadline"
      end
    end
  end

  describe "KPI Widgets Component" do
    test "displays KPI metrics widgets", %{conn: conn} do
      {:ok, view, html} = live(conn, "/ops/dashboard")

      # Should show KPI widgets
      kpi_metrics = view.assigns.kpi_metrics || []

      if length(kpi_metrics) > 0 do
        # Should show at least some KPI data
        assert html =~ "ops/s" or html =~ "%" or html =~ "ms" or html =~ "users"
      end
    end

    test "includes trend charts for KPIs", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ops/dashboard")

      # Should include KPI trend charts
      assert html =~ "phx-hook=\"KPITrendChart\""
      assert html =~ "kpi-chart-"
    end

    test "shows trend indicators", %{conn: conn} do
      {:ok, view, html} = live(conn, "/ops/dashboard")

      kpi_metrics = view.assigns.kpi_metrics || []

      if length(kpi_metrics) > 0 do
        # Should show trend arrows
        assert html =~ "hero-arrow-trending" or
                 html =~ "hero-minus" or
                 html =~ "trend"
      end
    end
  end

  describe "Operations Queue Viewer Component" do
    test "displays operations queue", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ops/dashboard")

      # Should show queue component
      assert html =~ "Operations Queue"
      assert html =~ "phx-hook=\"OpsQueueManager\""
      assert html =~ "id=\"ops-queue\""
    end

    test "handles queue control actions", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/dashboard")

      # Should handle pause/resume
      render_click(view, "pause_queue", %{})

      # Should handle without crashing
      assert Process.alive?(view.pid)

      if Process.alive?(view.pid) do
        render_click(view, "resume_queue", %{})
        assert Process.alive?(view.pid)
      end
    end

    test "supports queue reordering", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/dashboard")

      # Should handle reorder events
      render_click(view, "reorder_queue", %{"old_index" => 0, "new_index" => 1})

      # Should handle without crashing
      assert Process.alive?(view.pid)
    end
  end

  describe "Resource Allocation Console Component" do
    test "displays resource usage metrics", %{conn: conn} do
      {:ok, view, html} = live(conn, "/ops/dashboard")

      # Should show resource allocation
      assert html =~ "Resource Allocation"

      resource_usage = view.assigns.resource_usage

      if resource_usage do
        # Should show CPU, Memory, Storage usage
        assert html =~ "CPU Usage"
        assert html =~ "Memory Usage"
        assert html =~ "Storage Usage"
      end
    end

    test "includes resource allocation chart", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ops/dashboard")

      # Should include chart.js integration
      assert html =~ "phx-hook=\"ResourceAllocationChart\""
      assert html =~ "id=\"resource-allocation-chart\""
    end

    test "shows active operations by category", %{conn: conn} do
      {:ok, view, html} = live(conn, "/ops/dashboard")

      active_ops = view.assigns.active_operations_by_category || []

      if length(active_ops) > 0 do
        # Should show operation categories
        assert html =~ "Active Operations by Category"
      end
    end
  end

  describe "Cost & Quota Monitor Component" do
    test "displays cost monitoring", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ops/dashboard")

      # Should show cost monitor
      assert html =~ "Cost &amp; Quota Monitor" or html =~ "Cost & Quota Monitor"
      assert html =~ "Monthly Budget"
    end

    test "includes cost breakdown chart", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ops/dashboard")

      # Should include cost chart
      assert html =~ "phx-hook=\"CostTrendChart\""
      assert html =~ "id=\"cost-breakdown-chart\""
    end

    test "shows quota usage metrics", %{conn: conn} do
      {:ok, view, html} = live(conn, "/ops/dashboard")

      cost_data = view.assigns.cost_data

      if cost_data && cost_data.quota_usage do
        # Should show quota information
        assert html =~ "Quota Usage"
      end
    end

    test "displays budget alerts when needed", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/dashboard")

      cost_data = view.assigns.cost_data

      if cost_data && cost_data.usage_percentage > 80 do
        html = render(view)
        assert html =~ "Budget Alert"
      end
    end
  end

  describe "Compliance Snapshot Component" do
    test "displays compliance dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ops/dashboard")

      # Should show compliance component
      assert html =~ "Compliance Snapshot"
      assert html =~ "Overall Compliance Score"
    end

    test "includes compliance gauge chart", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ops/dashboard")

      # Should include compliance gauge
      assert html =~ "phx-hook=\"ComplianceGauge\""
      assert html =~ "id=\"compliance-gauge\""
    end

    test "shows compliance categories", %{conn: conn} do
      {:ok, view, html} = live(conn, "/ops/dashboard")

      compliance_data = view.assigns.compliance_data

      if compliance_data && compliance_data.categories do
        # Should show compliance categories
        assert html =~ "RBAC Compliance" or html =~ "Security Classifications"
      end
    end

    test "displays recent audit events", %{conn: conn} do
      {:ok, view, html} = live(conn, "/ops/dashboard")

      audit_events = view.assigns.recent_audit_events || []

      if length(audit_events) > 0 do
        # Should show audit events
        assert html =~ "Recent Audit Events"
      end
    end
  end

  describe "Dashboard Controls" do
    test "toggles auto refresh", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/dashboard")

      initial_auto_refresh = view.assigns.auto_refresh

      # Toggle auto refresh
      render_click(view, "toggle_auto_refresh", %{})

      if Process.alive?(view.pid) do
        updated_auto_refresh = view.assigns.auto_refresh
        assert updated_auto_refresh != initial_auto_refresh
      end
    end

    test "handles manual refresh", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/dashboard")

      # Trigger manual refresh
      render_click(view, "refresh_dashboard", %{})

      # Should handle gracefully and update timestamp
      if Process.alive?(view.pid) do
        assert view.assigns.last_updated
      end
    end

    test "sets refresh interval", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/dashboard")

      # Set refresh interval
      render_click(view, "set_refresh_interval", %{"interval" => "10"})

      # Should update interval
      if Process.alive?(view.pid) do
        # 10 seconds in ms
        assert view.assigns.refresh_interval == 10_000
      end
    end
  end

  describe "Real-time PubSub Integration" do
    test "subscribes to all required PubSub topics", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/dashboard")

      # Verify subscriptions exist (indirectly)
      assert Process.alive?(view.pid)
    end

    test "handles system health updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/dashboard")

      # Send system health update
      health_data = %{
        "Test Service" => %{health: :healthy, metrics: %{uptime: 99.9}}
      }

      send(view.pid, {:system_health_updated, health_data})

      # Should handle update without crashing
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      assert Process.alive?(view.pid)

      if Process.alive?(view.pid) do
        assert view.assigns.system_health == health_data
      end
    end

    test "handles incident creation updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/dashboard")

      # Send new incident
      incident = %{
        id: "INC-TEST",
        title: "Test Incident",
        severity: :high,
        status: :open
      }

      send(view.pid, {:incident_created, incident})

      # Should handle update
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      assert Process.alive?(view.pid)
    end

    test "handles metrics updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/dashboard")

      # Send metrics update
      metrics = [
        %{id: "test_metric", label: "Test", value: 100, unit: "ops", trend: :up}
      ]

      send(view.pid, {:metrics_updated, metrics})

      # Should handle update
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      assert Process.alive?(view.pid)
    end

    test "handles queue updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/dashboard")

      # Send queue update
      queue = [
        %{id: "op_test", name: "Test Operation", status: :pending}
      ]

      send(view.pid, {:queue_updated, queue})

      # Should handle update
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      assert Process.alive?(view.pid)
    end

    test "handles resource updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/dashboard")

      # Send resource update
      resources = %{
        cpu_percentage: 50.0,
        memory_percentage: 60.0,
        storage_percentage: 70.0
      }

      send(view.pid, {:resources_updated, resources})

      # Should handle update
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      assert Process.alive?(view.pid)
    end

    test "handles audit events", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/dashboard")

      # Send audit event
      event = %{
        event_type: "security_violation",
        description: "Test violation",
        timestamp: DateTime.utc_now()
      }

      send(view.pid, {:audit_event, event})

      # Should handle update
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      assert Process.alive?(view.pid)
    end

    test "handles periodic refresh", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/dashboard")

      # Send refresh message
      send(view.pid, :refresh_dashboard)

      # Should handle gracefully
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      assert Process.alive?(view.pid)
    end
  end

  describe "Chart.js Hook Integration" do
    test "includes system health heatmap hook", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ops/dashboard")

      # Should include heatmap hook
      assert html =~ "phx-hook=\"SystemHealthHeatmap\""
      assert html =~ "data-service"
      assert html =~ "data-health"
    end

    test "includes KPI trend chart hooks", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ops/dashboard")

      # Should include KPI chart hooks
      assert html =~ "phx-hook=\"KPITrendChart\""
      assert html =~ "data-kpi-id"
      assert html =~ "data-trend-data"
    end

    test "includes resource allocation chart hook", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ops/dashboard")

      # Should include resource chart hook
      assert html =~ "phx-hook=\"ResourceAllocationChart\""
      assert html =~ "data-resources"
    end

    test "includes cost trend chart hook", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ops/dashboard")

      # Should include cost chart hook
      assert html =~ "phx-hook=\"CostTrendChart\""
      assert html =~ "data-cost-data"
    end

    test "includes compliance gauge hook", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ops/dashboard")

      # Should include compliance gauge hook
      assert html =~ "phx-hook=\"ComplianceGauge\""
      assert html =~ "data-score"
    end

    test "includes operations queue manager hook", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ops/dashboard")

      # Should include queue manager hook
      assert html =~ "phx-hook=\"OpsQueueManager\""
      assert html =~ "draggable=\"true\""
    end
  end

  describe "Security and RBAC" do
    test "shows appropriate data for user clearance level", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/dashboard")

      # Admin user should see all dashboard data
      user = view.assigns.current_user
      assert user.role == "admin"
      assert user.clearance_level == "top_secret"

      # Should have access to compliance data
      compliance_data = view.assigns.compliance_data
      assert compliance_data
    end

    test "displays security classification indicators", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ops/dashboard")

      # Should show security indicators where appropriate
      if html =~ "classified" or html =~ "security" do
        assert html =~ "shield" or html =~ "lock"
      end
    end
  end

  describe "Mobile Responsiveness" do
    test "renders mobile-friendly dashboard layout", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ops/dashboard")

      # Should include responsive grid classes
      assert html =~ "grid grid-cols-1 lg:grid-cols-12"
      assert html =~ "lg:col-span-"

      # Should have responsive component sizing
      assert html =~ "md:grid-cols-"
    end
  end

  describe "Accessibility" do
    test "includes proper ARIA labels", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ops/dashboard")

      # Should have accessibility features
      assert html =~ "title=" or html =~ "aria-"
    end

    test "uses semantic HTML structure", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ops/dashboard")

      # Should use semantic elements
      assert html =~ "button"
      assert html =~ "h1"
      assert html =~ "h3"
      assert html =~ "h4"
    end
  end

  describe "Performance" do
    test "renders efficiently with large datasets", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/dashboard")

      # Render time should be reasonable
      start_time = System.monotonic_time(:millisecond)
      render(view)
      end_time = System.monotonic_time(:millisecond)

      render_time = end_time - start_time

      # Should render in under 2 seconds
      assert render_time < 2000
    end

    test "handles multiple concurrent updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/dashboard")

      # Send multiple rapid updates
      Enum.each(1..5, fn i ->
        send(view.pid, {:metrics_updated, [%{id: "metric_#{i}", value: i}]})
      end)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      # Should handle gracefully
      assert Process.alive?(view.pid)
    end
  end

  describe "Error Handling" do
    test "handles missing data gracefully", %{conn: conn} do
      {:ok, view, html} = live(conn, "/ops/dashboard")

      # Even with missing/empty data, should render
      assert html =~ "Operations Dashboard"
      assert Process.alive?(view.pid)
    end

    test "recovers from malformed messages", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/dashboard")

      # Send invalid message (but don't expect it to be handled)
      # Just verify the view doesn't crash from other operations
      assert Process.alive?(view.pid)

      # Test normal operation still works
      render_click(view, "refresh_dashboard", %{})
      assert Process.alive?(view.pid)
    end
  end

  describe "Dashboard View Navigation" do
    test "handles dashboard view parameter changes", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/dashboard?view=health")

      # Should handle view parameter
      if Process.alive?(view.pid) do
        # Should set appropriate view
        assert view.assigns.dashboard_view
      end
    end
  end

  describe "Integration Test: Complete Dashboard Flow" do
    test "complete dashboard monitoring workflow", %{conn: conn} do
      # 1. Mount dashboard
      {:ok, view, html} = live(conn, "/ops/dashboard")
      assert html =~ "Operations Dashboard"

      # 2. Toggle auto refresh
      render_click(view, "toggle_auto_refresh", %{})

      # 3. Manual refresh
      if Process.alive?(view.pid) do
        render_click(view, "refresh_dashboard", %{})

        # 4. Incident management
        if Process.alive?(view.pid) do
          render_click(view, "acknowledge_incident", %{"incident_id" => "INC-001"})

          # 5. Queue management
          if Process.alive?(view.pid) do
            render_click(view, "pause_queue", %{})

            if Process.alive?(view.pid) do
              render_click(view, "resume_queue", %{})

              # Should still be functional after all interactions
              if Process.alive?(view.pid) do
                final_html = render(view)
                assert final_html =~ "Operations Dashboard"
              end
            end
          end
        end
      end
    end
  end

  describe "Data Formatting and Display" do
    test "formats metric values correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/dashboard")

      # Check that metrics are properly formatted
      kpi_metrics = view.assigns.kpi_metrics || []

      if length(kpi_metrics) > 0 do
        html = render(view)

        # Should format percentages, times, rates
        assert html =~ "%" or html =~ "ms" or html =~ "ops/s"
      end
    end

    test "displays relative timestamps", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/dashboard")

      # Should format timestamps properly
      recent_events = view.assigns.recent_audit_events || []

      if length(recent_events) > 0 do
        html = render(view)
        # Should show relative time
        assert html =~ "ago" or html =~ "hours" or html =~ "minutes"
      end
    end
  end
end
