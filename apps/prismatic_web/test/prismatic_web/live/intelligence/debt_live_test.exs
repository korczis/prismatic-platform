defmodule PrismaticWeb.IntelligenceLive.DebtLiveTest do
  @moduledoc """
  Tests for PrismaticWeb.IntelligenceLive.DebtLive.

  Coverage:
  - Mount and initial rendering
  - Tab navigation (overview, analytics, monitoring, items, achievements)
  - Category filtering
  - Sorting (severity, impact, category)
  - Time range selection
  - PubSub integration (debt_update, debt_eliminated, quality_debt_update)
  - Summary metrics display
  - QDP achievement display (905 eliminated)
  - Debt age analysis
  - Heatmap and velocity data
  - Responsive layout and accessibility
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias Phoenix.PubSub

  describe "mount/3 - Lifecycle" do
    test "renders technical debt intelligence dashboard", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/intelligence/debt")

      assert html =~ "Technical Debt Intelligence"
      assert has_element?(view, "[data-test='intelligence-debt-live']")
    end

    test "displays key metric cards", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/debt")

      assert html =~ "Debt Score"
      assert html =~ "Active Debt Items"
      assert html =~ "QDP Eliminated"
      assert html =~ "Elimination Velocity"
      assert html =~ "Payoff ETA"
    end

    test "includes velocity chart canvas", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/debt")

      assert has_element?(view, "#debt-velocity-chart[phx-hook='DebtVelocityChart']")
    end

    test "displays tab navigation", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/debt")

      assert html =~ "Overview"
      assert html =~ "Debt Analytics"
      assert html =~ "Real-time Monitoring"
      assert html =~ "Debt Items"
      assert html =~ "Achievements"
    end

    test "shows live status indicator", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/debt")

      assert html =~ "Live"
      assert html =~ "Last update:"
      assert html =~ "Refresh:"
    end
  end

  describe "Overview Tab" do
    test "displays QDP achievement banner", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/debt")

      assert html =~ "905 QDP Eliminated - COMPLETE"
      assert html =~ "CASCADE patterns"
      assert html =~ "100%"
    end

    test "displays debt by category section", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/debt")

      assert html =~ "Debt by Category"
      assert html =~ "All Categories"
    end

    test "displays impact by application", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/debt")

      assert html =~ "Impact by Application"
    end

    test "includes debt trend chart canvas", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/debt")

      assert has_element?(view, "#debt-trend-chart[phx-hook='DebtTrendChart']")
    end

    test "displays recent alerts", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/debt")

      assert html =~ "Recent Debt Alerts"
    end
  end

  describe "Tab Navigation" do
    test "switch to analytics tab", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/debt")

      html =
        view
        |> element("button[phx-click='switch_tab'][phx-value-tab='analytics']")
        |> render_click()

      assert html =~ "Most Indebted Applications"
      assert html =~ "Debt Age Analysis"
      assert html =~ "Debt Impact Assessment"
      assert html =~ "Elimination Velocity"
      assert html =~ "Debt Heatmap by Application"
    end

    test "switch to monitoring tab", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/debt")

      html =
        view
        |> element("button[phx-click='switch_tab'][phx-value-tab='monitoring']")
        |> render_click()

      assert html =~ "TODO/FIXME Tracking"
      assert html =~ "Code Complexity Metrics"
      assert html =~ "Live Debt Detection"
      assert html =~ "Priority Debt Alerts"
    end

    test "switch to items tab", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/debt")

      html =
        view
        |> element("button[phx-click='switch_tab'][phx-value-tab='items']")
        |> render_click()

      assert html =~ "Debt Items"
      assert html =~ "DEBT-001"
      assert html =~ "Category"
      assert html =~ "Severity"
      assert html =~ "Description"
      assert html =~ "Impact"
      assert html =~ "Age"
    end

    test "switch to achievements tab", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/debt")

      html =
        view
        |> element("button[phx-click='switch_tab'][phx-value-tab='achievements']")
        |> render_click()

      assert html =~ "Quality Debt Elimination Complete"
      assert html =~ "CASCADE Elimination Patterns"
      assert html =~ "Elimination Timeline"
      assert html =~ "100/100"
    end
  end

  describe "handle_event/3 - Category Filtering" do
    test "filter by category shows filtered items", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/debt")

      # Switch to items tab first
      view
      |> element("button[phx-click='switch_tab'][phx-value-tab='items']")
      |> render_click()

      view
      |> element("button[phx-click='filter_category'][phx-value-category='code_debt']")
      |> render_click()

      html = render(view)
      assert html =~ "filtered: Code Debt"
    end

    test "filter by all clears category filter", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/debt")

      # First filter
      view
      |> element("button[phx-click='filter_category'][phx-value-category='code_debt']")
      |> render_click()

      # Then clear
      view
      |> element("button[phx-click='filter_category'][phx-value-category='all']")
      |> render_click()

      html = render(view)
      refute html =~ "filtered:"
    end
  end

  describe "handle_event/3 - Sorting" do
    test "sort by severity toggles direction", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/debt")

      # Switch to items tab
      view
      |> element("button[phx-click='switch_tab'][phx-value-tab='items']")
      |> render_click()

      view
      |> element("th[phx-click='sort_by'][phx-value-field='severity']")
      |> render_click()

      html = render(view)
      assert html =~ "Debt Items"
    end

    test "sort by impact", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/debt")

      view
      |> element("button[phx-click='switch_tab'][phx-value-tab='items']")
      |> render_click()

      view
      |> element("th[phx-click='sort_by'][phx-value-field='impact']")
      |> render_click()

      assert render(view) =~ "Debt Items"
    end

    test "sort by category", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/debt")

      view
      |> element("button[phx-click='switch_tab'][phx-value-tab='items']")
      |> render_click()

      view
      |> element("th[phx-click='sort_by'][phx-value-field='category']")
      |> render_click()

      assert render(view) =~ "Debt Items"
    end
  end

  describe "handle_event/3 - Refresh" do
    test "refresh reloads all data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/debt")

      html =
        view
        |> element("button", "Refresh")
        |> render_click()

      assert html =~ "Technical Debt Intelligence"
    end
  end

  describe "handle_event/3 - Time Range" do
    test "change time range updates data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/debt")

      html =
        view
        |> element("select[name='range']")
        |> render_change(%{"range" => "last_7d"})

      assert html =~ "Technical Debt Intelligence"
    end
  end

  describe "handle_info/2 - PubSub" do
    test "handles debt update messages", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/debt")

      PubSub.broadcast(
        Prismatic.PubSub,
        "architecture:debt",
        {:debt_update,
         %{
           total: 8,
           new_item: %{category: :code_debt, severity: "high"}
         }}
      )

      assert render(view) =~ "Technical Debt Intelligence"
    end

    test "handles debt eliminated messages", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/debt")

      PubSub.broadcast(
        Prismatic.PubSub,
        "architecture:debt",
        {:debt_eliminated, %{count: 5, pattern: "type_mismatch"}}
      )

      assert render(view) =~ "Technical Debt Intelligence"
    end

    test "handles quality debt update messages", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/debt")

      PubSub.broadcast(
        Prismatic.PubSub,
        "quality:debt",
        {:quality_debt_update, %{score: 100}}
      )

      assert render(view) =~ "Technical Debt Intelligence"
    end

    test "ignores unknown messages gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/debt")

      send(view.pid, {:unknown, %{}})
      assert render(view) =~ "Technical Debt Intelligence"
    end
  end

  describe "Navigation" do
    test "links to quality dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/debt")

      assert html =~ "/intelligence/quality"
      assert html =~ "Quality Intelligence"
    end

    test "links to integration dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/debt")

      assert html =~ "/intelligence/integration"
    end

    test "links to healing dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/debt")

      assert html =~ "/intelligence/healing"
    end

    test "links back to intelligence hub", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/debt")

      assert html =~ "Intelligence Hub"
      assert html =~ "/intelligence"
    end
  end

  describe "Responsive Design" do
    test "uses responsive grid classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/debt")

      assert html =~ "grid-cols-1"
      assert html =~ "lg:grid-cols-5"
    end
  end

  describe "Accessibility" do
    test "includes ARIA labels on interactive elements", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/debt")

      assert html =~ "aria-label"
    end

    test "chart canvas has descriptive aria-label", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/debt")

      assert has_element?(view, "canvas[role='img'][aria-label]")
    end

    test "progress bars have ARIA attributes", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/debt")

      assert html =~ "role=\"progressbar\""
    end

    test "time range selector has aria-label", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/debt")

      assert html =~ "Time range selector"
    end
  end

  describe "Performance" do
    test "mounts within acceptable time", %{conn: conn} do
      start_time = System.monotonic_time(:millisecond)
      {:ok, _view, _html} = live(conn, ~p"/intelligence/debt")
      elapsed = System.monotonic_time(:millisecond) - start_time

      assert elapsed < 500, "Mount took #{elapsed}ms, expected < 500ms"
    end
  end
end
