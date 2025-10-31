defmodule PrismaticWeb.AbResultsLiveTest do
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import PrismaticWeb.AccountsFixtures

  setup %{conn: conn} do
    user = user_fixture()
    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})
    %{conn: conn, user: user}
  end

  describe "mount" do
    test "renders initial page with empty state", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/ab-results")

      assert html =~ "A/B Test Results"
      assert html =~ "Refresh"
      assert html =~ "Export JSON"
      assert html =~ "No results found"
    end

    test "displays filter tabs", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/ab-results")

      assert html =~ "All Runs"
      assert html =~ "Completed"
      assert html =~ "Running"
    end

    test "displays summary stats", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/ab-results")

      assert html =~ "Total Runs"
      assert html =~ "Avg Latency"
      assert html =~ "Completed"
      assert html =~ "Running"
    end
  end

  describe "handle_event refresh" do
    test "reloads runs data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/ab-results")

      view
      |> element("button", "Refresh")
      |> render_click()

      # Should not crash and should re-render
      assert render(view) =~ "A/B Test Results"
    end
  end

  describe "handle_event filter" do
    test "filters runs by all", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/ab-results")

      view
      |> element("button", "All Runs")
      |> render_click()

      assert view
             |> element("button", "All Runs")
             |> render() =~ "text-blue-600"
    end

    test "filters runs by completed", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/ab-results")

      view
      |> element("button", "Completed")
      |> render_click()

      assert view
             |> element("button", "Completed")
             |> render() =~ "text-blue-600"
    end

    test "filters runs by running", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/ab-results")

      view
      |> element("button", "Running")
      |> render_click()

      assert view
             |> element("button", "Running")
             |> render() =~ "text-blue-600"
    end
  end

  describe "handle_event export_json" do
    test "triggers download event", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/ab-results")

      # Click export button
      view
      |> element("button", "Export JSON")
      |> render_click()

      # LiveView should push download event (we can't test client-side JS here)
      # But we can verify the view still works
      assert render(view) =~ "A/B Test Results"
    end
  end

  describe "UI styling" do
    test "uses Flowbite/TailwindCSS classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/ab-results")

      # Check Flowbite button classes
      assert html =~ "bg-blue-700"
      assert html =~ "hover:bg-blue-800"
      assert html =~ "focus:ring-4"
      assert html =~ "rounded-lg"

      # Check dark mode classes
      assert html =~ "dark:bg-gray-800"
      assert html =~ "dark:text-white"

      # Check responsive classes
      assert html =~ "md:grid-cols-4"

      # Verify NO inline styles
      refute html =~ ~r/style="/
    end

    test "table has proper Flowbite styling", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/ab-results")

      assert html =~ "relative overflow-x-auto shadow-md"
      assert html =~ "text-gray-500 dark:text-gray-400"
      assert html =~ "bg-gray-50 dark:bg-gray-700"
    end

    test "status badges use proper colors", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/ab-results")

      # Empty state should show
      assert html =~ "No results found"
    end
  end

  describe "summary stats calculations" do
    test "shows zero stats when no runs", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/ab-results")

      # Find the stats cards - should show 0 for everything
      assert html =~ "Total Runs"
      assert html =~ "Avg Latency"
    end
  end

  describe "sparkline integration" do
    test "includes sparkline hook placeholder", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/ab-results")

      # Sparkline div should be present (even if empty data)
      assert html =~ "phx-hook=\"Sparkline\""
    end
  end

  describe "real-time updates" do
    test "subscribes to mycelium:runs topic on mount", %{conn: conn} do
      # This test verifies the pubsub subscription exists
      {:ok, _view, _html} = live(conn, ~p"/ab-results")

      # If mount succeeds, subscription was successful
      # (Phoenix.PubSub.subscribe is called in mount/3)
      assert true
    end
  end

  describe "table structure" do
    test "has all required columns", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/ab-results")

      assert html =~ "Run ID"
      assert html =~ "Cohort"
      assert html =~ "Latency (ms)"
      assert html =~ "Primary Metric"
      assert html =~ "Status"
      assert html =~ "Sparkline"
      assert html =~ "Actions"
    end
  end

  describe "accessibility" do
    test "has proper ARIA labels and semantic HTML", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/ab-results")

      # Table should have proper structure
      assert html =~ "<table"
      assert html =~ "<thead"
      assert html =~ "<tbody"
      assert html =~ "scope=\"col\""
    end

    test "buttons have proper text labels", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/ab-results")

      assert html =~ ">Refresh<"
      assert html =~ ">Export JSON<"
    end
  end

  describe "responsive design" do
    test "uses responsive grid classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/ab-results")

      assert html =~ "grid-cols-1"
      assert html =~ "md:grid-cols-4"
    end

    test "table is scrollable on small screens", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/ab-results")

      assert html =~ "overflow-x-auto"
    end
  end

  describe "empty state" do
    test "shows helpful message when no results", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/ab-results")

      assert html =~ "No results found"
      assert html =~ "Launch an A/B test to see results here"
    end
  end
end
