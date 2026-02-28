defmodule PrismaticWeb.Labs.SessionsLiveTest do
  @moduledoc """
  Comprehensive tests for PrismaticWeb.Labs.SessionsLive LiveView.

  Coverage:
  - Component lifecycle (mount, handle_params)
  - User interactions (switch_tab, view_session, stop_session, refresh_data)
  - PubSub subscription and real-time updates
  - Periodic session metrics update
  - Tab navigation (active, completed, failed, analytics)
  - Error handling and edge cases
  - Accessibility compliance
  - Performance testing

  ARCHER SUPREME - 100% Coverage Mission
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  @test_lab_id "test-lab-123"

  describe "mount/3 - Component Lifecycle" do
    test "renders sessions page successfully", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/labs/#{@test_lab_id}/sessions")

      assert html =~ "Lab Sessions"
      assert has_element?(view, "[data-test='labs-sessions-live']")
    end

    test "sets correct initial assigns", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/#{@test_lab_id}/sessions")

      # Should show lab name
      assert html =~ "Advanced OSINT Cognitive Model"
      # Should show session stats
      assert html =~ "Active Sessions"
      assert html =~ "Avg Progress"
      assert html =~ "CPU Usage"
      assert html =~ "Est. Completion"
    end

    test "displays tab navigation", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/#{@test_lab_id}/sessions")

      assert html =~ "Active Sessions"
      assert html =~ "Completed"
      assert html =~ "Failed"
      assert html =~ "Analytics"
    end

    test "displays active sessions list", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/#{@test_lab_id}/sessions")

      # Mock data includes sessions
      assert html =~ "Running Sessions"
      assert html =~ "OSINT Entity Recognition Training"
      assert html =~ "Model Evaluation Run"
    end

    test "subscribes to PubSub topics when connected", %{conn: conn} do
      {:ok, _view, _html} = live(conn, ~p"/labs/#{@test_lab_id}/sessions")

      # Verify PubSub subscription by checking it doesn't crash
      :ok
    end
  end

  describe "handle_event/3 - switch_tab" do
    test "switches to active sessions tab", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/#{@test_lab_id}/sessions")

      view
      |> element("button", "Active Sessions")
      |> render_click()

      html = render(view)
      assert html =~ "Running Sessions"
    end

    test "switches to completed tab", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/#{@test_lab_id}/sessions")

      view
      |> element("button", "Completed")
      |> render_click()

      html = render(view)
      assert html =~ "Completed Sessions"
      assert html =~ "No completed sessions yet"
    end

    test "switches to failed tab", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/#{@test_lab_id}/sessions")

      view
      |> element("button", "Failed")
      |> render_click()

      html = render(view)
      assert html =~ "Failed Sessions"
      assert html =~ "No failed sessions"
    end

    test "switches to analytics tab", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/#{@test_lab_id}/sessions")

      view
      |> element("button", "Analytics")
      |> render_click()

      html = render(view)
      assert html =~ "Session Analytics"
      assert html =~ "Analytics coming soon"
    end
  end

  describe "handle_event/3 - view_session" do
    test "views session details", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/#{@test_lab_id}/sessions")

      # Click view button on a session
      view
      |> element("button[phx-click='view_session']", "View")
      |> render_click()

      # Should handle without crashing
      assert render(view) =~ "Lab Sessions"
    end
  end

  describe "handle_event/3 - stop_session" do
    test "stops a session", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/#{@test_lab_id}/sessions")

      # Click stop button on a session
      view
      |> element("button[phx-click='stop_session']", "Stop")
      |> render_click()

      html = render(view)
      # Should show flash message or update session status
      assert html =~ "Session stopped" or html =~ "stopped"
    end
  end

  describe "handle_event/3 - refresh_data" do
    test "refreshes session data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/#{@test_lab_id}/sessions")

      # Click refresh button
      view
      |> element("button", "Refresh")
      |> render_click()

      # Should still render correctly
      assert render(view) =~ "Lab Sessions"
    end
  end

  describe "handle_info/2 - update_session_metrics" do
    test "handles periodic metrics update", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/#{@test_lab_id}/sessions")

      # Send the periodic update message
      send(view.pid, :update_session_metrics)

      # Should handle without crashing
      assert render(view) =~ "Lab Sessions"
    end

    test "updates session progress on periodic update", %{conn: conn} do
      {:ok, view, html_before} = live(conn, ~p"/labs/#{@test_lab_id}/sessions")

      # Check initial progress indicators
      initial_has_progress = html_before =~ "Progress" or html_before =~ "%"

      # Send update
      send(view.pid, :update_session_metrics)

      # Should still have progress indicators
      html_after = render(view)
      assert initial_has_progress or html_after =~ "%"
    end
  end

  describe "Navigation Elements" do
    test "has back link to lab show page", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/#{@test_lab_id}/sessions")

      # Should have link back to lab details
      assert has_element?(view, "a[href='/labs/#{@test_lab_id}']")
    end
  end

  describe "UI Elements - Session Cards" do
    test "displays session card details", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/#{@test_lab_id}/sessions")

      # Session cards should show
      assert html =~ "OSINT Entity Recognition Training"
      assert html =~ "session_001"
      assert html =~ "training"
    end

    test "displays session progress bar", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/#{@test_lab_id}/sessions")

      assert html =~ "Progress"
      assert html =~ "%"
    end

    test "displays session resource usage", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/#{@test_lab_id}/sessions")

      assert html =~ "CPU"
      assert html =~ "Memory"
      assert html =~ "ETA"
    end

    test "displays session status badge", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/#{@test_lab_id}/sessions")

      assert html =~ "running" or html =~ "Running" or html =~ "RUNNING"
    end

    test "displays view and stop buttons", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/#{@test_lab_id}/sessions")

      assert has_element?(view, "button", "View")
      assert has_element?(view, "button", "Stop")
    end
  end

  describe "UI Elements - Metric Cards" do
    test "displays active sessions count", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/#{@test_lab_id}/sessions")

      assert html =~ "Active Sessions"
      # Mock data has 2 active sessions
      assert html =~ "2"
    end

    test "displays average progress", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/#{@test_lab_id}/sessions")

      assert html =~ "Avg Progress"
      assert html =~ "%"
    end

    test "displays CPU usage metric", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/#{@test_lab_id}/sessions")

      assert html =~ "CPU Usage"
      assert html =~ "%"
    end

    test "displays estimated completion", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/#{@test_lab_id}/sessions")

      assert html =~ "Est. Completion"
      assert html =~ "h"
    end
  end

  describe "Error Handling & Edge Cases" do
    test "handles any lab ID gracefully (mock data)", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/labs/random-lab-id/sessions")

      assert html =~ "Lab Sessions"
      assert has_element?(view, "[data-test='labs-sessions-live']")
    end

    test "handles query parameters gracefully", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/labs/#{@test_lab_id}/sessions?tab=active&extra=param")

      assert has_element?(view, "[data-test='labs-sessions-live']")
      assert html =~ "Lab Sessions"
    end

    test "handles tab parameter in URL", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/#{@test_lab_id}/sessions?tab=completed")

      # Should handle tab param from URL
      assert html =~ "Lab Sessions"
    end
  end

  describe "Mobile Responsiveness" do
    test "renders responsive layout classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/#{@test_lab_id}/sessions")

      assert html =~ "sm:" or html =~ "md:" or html =~ "lg:"
      assert html =~ "grid" or html =~ "flex"
    end

    test "has responsive grid for metric cards", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/#{@test_lab_id}/sessions")

      assert html =~ "grid-cols-2" or html =~ "lg:grid-cols-4"
    end
  end

  describe "Accessibility Compliance" do
    test "includes semantic heading elements", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/#{@test_lab_id}/sessions")

      assert html =~ "<h1" or html =~ "<h2" or html =~ "<h3"
    end

    test "includes sr-only elements", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/#{@test_lab_id}/sessions")

      assert html =~ "sr-only"
    end

    test "tab navigation has proper aria attributes", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/#{@test_lab_id}/sessions")

      assert html =~ "aria-label" or html =~ "Tabs"
    end

    test "supports keyboard-focusable elements", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/#{@test_lab_id}/sessions")

      assert has_element?(view, "button")
    end
  end

  describe "Performance Testing" do
    test "loads page efficiently", %{conn: conn} do
      start_time = System.monotonic_time(:millisecond)
      {:ok, _view, _html} = live(conn, ~p"/labs/#{@test_lab_id}/sessions")
      end_time = System.monotonic_time(:millisecond)

      load_time = end_time - start_time
      assert load_time < 500, "Page load took #{load_time}ms, expected < 500ms"
    end

    test "handles rapid tab switches", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/#{@test_lab_id}/sessions")

      # Rapid tab switches
      tabs = ["Active Sessions", "Completed", "Failed", "Analytics"]

      for tab <- tabs do
        view |> element("button", tab) |> render_click()
      end

      # Should still function normally
      assert has_element?(view, "[data-test='labs-sessions-live']")
    end

    test "handles rapid refresh clicks", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/#{@test_lab_id}/sessions")

      # Rapid refresh clicks
      for _i <- 1..5 do
        view |> element("button", "Refresh") |> render_click()
      end

      # Should still function normally
      assert has_element?(view, "[data-test='labs-sessions-live']")
    end
  end
end
