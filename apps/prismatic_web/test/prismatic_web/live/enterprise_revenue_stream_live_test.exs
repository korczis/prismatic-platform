defmodule PrismaticWeb.EnterpriseRevenueStreamLiveTest do
  @moduledoc """
  Comprehensive test suite for Enterprise Revenue Stream LiveView

  Tests navigation, data presentation, interactions, and export functionality
  for revenue stream detail views.
  """
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  describe "Enterprise Revenue Stream Detail View" do
    test "renders revenue stream detail page for product sales", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/enterprise/revenue/streams/product_sales")

      # Test page title and breadcrumbs
      assert html =~ "Product Sales Analytics"
      assert html =~ "Revenue Stream: Product Sales"
      assert has_element?(view, "nav[aria-label='Breadcrumb']")

      # Test key metrics display
      assert html =~ "Total Revenue"
      assert html =~ "$1,470,000"
      assert html =~ "Active Customers"
      assert html =~ "1,250"
      assert html =~ "Avg Revenue/Customer"
      assert html =~ "$1,176"
      assert html =~ "Churn Rate"
      assert html =~ "5.8%"

      # Test performance indicators
      assert html =~ "+15.2%"
      assert html =~ "42.5% margin"
      assert html =~ "$12,400 LTV"
    end

    test "renders revenue stream detail page for services", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/enterprise/revenue/streams/services")

      assert html =~ "Professional Services Analytics"
      assert html =~ "$735,000"
      assert html =~ "180"
      assert html =~ "+22.8%"
      assert html =~ "38.2% margin"
    end

    test "renders revenue stream detail page for licensing", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/enterprise/revenue/streams/licensing")

      assert html =~ "Software Licensing Analytics"
      assert html =~ "$245,000"
      assert html =~ "45"
      assert html =~ "+8.5%"
      assert html =~ "78.5% margin"
    end

    test "handles unknown stream gracefully", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/enterprise/revenue/streams/unknown_stream")

      assert html =~ "Unknown Stream Analytics"
      assert html =~ "$0"
    end

    test "displays revenue trend chart", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/enterprise/revenue/streams/product_sales")

      # Test chart canvas element
      assert has_element?(view, "canvas#revenue-trend-chart")
      assert has_element?(view, "canvas[phx-hook='Chart']")

      # Test chart data attributes
      chart_element = element(view, "canvas#revenue-trend-chart")
      assert render(chart_element) =~ "data-chart-type=\"line\""
      assert render(chart_element) =~ "data-chart-data"
    end

    test "displays customer segmentation data", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/enterprise/revenue/streams/product_sales")

      # Test customer segments
      assert html =~ "Customer Segmentation"
      assert html =~ "Enterprise"
      assert html =~ "Mid-Market"
      assert html =~ "SMB"

      # Test segment metrics
      assert html =~ "45 customers"
      assert html =~ "$675,000"
      assert html =~ "$15,000"
    end

    test "displays optimization opportunities", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/enterprise/revenue/streams/product_sales")

      # Test optimization section
      assert html =~ "Optimization Opportunities"
      assert html =~ "Pricing Model Optimization"
      assert html =~ "Geographic Expansion"
      assert html =~ "Customer Success Program"

      # Test impact indicators
      assert html =~ "High Impact"
      assert html =~ "+$147,000 potential"
      assert html =~ "+$320,000 potential"
      assert html =~ "+$89,000 potential"
    end

    test "displays risk factors and growth opportunities", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/enterprise/revenue/streams/product_sales")

      # Test risk factors
      assert html =~ "Risk Factors"
      assert html =~ "High competition in mid-market segment"
      assert html =~ "Dependency on key enterprise accounts"
      assert html =~ "Seasonal demand fluctuations"

      # Test growth opportunities
      assert html =~ "Growth Opportunities"
      assert html =~ "Expand into European markets"
      assert html =~ "Develop mid-tier product offerings"
      assert html =~ "Implement usage-based pricing"
    end

    test "handles refresh data event", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/revenue/streams/product_sales")

      # Test refresh button click
      assert render_click(view, "refresh_stream_data") =~ "Product Sales Analytics"

      # Verify data is refreshed (same data in this test, but handler executes)
      assert has_element?(view, "button", "Refresh Data")
    end

    test "handles optimization action events", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/revenue/streams/product_sales")

      # Test optimization initiation
      html = render_click(view, "optimize_stream", %{"optimization_id" => "pricing_optimization"})

      # Should show flash message
      assert html =~ "Optimization strategy initiated for pricing_optimization"
    end

    test "handles export stream analysis event", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/revenue/streams/product_sales")

      # Test export button click
      html = render_click(view, "export_stream_analysis")

      # Should show flash message
      assert html =~ "Stream analysis export initiated"
    end

    test "navigation breadcrumbs work correctly", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/enterprise/revenue/streams/product_sales")

      # Test breadcrumb navigation
      assert has_element?(view, "a[href='/enterprise']", "Enterprise")
      assert has_element?(view, "a[href='/enterprise/revenue']", "Revenue Analytics")
      assert html =~ "Product Sales"
    end

    test "responsive design elements are present", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/enterprise/revenue/streams/product_sales")

      # Test responsive grid classes
      assert html =~ "grid-cols-1"
      assert html =~ "md:grid-cols-2"
      assert html =~ "lg:grid-cols-4"
      assert html =~ "lg:grid-cols-2"

      # Test mobile-friendly design
      assert html =~ "max-w-7xl"
      assert html =~ "px-4 sm:px-6 lg:px-8"
    end

    test "accessibility features are implemented", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/enterprise/revenue/streams/product_sales")

      # Test ARIA labels
      assert html =~ "aria-label=\"Breadcrumb\""
      assert html =~ "aria-current=\"page\""

      # Test semantic HTML structure
      assert has_element?(view, "nav")
      assert has_element?(view, "main")
      assert has_element?(view, "h1")
      assert has_element?(view, "h2")
      assert has_element?(view, "h3")
    end

    test "dark mode classes are present", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/enterprise/revenue/streams/product_sales")

      # Test dark mode responsive classes
      assert html =~ "dark:bg-gray-900"
      assert html =~ "dark:bg-gray-800"
      assert html =~ "dark:text-white"
      assert html =~ "dark:text-gray-400"
      assert html =~ "dark:border-gray-700"
      assert html =~ "dark:hover:bg-gray-700"
    end

    test "performance metrics display correctly", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/enterprise/revenue/streams/product_sales")

      # Test revenue trend metrics
      assert html =~ "245,000"
      assert html =~ "212,000"
      assert html =~ "15.6%"

      # Test customer metrics
      # new customers
      assert html =~ "45"
      # churned customers
      assert html =~ "12"
      # net growth
      assert html =~ "33"

      # Test operational metrics
      # cost per acquisition
      assert html =~ "850"
      # payback period
      assert html =~ "8.2"
      # gross margin
      assert html =~ "42.5"
    end
  end

  describe "Stream-specific behavior" do
    test "product sales stream shows recurring revenue type", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/revenue/streams/product_sales")

      # Verify product sales specific data
      stream_data = :sys.get_state(view.pid).socket.assigns.stream_data
      assert stream_data.type == :recurring
      assert stream_data.stream_id == "product_sales"
    end

    test "services stream shows one-time revenue type", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/revenue/streams/services")

      # Verify services specific data
      stream_data = :sys.get_state(view.pid).socket.assigns.stream_data
      assert stream_data.type == :one_time
      assert stream_data.stream_id == "services"
    end

    test "licensing stream shows subscription revenue type", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/revenue/streams/licensing")

      # Verify licensing specific data
      stream_data = :sys.get_state(view.pid).socket.assigns.stream_data
      assert stream_data.type == :subscription
      assert stream_data.stream_id == "licensing"
    end
  end

  describe "Error handling" do
    test "handles missing stream gracefully", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/enterprise/revenue/streams/nonexistent")

      # Should not crash and show default data
      assert html =~ "Unknown Stream Analytics"
      assert html =~ "$0"
    end

    test "handles malformed stream IDs", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/enterprise/revenue/streams/malformed123!")

      # Should handle gracefully
      assert html =~ "Unknown Stream Analytics"
    end
  end

  describe "Real-time features" do
    test "chart data is properly formatted for JavaScript", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/revenue/streams/product_sales")

      chart_element = element(view, "canvas#revenue-trend-chart")
      chart_html = render(chart_element)

      # Verify JSON data structure
      assert chart_html =~ "\"labels\":"
      assert chart_html =~ "\"datasets\":"
      assert chart_html =~ ~s("label":"Revenue")
      assert chart_html =~ ~s("label":"Customers")
    end

    test "trend analysis data structure is correct", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/revenue/streams/product_sales")

      trend_analysis = :sys.get_state(view.pid).socket.assigns.trend_analysis

      # Verify data structure
      assert is_list(trend_analysis.twelve_month_trend)
      assert is_map(trend_analysis.growth_patterns)
      assert is_list(trend_analysis.leading_indicators)

      # Verify trend data points
      first_trend = List.first(trend_analysis.twelve_month_trend)
      assert Map.has_key?(first_trend, :period)
      assert Map.has_key?(first_trend, :revenue)
      assert Map.has_key?(first_trend, :customers)
    end
  end
end
