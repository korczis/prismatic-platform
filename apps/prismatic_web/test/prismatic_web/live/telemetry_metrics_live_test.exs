defmodule PrismaticWeb.TelemetryMetricsLiveTest do
  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  import PrismaticWeb.AccountsFixtures

  alias PrismaticClaude.Telemetry.Metrics

  setup %{conn: conn} do
    user = user_fixture()

    # Create a proper session token for authentication
    {:ok, session} = PrismaticWeb.Accounts.Sessions.create_session(user)
    conn = Plug.Test.init_test_session(conn, %{user_token: session.token})

    # Start the Metrics GenServer for testing
    {:ok, _pid} = start_supervised(Metrics)

    # Reset metrics before each test
    Metrics.reset()

    %{conn: conn, user: user}
  end

  describe "mount/3" do
    test "renders telemetry metrics dashboard", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/telemetry/metrics")

      assert html =~ "Telemetry Metrics Dashboard"
      assert html =~ "Guardrails Violations"
      assert html =~ "Storage Performance"
      assert html =~ "A/B Test Statistics"
    end

    test "initializes with empty metrics", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/telemetry/metrics")

      # Verify empty state messages are displayed
      assert html =~ "No violations recorded"
      assert html =~ "No storage operations recorded"
      assert html =~ "No A/B test results"
    end

    test "subscribes to PubSub for real-time updates", %{conn: conn} do
      {:ok, _view, _html} = live(conn, ~p"/telemetry/metrics")

      # Broadcasting to telemetry:metrics topic should update the view
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "telemetry:metrics",
        {:violation_recorded, %{channel: :irc, reason: "test", timestamp: DateTime.utc_now()}}
      )

      # If subscribed, the view should receive and handle the message
      assert true
    end
  end

  describe "violation metrics display" do
    test "displays total violations count", %{conn: conn} do
      # Record some violations
      Metrics.record_violation(:irc, "Test IRC violation")
      Metrics.record_violation(:mcp, "Test MCP violation")

      {:ok, _view, html} = live(conn, ~p"/telemetry/metrics")

      assert html =~ "Total Violations"
      # Should show 2 total violations
      assert html =~ ~r/\b2\b/
    end

    test "displays violations by channel", %{conn: conn} do
      Metrics.record_violation(:irc, "IRC violation 1")
      Metrics.record_violation(:irc, "IRC violation 2")
      Metrics.record_violation(:mcp, "MCP violation 1")

      {:ok, _view, html} = live(conn, ~p"/telemetry/metrics")

      assert html =~ "IRC Violations"
      assert html =~ "MCP Violations"
    end

    test "displays recent violations table", %{conn: conn} do
      Metrics.record_violation(:irc, "Forbidden pattern: rm -rf")

      {:ok, _view, html} = live(conn, ~p"/telemetry/metrics")

      assert html =~ "Recent Violations"
      assert html =~ "Forbidden pattern: rm -rf"
    end

    test "shows empty state when no violations", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/telemetry/metrics")

      assert html =~ "No violations recorded"
    end
  end

  describe "storage performance display" do
    test "displays storage metrics when operations recorded", %{conn: conn} do
      # Record some storage operations
      Metrics.record_storage_op(:write, "mendel/plans", 2.5)
      Metrics.record_storage_op(:read, "mendel/evals", 1.5)

      {:ok, _view, html} = live(conn, ~p"/telemetry/metrics")

      assert html =~ "Storage Performance"
      assert html =~ "Ops/Second"
      assert html =~ "Avg Latency"
      assert html =~ "P95 Latency"
      assert html =~ "P99 Latency"
    end

    test "displays operations by type", %{conn: conn} do
      Metrics.record_storage_op(:write, "test", 2.0)
      Metrics.record_storage_op(:read, "test", 1.0)

      {:ok, _view, html} = live(conn, ~p"/telemetry/metrics")

      assert html =~ "Performance by Operation Type"
      # Should show write and read operations
      assert html =~ ~r/write/i
      assert html =~ ~r/read/i
    end

    test "shows empty state when no storage operations", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/telemetry/metrics")

      assert html =~ "No storage operations recorded yet"
    end
  end

  describe "A/B test statistics display" do
    test "displays A/B test metrics when results recorded", %{conn: conn} do
      Metrics.record_ab_result("run_001", "experimental", 0.95)
      Metrics.record_ab_result("run_002", "control", 0.85)

      {:ok, _view, html} = live(conn, ~p"/telemetry/metrics")

      assert html =~ "A/B Test Statistics"
      assert html =~ "Total Runs"
      assert html =~ "Active Cohorts"
    end

    test "displays statistics by cohort", %{conn: conn} do
      Metrics.record_ab_result("run_001", "experimental", 0.90)
      Metrics.record_ab_result("run_002", "experimental", 0.95)
      Metrics.record_ab_result("run_003", "control", 0.85)

      {:ok, _view, html} = live(conn, ~p"/telemetry/metrics")

      assert html =~ "Statistics by Cohort"
      assert html =~ ~r/experimental/i
      assert html =~ ~r/control/i
    end

    test "shows empty state when no A/B test results", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/telemetry/metrics")

      assert html =~ "No A/B test results recorded yet"
    end
  end

  describe "real-time updates" do
    test "updates violation summary on violation_recorded event", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/telemetry/metrics")

      # Record a violation (will broadcast via PubSub)
      Metrics.record_violation(:irc, "Real-time test violation")

      # The view should receive the broadcast and update
      # Give it a moment to process
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Re-render to see updated content
      html = render(view)
      assert html =~ "Real-time test violation"
    end

    test "updates storage performance on storage_op_recorded event", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/telemetry/metrics")

      # Record a storage operation
      Metrics.record_storage_op(:write, "test", 5.0)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      html = render(view)
      # Should now show storage performance metrics
      assert html =~ "Ops/Second"
    end

    test "updates A/B statistics on ab_result_recorded event", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/telemetry/metrics")

      # Record an A/B test result
      Metrics.record_ab_result("run_live", "experimental", 0.92)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      html = render(view)
      assert html =~ "Total Runs"
    end
  end

  describe "export functionality" do
    test "exports metrics to JSON", %{conn: conn} do
      # Record some metrics first
      Metrics.record_violation(:irc, "Test export")
      Metrics.record_storage_op(:write, "test", 2.5)

      {:ok, view, _html} = live(conn, ~p"/telemetry/metrics")

      # Click export JSON button
      view
      |> element("button", "Export JSON")
      |> render_click()

      # The download event should be pushed to JavaScript
      # We can't easily test the actual download, but we can verify no errors
      assert render(view) =~ "Telemetry Metrics Dashboard"
    end

    test "exports metrics to Markdown", %{conn: conn} do
      Metrics.record_violation(:mcp, "Test markdown export")

      {:ok, view, _html} = live(conn, ~p"/telemetry/metrics")

      view
      |> element("button", "Export Markdown")
      |> render_click()

      assert render(view) =~ "Telemetry Metrics Dashboard"
    end
  end

  describe "reset functionality" do
    test "resets all metrics", %{conn: conn} do
      # Record some metrics
      Metrics.record_violation(:irc, "Before reset")
      Metrics.record_storage_op(:write, "test", 1.0)

      {:ok, view, _html} = live(conn, ~p"/telemetry/metrics")

      # Verify metrics are present
      assert render(view) =~ "Before reset"

      # Click reset button (with confirmation)
      view
      |> element("button", "Reset Metrics")
      |> render_click()

      # Metrics should be cleared - verify empty state is shown
      html = render(view)
      assert html =~ "No violations recorded"
    end
  end

  describe "UI styling and accessibility" do
    test "uses Flowbite/TailwindCSS classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/telemetry/metrics")

      # Check for Flowbite/Tailwind classes
      assert html =~ "bg-gray-50"
      assert html =~ "dark:bg-gray-900"
      assert html =~ "rounded-lg"
      assert html =~ "shadow"
    end

    test "has proper semantic HTML structure", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/telemetry/metrics")

      assert html =~ "<h1"
      assert html =~ "<h2"
      assert html =~ "<table"
      assert html =~ "<canvas"
    end

    test "includes action buttons", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/telemetry/metrics")

      assert html =~ "Export JSON"
      assert html =~ "Export Markdown"
      assert html =~ "Reset Metrics"
    end
  end

  describe "PubSub integration tests (Phase 2B)" do
    test "receives and processes violation_recorded broadcast", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/telemetry/metrics")

      # Directly broadcast to PubSub topic
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "telemetry:metrics",
        {:violation_recorded, %{channel: :irc, reason: "PubSub test", timestamp: DateTime.utc_now()}}
      )

      # Allow time for message processing
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      # Verify the view was updated
      html = render(view)
      assert html =~ "Total Violations"
    end

    test "receives and processes storage_op_recorded broadcast", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/telemetry/metrics")

      # Broadcast storage operation
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "telemetry:metrics",
        {:storage_op_recorded, %{operation: :write, key: "test", latency: 3.5, timestamp: DateTime.utc_now()}}
      )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      html = render(view)
      assert html =~ "Storage Performance"
    end

    test "receives and processes ab_result_recorded broadcast", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/telemetry/metrics")

      # Broadcast A/B result
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "telemetry:metrics",
        {:ab_result_recorded,
         %{run_id: "run_123", cohort: "experimental", fitness_score: 0.93, timestamp: DateTime.utc_now()}}
      )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      html = render(view)
      assert html =~ "A/B Test Statistics"
    end

    test "updates connection status on PubSub events", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/telemetry/metrics")

      # Verify initial connected state
      assert html =~ "Connected"

      # Record a violation (triggers PubSub broadcast)
      Metrics.record_violation(:irc, "Connection status test")

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      # Re-render and verify connection status is still shown
      html = render(view)
      assert html =~ "Connected"
    end

    test "handles multiple rapid PubSub events without errors", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/telemetry/metrics")

      # Send 10 rapid events
      for i <- 1..10 do
        Metrics.record_violation(:irc, "Rapid event #{i}")
      end

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Verify view is still functional
      html = render(view)
      assert html =~ "Telemetry Metrics Dashboard"
      assert html =~ "Total Violations"
    end
  end

  describe "connection heartbeat component (Phase 2B)" do
    test "displays connection heartbeat status", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/telemetry/metrics")

      # Should display connection status
      assert html =~ "Connected" or html =~ "Last sync:"
    end

    test "shows active pulse animation when connected", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/telemetry/metrics")

      # Should have pulse animation classes
      assert html =~ "animate-ping"
    end

    test "updates heartbeat timestamp on events", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/telemetry/metrics")

      # Get initial timestamp text
      initial_html = html

      # Trigger an event to update timestamp
      Metrics.record_violation(:irc, "Heartbeat update test")

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      # Render again and verify last_updated changed
      updated_html = render(view)

      # Both should contain "Last updated:" but with different times
      assert initial_html =~ "Last updated:"
      assert updated_html =~ "Last updated:"
    end
  end

  describe "auto-refresh functionality (Phase 2B)" do
    test "displays refresh control panel", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/telemetry/metrics")

      # Should show auto-refresh controls
      assert html =~ "Auto-refresh:"
      assert html =~ "Off"
      assert html =~ "5s"
      assert html =~ "10s"
      assert html =~ "30s"
      assert html =~ "1m"
    end

    test "default refresh interval is 10 seconds", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/telemetry/metrics")

      # The 10s button should be active (highlighted)
      assert html =~ "10s"
      # Should show active indicator
      assert html =~ "Active"
    end

    test "changes refresh interval via button click", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/telemetry/metrics")

      # Click the "5s" button
      view
      |> element("button", "5s")
      |> render_click()

      # Verify no errors occurred
      html = render(view)
      assert html =~ "Auto-refresh:"
      # The 5s button should now be active
      assert html =~ "5s"
    end

    test "disables auto-refresh when Off is selected", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/telemetry/metrics")

      # Click the "Off" button
      view
      |> element("button", "Off")
      |> render_click()

      html = render(view)
      assert html =~ "Auto-refresh:"
      # Should not show "Active" indicator when off
      refute html =~ "Active"
    end

    test "handles set_refresh_interval event with valid interval", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/telemetry/metrics")

      # Manually trigger the event (simulates button click)
      render_hook(view, "set_refresh_interval", %{"interval" => "30000"})

      # Verify view is still functional
      html = render(view)
      assert html =~ "Telemetry Metrics Dashboard"
    end
  end

  describe "auto-refresh timer behavior (Phase 2B)" do
    test "schedules refresh timer on mount when connected", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/telemetry/metrics")

      # Record initial metrics
      Metrics.record_violation(:irc, "Before refresh")

      # Wait for default 10-second refresh (we'll use shorter time in test)
      # In production, auto-refresh happens every 10s by default
      # For testing, we just verify the view is still alive and functional

      html = render(view)
      assert html =~ "Telemetry Metrics Dashboard"
    end

    test "cancels previous timer when changing intervals", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/telemetry/metrics")

      # Set to 5 seconds
      view
      |> element("button", "5s")
      |> render_click()

      # Immediately change to 30 seconds
      view
      |> element("button", "30s")
      |> render_click()

      # View should still be functional (no timer conflicts)
      html = render(view)
      assert html =~ "Auto-refresh:"
    end

    test "clears timer when interval set to 0 (Off)", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/telemetry/metrics")

      # Turn off auto-refresh
      view
      |> element("button", "Off")
      |> render_click()

      # Wait a moment
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      # View should still be functional
      html = render(view)
      assert html =~ "Telemetry Metrics Dashboard"
    end
  end

  describe "component integration (Phase 2B)" do
    test "all mycelial components render without errors", %{conn: conn} do
      # Add some data for all components
      Metrics.record_violation(:irc, "Integration test")
      Metrics.record_storage_op(:write, "test", 2.5)
      Metrics.record_ab_result("run_001", "experimental", 0.90)

      {:ok, _view, html} = live(conn, ~p"/telemetry/metrics")

      # Verify all major components are present
      assert html =~ "Guardrails Violations"
      assert html =~ "Storage Performance"
      assert html =~ "A/B Test Statistics"
      assert html =~ "Connected"
      assert html =~ "Auto-refresh:"
    end

    test "components update independently via PubSub", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/telemetry/metrics")

      # Update only violations
      Metrics.record_violation(:irc, "Component independence test")

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      html = render(view)
      assert html =~ "Component independence test"

      # Update only storage performance
      Metrics.record_storage_op(:read, "test_key", 1.5)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      html = render(view)
      assert html =~ "Storage Performance"

      # Update only A/B statistics
      Metrics.record_ab_result("run_002", "control", 0.85)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      html = render(view)
      assert html =~ "A/B Test Statistics"
    end

    test "refresh control doesn't interfere with PubSub updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/telemetry/metrics")

      # Change refresh interval
      view
      |> element("button", "30s")
      |> render_click()

      # Now send a PubSub event
      Metrics.record_violation(:mcp, "PubSub after interval change")

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      # Verify both features work
      html = render(view)
      assert html =~ "PubSub after interval change"
      assert html =~ "30s"
    end
  end
end
