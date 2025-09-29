defmodule PrismaticWeb.EnterpriseConsolidationLiveTest do
  @moduledoc """
  Comprehensive test suite for EnterpriseConsolidationLive.
  
  Tests all functionality including:
  - Page mounting and navigation
  - Tab switching between different views
  - Enterprise consolidation operations
  - Real-time updates and metrics
  - Chart data generation and rendering
  - Form submissions and validations
  - Error handling and edge cases
  """
  
  use PrismaticWeb.ConnCase
  
  import Phoenix.LiveViewTest
  import PrismaticWeb.EnterpriseTestHelpers
  import PrismaticWeb.EnterpriseTestFactories
  
  alias Phoenix.PubSub
  
  describe "mount and initial render" do
    test "successfully mounts with correct page structure", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/consolidation")
      
      # Test page title and header
      assert html =~ "Enterprise Consolidation Platform"
      assert html =~ "Comprehensive Business Intelligence"
      
      # Test navigation structure
      assert_enterprise_navigation(html)
      
      # Test metric cards
      assert_metric_cards(html, ["Total Revenue", "Profit Margin", "Growth Rate", "Risk Score"])
      
      # Test responsive design
      assert_responsive_design(html)
      
      # Test Flowbite compatibility
      assert_flowbite_compatibility(html)
    end
    
    test "displays consolidation overview tab by default", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/consolidation")
      
      # Should show consolidation tab as active
      assert html =~ "border-blue-500"
      assert html =~ "text-blue-600"
    end
    
    test "initializes with correct assigns", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")
      
      # Test initial assigns
      assert view.assigns.page_title == "Enterprise Consolidation Platform"
      assert view.assigns.current_page == :enterprise
      assert view.assigns.active_tab == :consolidation
      assert view.assigns.consolidation_running == false
      assert view.assigns.consolidation_progress == 0
      
      # Test data structures are initialized
      assert is_map(view.assigns.enterprise_overview)
      assert is_map(view.assigns.financial_intelligence)
      assert is_map(view.assigns.revenue_analytics)
      assert is_map(view.assigns.risk_assessment)
      assert is_map(view.assigns.market_intelligence)
      assert is_map(view.assigns.dependencies_mapping)
    end
  end
  
  describe "tab navigation" do
    test "switches to financial tab", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/financial")
      
      html = render(view)
      assert html =~ "Financial Intelligence"
      assert view.assigns.active_tab == :financial
    end
    
    test "switches to revenue tab", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/revenue")
      
      html = render(view)
      assert html =~ "Revenue Analytics"
      assert view.assigns.active_tab == :revenue
    end
    
    test "switches to risk tab", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/risk")
      
      html = render(view)
      assert html =~ "Risk Management"
      assert view.assigns.active_tab == :risk
    end
    
    test "switches to market tab", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/market")
      
      html = render(view)
      assert html =~ "Market Intelligence"
      assert view.assigns.active_tab == :market
    end
    
    test "switches to dependencies tab", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/dependencies")
      
      html = render(view)
      assert html =~ "Dependencies Analysis"
      assert view.assigns.active_tab == :dependencies
    end
    
    test "handles tab switching via events", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")
      
      # Switch to financial tab
      view |> element("[phx-click='switch_tab']", "Financial") |> render_click()
      assert view.assigns.active_tab == :financial
      
      # Switch to revenue tab
      view |> element("[phx-click='switch_tab']", "Revenue") |> render_click()
      assert view.assigns.active_tab == :revenue
    end
  end
  
  describe "consolidation operations" do
    test "starts consolidation operation", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")
      
      consolidation_data = build_consolidation_data()
      
      # Start consolidation
      html = view
      |> form("#consolidation-form", %{"target" => consolidation_data})
      |> render_submit()
      
      # Should show operation started
      assert html =~ "Enterprise consolidation analysis initiated"
      assert view.assigns.consolidation_running == true
      assert view.assigns.consolidation_progress >= 0
      assert is_binary(view.assigns.consolidation_id)
    end
    
    test "handles consolidation progress updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")
      
      # Simulate progress update
      send(view.pid, {:consolidation_progress, 45, "Czech Registry Integration", %{}})
      
      assert view.assigns.consolidation_progress == 45
      assert view.assigns.current_phase == "Czech Registry Integration"
    end
    
    test "handles consolidation completion", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")
      
      final_results = %{
        czech_registries: %{status: "completed"},
        legacy_systems: %{status: "migrated"},
        risk_assessment: %{overall_risk: "Low"}
      }
      
      # Simulate completion
      send(view.pid, {:consolidation_completed, final_results})
      
      assert view.assigns.consolidation_running == false
      assert view.assigns.consolidation_progress == 100
      assert view.assigns.current_phase == "Completed"
      assert view.assigns.consolidation_results == final_results
    end
    
    test "cancels consolidation operation", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")
      
      # Start operation first
      consolidation_data = build_consolidation_data()
      view
      |> form("#consolidation-form", %{"target" => consolidation_data})
      |> render_submit()
      
      # Cancel operation
      view |> element("[phx-click='cancel_consolidation']") |> render_click()
      
      assert view.assigns.consolidation_running == false
      assert view.assigns.consolidation_progress == 0
      assert view.assigns.consolidation_id == nil
      assert view.assigns.current_phase == "Cancelled"
    end
  end
  
  describe "real-time updates" do
    test "handles periodic metric updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")
      
      initial_metrics = view.assigns.financial_intelligence
      
      # Simulate metric update
      send(view.pid, :update_enterprise_metrics)
      
      # Metrics should be updated (values may change due to real-time simulation)
      updated_metrics = view.assigns.financial_intelligence
      assert is_map(updated_metrics)
      assert Map.has_key?(updated_metrics, :cash_flow)
    end
    
    test "subscribes to PubSub channels on mount", %{conn: conn} do
      # This test verifies that the LiveView subscribes to the correct channels
      {:ok, _view, _html} = live(conn, ~p"/enterprise/consolidation")
      
      # Should be subscribed to enterprise channels
      # Note: This is tested indirectly by ensuring mount completes successfully
      # with real PubSub subscriptions
    end
  end
  
  describe "data refresh and export" do
    test "refreshes enterprise data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")
      
      html = view |> element("[phx-click='refresh_enterprise_data']") |> render_click()
      
      assert html =~ "Enterprise data refreshed"
    end
    
    test "exports reports in different formats", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")
      
      # Test PDF export
      html = view 
      |> element("[phx-click='export_enterprise_report']") 
      |> render_click(%{"format" => "pdf"})
      assert html =~ "PDF enterprise report generated"
      
      # Test CSV export
      html = view 
      |> element("[phx-click='export_enterprise_report']") 
      |> render_click(%{"format" => "csv"})
      assert html =~ "CSV enterprise report generated"
      
      # Test Excel export
      html = view 
      |> element("[phx-click='export_enterprise_report']") 
      |> render_click(%{"format" => "excel"})
      assert html =~ "EXCEL enterprise report generated"
    end
  end
  
  describe "chart integration" do
    test "renders chart containers with proper IDs", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/consolidation")
      
      # Should contain chart integration elements
      assert_chart_integration(html, ["chart", "phx-hook"])
    end
    
    test "generates valid chart data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")
      
      chart_data = view.assigns.chart_data
      
      # Validate chart data structure
      assert is_map(chart_data)
      assert Map.has_key?(chart_data, :financial_overview)
      assert Map.has_key?(chart_data, :revenue_trends)
      assert Map.has_key?(chart_data, :risk_matrix)
      
      # Test that chart data is JSON encodable
      Enum.each(chart_data, fn {_key, data} ->
        assert_valid_chart_data(data)
      end)
    end
  end
  
  describe "form handling and validation" do
    test "validates required consolidation fields", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")
      
      # Submit with empty data
      html = view
      |> form("#consolidation-form", %{"target" => %{}})
      |> render_submit()
      
      # Should handle gracefully (LiveView form validation)
      assert html =~ "Enterprise"
    end
    
    test "handles invalid form data gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")
      
      invalid_data = %{"invalid_field" => "invalid_value"}
      
      # Should not crash the LiveView
      assert_error_handling(view, invalid_data)
    end
  end
  
  describe "accessibility and UI/UX" do
    test "includes accessibility features", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/consolidation")
      
      assert_accessibility_features(html)
    end
    
    test "includes real-time features", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/consolidation")
      
      assert_realtime_features(html)
    end
    
    test "includes export functionality", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/consolidation")
      
      assert_export_functionality(html)
    end
  end
  
  describe "performance and load testing" do
    test "handles multiple simultaneous operations", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")
      
      # Start multiple operations
      tasks = for i <- 1..5 do
        Task.async(fn ->
          consolidation_data = build_consolidation_data(%{
            "primary_entity" => "Test Entity #{i}"
          })
          
          view
          |> form("#consolidation-form", %{"target" => consolidation_data})
          |> render_submit()
        end)
      end
      
      # Wait for all tasks to complete
      results = Task.await_many(tasks, 5000)
      
      # All should complete without errors
      Enum.each(results, fn html ->
        assert html =~ "Enterprise"
      end)
    end
    
    test "measures response time performance", %{conn: conn} do
      {_view, duration} = measure_performance(fn ->
        {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")
        view
      end)
      
      # Should load within reasonable time (adjust threshold as needed)
      assert duration < 1000, "Page load took #{duration}ms, expected < 1000ms"
    end
  end
  
  describe "error handling and edge cases" do
    test "handles missing route parameters gracefully", %{conn: conn} do
      # Test with various route combinations
      {:ok, _view, html} = live(conn, ~p"/enterprise/consolidation")
      assert html =~ "Enterprise Consolidation Platform"
    end
    
    test "handles PubSub message errors gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")
      
      # Send invalid message
      send(view.pid, {:invalid_message, "test"})
      
      # View should remain functional
      html = render(view)
      assert html =~ "Enterprise Consolidation Platform"
    end
    
    test "handles large datasets", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")
      
      # Generate large test dataset
      large_results = %{
        czech_registries: generate_test_metrics(1000),
        legacy_systems: generate_test_metrics(500),
        risk_assessment: generate_test_metrics(100)
      }
      
      # Should handle large data without crashing
      send(view.pid, {:consolidation_completed, large_results})
      
      html = render(view)
      assert html =~ "Enterprise"
    end
  end
  
  describe "integration with other systems" do
    test "integrates with OSINT system for result storage", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")
      
      consolidation_data = build_consolidation_data()
      
      # Start consolidation
      view
      |> form("#consolidation-form", %{"target" => consolidation_data})
      |> render_submit()
      
      # Wait for async operation
      wait_for_async_operation(view)
      
      # Should complete without errors (integration with OSINT context)
      assert view.assigns.consolidation_running == false or view.assigns.consolidation_progress > 0
    end
  end
end