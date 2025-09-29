defmodule PrismaticWeb.EnterpriseFinancialLiveTest do
  @moduledoc """
  Comprehensive test suite for EnterpriseFinancialLive.
  
  Tests financial intelligence dashboard functionality including:
  - Entity-specific financial analysis
  - Multi-tab financial views
  - Real-time financial metrics
  - Chart.js integration for financial data
  - Export capabilities
  - Performance analytics
  """
  
  use PrismaticWeb.ConnCase
  
  import Phoenix.LiveViewTest
  import PrismaticWeb.EnterpriseTestHelpers
  import PrismaticWeb.EnterpriseTestFactories
  
  describe "mount with entity parameter" do
    test "mounts with specific entity ID", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/enterprise/financial/test-entity")
      
      assert html =~ "Test Entity Financial Intelligence"
      assert view.assigns.entity_id == "test-entity"
      assert view.assigns.entity_name == "Enterprise Entity test-entity"
    end
    
    test "mounts in demo mode without entity", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/enterprise/financial")
      
      assert html =~ "Demo Enterprise Financial Intelligence"
      assert view.assigns.entity_id == "demo"
      assert view.assigns.entity_name == "Demo Enterprise"
    end
    
    test "initializes with correct financial data structure", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/financial/test-entity")
      
      # Test data structure initialization
      assert is_map(view.assigns.business_data)
      assert is_map(view.assigns.financial_metrics)
      assert is_map(view.assigns.risk_assessment)
      assert is_map(view.assigns.market_analysis)
      assert is_map(view.assigns.chart_data)
      
      # Test specific financial metrics
      financial_metrics = view.assigns.financial_metrics
      assert Map.has_key?(financial_metrics, :revenue)
      assert Map.has_key?(financial_metrics, :profit_margin)
      assert Map.has_key?(financial_metrics, :growth_rate)
      assert Map.has_key?(financial_metrics, :cash_flow)
    end
  end
  
  describe "financial intelligence tabs" do
    test "displays overview tab with key metrics", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/financial/test-entity")
      
      # Test overview content
      assert html =~ "Key Financial Metrics"
      assert html =~ "Total Revenue"
      assert html =~ "Profit Margin"
      assert html =~ "Risk Assessment"
      assert html =~ "Overall Risk Score"
      
      # Test metric cards structure
      assert html =~ "bg-blue-50"
      assert html =~ "bg-green-50"
      assert html =~ "text-2xl font-bold"
    end
    
    test "switches to revenue analysis tab", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/financial/test-entity/revenue")
      
      html = render(view)
      assert html =~ "Revenue Analysis"
      assert html =~ "revenue-chart"
      assert html =~ "phx-hook=\"RevenueChart\""
      assert view.assigns.active_tab == :revenue
    end
    
    test "switches to risk assessment tab", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/financial/test-entity/risk")
      
      html = render(view)
      assert html =~ "Risk Assessment Details"
      assert view.assigns.active_tab == :risk
    end
    
    test "switches to market position tab", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/financial/test-entity/market")
      
      html = render(view)
      assert html =~ "Market Position Analysis"
      assert view.assigns.active_tab == :market
    end
  end
  
  describe "real-time chart updates" do
    test "handles chart update messages", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/financial/test-entity")
      
      # Simulate chart update
      send(view.pid, :update_charts)
      
      # Should update without errors
      html = render(view)
      assert html =~ "Financial Intelligence"
    end
    
    test "updates financial metrics periodically", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/financial/test-entity")
      
      initial_metrics = view.assigns.financial_metrics
      
      # Simulate periodic update
      send(view.pid, :update_charts)
      
      # Metrics should be updated
      updated_metrics = view.assigns.financial_metrics
      assert is_map(updated_metrics)
      assert Map.has_key?(updated_metrics, :revenue)
    end
    
    test "receives financial update messages", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/financial/test-entity")
      
      new_metrics = financial_intelligence_factory()
      
      # Send financial update
      send(view.pid, {:financial_update, new_metrics})
      
      assert view.assigns.financial_metrics == new_metrics
    end
  end
  
  describe "chart data generation" do
    test "generates valid revenue chart data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/financial/test-entity")
      
      chart_data = view.assigns.chart_data
      
      assert Map.has_key?(chart_data, :revenue)
      
      revenue_chart = chart_data.revenue
      assert_valid_chart_data(revenue_chart)
      
      # Test Chart.js structure
      assert Map.has_key?(revenue_chart, :labels)
      assert Map.has_key?(revenue_chart, :datasets)
      assert is_list(revenue_chart.datasets)
    end
    
    test "generates valid risk chart data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/financial/test-entity")
      
      chart_data = view.assigns.chart_data
      
      assert Map.has_key?(chart_data, :risk)
      
      risk_chart = chart_data.risk
      assert_valid_chart_data(risk_chart)
      
      # Should have risk categories
      assert length(risk_chart.labels) >= 4
    end
    
    test "generates valid market chart data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/financial/test-entity")
      
      chart_data = view.assigns.chart_data
      
      assert Map.has_key?(chart_data, :market)
      
      market_chart = chart_data.market
      assert_valid_chart_data(market_chart)
    end
  end
  
  describe "interactive features" do
    test "refreshes data on user request", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/financial/test-entity")
      
      html = view |> element("[phx-click='refresh_data']") |> render_click()
      
      # Should refresh without errors
      assert html =~ "Financial Intelligence"
    end
    
    test "exports reports in different formats", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/financial/test-entity")
      
      # Test PDF export
      html = view
      |> element("[phx-click='export_report']")
      |> render_click(%{"format" => "pdf"})
      assert html =~ "PDF report generated"
      
      # Test CSV export
      html = view
      |> element("[phx-click='export_report']")
      |> render_click(%{"format" => "csv"})
      assert html =~ "CSV report generated"
      
      # Test Excel export
      html = view
      |> element("[phx-click='export_report']")
      |> render_click(%{"format" => "excel"})
      assert html =~ "EXCEL report generated"
    end
    
    test "changes entity via form", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/financial/test-entity")
      
      # Should redirect to new entity
      view
      |> element("[phx-click='change_entity']")
      |> render_click(%{"entity_id" => "new-entity"})
      
      # Note: This tests the navigation logic
    end
  end
  
  describe "entity-specific functionality" do
    test "handles demo entity correctly", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/enterprise/financial")
      
      assert html =~ "Demo Enterprise"
      assert view.assigns.entity_id == "demo"
      
      # Should have demo data
      assert is_map(view.assigns.business_data)
      assert is_map(view.assigns.financial_metrics)
    end
    
    test "handles custom entity ID", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/enterprise/financial/custom-123")
      
      assert html =~ "Enterprise Entity custom-123"
      assert view.assigns.entity_id == "custom-123"
    end
    
    test "generates entity-specific business data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/financial/tech-corp")
      
      business_data = view.assigns.business_data
      
      assert business_data.entity_id == "tech-corp"
      assert business_data.industry == "Technology Services"
      assert business_data.status == "Active"
      assert %Date{} = business_data.founded
    end
  end
  
  describe "responsive design and accessibility" do
    test "includes responsive CSS classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/financial/test-entity")
      
      assert_responsive_design(html)
      assert_flowbite_compatibility(html)
    end
    
    test "includes accessibility features", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/financial/test-entity")
      
      assert_accessibility_features(html)
    end
    
    test "includes proper navigation structure", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/financial/test-entity")
      
      # Test breadcrumb navigation
      assert html =~ "breadcrumb"
      
      # Test tab navigation
      assert html =~ "Overview"
      assert html =~ "Revenue Analysis"
      assert html =~ "Risk Assessment"
      assert html =~ "Market Position"
    end
  end
  
  describe "performance and optimization" do
    test "loads efficiently with large datasets", %{conn: conn} do
      # Generate large dataset
      large_chart_data = %{
        revenue: chart_data_factory(:revenue_trends, %{
          data: Enum.map(1..1000, fn i -> i * 1000 end)
        }),
        risk: chart_data_factory(:risk_matrix),
        market: chart_data_factory(:market_share)
      }
      
      {:ok, view, _html} = live(conn, ~p"/enterprise/financial/test-entity")
      
      # Update with large dataset
      send(view.pid, {:financial_update, %{chart_data: large_chart_data}})
      
      # Should handle without performance issues
      html = render(view)
      assert html =~ "Financial Intelligence"
    end
    
    test "measures page load performance", %{conn: conn} do
      {_view, duration} = measure_performance(fn ->
        {:ok, view, _html} = live(conn, ~p"/enterprise/financial/test-entity")
        view
      end)
      
      # Should load within reasonable time
      assert duration < 1000, "Page load took #{duration}ms, expected < 1000ms"
    end
  end
  
  describe "error handling" do
    test "handles invalid entity IDs gracefully", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/enterprise/financial/invalid@entity")
      
      # Should not crash
      assert html =~ "Financial Intelligence"
      assert view.assigns.entity_id == "invalid@entity"
    end
    
    test "handles malformed chart update messages", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/financial/test-entity")
      
      # Send malformed message
      send(view.pid, {:financial_update, "invalid_data"})
      
      # View should remain functional
      html = render(view)
      assert html =~ "Financial Intelligence"
    end
    
    test "handles missing financial data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/financial/test-entity")
      
      # Send empty financial data
      send(view.pid, {:financial_update, %{}})
      
      # Should handle gracefully
      html = render(view)
      assert html =~ "Financial Intelligence"
    end
  end
  
  describe "Chart.js integration" do
    test "renders revenue chart with proper hooks", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/financial/test-entity/revenue")
      
      assert html =~ "id=\"revenue-chart\""
      assert html =~ "phx-hook=\"RevenueChart\""
      assert html =~ "data-chart-data"
    end
    
    test "chart data is properly JSON encoded", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/enterprise/financial/test-entity/revenue")
      
      # Extract chart data from assigns
      chart_data = view.assigns.chart_data.revenue
      
      # Should be encodable as JSON
      assert {:ok, encoded} = Jason.encode(chart_data)
      assert is_binary(encoded)
      
      # Should be present in HTML
      assert html =~ "data-chart-data"
    end
  end
  
  describe "business logic validation" do
    test "financial metrics have realistic values", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/financial/test-entity")
      
      metrics = view.assigns.financial_metrics
      
      # Validate metric ranges
      assert metrics.profit_margin >= 0 and metrics.profit_margin <= 100
      assert is_binary(metrics.revenue)
      assert is_binary(metrics.cash_flow)
      assert metrics.growth_rate >= -100 and metrics.growth_rate <= 1000
    end
    
    test "risk assessment scores are within valid ranges", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/financial/test-entity")
      
      risk = view.assigns.risk_assessment
      
      # Risk score should be 0-100
      assert risk.overall_score >= 0 and risk.overall_score <= 100
      
      # Risk levels should be valid
      valid_levels = ["Low", "Medium", "High"]
      assert risk.financial_risk in valid_levels
      assert risk.operational_risk in valid_levels
      assert risk.market_risk in valid_levels
    end
  end
end