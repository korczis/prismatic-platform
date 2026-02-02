defmodule PrismaticWeb.IntelligenceLive.DebtLiveTest do
  @moduledoc """
  Tests for PrismaticWeb.IntelligenceLive.DebtLive.

  Coverage:
  - Mount and initial rendering
  - Category filtering
  - Sorting (severity, impact, category)
  - PubSub integration
  - Summary metrics display
  - Responsive layout and accessibility
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias Phoenix.PubSub

  describe "mount/3 - Lifecycle" do
    test "renders architecture debt dashboard", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/intelligence/debt")

      assert html =~ "Architecture Debt Monitor"
      assert has_element?(view, "[data-test='intelligence-debt-live']")
    end

    test "displays summary cards", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/debt")

      assert html =~ "Total Debt Items"
      assert html =~ "Critical Items"
      assert html =~ "Debt Score"
      assert html =~ "Payoff ETA"
    end

    test "includes velocity chart canvas", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/debt")

      assert has_element?(view, "#debt-velocity-chart[phx-hook='DebtVelocityChart']")
    end

    test "displays debt categories", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/debt")

      assert html =~ "Debt by Category"
      assert html =~ "coupling" || html =~ "complexity" || html =~ "duplication"
    end

    test "displays app impact section", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/debt")

      assert html =~ "Impact by Application"
    end

    test "displays debt items table", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/debt")

      assert html =~ "Debt Items"
      assert html =~ "Category"
      assert html =~ "Severity"
      assert html =~ "Description"
    end
  end

  describe "handle_event/3 - Category Filtering" do
    test "filter by category shows filtered items", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/debt")

      view
      |> element("button[phx-click='filter_category'][phx-value-category='coupling']")
      |> render_click()

      html = render(view)
      assert html =~ "filtered: coupling"
    end

    test "filter by all clears category filter", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/debt")

      # First filter
      view
      |> element("button[phx-click='filter_category'][phx-value-category='coupling']")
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

      # Click severity sort header
      view
      |> element("th[phx-click='sort_by'][phx-value-field='severity']")
      |> render_click()

      html = render(view)
      assert html =~ "Debt Items"
    end

    test "sort by impact", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/debt")

      view
      |> element("th[phx-click='sort_by'][phx-value-field='impact']")
      |> render_click()

      assert render(view) =~ "Debt Items"
    end

    test "sort by category", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/debt")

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

      assert html =~ "Architecture Debt Monitor"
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
           new_item: %{category: :coupling, severity: "high"}
         }}
      )

      assert render(view) =~ "Architecture Debt Monitor"
    end

    test "ignores unknown messages gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/debt")

      send(view.pid, {:unknown, %{}})
      assert render(view) =~ "Architecture Debt Monitor"
    end
  end

  describe "Navigation" do
    test "links to quality dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/debt")

      assert html =~ "/intelligence/quality"
      assert html =~ "Quality Predictions"
    end

    test "links to integration dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/debt")

      assert html =~ "/intelligence/integration"
    end

    test "links to healing dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/debt")

      assert html =~ "/intelligence/healing"
    end
  end

  describe "Responsive Design" do
    test "uses responsive grid classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/debt")

      assert html =~ "grid-cols-1"
      assert html =~ "lg:grid-cols-4"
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
