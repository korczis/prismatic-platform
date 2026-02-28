defmodule PrismaticWeb.IntelligenceLive.IntegrationLiveTest do
  @moduledoc """
  Tests for PrismaticWeb.IntelligenceLive.IntegrationLive.

  Coverage:
  - Mount and initial rendering
  - View mode switching (overview, channels, latency)
  - App selection
  - PubSub integration
  - Alert display
  - Responsive layout and accessibility
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias Phoenix.PubSub

  describe "mount/3 - Lifecycle" do
    test "renders integration health dashboard", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/intelligence/integration")

      assert html =~ "Integration Health Map"
      assert has_element?(view, "[data-test='intelligence-integration-live']")
    end

    test "displays summary metrics", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/integration")

      assert html =~ "Overall Health"
      assert html =~ "Active Connections"
      assert html =~ "PubSub Channels"
      assert html =~ "Avg Latency"
    end

    test "renders overview mode by default", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/integration")

      assert html =~ "Application Integration Map"
    end

    test "includes integration map chart canvas", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/integration")

      assert has_element?(view, "#integration-map-chart[phx-hook='IntegrationMapChart']")
    end

    test "displays connection cards", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/integration")

      assert html =~ "Application Connections"
      assert html =~ "prismatic_web"
    end

    test "displays integration alerts when present", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/integration")

      assert html =~ "Integration Alerts"
    end
  end

  describe "handle_event/3 - View Mode Switching" do
    test "switches to channels view", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/integration")

      view
      |> element("button[phx-click='set_view'][phx-value-mode='channels']")
      |> render_click()

      html = render(view)
      assert html =~ "PubSub Channel Health"
      assert html =~ "Channel"
      assert html =~ "Subscribers"
      assert html =~ "Msg/sec"
    end

    test "switches to latency view", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/integration")

      view
      |> element("button[phx-click='set_view'][phx-value-mode='latency']")
      |> render_click()

      html = render(view)
      assert html =~ "Cross-App Communication Latency"
    end

    test "switches back to overview", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/integration")

      # Switch to channels first
      view
      |> element("button[phx-click='set_view'][phx-value-mode='channels']")
      |> render_click()

      # Switch back to overview
      view
      |> element("button[phx-click='set_view'][phx-value-mode='overview']")
      |> render_click()

      html = render(view)
      assert html =~ "Application Integration Map"
    end

    test "latency view includes heatmap chart", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/integration")

      view
      |> element("button[phx-click='set_view'][phx-value-mode='latency']")
      |> render_click()

      assert has_element?(view, "#latency-heatmap-chart[phx-hook='LatencyHeatmapChart']")
    end
  end

  describe "handle_event/3 - App Selection" do
    test "select_app highlights connection", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/integration")

      view
      |> element("button[phx-click='select_app'][phx-value-app='prismatic_web']")
      |> render_click()

      html = render(view)
      assert html =~ "Clear selection"
    end

    test "clear_app removes selection", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/integration")

      view
      |> element("button[phx-click='select_app'][phx-value-app='prismatic_web']")
      |> render_click()

      view
      |> element("button", "Clear selection")
      |> render_click()

      html = render(view)
      refute html =~ "Clear selection"
    end
  end

  describe "handle_event/3 - Refresh" do
    test "refresh reloads all data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/integration")

      html =
        view
        |> element("button", "Refresh")
        |> render_click()

      assert html =~ "Integration Health Map"
    end
  end

  describe "handle_info/2 - PubSub" do
    test "handles integration update", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/integration")

      PubSub.broadcast(
        Prismatic.PubSub,
        "integration:health",
        {:integration_update,
         %{
           health: 95,
           connections: 25
         }}
      )

      assert render(view) =~ "Integration Health Map"
    end

    test "handles integration alert", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/integration")

      PubSub.broadcast(
        Prismatic.PubSub,
        "integration:health",
        {:integration_alert,
         %{
           title: "Test Alert",
           description: "Test alert description",
           severity: "warning",
           detected_at: DateTime.truncate(DateTime.utc_now(), :second)
         }}
      )

      assert render(view) =~ "Integration Health Map"
    end

    test "ignores unknown messages", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/integration")

      send(view.pid, {:unknown, %{}})
      assert render(view) =~ "Integration Health Map"
    end
  end

  describe "Navigation" do
    test "links to other intelligence dashboards", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/integration")

      assert html =~ "/intelligence/quality"
      assert html =~ "/intelligence/debt"
      assert html =~ "/intelligence/healing"
    end
  end

  describe "Responsive Design" do
    test "uses responsive grid classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/integration")

      assert html =~ "grid-cols-1"
      assert html =~ "lg:grid-cols-4"
    end

    test "connection cards use responsive grid", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/integration")

      assert html =~ "sm:grid-cols-2"
      assert html =~ "lg:grid-cols-3"
    end
  end

  describe "Accessibility" do
    test "includes ARIA labels", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/integration")

      assert html =~ "aria-label"
    end

    test "view mode buttons have group role", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/integration")

      assert html =~ "role=\"group\""
    end

    test "chart canvas has ARIA attributes", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/integration")

      assert has_element?(view, "canvas[role='img'][aria-label]")
    end
  end

  describe "Performance" do
    test "mounts within acceptable time", %{conn: conn} do
      start_time = System.monotonic_time(:millisecond)
      {:ok, _view, _html} = live(conn, ~p"/intelligence/integration")
      elapsed = System.monotonic_time(:millisecond) - start_time

      assert elapsed < 500, "Mount took #{elapsed}ms, expected < 500ms"
    end
  end
end
