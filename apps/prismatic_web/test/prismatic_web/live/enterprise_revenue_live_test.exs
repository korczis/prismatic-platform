defmodule PrismaticWeb.EnterpriseRevenueLiveTest do
  @moduledoc """
  Comprehensive test suite for EnterpriseRevenueLive.
  
  Tests revenue analytics functionality including:
  - Revenue data visualization
  - Forecasting models execution
  - Performance metrics analysis
  - Real-time revenue tracking
  - Export capabilities
  """
  
  use PrismaticWeb.ConnCase
  
  import Phoenix.LiveViewTest
  import PrismaticWeb.EnterpriseTestHelpers
  import PrismaticWeb.EnterpriseTestFactories
  
  describe "mount and initialization" do
    test "mounts successfully with revenue analytics", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/enterprise/revenue")
      
      assert html =~ "Enterprise Revenue Analytics"
      assert view.assigns.page_title == "Enterprise Revenue Analytics"
      assert view.assigns.active_tab == "overview"
      assert view.assigns.analysis_running == false
    end
    
    test "initializes with revenue data structure", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/revenue")
      
      # Test revenue data structure
      revenue_data = view.assigns.revenue_data
      assert is_map(revenue_data)
      assert Map.has_key?(revenue_data, :total_revenue)
      assert Map.has_key?(revenue_data, :monthly_growth)
      assert Map.has_key?(revenue_data, :revenue_streams)
      assert Map.has_key?(revenue_data, :monthly_breakdown)
      
      # Test revenue streams structure
      assert is_list(revenue_data.revenue_streams)
      assert length(revenue_data.revenue_streams) >= 3
      
      Enum.each(revenue_data.revenue_streams, fn stream ->
        assert Map.has_key?(stream, :name)
        assert Map.has_key?(stream, :amount)
        assert Map.has_key?(stream, :percentage)
      end)
    end
    
    test "initializes forecasting models", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/revenue")
      
      models = view.assigns.forecasting_models
      assert is_list(models)
      assert length(models) >= 3
      
      # Test model structure
      Enum.each(models, fn model ->
        assert Map.has_key?(model, :name)
        assert Map.has_key?(model, :accuracy)
        assert Map.has_key?(model, :prediction)
        assert Map.has_key?(model, :confidence)
        assert Map.has_key?(model, :status)
      end)
    end
    
    test "initializes performance metrics", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/revenue")
      
      metrics = view.assigns.performance_metrics
      assert is_map(metrics)
      
      # Test key performance indicators
      assert Map.has_key?(metrics, :revenue_per_customer)
      assert Map.has_key?(metrics, :customer_acquisition_cost)
      assert Map.has_key?(metrics, :lifetime_value)
      assert Map.has_key?(metrics, :churn_rate)
      assert Map.has_key?(metrics, :conversion_rate)
      assert Map.has_key?(metrics, :average_deal_size)
    end
  end
  
  describe "tab navigation" do
    test "switches between different tabs", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/revenue")
      
      # Switch to forecasting tab
      html = view
      |> element("[phx-click='switch_tab']")
      |> render_click(%{"tab" => "forecasting"})
      
      assert view.assigns.active_tab == "forecasting"
      
      # Switch to performance tab
      html = view
      |> element("[phx-click='switch_tab']")
      |> render_click(%{"tab" => "performance"})
      
      assert view.assigns.active_tab == "performance"
      
      # Switch back to overview
      html = view
      |> element("[phx-click='switch_tab']")
      |> render_click(%{"tab" => "overview"})
      
      assert view.assigns.active_tab == "overview"
    end
  end
  
  describe "revenue data management" do
    test "refreshes revenue data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/revenue")
      
      initial_data = view.assigns.revenue_data
      
      # Refresh data
      html = view
      |> element("[phx-click='refresh_revenue_data']")
      |> render_click()
      
      # Data should be refreshed (structure should remain consistent)
      updated_data = view.assigns.revenue_data
      assert is_map(updated_data)
      assert Map.has_key?(updated_data, :total_revenue)
      assert Map.has_key?(updated_data, :monthly_growth)
    end
    
    test "exports revenue reports", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/revenue")
      
      # Test export functionality
      html = view
      |> element("[phx-click='export_revenue_report']")
      |> render_click()
      
      # Should handle export without errors
      assert html =~ "Revenue Analytics"
    end
  end
  
  describe "forecasting models" do
    test "runs forecasting models", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/revenue")
      
      # Run linear regression model
      html = view
      |> element("[phx-click='run_forecasting_model']")
      |> render_click(%{"model" => "linear_regression"})
      
      assert view.assigns.analysis_running == true
      
      # Wait for completion
      send(view.pid, {:forecasting_complete, "linear_regression"})
      
      assert view.assigns.analysis_running == false
      
      # Models should be updated
      models = view.assigns.forecasting_models
      assert is_list(models)
    end
    
    test "runs ARIMA model", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/revenue")
      
      # Run ARIMA model
      view
      |> element("[phx-click='run_forecasting_model']")
      |> render_click(%{"model" => "arima"})
      
      assert view.assigns.analysis_running == true
      
      # Simulate completion
      send(view.pid, {:forecasting_complete, "arima"})
      
      assert view.assigns.analysis_running == false
    end
    
    test "runs neural network model", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/revenue")
      
      # Run neural network model
      view
      |> element("[phx-click='run_forecasting_model']")
      |> render_click(%{"model" => "neural_network"})
      
      assert view.assigns.analysis_running == true
      
      # Simulate completion
      send(view.pid, {:forecasting_complete, "neural_network"})
      
      assert view.assigns.analysis_running == false
    end
    
    test "handles multiple concurrent model runs", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/revenue")
      
      # Start multiple models
      models = ["linear_regression", "arima", "neural_network"]
      
      Enum.each(models, fn model ->
        view
        |> element("[phx-click='run_forecasting_model']")
        |> render_click(%{"model" => model})
      end)
      
      # Should handle multiple runs
      assert view.assigns.analysis_running == true
      
      # Complete all models
      Enum.each(models, fn model ->
        send(view.pid, {:forecasting_complete, model})
      end)
    end
  end
  
  describe "revenue metrics validation" do
    test "validates revenue amounts are positive", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/revenue")
      
      revenue_data = view.assigns.revenue_data
      
      # Total revenue should be positive
      assert revenue_data.total_revenue > 0
      assert revenue_data.quarterly_revenue > 0
      assert revenue_data.annual_projection > 0
      
      # Revenue streams should sum correctly
      total_percentage = revenue_data.revenue_streams
      |> Enum.map(& &1.percentage)
      |> Enum.sum()
      
      assert total_percentage <= 100
    end
    
    test "validates monthly breakdown consistency", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/revenue")
      
      revenue_data = view.assigns.revenue_data
      monthly_breakdown = revenue_data.monthly_breakdown
      
      # Should have 12 months or current data
      assert length(monthly_breakdown) >= 6
      
      # Each month should have valid data
      Enum.each(monthly_breakdown, fn month_data ->
        assert Map.has_key?(month_data, :month)
        assert Map.has_key?(month_data, :revenue)
        assert month_data.revenue > 0
      end)
    end
    
    test "validates forecasting model accuracy", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/revenue")
      
      models = view.assigns.forecasting_models
      
      Enum.each(models, fn model ->
        # Accuracy should be 0-100
        assert model.accuracy >= 0 and model.accuracy <= 100
        
        # Confidence should be 0-100
        assert model.confidence >= 0 and model.confidence <= 100
        
        # Prediction should be positive
        assert model.prediction > 0
        
        # Status should be valid
        assert model.status in ["completed", "running", "pending", "failed"]
      end)
    end
    
    test "validates performance metrics ranges", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/revenue")
      
      metrics = view.assigns.performance_metrics
      
      # Revenue per customer should be positive
      assert metrics.revenue_per_customer > 0
      
      # CAC should be positive
      assert metrics.customer_acquisition_cost > 0
      
      # LTV should be greater than CAC
      assert metrics.lifetime_value > metrics.customer_acquisition_cost
      
      # Churn rate should be 0-100%
      assert metrics.churn_rate >= 0 and metrics.churn_rate <= 100
      
      # Conversion rate should be 0-100%
      assert metrics.conversion_rate >= 0 and metrics.conversion_rate <= 100
      
      # Average deal size should be positive
      assert metrics.average_deal_size > 0
    end
  end
  
  describe "real-time updates and performance" do
    test "handles high-frequency data updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/revenue")
      
      # Send multiple rapid updates
      for i <- 1..100 do
        updated_data = build_revenue_data()
        |> Map.put(:total_revenue, 2_000_000 + i * 1000)
        
        # Simulate revenue update
        send(view.pid, {:revenue_update, updated_data})
      end
      
      # View should remain stable
      html = render(view)
      assert html =~ "Revenue Analytics"
    end
    
    test "measures forecasting performance", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/revenue")
      
      {_result, duration} = measure_performance(fn ->
        view
        |> element("[phx-click='run_forecasting_model']")
        |> render_click(%{"model" => "linear_regression"})
        
        send(view.pid, {:forecasting_complete, "linear_regression"})
        render(view)
      end)
      
      # Forecasting should complete quickly
      assert duration < 500, "Forecasting took #{duration}ms, expected < 500ms"
    end
  end
  
  describe "chart integration and visualization" do
    test "generates revenue trend charts", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/revenue")
      
      revenue_data = view.assigns.revenue_data
      monthly_breakdown = revenue_data.monthly_breakdown
      
      # Should be suitable for Chart.js
      assert is_list(monthly_breakdown)
      assert length(monthly_breakdown) > 0
      
      # Each data point should be chart-ready
      Enum.each(monthly_breakdown, fn month_data ->
        assert is_binary(month_data.month) or is_integer(month_data.month)
        assert is_integer(month_data.revenue)
      end)
    end
    
    test "generates forecasting visualization data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/revenue")
      
      models = view.assigns.forecasting_models
      
      # Should provide chart-ready data
      chart_data = %{
        labels: Enum.map(models, & &1.name),
        datasets: [
          %{
            label: "Accuracy",
            data: Enum.map(models, & &1.accuracy),
            backgroundColor: "rgba(59, 130, 246, 0.2)",
            borderColor: "rgb(59, 130, 246)"
          }
        ]
      }
      
      assert_valid_chart_data(chart_data)
    end
    
    test "generates performance metrics visualization", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/revenue")
      
      metrics = view.assigns.performance_metrics
      
      # Convert metrics to chart format
      chart_data = %{
        labels: ["Revenue/Customer", "CAC", "LTV", "Churn Rate", "Conversion Rate"],
        datasets: [
          %{
            label: "Performance Metrics",
            data: [
              metrics.revenue_per_customer,
              metrics.customer_acquisition_cost,
              metrics.lifetime_value,
              metrics.churn_rate,
              metrics.conversion_rate
            ]
          }
        ]
      }
      
      assert_valid_chart_data(chart_data)
    end
  end
  
  describe "error handling and edge cases" do
    test "handles missing revenue data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/revenue")
      
      # Send empty revenue data
      send(view.pid, {:revenue_update, %{}})
      
      # Should handle gracefully
      html = render(view)
      assert html =~ "Revenue Analytics"
    end
    
    test "handles forecasting model failures", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/revenue")
      
      # Start forecasting
      view
      |> element("[phx-click='run_forecasting_model']")
      |> render_click(%{"model" => "invalid_model"})
      
      # Send failure message
      send(view.pid, {:forecasting_failed, "Model execution failed"})
      
      # Should handle gracefully
      html = render(view)
      assert html =~ "Revenue Analytics"
    end
    
    test "handles malformed performance data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/revenue")
      
      # Send malformed data
      send(view.pid, {:performance_update, "invalid_data"})
      
      # View should remain functional
      html = render(view)
      assert html =~ "Revenue Analytics"
    end
  end
  
  describe "business logic and calculations" do
    test "calculates revenue growth correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/revenue")
      
      revenue_data = view.assigns.revenue_data
      monthly_breakdown = revenue_data.monthly_breakdown
      
      # Calculate growth rate
      if length(monthly_breakdown) >= 2 do
        latest = List.last(monthly_breakdown)
        previous = Enum.at(monthly_breakdown, -2)
        
        growth_rate = ((latest.revenue - previous.revenue) / previous.revenue) * 100
        
        # Growth rate should be reasonable
        assert growth_rate >= -50 and growth_rate <= 200
      end
    end
    
    test "validates forecasting model consistency", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/revenue")
      
      models = view.assigns.forecasting_models
      
      # Models should have consistent prediction ranges
      predictions = Enum.map(models, & &1.prediction)
      min_prediction = Enum.min(predictions)
      max_prediction = Enum.max(predictions)
      
      # Predictions shouldn't vary wildly (within 50% of each other)
      variation = (max_prediction - min_prediction) / min_prediction
      assert variation <= 0.5, "Forecasting models vary too much: #{variation * 100}%"
    end
  end
  
  describe "accessibility and usability" do
    test "includes proper ARIA labels and roles", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/revenue")
      
      assert_accessibility_features(html)
    end
    
    test "includes responsive design elements", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/revenue")
      
      assert_responsive_design(html)
      assert_flowbite_compatibility(html)
    end
    
    test "includes loading states for async operations", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/revenue")
      
      # Start forecasting
      view
      |> element("[phx-click='run_forecasting_model']")
      |> render_click(%{"model" => "linear_regression"})
      
      # Should show loading state
      html = render(view)
      assert view.assigns.analysis_running == true
    end
  end
end