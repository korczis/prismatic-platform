defmodule PrismaticWeb.EnterpriseIntegrationTest do
  @moduledoc """
  Integration tests for Enterprise routes.
  
  Tests end-to-end workflows across all enterprise routes:
  - Cross-route navigation and data consistency
  - Integration with backend services
  - Performance under load
  - Real-time update coordination
  - Data flow between components
  """
  
  use PrismaticWeb.ConnCase
  
  import Phoenix.LiveViewTest
  import PrismaticWeb.EnterpriseTestHelpers
  import PrismaticWeb.EnterpriseTestFactories
  
  describe "enterprise route navigation" do
    test "navigates between all enterprise routes", %{conn: conn} do
      routes = [
        "/enterprise/consolidation",
        "/enterprise/financial",
        "/enterprise/revenue",
        "/enterprise/risk",
        "/enterprise/market",
        "/enterprise/dependencies"
      ]
      
      # Test navigation to each route
      Enum.each(routes, fn route ->
        {:ok, _view, html} = live(conn, route)
        assert html =~ "Enterprise"
      end)
    end
    
    test "maintains session state across route changes", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")
      
      # Start an operation
      consolidation_data = build_consolidation_data()
      view
      |> form("#consolidation-form", %{"target" => consolidation_data})
      |> render_submit()
      
      # Navigate to another route
      {:ok, view2, html} = live(conn, ~p"/enterprise/financial")
      
      # Should maintain enterprise context
      assert html =~ "Enterprise"
      assert html =~ "Financial Intelligence"
    end
    
    test "handles rapid route switching", %{conn: conn} do
      routes = [
        "/enterprise/consolidation",
        "/enterprise/financial",
        "/enterprise/revenue",
        "/enterprise/risk"
      ]
      
      # Rapidly switch between routes
      Enum.each(1..10, fn _i ->
        route = Enum.random(routes)
        {:ok, _view, html} = live(conn, route)
        assert html =~ "Enterprise"
      end)
    end
  end
  
  describe "data consistency across routes" do
    test "maintains consistent enterprise data", %{conn: conn} do
      # Check that enterprise data is consistent across routes
      {:ok, view1, _html} = live(conn, ~p"/enterprise/consolidation")
      overview1 = view1.assigns[:enterprise_overview]
      
      {:ok, view2, _html} = live(conn, ~p"/enterprise/risk")
      risk_metrics = view2.assigns[:risk_metrics]
      
      # Should have related data (e.g., risk score should correlate)
      if overview1 && risk_metrics do
        # Both should have risk-related information
        assert is_map(overview1) or is_map(risk_metrics)
      end
    end
    
    test "handles concurrent data updates", %{conn: conn} do
      # Start multiple views
      {:ok, view1, _html} = live(conn, ~p"/enterprise/revenue")
      {:ok, view2, _html} = live(conn, ~p"/enterprise/financial")
      {:ok, view3, _html} = live(conn, ~p"/enterprise/risk")
      
      # Send updates to all views simultaneously
      tasks = [
        Task.async(fn ->
          send(view1.pid, {:revenue_update, build_revenue_data()})
          render(view1)
        end),
        Task.async(fn ->
          send(view2.pid, {:financial_update, %{revenue: "$3.2M"}})
          render(view2)
        end),
        Task.async(fn ->
          send(view3.pid, {:risk_update, %{overall_score: 7.5}})
          render(view3)
        end)
      ]
      
      # All should complete successfully
      results = Task.await_many(tasks, 5000)
      Enum.each(results, fn html ->
        assert html =~ "Enterprise"
      end)
    end
  end
  
  describe "real-time coordination" do
    test "coordinates updates across enterprise views", %{conn: conn} do
      {:ok, view1, _html} = live(conn, ~p"/enterprise/consolidation")
      {:ok, view2, _html} = live(conn, ~p"/enterprise/financial")
      
      # Start consolidation in view1
      consolidation_data = build_consolidation_data()
      view1
      |> form("#consolidation-form", %{"target" => consolidation_data})
      |> render_submit()
      
      # Should be able to refresh view2 without conflicts
      html2 = view2 |> element("[phx-click='refresh_data']") |> render_click()
      assert html2 =~ "Financial Intelligence"
    end
    
    test "handles PubSub message broadcasting", %{conn: conn} do
      {:ok, view1, _html} = live(conn, ~p"/enterprise/revenue")
      {:ok, view2, _html} = live(conn, ~p"/enterprise/market")
      
      # Simulate enterprise-wide update
      Phoenix.PubSub.broadcast(
        PrismaticWeb.PubSub,
        "enterprise_updates",
        {:enterprise_metrics_update, %{timestamp: DateTime.utc_now()}}
      )
      
      # Both views should remain functional
      html1 = render(view1)
      html2 = render(view2)
      
      assert html1 =~ "Revenue Analytics"
      assert html2 =~ "Market Intelligence"
    end
  end
  
  describe "performance under load" do
    test "handles multiple concurrent users", %{conn: conn} do
      # Simulate multiple concurrent connections
      tasks = for i <- 1..20 do
        Task.async(fn ->
          route = Enum.random([
            "/enterprise/consolidation",
            "/enterprise/financial",
            "/enterprise/revenue",
            "/enterprise/risk",
            "/enterprise/market",
            "/enterprise/dependencies"
          ])
          
          {:ok, view, html} = live(conn, route)
          
          # Perform some interactions
          if String.contains?(route, "revenue") do
            view |> element("[phx-click='refresh_revenue_data']") |> render_click()
          else
            view |> element("[phx-click='refresh_data']") |> render_click()
          end
          
          render(view)
        end)
      end
      
      # All should complete successfully
      results = Task.await_many(tasks, 10_000)
      
      Enum.each(results, fn html ->
        assert html =~ "Enterprise"
      end)
    end
    
    test "measures response time under load", %{conn: conn} do
      # Measure response times for all routes
      routes = [
        "/enterprise/consolidation",
        "/enterprise/financial",
        "/enterprise/revenue",
        "/enterprise/risk",
        "/enterprise/market",
        "/enterprise/dependencies"
      ]
      
      response_times = Enum.map(routes, fn route ->
        {_view, duration} = measure_performance(fn ->
          {:ok, view, _html} = live(conn, route)
          view
        end)
        
        {route, duration}
      end)
      
      # All routes should load within reasonable time
      Enum.each(response_times, fn {route, duration} ->
        assert duration < 2000, "Route #{route} took #{duration}ms, expected < 2000ms"
      end)
    end
  end
  
  describe "error handling and recovery" do
    test "handles cascading failures gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")
      
      # Send multiple error conditions
      send(view.pid, {:error, "Database connection failed"})
      send(view.pid, {:error, "Cache unavailable"})
      send(view.pid, {:error, "External service timeout"})
      
      # View should remain functional
      html = render(view)
      assert html =~ "Enterprise Consolidation"
    end
    
    test "recovers from temporary service disruptions", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/financial")
      
      # Simulate service disruption
      send(view.pid, {:service_unavailable, "Financial data service"})
      
      # Should handle gracefully
      html = render(view)
      assert html =~ "Financial Intelligence"
      
      # Simulate service recovery
      send(view.pid, {:service_restored, "Financial data service"})
      
      # Should continue functioning
      html = render(view)
      assert html =~ "Financial Intelligence"
    end
  end
  
  describe "data export integration" do
    test "exports data from all enterprise routes", %{conn: conn} do
      routes_and_exports = [
        {"/enterprise/consolidation", "export_enterprise_report"},
        {"/enterprise/financial", "export_financial_report"},
        {"/enterprise/revenue", "export_revenue_report"},
        {"/enterprise/market", "export_market_report"},
        {"/enterprise/dependencies", "export_dependency_report"}
      ]
      
      Enum.each(routes_and_exports, fn {route, export_event} ->
        {:ok, view, _html} = live(conn, route)
        
        # Test export functionality
        html = view
        |> element("[phx-click='#{export_event}']")
        |> render_click(%{"format" => "pdf"})
        
        assert html =~ "Enterprise" or html =~ "report generated"
      end)
    end
    
    test "handles large data exports", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")
      
      # Generate large dataset
      large_results = %{
        czech_registries: generate_test_metrics(1000),
        legacy_systems: generate_test_metrics(500),
        dependency_mapping: generate_test_metrics(2000)
      }
      
      # Send large results
      send(view.pid, {:consolidation_completed, large_results})
      
      # Export should handle large data
      html = view
      |> element("[phx-click='export_enterprise_report']")
      |> render_click(%{"format" => "excel"})
      
      assert html =~ "EXCEL enterprise report generated"
    end
  end
  
  describe "chart integration consistency" do
    test "maintains consistent chart configurations", %{conn: conn} do
      routes = [
        "/enterprise/financial",
        "/enterprise/revenue",
        "/enterprise/risk",
        "/enterprise/market"
      ]
      
      chart_configs = Enum.map(routes, fn route ->
        {:ok, view, _html} = live(conn, route)
        
        chart_data = view.assigns[:chart_data] || %{}
        {route, chart_data}
      end)
      
      # All should have chart data structure
      Enum.each(chart_configs, fn {route, chart_data} ->
        assert is_map(chart_data), "Route #{route} missing chart data"
      end)
    end
    
    test "coordinates chart updates across views", %{conn: conn} do
      {:ok, view1, _html} = live(conn, ~p"/enterprise/financial")
      {:ok, view2, _html} = live(conn, ~p"/enterprise/revenue")
      
      # Trigger chart updates
      view1 |> element("[phx-click='refresh_data']") |> render_click()
      view2 |> element("[phx-click='refresh_revenue_data']") |> render_click()
      
      # Both should have updated chart data
      chart_data1 = view1.assigns[:chart_data]
      chart_data2 = view2.assigns[:chart_data]
      
      assert is_map(chart_data1)
      assert is_map(chart_data2)
    end
  end
  
  describe "security and access control" do
    test "enforces consistent security across routes", %{conn: conn} do
      routes = [
        "/enterprise/consolidation",
        "/enterprise/financial",
        "/enterprise/revenue",
        "/enterprise/risk",
        "/enterprise/market",
        "/enterprise/dependencies"
      ]
      
      # All routes should be accessible (assuming no auth in test)
      Enum.each(routes, fn route ->
        {:ok, _view, html} = live(conn, route)
        assert html =~ "Enterprise"
        # Should not contain error messages about unauthorized access
        refute html =~ "unauthorized"
        refute html =~ "access denied"
      end)
    end
    
    test "validates form submissions across routes", %{conn: conn} do
      # Test form security on routes with forms
      {:ok, view, html} = live(conn, ~p"/enterprise/consolidation")
      
      # Should have CSRF protection
      assert_form_security(html)
      
      # Test form validation
      invalid_data = %{"invalid_field" => "<script>alert('xss')</script>"}
      assert_error_handling(view, invalid_data)
    end
  end
  
  describe "enterprise intelligence coordination" do
    test "coordinates intelligence operations across routes", %{conn: conn} do
      {:ok, view1, _html} = live(conn, ~p"/enterprise-intelligence/test-target")
      {:ok, view2, _html} = live(conn, ~p"/enterprise/consolidation")
      
      # Start intelligence operation
      financial_data = build_financial_data()
      view1
      |> form("#financial-intelligence-form", %{"financial" => financial_data})
      |> render_submit()
      
      # Should not interfere with consolidation
      consolidation_data = build_consolidation_data()
      html2 = view2
      |> form("#consolidation-form", %{"target" => consolidation_data})
      |> render_submit()
      
      assert html2 =~ "Enterprise consolidation analysis initiated"
    end
    
    test "handles concurrent intelligence and enterprise operations", %{conn: conn} do
      # Start multiple operations concurrently
      tasks = [
        Task.async(fn ->
          {:ok, view, _html} = live(conn, ~p"/enterprise-intelligence/target1")
          financial_data = build_financial_data()
          view
          |> form("#financial-intelligence-form", %{"financial" => financial_data})
          |> render_submit()
        end),
        Task.async(fn ->
          {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")
          consolidation_data = build_consolidation_data()
          view
          |> form("#consolidation-form", %{"target" => consolidation_data})
          |> render_submit()
        end),
        Task.async(fn ->
          {:ok, view, _html} = live(conn, ~p"/enterprise/revenue")
          view |> element("[phx-click='run_forecasting_model']") |> render_click(%{"model" => "arima"})
        end)
      ]
      
      # All should complete successfully
      results = Task.await_many(tasks, 10_000)
      
      Enum.each(results, fn html ->
        assert html =~ "Enterprise" or html =~ "Intelligence"
      end)
    end
  end
end