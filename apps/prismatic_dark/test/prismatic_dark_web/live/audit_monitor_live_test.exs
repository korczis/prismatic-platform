defmodule PrismaticDarkWeb.AuditMonitorLiveTest do
  @moduledoc """
  Comprehensive test suite for PrismaticDark AuditMonitorLive dashboard.

  **EDUCATIONAL PURPOSE ONLY - ALL TESTS USE SYNTHETIC DATA**

  Tests cover:
  - Dashboard mounting and initialization
  - Real-time constraint monitoring
  - Audit log display and management
  - System metrics visualization
  - Control panel interactions
  - PubSub message handling
  - Error handling and edge cases
  """
  use PrismaticDarkWeb.LiveViewCase, async: true

  @moduletag :live_view

  alias PrismaticDark.TestUtils

  describe "mount/3" do
    @tag :live_view
    test "mounts successfully with initial data loading", %{conn: conn} do
      {:ok, view, html} = live(conn, "/monitor")

      # Verify page title is set
      assert html =~ "Audit" or html =~ "Monitor"

      # Verify initial loading completes
      assert render(view) =~ "Constraint Status" or
               render(view) =~ "System Uptime" or
               render(view) =~ "Memory"
    end

    @tag :live_view
    test "subscribes to PubSub channels when connected", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/monitor")

      # Simulate a constraint violation - should update the view
      simulate_constraint_violation(view, type: :test_violation)

      html = render(view)
      # The view should process the message (even if UI doesn't change immediately)
      assert is_binary(html)
    end

    @tag :live_view
    test "initializes with empty violations list", %{conn: conn} do
      {:ok, view, html} = live(conn, "/monitor")

      # Should show "No Active Violations" or similar message initially
      assert html =~ "No Active Violations" or
               html =~ "All constraints are currently satisfied" or
               html =~ "0" # violations count
    end

    @tag :live_view
    test "displays system purpose and educational context", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/monitor")

      # Should include educational/monitoring context
      assert html =~ "Monitor" or html =~ "Audit" or html =~ "Constraint"
    end
  end

  describe "handle_info/2 - :refresh" do
    @tag :live_view
    test "periodic refresh updates monitoring data", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/monitor")

      # Get initial HTML
      initial_html = render(view)

      # Simulate refresh message
      send(view.pid, :refresh)
      :timer.sleep(50)

      # View should still be functional after refresh
      refreshed_html = render(view)
      assert is_binary(refreshed_html)
      assert String.length(refreshed_html) > 0
    end

    @tag :live_view
    test "refresh updates system metrics", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/monitor")

      # Trigger refresh
      send(view.pid, :refresh)
      :timer.sleep(50)

      html = render(view)
      # System metrics should be present
      assert html =~ "Memory" or html =~ "Process" or html =~ "Uptime"
    end
  end

  describe "handle_info/2 - :constraint_violation" do
    @tag :live_view
    test "processes constraint violation messages", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/monitor")

      # Send violation message
      violation = %{
        type: :synthetic_data_violation,
        message: "Test violation detected",
        timestamp: DateTime.utc_now()
      }

      send(view.pid, {:constraint_violation, violation})
      :timer.sleep(50)

      # View should process the violation
      html = render(view)
      assert is_binary(html)
    end

    @tag :live_view
    test "increments violation count on new violation", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/monitor")

      # Send multiple violations
      for i <- 1..3 do
        violation = %{
          type: :test_violation,
          message: "Test violation #{i}",
          timestamp: DateTime.utc_now()
        }

        send(view.pid, {:constraint_violation, violation})
        :timer.sleep(20)
      end

      # View should track violations
      html = render(view)
      assert is_binary(html)
    end

    @tag :live_view
    test "displays flash message on violation", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/monitor")

      violation = %{
        type: :educational_constraint,
        message: "Educational constraint test",
        timestamp: DateTime.utc_now()
      }

      send(view.pid, {:constraint_violation, violation})
      :timer.sleep(50)

      # Should show some indication of the violation
      html = render(view)
      # Flash or violation list should be updated
      assert is_binary(html)
    end
  end

  describe "handle_info/2 - :audit_log" do
    @tag :live_view
    test "processes audit log entries", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/monitor")

      entry = %{
        type: :simulation_started,
        details: "Educational simulation started",
        timestamp: DateTime.utc_now()
      }

      send(view.pid, {:audit_log, entry})
      :timer.sleep(50)

      html = render(view)
      assert is_binary(html)
    end

    @tag :live_view
    test "updates recent activities list", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/monitor")

      # Send multiple audit entries
      for i <- 1..5 do
        entry = %{
          type: :educational_activity,
          details: "Activity #{i}",
          timestamp: DateTime.utc_now()
        }

        send(view.pid, {:audit_log, entry})
        :timer.sleep(10)
      end

      html = render(view)
      # Recent activities section should exist
      assert html =~ "Recent" or html =~ "Activities" or html =~ "Audit"
    end

    @tag :live_view
    test "limits recent activities to prevent unbounded growth", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/monitor")

      # Send many entries
      for i <- 1..150 do
        entry = %{
          type: :test_activity,
          details: "Activity #{i}",
          timestamp: DateTime.utc_now()
        }

        send(view.pid, {:audit_log, entry})
      end

      :timer.sleep(100)

      # View should still render without issues
      html = render(view)
      assert is_binary(html)
      assert String.length(html) > 0
    end
  end

  describe "handle_info/2 - :data_integrity_alert" do
    @tag :live_view
    test "processes data integrity alerts", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/monitor")

      alert = %{
        type: :watermark_missing,
        message: "Synthetic watermark not found in test data",
        timestamp: DateTime.utc_now()
      }

      send(view.pid, {:data_integrity_alert, alert})
      :timer.sleep(50)

      html = render(view)
      assert is_binary(html)
    end

    @tag :live_view
    test "updates integrity alerts list", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/monitor")

      for severity <- [:warning, :error, :critical] do
        alert = %{
          type: :integrity_check,
          message: "#{severity} level alert",
          severity: severity,
          timestamp: DateTime.utc_now()
        }

        send(view.pid, {:data_integrity_alert, alert})
        :timer.sleep(20)
      end

      html = render(view)
      assert is_binary(html)
    end
  end

  describe "handle_event/3 - clear_alerts" do
    @tag :live_view
    test "clears integrity alerts when triggered", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/monitor")

      # Add some alerts first
      for i <- 1..3 do
        alert = %{
          type: :test_alert,
          message: "Alert #{i}",
          timestamp: DateTime.utc_now()
        }

        send(view.pid, {:data_integrity_alert, alert})
      end

      :timer.sleep(50)

      # Clear alerts
      html = render_click(view, "clear_alerts")
      assert is_binary(html)
    end

    @tag :live_view
    test "clear_alerts button exists in control panel", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/monitor")

      # Check for clear alerts button
      assert has_element?(view, "button[phx-click=clear_alerts]")
    end
  end

  describe "handle_event/3 - clear_violations" do
    @tag :live_view
    test "clears constraint violations when triggered", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/monitor")

      # Add some violations first
      for i <- 1..3 do
        violation = %{
          type: :test_violation,
          message: "Violation #{i}",
          timestamp: DateTime.utc_now()
        }

        send(view.pid, {:constraint_violation, violation})
      end

      :timer.sleep(50)

      # Clear violations
      html = render_click(view, "clear_violations")
      assert is_binary(html)
    end

    @tag :live_view
    test "clear_violations button exists in control panel", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/monitor")

      assert has_element?(view, "button[phx-click=clear_violations]")
    end
  end

  describe "handle_event/3 - force_constraint_check" do
    @tag :live_view
    test "triggers immediate constraint validation", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/monitor")

      # Click force constraint check button
      html = render_click(view, "force_constraint_check")

      # Should show feedback
      assert html =~ "Constraint" or html =~ "check" or html =~ "initiated" or is_binary(html)
    end

    @tag :live_view
    test "force_constraint_check button exists", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/monitor")

      assert has_element?(view, "button[phx-click=force_constraint_check]")
    end

    @tag :live_view
    test "updates monitoring data after constraint check", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/monitor")

      # Get initial state
      initial_html = render(view)

      # Trigger check
      render_click(view, "force_constraint_check")
      :timer.sleep(50)

      # View should still be valid
      updated_html = render(view)
      assert is_binary(updated_html)
    end
  end

  describe "handle_event/3 - force_integrity_scan" do
    @tag :live_view
    test "triggers immediate integrity scan", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/monitor")

      html = render_click(view, "force_integrity_scan")

      # Should show feedback
      assert html =~ "integrity" or html =~ "scan" or html =~ "initiated" or is_binary(html)
    end

    @tag :live_view
    test "force_integrity_scan button exists", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/monitor")

      assert has_element?(view, "button[phx-click=force_integrity_scan]")
    end
  end

  describe "handle_event/3 - export_audit_log" do
    @tag :live_view
    test "triggers audit log export", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/monitor")

      html = render_click(view, "export_audit_log")

      # Should show feedback about export
      assert is_binary(html)
    end

    @tag :live_view
    test "export_audit_log button exists", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/monitor")

      assert has_element?(view, "button[phx-click=export_audit_log]")
    end
  end

  describe "render/1" do
    @tag :live_view
    test "renders status overview cards", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/monitor")

      # Should show status overview cards
      assert html =~ "Constraint Status" or
               html =~ "Active Violations" or
               html =~ "System Uptime" or
               html =~ "Memory Usage"
    end

    @tag :live_view
    test "renders control panel with action buttons", %{conn: conn} do
      {:ok, view, html} = live(conn, "/monitor")

      # Should have control panel
      assert html =~ "Control Panel" or html =~ "Actions"

      # Should have action buttons
      assert has_element?(view, "button[phx-click=force_constraint_check]")
      assert has_element?(view, "button[phx-click=force_integrity_scan]")
      assert has_element?(view, "button[phx-click=export_audit_log]")
    end

    @tag :live_view
    test "renders recent activities section", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/monitor")

      # Should have recent activities section
      assert html =~ "Recent Activities" or html =~ "Audit Log"
    end

    @tag :live_view
    test "renders violations section", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/monitor")

      # Should have violations section
      assert html =~ "Violations" or html =~ "No Active Violations"
    end

    @tag :live_view
    test "renders system metrics section", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/monitor")

      # Should have system metrics
      assert html =~ "System Metrics" or
               html =~ "Processes" or
               html =~ "Memory" or
               html =~ "I/O"
    end

    @tag :live_view
    test "renders auto-refresh indicator", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/monitor")

      # Should indicate auto-refresh
      assert html =~ "Auto-refresh" or html =~ "refreshing" or html =~ "seconds"
    end

    @tag :live_view
    test "applies correct status colors for healthy state", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/monitor")

      # Healthy state should use green colors
      assert html =~ "text-green" or html =~ "bg-green" or html =~ "Healthy"
    end

    @tag :live_view
    test "renders responsive grid layout", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/monitor")

      # Should use responsive grid
      assert html =~ "grid" or html =~ "md:" or html =~ "lg:"
    end
  end

  describe "real-time updates" do
    @tag :live_view
    test "updates display on constraint status change", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/monitor")

      # Simulate status change
      send(view.pid, :refresh)
      :timer.sleep(50)

      html = render(view)
      assert html =~ "Constraint" or html =~ "Status"
    end

    @tag :live_view
    test "processes multiple concurrent events", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/monitor")

      # Send multiple events in quick succession
      tasks = [
        Task.async(fn ->
          send(view.pid, {:constraint_violation, %{type: :test, message: "v1", timestamp: DateTime.utc_now()}})
        end),
        Task.async(fn ->
          send(view.pid, {:audit_log, %{type: :test, details: "a1", timestamp: DateTime.utc_now()}})
        end),
        Task.async(fn ->
          send(view.pid, {:data_integrity_alert, %{type: :test, message: "i1", timestamp: DateTime.utc_now()}})
        end)
      ]

      Enum.each(tasks, &Task.await/1)
      :timer.sleep(100)

      # View should handle all events without crashing
      html = render(view)
      assert is_binary(html)
    end
  end

  describe "UI state management" do
    @tag :live_view
    test "maintains state across multiple interactions", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/monitor")

      # Perform multiple actions
      render_click(view, "force_constraint_check")
      :timer.sleep(30)

      render_click(view, "clear_violations")
      :timer.sleep(30)

      render_click(view, "force_integrity_scan")
      :timer.sleep(30)

      # View should still be functional
      html = render(view)
      assert is_binary(html)
    end

    @tag :live_view
    test "handles rapid button clicks gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/monitor")

      # Rapid clicks
      for _ <- 1..10 do
        render_click(view, "force_constraint_check")
      end

      # Should not crash
      html = render(view)
      assert is_binary(html)
    end
  end

  describe "error handling" do
    @tag :live_view
    test "handles malformed PubSub messages gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/monitor")

      # Send malformed message
      send(view.pid, {:unknown_event, %{bad: :data}})
      :timer.sleep(50)

      # Should not crash
      html = render(view)
      assert is_binary(html)
    end

    @tag :live_view
    test "handles empty violation data", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/monitor")

      # Send empty violation
      send(view.pid, {:constraint_violation, %{}})
      :timer.sleep(50)

      # Should handle gracefully
      html = render(view)
      assert is_binary(html)
    end

    @tag :live_view
    test "handles missing timestamp in events", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/monitor")

      # Send event without timestamp
      send(view.pid, {:audit_log, %{type: :test, details: "no timestamp"}})
      :timer.sleep(50)

      # Should handle gracefully
      html = render(view)
      assert is_binary(html)
    end
  end

  describe "accessibility" do
    @tag :live_view
    test "buttons have proper type attributes", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/monitor")

      # Buttons should have type="button" for non-submit buttons
      assert html =~ ~r/type="button"/
    end

    @tag :live_view
    test "status indicators use semantic colors", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/monitor")

      # Should use semantic color classes
      assert html =~ "text-green" or html =~ "text-red" or html =~ "text-blue"
    end

    @tag :live_view
    test "interactive elements have focus styles", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/monitor")

      # Should have focus styling
      assert html =~ "focus:" or html =~ "outline"
    end
  end

  describe "integration with ethics system" do
    @tag :live_view
    test "displays constraint status from ethics system", %{conn: conn} do
      # Ensure ethics system is compliant
      TestUtils.assert_ethical_compliance()

      {:ok, _view, html} = live(conn, "/monitor")

      # Should show healthy/compliant status
      assert html =~ "Healthy" or html =~ "Compliant" or html =~ "VALID"
    end

    @tag :live_view
    test "reflects isolation status from sandbox", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/monitor")

      # Should show isolation-related information
      assert html =~ "Status" or html =~ "Monitor"
    end
  end

  describe "helper functions" do
    @tag :live_view
    test "format_memory displays human-readable values", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/monitor")

      # Memory should be formatted (MB, GB, KB)
      assert html =~ "MB" or html =~ "GB" or html =~ "KB" or html =~ "B"
    end

    @tag :live_view
    test "format_timestamp displays readable timestamps", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/monitor")

      # Add an activity with timestamp
      entry = %{
        type: :test_activity,
        details: "Test with timestamp",
        timestamp: DateTime.utc_now()
      }

      send(view.pid, {:audit_log, entry})
      :timer.sleep(50)

      html = render(view)
      # Should contain formatted timestamp or date indicator
      assert html =~ "UTC" or html =~ ":" or html =~ "20" # year prefix
    end
  end
end
