defmodule PrismaticWeb.Hub.QualityReportsLiveTest do
  @moduledoc """
  LiveView tests for QualityReportsLive dashboard.

  Meta-testing: The test results dashboard is itself tested —
  verifying mount, tab switching, sorting, search, PubSub updates,
  and rendering of test/benchmark/coverage data.
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias PrismaticWeb.QualityReports.Store

  setup [:register_and_log_in_user]

  setup do
    # Ensure Store is running and clean
    case GenServer.whereis(Store) do
      nil ->
        {:ok, _pid} = Store.start_link([])

      _pid ->
        try do
          :ets.delete_all_objects(:quality_reports_tests)
          :ets.delete_all_objects(:quality_reports_benchmarks)
          :ets.delete_all_objects(:quality_reports_coverage)
          :ets.delete_all_objects(:quality_reports_meta)
        rescue
          ArgumentError -> :ok
        end
    end

    :ok
  end

  describe "mount" do
    test "renders the quality reports dashboard", %{conn: conn} do
      {:ok, view, html} = live(conn, "/hub/quality/reports")

      assert html =~ "Quality Reports"
      assert html =~ "Overview"
      assert html =~ "Test Results"
      assert html =~ "Benchee Reports"
      assert html =~ "Coverage"
    end

    test "shows empty state when no data", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/quality/reports")

      assert html =~ "0"
      assert html =~ "No test data available"
    end

    test "displays test data when available", %{conn: conn} do
      Store.store_test_results(:prismatic, %{
        passed: 42,
        failed: 1,
        skipped: 2,
        total: 45,
        duration_ms: 5000,
        details: []
      })

      Process.sleep(50)

      {:ok, _view, html} = live(conn, "/hub/quality/reports")

      assert html =~ "45"
      assert html =~ "42 passed"
    end
  end

  describe "tab switching" do
    test "switches to tests tab", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/quality/reports")

      html = view |> element("button", "Test Results") |> render_click()
      assert html =~ "App"
      assert html =~ "Passed"
      assert html =~ "Failed"
      assert html =~ "Duration"
      assert html =~ "Pass Rate"
    end

    test "switches to benchmarks tab", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/quality/reports")

      html = view |> element("button", "Benchee Reports") |> render_click()
      assert html =~ "Benchmark"
      assert html =~ "IPS"
      assert html =~ "Avg"
      assert html =~ "Memory"
    end

    test "switches to coverage tab", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/quality/reports")

      html = view |> element("button", "Coverage") |> render_click()
      assert html =~ "Coverage"
      assert html =~ "Import from coveralls.json"
    end

    test "switches back to overview tab", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/quality/reports")

      # Switch to tests first
      view |> element("button", "Test Results") |> render_click()
      # Then back to overview
      html = view |> element("button", "Overview") |> render_click()
      assert html =~ "Total Tests"
      assert html =~ "Pass Rate"
      assert html =~ "Benchmarks"
      assert html =~ "Avg Coverage"
    end
  end

  describe "sorting" do
    test "sorts test results by app name", %{conn: conn} do
      Store.store_test_results(:beta_app, %{passed: 5, failed: 0, skipped: 0, total: 5, duration_ms: 100, details: []})

      Store.store_test_results(:alpha_app, %{
        passed: 10,
        failed: 0,
        skipped: 0,
        total: 10,
        duration_ms: 200,
        details: []
      })

      Process.sleep(50)

      {:ok, view, _html} = live(conn, "/hub/quality/reports")
      view |> element("button", "Test Results") |> render_click()

      # Default sort is by app asc - alpha should be first
      html = render(view)
      alpha_pos = html |> :binary.match("alpha_app") |> elem(0)
      beta_pos = html |> :binary.match("beta_app") |> elem(0)
      assert alpha_pos < beta_pos
    end

    test "toggles sort direction", %{conn: conn} do
      Store.store_test_results(:prismatic, %{
        passed: 10,
        failed: 0,
        skipped: 0,
        total: 10,
        duration_ms: 100,
        details: []
      })

      Process.sleep(50)

      {:ok, view, _html} = live(conn, "/hub/quality/reports")
      view |> element("button", "Test Results") |> render_click()

      # Click sort on "total" column
      html = view |> element("th", "Total") |> render_click()
      assert html =~ "10"
    end
  end

  describe "PubSub real-time updates" do
    test "updates on new test results", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/quality/reports")

      # Store new results (triggers PubSub)
      Store.store_test_results(:prismatic, %{
        passed: 100,
        failed: 0,
        skipped: 0,
        total: 100,
        duration_ms: 10_000,
        details: []
      })

      # Wait for PubSub and re-render
      Process.sleep(100)
      html = render(view)
      assert html =~ "100"
    end

    test "updates on new benchmark results", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/quality/reports")

      Store.store_benchmark_results("my_benchmark", %{
        ips: 50_000.0,
        average_ms: 0.02,
        median_ms: 0.019,
        memory_kb: 2.5,
        samples: 500,
        app: :prismatic
      })

      Process.sleep(100)
      # Switch to benchmarks tab
      html = view |> element("button", "Benchee Reports") |> render_click()
      assert html =~ "my_benchmark"
    end

    test "updates on new coverage data", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/quality/reports")

      Store.store_coverage(:prismatic, %{
        percentage: 92.5,
        lines_covered: 925,
        lines_total: 1000,
        files_covered: 30,
        files_total: 33
      })

      Process.sleep(100)
      # Switch to coverage tab
      html = view |> element("button", "Coverage") |> render_click()
      assert html =~ "92.5%"
    end
  end

  describe "overview tab rendering" do
    test "shows summary cards with correct data", %{conn: conn} do
      Store.store_test_results(:prismatic, %{
        passed: 95,
        failed: 3,
        skipped: 2,
        total: 100,
        duration_ms: 5000,
        details: []
      })

      Store.store_benchmark_results("fast_fn", %{
        ips: 1_000_000.0,
        average_ms: 0.001,
        median_ms: 0.001,
        memory_kb: 0.5,
        samples: 10_000,
        app: :prismatic
      })

      Store.store_coverage(:prismatic, %{
        percentage: 88.0,
        lines_covered: 880,
        lines_total: 1000,
        files_covered: 25,
        files_total: 28
      })

      Process.sleep(50)

      {:ok, _view, html} = live(conn, "/hub/quality/reports")

      # Summary cards
      assert html =~ "Total Tests"
      assert html =~ "100"
      assert html =~ "95 passed"
      assert html =~ "Pass Rate"
      assert html =~ "Benchmarks"
      assert html =~ "Avg Coverage"
      assert html =~ "88.0%"
    end

    test "displays pass rate color coding correctly", %{conn: conn} do
      Store.store_test_results(:prismatic, %{
        passed: 98,
        failed: 0,
        skipped: 2,
        total: 100,
        duration_ms: 5000,
        details: []
      })

      Process.sleep(50)

      {:ok, _view, html} = live(conn, "/hub/quality/reports")
      # 98% pass rate should show green
      assert html =~ "bg-green-500"
    end
  end

  describe "edge cases" do
    test "handles zero tests gracefully", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/quality/reports")
      assert html =~ "0.0%"
    end

    test "handles very large numbers", %{conn: conn} do
      Store.store_test_results(:prismatic, %{
        passed: 999_999,
        failed: 0,
        skipped: 0,
        total: 999_999,
        duration_ms: 999_999,
        details: []
      })

      Process.sleep(50)

      {:ok, _view, html} = live(conn, "/hub/quality/reports")
      assert html =~ "999999"
    end

    test "handles concurrent updates without crash", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/quality/reports")

      # Fire multiple concurrent updates
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            app = String.to_atom("app_#{i}")

            Store.store_test_results(app, %{
              passed: i * 10,
              failed: 0,
              skipped: 0,
              total: i * 10,
              duration_ms: i * 100,
              details: []
            })
          end)
        end

      Task.await_many(tasks)
      Process.sleep(200)

      # Dashboard should still be functional
      html = render(view)
      assert html =~ "Quality Reports"
    end
  end
end
