defmodule PrismaticWeb.PrismaticUIRuntimeLiveTest do
  use PrismaticWeb.ConnCase, async: true

  # The `:dev_tools` live_session wraps this route in a layout that
  # invokes the platform markdown renderer (Earmark). On contended CI
  # nodes this can take >60s; lift the timeout to 3 minutes.
  import Phoenix.LiveViewTest

  @moduletag timeout: 180_000

  describe "mount/3" do
    test "renders the runtime dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/dev/prismatic-ui/runtime")

      assert html =~ "Prismatic"
      assert html =~ "Runtime"
      assert html =~ "PRISMATIC · COGNITIVE OS"
    end

    test "renders foundational widget titles", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/dev/prismatic-ui/runtime")

      assert html =~ "Runtime · BEAM Health"
      assert html =~ "Telemetry · Handler surface"
    end

    test "surfaces DEMO FALLBACK label when fallback adapters are used", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/dev/prismatic-ui/runtime")

      # Demo fallback adapter is always demo by design.
      assert html =~ "DEMO FALLBACK"
    end

    test "shows real RUNTIME provenance from BEAM introspection", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/dev/prismatic-ui/runtime")
      assert html =~ "RUNTIME"
    end

    test "renders auto-refresh toggle and refresh-all action", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/dev/prismatic-ui/runtime")
      assert html =~ "refresh · all"
      assert html =~ "auto · 5s"
    end
  end

  describe "filter events" do
    test "set_filter limits visible widgets by family", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dev/prismatic-ui/runtime")

      view
      |> element("button[phx-value-key='family'][phx-value-value='simulation']")
      |> render_click()

      # Simulation widgets stay rendered
      assert has_element?(view, "[data-widget-id='monte_carlo_surface']")
      assert has_element?(view, "[data-widget-id='bifurcation_surface']")
      # Quality widget (different family) is no longer present
      refute has_element?(view, "[data-widget-id='quality_gates']")
      refute has_element?(view, "[data-widget-id='runtime_overview']")
    end

    test "clear_filter restores all widgets", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dev/prismatic-ui/runtime")

      view
      |> element("button[phx-value-key='family'][phx-value-value='simulation']")
      |> render_click()

      view
      |> element("button[phx-click='clear_filter'][phx-value-key='family']")
      |> render_click()

      assert has_element?(view, "[data-widget-id='quality_gates']")
      assert has_element?(view, "[data-widget-id='runtime_overview']")
    end
  end

  describe "select / inspect" do
    test "select_widget surfaces the inspector with widget details", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dev/prismatic-ui/runtime")

      html =
        view
        |> element("button[phx-click='select_widget'][phx-value-widget-id='runtime_overview']")
        |> render_click()

      assert html =~ "Inspector · Runtime · BEAM Health"
    end

    test "close_inspector clears selection", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dev/prismatic-ui/runtime")

      view
      |> element("button[phx-click='select_widget'][phx-value-widget-id='runtime_overview']")
      |> render_click()

      html =
        view
        |> element("button[phx-click='close_inspector']")
        |> render_click()

      assert html =~ "no widget selected"
    end
  end

  describe "refresh events" do
    test "refresh_widget appends an event to the interaction log", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dev/prismatic-ui/runtime")

      html =
        view
        |> element("button[phx-click='refresh_widget'][phx-value-widget-id='runtime_overview']")
        |> render_click()

      assert html =~ "refresh"
      assert html =~ "runtime_overview"
    end

    test "refresh_all updates last_refreshed timestamp", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dev/prismatic-ui/runtime")

      html =
        view
        |> element("button[phx-click='refresh_all']")
        |> render_click()

      assert html =~ "refreshed"
    end
  end

  describe "auto-refresh toggle" do
    test "pause flips runtime status to paused", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dev/prismatic-ui/runtime")

      html =
        view
        |> element("button[phx-click='toggle_auto_refresh']")
        |> render_click()

      assert html =~ "paused"
      assert html =~ "runtime · paused"
    end
  end
end
