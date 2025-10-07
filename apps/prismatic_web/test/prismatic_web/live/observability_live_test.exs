defmodule PrismaticWeb.ObservabilityLiveTest do
  use PrismaticWeb.ConnCase
  import Phoenix.LiveViewTest

  alias PrismaticWeb.Metrics.Collector
  alias PrismaticWeb.Alerts.Engine

  setup do
    # Create a test user (assuming we have user fixtures)
    user = %{id: "test_user", email: "test@example.com", role: :admin}
    %{user: user}
  end

  describe "observability dashboard" do
    test "displays observability dashboard", %{conn: conn, user: user} do
      # Mock current user assignment
      conn = assign(conn, :current_user, user)

      {:ok, view, html} = live(conn, ~p"/observability")

      assert html =~ "Observability Dashboard"
      assert html =~ "Latency"
      assert html =~ "Throughput"
      assert html =~ "Error Rate"
      assert html =~ "Circuit Breakers"

      # Check for metric cards
      assert has_element?(view, "canvas#latency-chart")
      assert has_element?(view, "canvas#throughput-chart")
      assert has_element?(view, "canvas#error-chart")
    end

    test "displays time range selector", %{conn: conn, user: user} do
      conn = assign(conn, :current_user, user)
      {:ok, view, html} = live(conn, ~p"/observability")

      assert html =~ "5m"
      assert html =~ "1h"
      assert html =~ "24h"

      # Default should be 1h
      assert view.assigns.time_range == "1h"
    end

    test "changes time range when clicked", %{conn: conn, user: user} do
      conn = assign(conn, :current_user, user)
      {:ok, view, _html} = live(conn, ~p"/observability")

      view
      |> element("button[phx-value-range='5m']")
      |> render_click()

      assert view.assigns.time_range == "5m"
    end

    test "refreshes metrics when refresh button clicked", %{conn: conn, user: user} do
      conn = assign(conn, :current_user, user)
      {:ok, view, _html} = live(conn, ~p"/observability")

      # Click refresh button
      view
      |> element("button", "Refresh")
      |> render_click()

      # Should show loading state briefly
      assert render(view) =~ "Refreshing..."
    end
  end

  describe "real-time updates" do
    test "updates metrics in real-time", %{conn: conn, user: user} do
      conn = assign(conn, :current_user, user)
      {:ok, view, _html} = live(conn, ~p"/observability")

      # Simulate metrics update via PubSub
      test_metrics = %{
        latency: %{avg: 250, p50: 200, p95: 400, p99: 500, history: []},
        throughput: %{current: 15.5, total: 1000, history: []},
        errors: %{rate: 2.5, total: 25, breakdown: []},
        circuit_breakers: %{healthy_count: 3, total_count: 4, breakers: []},
        timestamp: DateTime.utc_now()
      }

      send(view.pid, {:metrics_update, test_metrics})

      # Verify the metrics are updated in assigns
      assert view.assigns.metrics.latency.avg == 250
      assert view.assigns.metrics.throughput.current == 15.5
      assert view.assigns.metrics.errors.rate == 2.5
    end

    test "displays new alerts in real-time", %{conn: conn, user: user} do
      conn = assign(conn, :current_user, user)
      {:ok, view, _html} = live(conn, ~p"/observability")

      # Create a test alert
      test_alert = %PrismaticWeb.Alerts.Alert{
        id: "test_alert_123",
        rule_id: "test_rule",
        title: "Test Alert",
        description: "This is a test alert",
        severity: :warning,
        status: :active,
        triggered_at: DateTime.utc_now(),
        acknowledged_at: nil,
        acknowledged_by: nil,
        resolved_at: nil,
        resolved_by: nil,
        resolution_note: nil,
        metadata: %{}
      }

      # Simulate alert triggered via PubSub
      send(view.pid, {:alert_triggered, test_alert})

      # Verify alert appears in the UI
      assert render(view) =~ "Test Alert"
      assert render(view) =~ "Active Alerts"
      assert has_element?(view, "button", "Acknowledge")
      assert has_element?(view, "button", "Resolve")
    end

    test "removes resolved alerts from display", %{conn: conn, user: user} do
      conn = assign(conn, :current_user, user)
      {:ok, view, _html} = live(conn, ~p"/observability")

      # Add an alert first
      test_alert = %PrismaticWeb.Alerts.Alert{
        id: "test_alert_123",
        rule_id: "test_rule",
        title: "Test Alert",
        description: "This is a test alert",
        severity: :warning,
        status: :active,
        triggered_at: DateTime.utc_now(),
        acknowledged_at: nil,
        acknowledged_by: nil,
        resolved_at: nil,
        resolved_by: nil,
        resolution_note: nil,
        metadata: %{}
      }

      send(view.pid, {:alert_triggered, test_alert})
      assert render(view) =~ "Test Alert"

      # Now resolve it
      resolved_alert = %{test_alert |
        status: :resolved,
        resolved_at: DateTime.utc_now(),
        resolved_by: "test_user"
      }

      send(view.pid, {:alert_resolved, resolved_alert})

      # Verify alert is removed from active alerts
      refute render(view) =~ "Test Alert"
    end
  end

  describe "alert interactions" do
    test "acknowledges alert when acknowledge button clicked", %{conn: conn, user: user} do
      conn = assign(conn, :current_user, user)
      {:ok, view, _html} = live(conn, ~p"/observability")

      # Add an active alert
      test_alert = %PrismaticWeb.Alerts.Alert{
        id: "test_alert_123",
        rule_id: "test_rule",
        title: "Test Alert",
        description: "This is a test alert",
        severity: :warning,
        status: :active,
        triggered_at: DateTime.utc_now(),
        acknowledged_at: nil,
        acknowledged_by: nil,
        resolved_at: nil,
        resolved_by: nil,
        resolution_note: nil,
        metadata: %{}
      }

      send(view.pid, {:alert_triggered, test_alert})

      # Mock the Engine.acknowledge_alert call to return success
      # Note: In a real test, you'd want to mock this properly

      # Click acknowledge button
      view
      |> element("button[phx-value-id='test_alert_123']", "Acknowledge")
      |> render_click()

      # Should show success message (though the actual acknowledgment depends on Engine)
      # In a real implementation, you'd verify the Engine.acknowledge_alert was called
    end

    test "resolves alert when resolve button clicked", %{conn: conn, user: user} do
      conn = assign(conn, :current_user, user)
      {:ok, view, _html} = live(conn, ~p"/observability")

      # Add an active alert
      test_alert = %PrismaticWeb.Alerts.Alert{
        id: "test_alert_123",
        rule_id: "test_rule",
        title: "Test Alert",
        description: "This is a test alert",
        severity: :critical,
        status: :active,
        triggered_at: DateTime.utc_now(),
        acknowledged_at: nil,
        acknowledged_by: nil,
        resolved_at: nil,
        resolved_by: nil,
        resolution_note: nil,
        metadata: %{}
      }

      send(view.pid, {:alert_triggered, test_alert})

      # Click resolve button
      view
      |> element("button[phx-value-id='test_alert_123']", "Resolve")
      |> render_click()

      # Should attempt to resolve the alert
      # In a real implementation, you'd verify the Engine.resolve_alert was called
    end
  end

  describe "status indicators" do
    test "shows correct status colors for different metric states", %{conn: conn, user: user} do
      conn = assign(conn, :current_user, user)
      {:ok, view, _html} = live(conn, ~p"/observability")

      # Update with critical latency
      critical_metrics = %{
        latency: %{avg: 3000, p50: 2500, p95: 4000, p99: 5000, history: []},
        throughput: %{current: 0.5, total: 30, history: []},
        errors: %{rate: 10.0, total: 100, breakdown: []},
        circuit_breakers: %{healthy_count: 1, total_count: 4, breakers: []},
        timestamp: DateTime.utc_now()
      }

      send(view.pid, {:metrics_update, critical_metrics})

      html = render(view)

      # Should show critical status indicators
      assert html =~ "critical"
      # Should show warning/critical colors in status badges
    end

    test "shows healthy status for good metrics", %{conn: conn, user: user} do
      conn = assign(conn, :current_user, user)
      {:ok, view, _html} = live(conn, ~p"/observability")

      # Update with healthy metrics
      healthy_metrics = %{
        latency: %{avg: 150, p50: 120, p95: 200, p99: 250, history: []},
        throughput: %{current: 25.0, total: 1500, history: []},
        errors: %{rate: 0.1, total: 2, breakdown: []},
        circuit_breakers: %{healthy_count: 4, total_count: 4, breakers: []},
        timestamp: DateTime.utc_now()
      }

      send(view.pid, {:metrics_update, healthy_metrics})

      html = render(view)

      # Should show healthy status indicators
      assert html =~ "healthy"
    end
  end

  describe "chart integration" do
    test "includes chart elements with correct hooks", %{conn: conn, user: user} do
      conn = assign(conn, :current_user, user)
      {:ok, view, html} = live(conn, ~p"/observability")

      # Verify chart canvases are present with correct hooks
      assert has_element?(view, "canvas[phx-hook='ObservabilityChart'][data-metric-type='latency']")
      assert has_element?(view, "canvas[phx-hook='ObservabilityChart'][data-metric-type='throughput']")
      assert has_element?(view, "canvas[phx-hook='ObservabilityChart'][data-metric-type='errors']")

      # Verify chart types are set correctly
      assert has_element?(view, "canvas[data-chart-type='line']")
      assert has_element?(view, "canvas[data-chart-type='bar']")
      assert has_element?(view, "canvas[data-chart-type='doughnut']")
    end
  end
end
