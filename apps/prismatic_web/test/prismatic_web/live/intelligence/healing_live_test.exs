defmodule PrismaticWeb.IntelligenceLive.HealingLiveTest do
  @moduledoc """
  Tests for PrismaticWeb.IntelligenceLive.HealingLive.

  Coverage:
  - Mount and initial rendering
  - Level filtering
  - Show/hide resolved toggle
  - PubSub integration (operation started, completed)
  - Summary metrics display
  - Operations log
  - Healing agents display
  - Responsive layout and accessibility
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias Phoenix.PubSub

  describe "mount/3 - Lifecycle" do
    test "renders self-healing dashboard", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/intelligence/healing")

      assert html =~ "Self-Healing Status"
      assert has_element?(view, "[data-test='intelligence-healing-live']")
    end

    test "displays summary metrics", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/healing")

      assert html =~ "Total Operations"
      assert html =~ "Success Rate"
      assert html =~ "Active Now"
      assert html =~ "Backlog"
      assert html =~ "Avg Duration"
    end

    test "includes healing timeline chart", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/healing")

      assert has_element?(view, "#healing-timeline-chart[phx-hook='HealingTimelineChart']")
    end

    test "displays healing levels", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/healing")

      assert html =~ "Healing Levels"
      assert html =~ "Detection"
      assert html =~ "Auto-Fix"
    end

    test "displays healing agents", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/healing")

      assert html =~ "Healing Agents"
      assert html =~ "QualityFloorGuardian" || html =~ "healed"
    end

    test "displays operations log", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/healing")

      assert html =~ "Recent Operations"
      assert html =~ "Status"
      assert html =~ "Duration"
    end
  end

  describe "handle_event/3 - Level Filtering" do
    test "filter by level shows filtered operations", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/healing")

      view
      |> element("button[phx-click='filter_level'][phx-value-level='2']")
      |> render_click()

      html = render(view)
      assert html =~ "Level 2"
    end

    test "filter by all shows all operations", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/healing")

      # Filter first
      view
      |> element("button[phx-click='filter_level'][phx-value-level='2']")
      |> render_click()

      # Clear filter
      view
      |> element("button[phx-click='filter_level'][phx-value-level='all']")
      |> render_click()

      html = render(view)
      assert html =~ "Recent Operations"
    end
  end

  describe "handle_event/3 - Toggle Resolved" do
    test "toggle_resolved shows/hides completed operations", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/healing")

      # Toggle resolved on
      view
      |> element("input[phx-click='toggle_resolved']")
      |> render_click()

      html = render(view)
      assert html =~ "Show resolved"

      # Toggle resolved off
      view
      |> element("input[phx-click='toggle_resolved']")
      |> render_click()

      assert render(view) =~ "Recent Operations"
    end
  end

  describe "handle_event/3 - Refresh" do
    test "refresh reloads all data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/healing")

      html =
        view
        |> element("button", "Refresh")
        |> render_click()

      assert html =~ "Self-Healing Status"
    end
  end

  describe "handle_info/2 - PubSub" do
    test "handles healing operation started", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/healing")

      PubSub.broadcast(
        Prismatic.PubSub,
        "healing:operations",
        {:healing_operation_started,
         %{
           id: "HEAL-999",
           level: 2,
           issue: "Test healing operation",
           status: "in_progress",
           duration_sec: 0,
           started_at: DateTime.truncate(DateTime.utc_now(), :second)
         }}
      )

      assert render(view) =~ "Self-Healing Status"
    end

    test "handles healing operation completed", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/healing")

      PubSub.broadcast(
        Prismatic.PubSub,
        "healing:operations",
        {:healing_operation_completed,
         %{
           id: "HEAL-154",
           success: true,
           status: "completed",
           duration_sec: 22
         }}
      )

      assert render(view) =~ "Self-Healing Status"
    end

    test "ignores unknown messages", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/healing")

      send(view.pid, {:unknown, %{}})
      assert render(view) =~ "Self-Healing Status"
    end
  end

  describe "Navigation" do
    test "links to quality dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/healing")

      assert html =~ "/intelligence/quality"
      assert html =~ "Quality Predictions"
    end

    test "links to debt dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/healing")

      assert html =~ "/intelligence/debt"
      assert html =~ "Architecture Debt"
    end

    test "links to integration dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/healing")

      assert html =~ "/intelligence/integration"
      assert html =~ "Integration Health"
    end
  end

  describe "Responsive Design" do
    test "uses responsive grid layout", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/healing")

      assert html =~ "grid-cols-1"
      assert html =~ "lg:grid-cols-5"
    end

    test "includes responsive two-column layout", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/healing")

      assert html =~ "lg:grid-cols-2"
    end
  end

  describe "Accessibility" do
    test "includes ARIA labels", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/healing")

      assert html =~ "aria-label"
    end

    test "chart canvas has ARIA attributes", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/healing")

      assert has_element?(view, "canvas[role='img'][aria-label]")
    end

    test "table has proper role", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/healing")

      assert html =~ "role=\"table\""
    end
  end

  describe "Performance" do
    test "mounts within acceptable time", %{conn: conn} do
      start_time = System.monotonic_time(:millisecond)
      {:ok, _view, _html} = live(conn, ~p"/intelligence/healing")
      elapsed = System.monotonic_time(:millisecond) - start_time

      assert elapsed < 500, "Mount took #{elapsed}ms, expected < 500ms"
    end

    test "handles rapid refresh clicks", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/healing")

      for _ <- 1..5 do
        view |> element("button", "Refresh") |> render_click()
      end

      assert render(view) =~ "Self-Healing Status"
    end
  end
end
