defmodule PrismaticWeb.E2E.ChartVisualizationTest do
  @moduledoc """
  Comprehensive E2E tests for Chart and Data Visualization components.

  Tests cover:
  - Chart.js rendering
  - Real-time data updates
  - Chart interactions
  - Export functionality
  - Responsive behavior
  - Accessibility features

  ## Test Categories
  - **Rendering**: Chart display, loading
  - **Interaction**: Hover, click, zoom
  - **Data**: Updates, streaming
  - **Export**: Image, data
  """

  use PrismaticPlatform.E2ECase, async: false

  @moduletag :e2e
  @moduletag :charts
  @moduletag :visualization

  describe "Charts - Rendering" do
    @tag :authenticated
    test "operations chart renders on dashboard", %{session: session} do
      session
      |> visit("/dashboard")
      |> wait_for(css("#operations-chart canvas"), timeout: @chart_timeout)
    end

    @tag :authenticated
    test "latency chart renders on dashboard", %{session: session} do
      session
      |> visit("/dashboard")
      |> wait_for(css("#latency-chart canvas"), timeout: @chart_timeout)
    end

    @tag :authenticated
    test "chart shows loading state initially", %{session: session} do
      session
      |> visit("/analytics/operations")
      |> assert_has(css(".chart-loading"))
    end

    @tag :authenticated
    test "chart loading completes", %{session: session} do
      session
      |> visit("/analytics/operations")
      |> wait_for(css(".chart-loaded"), timeout: @chart_timeout)
      |> assert_element_not_present(css(".chart-loading"))
    end

    @tag :authenticated
    test "no data state displayed when empty", %{session: session} do
      session
      |> visit("/analytics/operations?empty=true")
      |> assert_has(css(".no-data-message"))
    end

    @tag :authenticated
    test "chart title displayed", %{session: session} do
      session
      |> visit("/dashboard")
      |> wait_for(css("#operations-chart"), timeout: @chart_timeout)
      |> assert_has(css(".chart-title"))
    end

    @tag :authenticated
    test "chart legend displayed", %{session: session} do
      session
      |> visit("/dashboard")
      |> wait_for(css("#operations-chart"), timeout: @chart_timeout)
      |> assert_has(css(".chart-legend"))
    end
  end

  describe "Charts - Interaction" do
    @tag :authenticated
    test "tooltip appears on hover", %{session: session} do
      session
      |> visit("/dashboard")
      |> wait_for(css("#operations-chart canvas"), timeout: @chart_timeout)
      |> hover(css("#operations-chart canvas"))
      |> assert_has(css(".chart-tooltip"))
    end

    @tag :authenticated
    test "legend items toggleable", %{session: session} do
      session
      |> visit("/dashboard")
      |> wait_for(css("#operations-chart"), timeout: @chart_timeout)
      |> click(css(".legend-item:first-child"))
      |> assert_has(css(".legend-item:first-child.hidden"))
    end

    @tag :authenticated
    test "chart zoom controls visible", %{session: session} do
      session
      |> visit("/analytics/operations")
      |> wait_for(css(".analytics-chart"), timeout: @chart_timeout)
      |> assert_has(css(".zoom-controls"))
      |> assert_has(css(".zoom-in-button"))
      |> assert_has(css(".zoom-out-button"))
      |> assert_has(css(".reset-zoom-button"))
    end

    @tag :authenticated
    test "zoom in works", %{session: session} do
      session
      |> visit("/analytics/operations")
      |> wait_for(css(".analytics-chart"), timeout: @chart_timeout)
      |> click(css(".zoom-in-button"))
      |> assert_has(css(".chart-zoomed"))
    end

    @tag :authenticated
    test "zoom reset works", %{session: session} do
      session
      |> visit("/analytics/operations")
      |> wait_for(css(".analytics-chart"), timeout: @chart_timeout)
      |> click(css(".zoom-in-button"))
      |> click(css(".reset-zoom-button"))
      |> assert_element_not_present(css(".chart-zoomed"))
    end

    @tag :authenticated
    test "click on data point shows details", %{session: session} do
      session
      |> visit("/analytics/operations")
      |> wait_for(css(".analytics-chart canvas"), timeout: @chart_timeout)
      |> click(css(".analytics-chart canvas"))
      |> assert_has(css(".data-point-details"))
    end
  end

  describe "Charts - Data Updates" do
    @tag :authenticated
    test "chart updates with new data", %{session: session} do
      session
      |> visit("/dashboard")
      |> wait_for(css("#operations-chart canvas"), timeout: @chart_timeout)
      |> wait_for(css(".chart-updated"), timeout: 15_000)
    end

    @tag :authenticated
    test "real-time streaming indicator", %{session: session} do
      session
      |> visit("/dashboard")
      |> wait_for(css("#operations-chart"), timeout: @chart_timeout)
      |> assert_has(css(".real-time-indicator"))
    end

    @tag :authenticated
    test "pause real-time updates", %{session: session} do
      session
      |> visit("/dashboard")
      |> wait_for(css("#operations-chart"), timeout: @chart_timeout)
      |> click(css(".pause-updates-button"))
      |> assert_has(css(".updates-paused"))
    end

    @tag :authenticated
    test "resume real-time updates", %{session: session} do
      session
      |> visit("/dashboard")
      |> wait_for(css("#operations-chart"), timeout: @chart_timeout)
      |> click(css(".pause-updates-button"))
      |> click(css(".resume-updates-button"))
      |> assert_element_not_present(css(".updates-paused"))
    end

    @tag :authenticated
    test "animation on data update", %{session: session} do
      session
      |> visit("/dashboard")
      |> wait_for(css("#operations-chart"), timeout: @chart_timeout)
      # Trigger update
      |> execute_script("window.dispatchEvent(new CustomEvent('chart-update'))")
      |> assert_has(css(".chart-animating"))
    end
  end

  describe "Charts - Time Range" do
    @tag :authenticated
    test "time range selector available", %{session: session} do
      session
      |> visit("/analytics/operations")
      |> wait_for(css(".analytics-chart"), timeout: @chart_timeout)
      |> assert_has(css(".time-range-selector"))
    end

    @tag :authenticated
    test "preset time ranges", %{session: session} do
      session
      |> visit("/analytics/operations")
      |> wait_for(css(".time-range-selector"), timeout: @chart_timeout)
      |> click(css(".time-range-selector"))
      |> assert_has(css(".range-option[data-range='1h']", text: "1 Hour"))
      |> assert_has(css(".range-option[data-range='24h']", text: "24 Hours"))
      |> assert_has(css(".range-option[data-range='7d']", text: "7 Days"))
      |> assert_has(css(".range-option[data-range='30d']", text: "30 Days"))
    end

    @tag :authenticated
    test "custom date range", %{session: session} do
      session
      |> visit("/analytics/operations")
      |> wait_for(css(".time-range-selector"), timeout: @chart_timeout)
      |> click(css(".custom-range-button"))
      |> assert_has(css(".date-range-picker"))
    end

    @tag :authenticated
    test "changing range updates chart", %{session: session} do
      session
      |> visit("/analytics/operations")
      |> wait_for(css(".analytics-chart"), timeout: @chart_timeout)
      |> click(css(".time-range-selector"))
      |> click(css(".range-option[data-range='7d']"))
      |> assert_has(css(".chart-loading"))
      |> wait_for(css(".chart-loaded"), timeout: @chart_timeout)
    end
  end

  describe "Charts - Export" do
    @tag :authenticated
    test "export button available", %{session: session} do
      session
      |> visit("/analytics/operations")
      |> wait_for(css(".analytics-chart"), timeout: @chart_timeout)
      |> assert_has(css(".chart-export-button"))
    end

    @tag :authenticated
    test "export as PNG", %{session: session} do
      session
      |> visit("/analytics/operations")
      |> wait_for(css(".analytics-chart"), timeout: @chart_timeout)
      |> click(css(".chart-export-button"))
      |> click(css(".export-option[data-format='png']"))
      |> assert_has(css(".export-started"))
    end

    @tag :authenticated
    test "export as SVG", %{session: session} do
      session
      |> visit("/analytics/operations")
      |> wait_for(css(".analytics-chart"), timeout: @chart_timeout)
      |> click(css(".chart-export-button"))
      |> click(css(".export-option[data-format='svg']"))
      |> assert_has(css(".export-started"))
    end

    @tag :authenticated
    test "export data as CSV", %{session: session} do
      session
      |> visit("/analytics/operations")
      |> wait_for(css(".analytics-chart"), timeout: @chart_timeout)
      |> click(css(".chart-export-button"))
      |> click(css(".export-option[data-format='csv']"))
      |> assert_has(css(".export-started"))
    end

    @tag :authenticated
    test "export data as JSON", %{session: session} do
      session
      |> visit("/analytics/operations")
      |> wait_for(css(".analytics-chart"), timeout: @chart_timeout)
      |> click(css(".chart-export-button"))
      |> click(css(".export-option[data-format='json']"))
      |> assert_has(css(".export-started"))
    end
  end

  describe "Charts - Responsive" do
    @tag :authenticated
    test "chart resizes on window resize", %{session: session} do
      session
      |> resize_window(1920, 1080)
      |> visit("/dashboard")
      |> wait_for(css("#operations-chart canvas"), timeout: @chart_timeout)
      |> resize_window(768, 1024)
      |> wait_for(css(".chart-resized"), timeout: 5000)
    end

    @tag :authenticated
    test "chart visible on mobile", %{session: session} do
      session
      |> resize_window(375, 667)
      |> visit("/dashboard")
      |> wait_for(css("#operations-chart canvas"), timeout: @chart_timeout)
    end

    @tag :authenticated
    test "legend stacks on mobile", %{session: session} do
      session
      |> resize_window(375, 667)
      |> visit("/dashboard")
      |> wait_for(css("#operations-chart"), timeout: @chart_timeout)
      |> assert_has(css(".chart-legend.stacked"))
    end

    @tag :authenticated
    test "touch interaction on mobile", %{session: session} do
      session
      |> resize_window(375, 667)
      |> visit("/dashboard")
      |> wait_for(css("#operations-chart canvas"), timeout: @chart_timeout)
      |> click(css("#operations-chart canvas"))
      |> assert_has(css(".chart-tooltip"))
    end
  end

  describe "Charts - Types" do
    @tag :authenticated
    test "line chart renders", %{session: session} do
      session
      |> visit("/analytics/operations")
      |> wait_for(css(".chart-type-line"), timeout: @chart_timeout)
    end

    @tag :authenticated
    test "bar chart renders", %{session: session} do
      session
      |> visit("/analytics/adapters")
      |> wait_for(css(".chart-type-bar"), timeout: @chart_timeout)
    end

    @tag :authenticated
    test "pie chart renders", %{session: session} do
      session
      |> visit("/analytics/distribution")
      |> wait_for(css(".chart-type-pie"), timeout: @chart_timeout)
    end

    @tag :authenticated
    test "doughnut chart renders", %{session: session} do
      session
      |> visit("/analytics/status")
      |> wait_for(css(".chart-type-doughnut"), timeout: @chart_timeout)
    end

    @tag :authenticated
    test "chart type switcher", %{session: session} do
      session
      |> visit("/analytics/operations")
      |> wait_for(css(".chart-type-switcher"), timeout: @chart_timeout)
      |> click(css(".type-option[data-type='bar']"))
      |> wait_for(css(".chart-type-bar"), timeout: 5000)
    end
  end

  describe "Charts - Accessibility" do
    @tag :authenticated
    @tag :a11y
    test "chart has accessible description", %{session: session} do
      session
      |> visit("/dashboard")
      |> wait_for(css("#operations-chart"), timeout: @chart_timeout)
      |> assert_has(css("#operations-chart[aria-label]"))
    end

    @tag :authenticated
    @tag :a11y
    test "data table alternative available", %{session: session} do
      session
      |> visit("/analytics/operations")
      |> wait_for(css(".analytics-chart"), timeout: @chart_timeout)
      |> assert_has(css(".show-data-table-button"))
      |> click(css(".show-data-table-button"))
      |> assert_has(css(".data-table"))
    end

    @tag :authenticated
    @tag :a11y
    test "color blind friendly colors", %{session: session} do
      session
      |> visit("/dashboard")
      |> wait_for(css("#operations-chart"), timeout: @chart_timeout)
      # Chart should use patterns in addition to colors
      |> assert_has(css(".chart-legend .pattern-indicator"))
    end

    @tag :authenticated
    @tag :a11y
    test "keyboard navigation for chart controls", %{session: session} do
      session
      |> visit("/analytics/operations")
      |> wait_for(css(".analytics-chart"), timeout: @chart_timeout)
      |> send_keys([:tab])
      |> assert_has(css(".chart-control:focus"))
    end
  end

  describe "Charts - Error Handling" do
    @tag :authenticated
    test "error state displayed on data failure", %{session: session} do
      session
      |> visit("/analytics/operations?simulate_error=true")
      |> wait_for(css(".chart-error"), timeout: 10_000)
    end

    @tag :authenticated
    test "retry button on error", %{session: session} do
      session
      |> visit("/analytics/operations?simulate_error=true")
      |> wait_for(css(".chart-error"), timeout: 10_000)
      |> assert_has(css(".retry-chart-button"))
    end

    @tag :authenticated
    test "graceful degradation on partial data", %{session: session} do
      session
      |> visit("/dashboard?partial_data=true")
      |> wait_for(css("#operations-chart"), timeout: @chart_timeout)
      |> assert_has(css(".partial-data-warning"))
    end
  end
end
