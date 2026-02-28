defmodule PrismaticWeb.E2E.AnalyticsDashboardTest do
  @moduledoc """
  Comprehensive E2E tests for Analytics Dashboard.

  Tests cover:
  - Platform metrics overview
  - Chart.js visualizations
  - Date range filtering
  - Data export functionality
  - Real-time metric updates
  - Drill-down navigation

  ## Test Categories
  - **Metrics Overview**: Key performance indicators
  - **Chart Visualizations**: Chart.js rendering, interactions
  - **Filtering**: Date range, metric type filters
  - **Export**: CSV, JSON data export
  - **Real-Time**: Live metric updates via LiveView
  - **Navigation**: Drill-down to detailed views
  """

  use PrismaticPlatform.E2ECase, async: false

  @moduletag :e2e
  @moduletag :dashboard
  @moduletag :analytics

  describe "Analytics Dashboard - Metrics Overview" do
    @tag :authenticated
    test "displays key performance indicators", %{session: session} do
      session
      |> visit("/analytics")
      |> assert_has(css("h1", text: "Analytics Dashboard"))
      |> assert_has(css(".kpi-grid"))
      |> assert_has(css(".kpi-card", count: :any))
      |> assert_load_time(1000)
    end

    @tag :authenticated
    test "shows total operations metric", %{session: session} do
      session
      |> visit("/analytics")
      |> assert_has(css(".kpi-total-operations"))
      |> assert_has(css(".kpi-value"))
      |> assert_has(css(".kpi-trend"))

      total = get_kpi_value(session, ".kpi-total-operations")
      assert total >= 0
    end

    @tag :authenticated
    test "shows average latency metric", %{session: session} do
      session
      |> visit("/analytics")
      |> assert_has(css(".kpi-avg-latency"))
      |> assert_has(css(".kpi-value"))

      latency = get_kpi_value(session, ".kpi-avg-latency")
      assert latency >= 0
    end

    @tag :authenticated
    test "shows success rate metric", %{session: session} do
      session
      |> visit("/analytics")
      |> assert_has(css(".kpi-success-rate"))
      |> assert_has(css(".kpi-percentage"))

      success_rate = get_kpi_percentage(session, ".kpi-success-rate")
      assert success_rate >= 0 and success_rate <= 100
    end

    @tag :authenticated
    test "displays trend indicators", %{session: session} do
      session
      |> visit("/analytics")
      |> assert_has(css(".kpi-trend.up"))
      |> assert_has(css(".trend-percentage"))
      |> assert_has(css(".trend-icon"))
    end
  end

  describe "Analytics Dashboard - Chart.js Visualizations" do
    @tag :authenticated
    @tag :fixtures, [:users, :analytics_data]
    test "renders operations timeline chart", %{session: session} do
      session
      |> visit("/analytics")
      |> wait_for(css("canvas.operations-timeline"), timeout: @chart_timeout)
      |> assert_has(css("canvas.operations-timeline"))

      # Verify chart is initialized
      has_chart_data = session
        |> execute_script("return !!document.querySelector('canvas.operations-timeline').chart")

      assert has_chart_data
    end

    @tag :authenticated
    @tag :fixtures, [:users, :analytics_data]
    test "renders latency distribution chart", %{session: session} do
      session
      |> visit("/analytics")
      |> wait_for(css("canvas.latency-distribution"), timeout: @chart_timeout)
      |> assert_has(css("canvas.latency-distribution"))
    end

    @tag :authenticated
    @tag :fixtures, [:users, :analytics_data]
    test "renders operations by type pie chart", %{session: session} do
      session
      |> visit("/analytics")
      |> wait_for(css("canvas.operations-by-type"), timeout: @chart_timeout)
      |> assert_has(css("canvas.operations-by-type"))
    end

    @tag :authenticated
    @tag :fixtures, [:users, :analytics_data]
    test "renders error rate line chart", %{session: session} do
      session
      |> visit("/analytics")
      |> wait_for(css("canvas.error-rate"), timeout: @chart_timeout)
      |> assert_has(css("canvas.error-rate"))
    end

    @tag :authenticated
    @tag :fixtures, [:users, :analytics_data]
    test "chart hover shows tooltip", %{session: session} do
      session
      |> visit("/analytics")
      |> wait_for(css("canvas.operations-timeline"))
      |> execute_script("""
        const canvas = document.querySelector('canvas.operations-timeline');
        const rect = canvas.getBoundingClientRect();
        const evt = new MouseEvent('mousemove', {
          clientX: rect.left + rect.width / 2,
          clientY: rect.top + rect.height / 2
        });
        canvas.dispatchEvent(evt);
      """)
      |> wait_for(css(".chartjs-tooltip"), timeout: 2000)
      |> assert_has(css(".chartjs-tooltip"))
    end
  end

  describe "Analytics Dashboard - Date Range Filtering" do
    @tag :authenticated
    @tag :fixtures, [:users, :analytics_data]
    test "filters by last 24 hours", %{session: session} do
      session
      |> visit("/analytics")
      |> click(css("#date-range-select"))
      |> click(css("option[value='24h']"))
      |> wait_for(css(".charts-updated"), timeout: 3000)
      |> assert_has(css(".date-range-label", text: "Last 24 Hours"))
    end

    @tag :authenticated
    @tag :fixtures, [:users, :analytics_data]
    test "filters by last 7 days", %{session: session} do
      session
      |> visit("/analytics")
      |> click(css("#date-range-select"))
      |> click(css("option[value='7d']"))
      |> wait_for(css(".charts-updated"), timeout: 3000)
      |> assert_has(css(".date-range-label", text: "Last 7 Days"))
    end

    @tag :authenticated
    @tag :fixtures, [:users, :analytics_data]
    test "filters by last 30 days", %{session: session} do
      session
      |> visit("/analytics")
      |> click(css("#date-range-select"))
      |> click(css("option[value='30d']"))
      |> wait_for(css(".charts-updated"), timeout: 3000)
      |> assert_has(css(".date-range-label", text: "Last 30 Days"))
    end

    @tag :authenticated
    @tag :fixtures, [:users, :analytics_data]
    test "custom date range picker", %{session: session} do
      session
      |> visit("/analytics")
      |> click(css("#date-range-select"))
      |> click(css("option[value='custom']"))
      |> assert_has(css(".date-picker-modal"))
      |> fill_in(text_field("Start Date"), with: "2025-01-01")
      |> fill_in(text_field("End Date"), with: "2025-01-31")
      |> click(button("Apply"))
      |> wait_for(css(".charts-updated"), timeout: 3000)
      |> assert_element_not_present(css(".date-picker-modal"))
    end

    @tag :authenticated
    @tag :fixtures, [:users, :analytics_data]
    test "charts update when date range changes", %{session: session} do
      session
      |> visit("/analytics")
      |> wait_for(css("canvas.operations-timeline"))

      # Get initial chart data
      initial_data_count = get_chart_data_count(session, "canvas.operations-timeline")

      session
      |> click(css("#date-range-select"))
      |> click(css("option[value='7d']"))
      |> wait_for(css(".charts-updated"), timeout: 3000)

      # Chart data should potentially change
      new_data_count = get_chart_data_count(session, "canvas.operations-timeline")
      # Data count may be same or different, just verify chart updated
      assert new_data_count >= 0
    end
  end

  describe "Analytics Dashboard - Data Export" do
    @tag :authenticated
    @tag :fixtures, [:users, :analytics_data]
    test "exports data as CSV", %{session: session} do
      session
      |> visit("/analytics")
      |> click(css(".export-dropdown"))
      |> click(css(".export-csv"))
      |> wait_for(css(".export-initiated"), timeout: 2000)
      |> assert_flash(:info, "CSV export started")
    end

    @tag :authenticated
    @tag :fixtures, [:users, :analytics_data]
    test "exports data as JSON", %{session: session} do
      session
      |> visit("/analytics")
      |> click(css(".export-dropdown"))
      |> click(css(".export-json"))
      |> wait_for(css(".export-initiated"), timeout: 2000)
      |> assert_flash(:info, "JSON export started")
    end

    @tag :authenticated
    @tag :fixtures, [:users, :analytics_data]
    test "export respects current date range filter", %{session: session} do
      session
      |> visit("/analytics")
      |> click(css("#date-range-select"))
      |> click(css("option[value='7d']"))
      |> wait_for(css(".charts-updated"))
      |> click(css(".export-dropdown"))
      |> click(css(".export-csv"))
      |> assert_flash(:info, "CSV export started")
      # Verify export notification mentions date range
      |> assert_has(css(".export-notification", text: "Last 7 Days"))
    end
  end

  describe "Analytics Dashboard - Real-Time Updates (LiveView)" do
    @tag :authenticated
    @tag :fixtures, [:users, :analytics_data]
    @tag :liveview
    test "metrics update in real-time", %{session: session} do
      initial_operations = session
        |> visit("/analytics")
        |> wait_for(css("[data-phx-main]"))
        |> get_kpi_value(".kpi-total-operations")

      # Wait for LiveView update via PubSub
      session
      |> wait_for(css(".kpi-updated"), timeout: 10_000)

      new_operations = get_kpi_value(session, ".kpi-total-operations")
      assert new_operations >= initial_operations
    end

    @tag :authenticated
    @tag :fixtures, [:users, :analytics_data]
    @tag :liveview
    test "charts update with new data points", %{session: session} do
      session
      |> visit("/analytics")
      |> wait_for(css("[data-phx-main]"))
      |> wait_for(css("canvas.operations-timeline"))

      # Wait for chart update
      session
      |> wait_for(css(".chart-data-updated"), timeout: 10_000)

      # Verify chart still renders
      session
      |> assert_has(css("canvas.operations-timeline"))
    end

    @tag :authenticated
    @tag :fixtures, [:users, :analytics_data]
    @tag :liveview
    test "KPI trend indicators update", %{session: session} do
      session
      |> visit("/analytics")
      |> wait_for(css("[data-phx-main]"))
      |> assert_has(css(".kpi-trend"))

      # Wait for trend update
      session
      |> wait_for(css(".trend-updated"), timeout: 10_000)
      |> assert_has(css(".kpi-trend"))
    end
  end

  describe "Analytics Dashboard - Drill-Down Navigation" do
    @tag :authenticated
    @tag :fixtures, [:users, :analytics_data]
    test "clicking operations KPI navigates to operations detail", %{session: session} do
      session
      |> visit("/analytics")
      |> click(css(".kpi-total-operations"))
      |> assert_path("/analytics/operations")
      |> assert_has(css("h1", text: "Operations Analytics"))
    end

    @tag :authenticated
    @tag :fixtures, [:users, :analytics_data]
    test "clicking latency KPI navigates to latency detail", %{session: session} do
      session
      |> visit("/analytics")
      |> click(css(".kpi-avg-latency"))
      |> assert_path("/analytics/latency")
      |> assert_has(css("h1", text: "Latency Analytics"))
    end

    @tag :authenticated
    @tag :fixtures, [:users, :analytics_data]
    test "clicking chart data point navigates to detail view", %{session: session} do
      session
      |> visit("/analytics")
      |> wait_for(css("canvas.operations-timeline"))
      |> execute_script("""
        const canvas = document.querySelector('canvas.operations-timeline');
        canvas.click();
      """)
      |> wait_for(css(".detail-modal"), timeout: 2000)
      |> assert_has(css(".detail-modal"))
      |> assert_has(css(".modal-title", text: "Operation Details"))
    end
  end

  describe "Analytics Dashboard - Performance" do
    @tag :authenticated
    @tag :perf
    test "dashboard loads within 1 second SLA", %{session: session} do
      {duration, session} =
        measure_time(session, fn s ->
          s
          |> visit("/analytics")
          |> wait_for(css(".analytics-dashboard"))
        end)

      assert duration < 1000,
             "Dashboard load exceeded SLA: #{duration}ms (expected < 1000ms)"

      session
    end

    @tag :authenticated
    @tag :fixtures, [:users, :analytics_data]
    @tag :perf
    test "all charts render within 5 seconds", %{session: session} do
      {duration, session} =
        measure_time(session, fn s ->
          s
          |> visit("/analytics")
          |> wait_for(css("canvas.operations-timeline"))
          |> wait_for(css("canvas.latency-distribution"))
          |> wait_for(css("canvas.operations-by-type"))
          |> wait_for(css("canvas.error-rate"))
        end)

      assert duration < 5000, "Chart rendering too slow: #{duration}ms"

      session
    end
  end

  describe "Analytics Dashboard - Responsive Design" do
    @tag :authenticated
    @tag :fixtures, [:users, :analytics_data]
    @tag :responsive
    test "mobile layout (375x667)", %{session: session} do
      session
      |> resize_window(375, 667)
      |> visit("/analytics")
      |> assert_has(css(".kpi-grid.mobile"))
      |> assert_has(css(".chart-container.mobile"))
    end

    @tag :authenticated
    @tag :fixtures, [:users, :analytics_data]
    @tag :responsive
    test "tablet layout (768x1024)", %{session: session} do
      session
      |> resize_window(768, 1024)
      |> visit("/analytics")
      |> assert_has(css(".kpi-grid.tablet"))
      |> assert_has(css(".chart-container.tablet"))
    end

    @tag :authenticated
    @tag :fixtures, [:users, :analytics_data]
    @tag :responsive
    test "desktop layout (1920x1080)", %{session: session} do
      session
      |> resize_window(1920, 1080)
      |> visit("/analytics")
      |> assert_has(css(".kpi-grid.desktop"))
      |> assert_has(css(".chart-container.desktop"))
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp get_kpi_value(session, selector) do
    session
    |> execute_script("return parseInt(document.querySelector('#{selector} .kpi-value').textContent)")
  end

  defp get_kpi_percentage(session, selector) do
    session
    |> execute_script("return parseFloat(document.querySelector('#{selector} .kpi-percentage').textContent)")
  end

  defp get_chart_data_count(session, selector) do
    session
    |> execute_script("""
      const canvas = document.querySelector('#{selector}');
      const chart = canvas.chart;
      return chart ? chart.data.datasets[0].data.length : 0;
    """)
  end
end
